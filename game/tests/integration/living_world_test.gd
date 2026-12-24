extends SceneTree
## Living World test (run: godot --headless --path game -s res://tests/integration/living_world_test.gd).
## Vermilion Lake (deep basins, the boats float there, moored skiffs you can
## take, the drowned Lantern Grotto: hidden from the map, found by diving,
## its chest), townsfolk never stand in deep water, the World Director (event
## frequency and category settings, which events fit where and when, clear
## spawn spots, one event at a time, cooldowns, completion and clean-up,
## choices with consequences, foes, an event chain from a sinking boat to a
## strongbox, the legendary Blood Moon and Black Stag, the island's older
## events scheduled through it), the world's memory and how people react,
## Mira Vale (her day, the lantern head that needs a boat, gifts that count
## once a day, the festival date, asking her out, the kiss, sunsets, the
## breakup), and that all of it survives saving, loading and old saves.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func frames(n: int) -> void:
	for i in n:
		await process_frame


func put(p: Player, at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at
	p.cam_pivot.global_position = at + Vector3(0, 1.6, 0)


## Steers the player with the stick towards `to` for up to `limit` seconds: true once within 0.7 m.
func walk_to(p: Player, to: Vector3, limit: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.7:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		while world.story.in_dialogue():
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	return false


func hour(h: float) -> void:
	world.sky.time_of_day = h
	Villager.hour = h


func _init() -> void:
	SaveGame.save_dir = "user://test_saves_living"
	SaveGame.legacy_path = "user://test_living_legacy.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_living_legacy.json"))
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	var p: Player = world.player
	var st: GameState = world.state
	var ex: Expansion = world.expansion
	var lake: VermilionLake = ex.lake
	var fi: Fishing = ex.fishing
	var dir: WorldDirector = ex.director
	var mem: WorldMemory = dir.memory
	dir.set_process(false)   # nothing random during the test
	ex.encounters.set_process(false)
	hour(10.0)

	# ================= Vermilion Lake =================
	check(lake != null and lake.lobes.size() == 4, "Lantern Bay opens into a lake of four basins (%d)" % (lake.lobes.size() if lake else 0))
	var deep := lake.depth(-48, 192)
	var lotus := lake.depth(-50, 104)
	var bay := lake.depth(-50, 145)
	check(deep > 8.0 and lotus > 1.0 and lotus < 2.5 and bay > 2.5, "deep water, shallows and the bay (%.1f / %.1f / %.1f m)" % [deep, lotus, bay])
	check(Water.depth_at(Vector3(-48, world.data.height(-48, 192), 192)) > 8.0 and Water.kind_at(Vector3(-28, -6, 162)) == "lake", "the water is really there in every basin")
	check(fi.floats_at(Vector3(-48, 0, 192)) and fi.floats_at(Vector3(-28, 0, 160)) and not fi.floats_at(Vector3(-10, 0, 160)), "boats float in the new basins, not on land")
	check(lake.skiffs.size() == 2, "two skiffs at the jetty")
	var sk: Fishing.Boat = lake.skiffs[0]
	put(p, sk.global_position + Vector3(0, 0.6, 1.5))
	sk.board()
	await frames(5)
	check(p.controller == sk and fi.boat == sk, "a moored skiff can be taken out")
	p.move_input = Vector2(0, -1)
	var b0 := sk.global_position
	await wait(1.5)
	p.move_input = Vector2.ZERO
	check(sk.global_position.distance_to(b0) > 1.0, "and rowed (%.1f m)" % sk.global_position.distance_to(b0))
	p.controller = null
	p.touch_labels = {}
	sk.body.collision_layer = 1
	# Swimming in the lake.
	put(p, Vector3(-48, -3.6 - 1.2, 185))
	await wait(1.0)
	check(p.swim_state == "swim", "out in the Deep Water you swim (%s)" % p.swim_state)
	# The drowned grotto: not on the map, not in rumours, found by diving.
	var names: Array = world.features.map_points().map(func(m) -> String: return m[0])
	check(not "Lantern Grotto: the Drowned Hall" in names, "the drowned hall isn't on the map")
	st.add_item("explorer_compass", 1)
	names = world.features.map_points().map(func(m) -> String: return m[0])
	check(not "Lantern Grotto: the Drowned Hall" in names, "not even with the explorer's compass")
	var gc := lake.grotto_center
	put(p, Vector3(gc.x, -3.6 - 1.2, gc.z - 1.0))
	await wait(1.2)
	check(not st.has_flag("disc:d_lantern_grotto_depths"), "swimming over it at the surface finds nothing")
	put(p, gc + Vector3(0, 0.6, -1.0))
	p._enter_water()
	p.swim_state = "dive"
	await wait(1.5)
	check(st.has_flag("disc:d_lantern_grotto_depths"), "diving down into the hall discovers it")
	var c0 := st.coins
	lake.open_chest(lake.chest)
	check(st.coins == c0 + 160 and st.count("drowned_lantern") == 1 and not lake.chest.enabled, "the keeper's chest: coins and the drowned lantern")
	var shaft := gc + Vector3(lake.cfg.grotto.chimney[0], 0, lake.cfg.grotto.chimney[1])
	var q := PhysicsRayQueryParameters3D.create(Vector3(shaft.x, gc.y + 1.5, shaft.z), Vector3(shaft.x, -3.6 + 3.0, shaft.z))
	q.exclude = [p.get_rid()]
	check(p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "the chimney is open all the way to the surface (a way back up)")
	p.breath = 28.0
	p._leave_water()
	put(p, Vector3(-20, world.data.height(-20, 150) + 0.3, 150))
	await wait(0.5)

	# ================= Townsfolk and deep water =================
	var swimmer: Villager = world.story.spawn_villager({"id": "test_swimmer", "name": "Wet Wil", "role": "villager", "mode": "wander", "home": [-48, 190], "wander": 2.0, "walk_speed": 4.0,
		"outfit": {"model": "male"}, "lines": {"default": ["Blub."]}}, 99)
	await wait(1.5)
	check(swimmer.in_water and swimmer.walking and swimmer.global_position.y > world.data.height(swimmer.global_position.x, swimmer.global_position.z) + 1.0,
		"someone in deep water swims (not walking on the lake bed) towards the shore")
	var tw := Time.get_ticks_msec()
	while swimmer.in_water and Time.get_ticks_msec() - tw < 30000:
		await wait(0.5)
	check(not swimmer.in_water, "and climbs out on dry land")
	world.story.remove_villager("test_swimmer")

	# ================= The World Director =================
	var settings: Dictionary = SaveGame.DEFAULT_SETTINGS
	check(settings.event_frequency == "normal" and settings.events_rare and settings.events_combat and settings.events_ambient, "settings: event frequency and three category toggles")
	var ev_count: int = dir.cfg.events.size()
	check(ev_count >= 80, "%d events to choose from" % ev_count)
	# Brickton's square.
	var sq := Vector3(-300, 0, 4)
	put(p, Vector3(sq.x, world.data.height(sq.x, sq.z) + 0.2, sq.z))
	await wait(0.5)
	var here := dir.places(p.global_position)
	check("town" in here and not "bay" in here, "in Brickton the director knows you're in town (%s)" % [here])
	check(dir.eligible(dir.events.pickpocket, here) and not dir.eligible(dir.events.sinking_boat, here), "a pickpocket fits the town; a sinking boat doesn't")
	hour(13.0)
	check(not dir.eligible(dir.events.tavern_brawl, here), "no tavern brawl at noon")
	hour(21.0)
	check(dir.eligible(dir.events.tavern_brawl, here), "but there is one in the evening")
	hour(10.0)
	dir.set_settings("normal", true, false, true)
	check(not dir.eligible(dir.events.caravan_ambush, ["road", "anywhere", "wild"]), "combat events off: no ambushes")
	dir.set_settings("normal", false, true, true)
	check(not dir.eligible(dir.events.meteor_shower, ["wild", "anywhere"]), "rare events off: no falling stars")
	dir.set_settings("normal", true, true, false)
	check(not dir.eligible(dir.events.street_performer, here), "ambient events off: no street performers")
	dir.set_settings("normal", true, true, true)
	var counts := {}
	for i in 400:
		var id := dir.pick()
		var tier := str(dir.events[id].tier) if id != "" else ""
		counts[tier] = int(counts.get(tier, 0)) + 1
	check(int(counts.get("ordinary", 0)) > int(counts.get("unusual", 0)) and int(counts.get("unusual", 0)) >= int(counts.get("rare", 0)), "ordinary things happen most, rare things least %s" % [counts])
	check(float(dir.cfg.frequency.low) > float(dir.cfg.frequency.normal) and float(dir.cfg.frequency.chaotic) < float(dir.cfg.frequency.high), "Low waits longer between events, Chaotic hardly at all")

	# A pickpocket: your purse, a chase, the coins back.
	st.add_coins(100)
	var before := st.coins
	check(dir.start("pickpocket"), "a pickpocket strikes")
	var ev: WorldEvent = dir.active
	check(st.coins < before, "your purse is lighter (%d -> %d)" % [before, st.coins])
	var ok_spots := true
	for a in ev.actors.values():
		if a.global_position.distance_to(p.global_position) < 1.0:
			ok_spots = false
	check(ok_spots and dir.spot_ok(ev.anchor + Vector3(0.01, 0, 0.01)) == dir.spot_ok(ev.anchor), "event people never appear on top of you, on a clear spot")
	check(not dir.start("street_performer"), "only one event at a time")
	await wait(1.0)
	var thief: Villager = ev.data.get("thief")
	check(thief != null and thief.walking and thief.global_position.distance_to(p.global_position) > 2.0, "the thief runs for it")
	put(p, thief.global_position + Vector3(0.5, 0.2, 0))
	await wait(0.3)
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)
	check(st.coins >= before and ev.done and ev.outcome == "caught", "caught: every coin back (%d)" % st.coins)
	check(mem.last_outcome("pickpocket") == "caught" and mem.tally("thieves_caught") == 1, "the world remembers how it went")
	check(not dir.eligible(dir.events.pickpocket, dir.places(p.global_position)), "and the same thing won't happen again today")
	await wait(2.0)
	check(world.story.by_id.has("ev_pickpocket_thief"), "the thief slinks off on foot, not into thin air")
	var away := p.global_position + Vector3(0, 0, 150)   # once you're well away...
	put(p, Vector3(away.x, world.data.height(away.x, away.z) + 0.3, away.z))
	await wait(7.0)
	check(not world.story.by_id.has("ev_pickpocket_thief") and not is_instance_valid(ev), "...everything it brought is cleared away")

	# A begging veteran: a choice with consequences (genuine or not).
	dir._last = ""
	check(dir.start("begging_veteran"), "an old soldier asks for a coin")
	ev = dir.active
	var vet: Villager = ev.actors.vet
	var convo := dir.talk(vet)
	check(convo.get("choices", []).size() == 3, "he has something to say, and you have choices")
	var h0 := mem.tally("helped")
	var c1 := st.coins
	convo.on_choice.call(0)
	check(st.coins == c1 - 10, "giving costs 10 coins")
	check((ev.variant == "genuine" and mem.tally("helped") == h0 + 1) or (ev.variant == "fake" and mem.tally("cheated_by") >= 1), "and it matters whether he was genuine (%s)" % ev.variant)
	await wait(0.2)
	check(ev.done, "the event is over")
	await wait(1.0)

	# Bandits robbing a caravan on the road: beat them for the merchant's thanks.
	var road := Vector3(-150, 0, 10)
	put(p, Vector3(road.x, world.data.height(road.x, road.z) + 0.2, road.z))
	await wait(0.5)
	dir._last = ""
	var at := dir.clear_spot(14.0)
	check(at != Vector3.INF and dir.start("caravan_ambush", at), "bandits rob a caravan")
	ev = dir.active
	check(ev.foes.size() == 3 and ev.actors.has("merchant"), "three bandits and their victim")
	var c2 := st.coins
	for f in ev.foes:
		f._yield()
	await wait(0.5)
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)
	check(ev.done and ev.outcome == "saved" and st.coins >= c2 + 60, "beaten: the merchant pays (%d)" % (st.coins - c2))
	await wait(1.0)

	# The island's older events now run through the director.
	dir._last = ""
	check(dir.start("feature_merchant"), "the travelling merchant is one of the director's events")
	check(not world.features.event.is_empty() and not dir.can_run(), "and while it's on, nothing else starts")
	world.features.end_event()
	await wait(0.2)

	# ---- An event chain: a sinking boat -> a wreck -> a letter -> a strongbox ----
	put(p, Vector3(-20, world.data.height(-20, 150) + 0.3, 150))
	await wait(0.5)
	dir._last = ""
	check(dir.start("sinking_boat"), "a fishing boat is sinking out on the lake")
	ev = dir.active
	var boat: Node3D = ev.set_pieces.s.boat
	put(p, boat.global_position + Vector3(2.0, -1.3, 0))
	await wait(1.0)
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)
	check(ev.done and ev.outcome == "rescued" and mem.tally("sailors_rescued") == 1, "swim out to the rower: rescued")
	check(mem.chain("wreck") == 1 and dir.eligible(dir.events.wreck_dive, dir.places(p.global_position)), "and his story starts a chain: the old wreck")
	p._leave_water()
	await wait(1.0)
	dir._last = ""
	check(dir.start("wreck_dive", Vector3(-30, world.data.height(-30, 175), 175)), "the wreck is out there now")
	ev = dir.active
	var packet: Interactable = null
	for n in ev.get_children():
		if n is Interactable and n.label.contains("oilskin"):
			packet = n
	check(packet != null and packet.global_position.y < -8.0, "deep down, in the wreck's hold: a packet")
	packet.use()
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)
	check(mem.chain("wreck") == 2, "a letter: the strongbox is under the Moon Bridge")
	var box: Interactable = null
	for n in ev.get_children():
		if n is Interactable and n.label.contains("strongbox"):
			box = n
	var c3 := st.coins
	box.use()
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)
	check(mem.chain("wreck") == 3 and st.coins == c3 + 150 and ev.done, "and there it is: the chain pays off")
	check(not dir.eligible(dir.events.wreck_dive, dir.places(p.global_position)), "the wreck is done with")
	await wait(1.0)

	# ---- Legendary: the Blood Moon, survived until dawn ----
	p._leave_water()
	put(p, Vector3(-10, world.data.height(-10, 140) + 0.3, 140))
	await wait(0.5)
	hour(22.0)
	world.weather.set_weather("clear")
	dir._last = ""
	check(dir.eligible(dir.events.blood_moon, ["anywhere"]) or st.level < 2, "the Blood Moon can rise at night")
	st.level = maxi(st.level, 2)
	check(dir.start("blood_moon"), "the Blood Moon rises")
	ev = dir.active
	await wait(1.0)
	check(ev.set_pieces.s.tint.color.a > 0.0, "the sky goes red")
	await wait(5.0)
	hour(6.2)
	await wait(1.5)
	check(ev.done and ev.outcome == "survived" and st.count("blood_moon_shard") == 1, "seen through to dawn: a shard of it")
	await wait(1.0)

	# ---- Legendary: the Black Stag leads the patient to its shrine ----
	hour(23.0)
	var woods := Vector3(60, 0, -60)
	put(p, Vector3(woods.x, world.data.height(woods.x, woods.z) + 0.2, woods.z))
	await wait(0.5)
	dir._last = ""
	check(dir.start("black_stag"), "a black stag watches from the trees")
	ev = dir.active
	var stag: Creature = ev.set_pieces.s.stag
	put(p, stag.global_position + (p.global_position - stag.global_position).normalized() * 8.0 + Vector3(0, 0.3, 0))
	await wait(1.0)
	check(ev.set_pieces.s.phase == "lead", "walk up quietly and it turns to lead you")
	put(p, ev.set_pieces.s.shrine + Vector3(4, 0.5, 4))
	for i in 40:
		stag.global_position = ev.set_pieces.s.shrine
		await frames(2)
	var shrine: Interactable = null
	for n in ev.get_children():
		for m in n.find_children("*", "Interactable", true, false):
			shrine = m
	check(shrine != null, "to an old shrine")
	if shrine:
		shrine.use()
		while world.story.in_dialogue():
			world.hud.dialogue_advanced.emit()
			await frames(2)
	check(st.count("stag_charm") == 1 and ev.done, "and its gift")
	hour(10.0)
	await wait(1.0)

	# ---- Memory: what people say ----
	for i in 3:
		mem.add("duels_won", 1)
	check(mem.title() == "the Duelist", "win three duels and folk call you the Duelist")
	mem.add("guards_helped", 2)
	var guard: Villager = null
	var kid: Villager = world.story.by_id.get("kid")
	for v in world.story.villagers:
		if v.role == "guard":
			guard = v
	var said_g := ""
	for i in 8:
		said_g += dir.react(guard) + "|"
	check(said_g.contains("garrison") or said_g.contains("the lads"), "guards greet a friend of the garrison")
	st.flags["memory_gift_day"] = dir.day()      # (now and then somebody has a present for you instead: not now)
	check(kid != null and dir.react(kid).contains("the Duelist"), "children shout your title")
	mem.add("stole", 2)
	check(mem.notoriety() >= 3 and dir.eligible(dir.events.bounty_hunters, ["anywhere"]), "the notorious attract bounty hunters")

	# ================= Mira Vale =================
	var mira: Mira = ex.mira
	var mv: Villager = mira.v
	check(mv != null and mv.display_name == "Mira Vale" and mira.stage() == "", "Mira Vale, the lantern-maker")
	world.weather.set_weather("clear", 1000.0)   # long enough for the clock jumps below: a storm keeps her home
	hour(10.0)
	await wait(1.2)
	check(mira.place == "stall", "by day she's at her lantern stall (%s)" % mira.place)
	hour(18.5)
	await wait(1.2)
	check(mira.place == "pier", "at sunset, on the pier (%s; weather %s, event %s)" % [mira.place, world.weather.kind, str(dir.active.def.id) if dir.active and is_instance_valid(dir.active) else "-"])
	hour(23.0)
	await wait(1.2)
	check(mira.place == "home" and not mv.hiding, "at night she goes home (and doesn't vanish)")
	# Her own front door, then her chair by the fire: you can call on her there.
	put(p, mira.door_out + Vector3(2.5, 0.3, 2.5))
	var waited := 0.0
	while waited < 45.0 and not (mira._inside and mv.mode == "sit"):
		await wait(1.0)
		waited += 1.0
	await wait(1.5)   # (if she was out of range she's already home; give the town a moment to wake her)
	check(mira._inside and mv.global_position.distance_to(mira.fireside) < 1.5, "she lets herself into her cottage and sits by the fire (%.1f m)" % mv.global_position.distance_to(mira.fireside))
	check(mv.visible and mv.mode == "sit", "and she's there, visible, when you come in (visible %s, mode %s, seated %s)" % [mv.visible, mv.mode, mv._seated])
	check(not mira.cottage.is_open, "she shuts the door behind her")
	put(p, mira.door_out + Vector3(0, 0.3, 0))
	mira.set_door(true, true)
	var walked := await walk_to(p, mira.door_in + Vector3(0, 0.3, 0), 8.0)
	check(walked, "you can walk in through her open door")
	var los := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 1.4, 0), mv.global_position + Vector3(0, 1.0, 0), 0xFFFFFFFF, [p.get_rid()]))
	check(los.is_empty() or (los.collider as Node).get_parent() is Villager, "and see her across the room")
	mira.set_door(false, true)
	hour(10.0)
	await wait(1.5)
	put(p, mv.global_position + Vector3(1.5, 0.3, 0))
	var mc := mira.talk(mv)
	check(mc.lines.size() == 3 and mc.choices[0].contains("fetch"), "she's lost her lantern head to the wind")
	mc.on_choice.call(0)
	check(mira.stage() == "met" and mira.lens.enabled, "it's out on Heron Rock")
	put(p, mira.lens.global_position + Vector3(1, 0.2, 0))
	mira.lens.use()
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)
	check(st.count("lantern_head") == 0, "too heavy to swim back with: you need a boat")
	if fi.rental == null:
		st.add_coins(10)
		fi.rent_boat()
	fi.boat = fi.rental
	fi.rental.place(mira.lens.global_position + Vector3(3, 0, 0), 0.0)
	mira.lens.use()
	check(st.count("lantern_head") == 1, "with a boat tied up by the rock, you can bring it")
	mc = mira.talk(mv)
	mc.on_choice.call(0)
	check(mira.stage() == "friend" and mira.affection() == 15 and st.count("mira_lantern") == 1, "she's delighted (affection %d)" % mira.affection())
	st.add_item("fish_perch", 2)
	var a0 := mira.affection()
	mira.give("fish_perch")
	var a1 := mira.affection()
	mira.give("fish_perch")
	check(a1 == a0 + 6 and mira.affection() == a1, "a fish makes her happy, but gifts only count once a day (%d -> %d -> %d)" % [a0, a1, mira.affection()])
	var mt := mira.journal_text()
	check(mt.contains("Affection") and mt.contains("Friend"), "her page in the journal shows affection")
	# The festival date.
	mira.m().affection = 55
	var fest: Festival = ex.festival
	var day: int = world.sky.day
	world.sky.day = day + fest.days_until(day)
	mc = mira.talk(mv)
	var inv := -1
	for i in mc.choices.size():
		if str(mc.choices[i]).contains("Festival"):
			inv = i
	check(inv >= 0, "fond enough, you can ask her to the Lantern Festival")
	mc.on_choice.call(inv)
	check(int(mira.m().invited_day) == world.sky.day, "and she says yes")
	hour(20.8)
	fest.begin()
	await wait(1.5)
	check(mira.place == "date", "on the night, she goes to the festival with you")
	put(p, Vector3(-120, world.data.height(-120, 145) + 0.3, 145))
	mv.global_position = Vector3(-119, world.data.height(-119, 146), 146)
	await wait(1.5)
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)
	put(p, Vector3(-112, world.data.height(-112, 140) + 0.3, 140))
	await wait(2.5)
	check(mv.global_position.distance_to(p.global_position) < 5.0, "she walks with you (%.1f m)" % mv.global_position.distance_to(p.global_position))
	mira.m().affection = 65
	mc = mira.talk(mv)
	var ask := -1
	for i in mc.choices.size():
		if str(mc.choices[i]).contains("fireworks"):
			ask = i
	check(ask >= 0, "under the fireworks, you can tell her how you feel")
	var r: Dictionary = mc.on_choice.call(ask)
	var r2: Dictionary = r.on_choice.call(0)
	check(mira.stage() == "dating", "she says yes")
	r2.on_end.call()
	await wait(0.3)
	check(p.controller is Mira.KissScene and p.body.current == "Kiss" and mv.body.current == "Kiss", "and you kiss")
	await wait(4.5)
	check(p.controller == null and p.spring.spring_length > 2.0, "the scene fades and play goes on")
	fest.end()
	world.sky.day += 1   # the festival runs from 16:00 on its own day
	world.weather.set_weather("clear", 1000.0)   # (a random storm would keep her home)
	hour(18.5)
	await wait(1.5)
	mc = mira.talk(mv)
	var opts: Array = mc.choices
	check(opts.has("Kiss"), "afterwards, a kiss is a dialogue option")
	var sun := opts.find("Watch the sunset with her")
	if sun >= 0:
		mc.on_choice.call(sun)
	check(p.well_rested > 0.0, "sunset on the pier together: Well Rested (place %s, weather %s, event %s, hour %.1f, opts %s)" % [mira.place, world.weather.kind, WorldDirector.instance.active.def.id if WorldDirector.instance.active else "none", Villager.hour, opts])
	# Saving and loading keep all of it.
	world.save_game()
	var slot: String = world.current_slot
	mira.m().stage = "friend"
	mem.add("duels_won", -3)
	world._load_slot(slot)
	await wait(1.5)
	check(Mira.instance.stage() == "dating" and Mira.instance.affection() >= 65, "your relationship survives saving and loading")
	check(WorldDirector.instance.memory.tally("duels_won") >= 3 and WorldDirector.instance.memory.chain("wreck") == 3, "and so does the world's memory")
	# The breakup: hurt, then herself again.
	mira = Mira.instance
	mc = mira.talk(mira.v)
	var bi: int = (mc.choices as Array).find("I think we should end this")
	var br: Dictionary = mc.on_choice.call(bi)
	br.on_choice.call(0)
	check(mira.stage() == "broken" and mira.affection() <= 30, "you can end it")
	check(not mira.talk(mira.v).has("choices"), "she needs a few days")
	world.sky.day += 3
	await wait(1.0)
	check(mira.stage() == "friend" and mira.talk(mira.v).lines[0].contains("friends"), "then she's herself again, never hostile")

	# ================= Old saves =================
	var old := {"player": [-300, 2, 4], "progress": {"coins": 77, "level": 3, "items": {"potion": 2}, "flags": {"got_shotgun": true}}, "quests": {}, "hour": 11.0}
	var f := FileAccess.open(SaveGame.legacy_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	SaveGame.list_slots()
	world._load_slot(SaveGame.LEGACY_SLOT)
	await wait(1.5)
	check(world.state.coins == 77 and Mira.instance.stage() == "" and WorldDirector.instance.memory.tally("helped") == 0 and WorldDirector.instance.memory.title() == "",
		"an old save loads with a fresh start for Mira and the world's memory")
	check(world.player.swim_state == "dry" and world.player.stamina_swim == 100.0, "and everything new starts safe")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.legacy_path))
	print("living_world_test: %s" % ("ALL PASSED" if fails == 0 else "%d failure(s)" % fails))
	quit(1 if fails > 0 else 0)
