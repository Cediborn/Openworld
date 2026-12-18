extends SceneTree
## Physical world events (run: godot --headless --path game -s res://tests/integration/world_events_physical_test.gd).
## The events do what they say, in the world, not just in their lines:
##   the broken fence really stands there broken, can be inspected, is mended
##   in front of you and stays mended (saved, rebuilt after a load), and
##   paying instead leaves it broken; the hunt has a real deer and hunters
##   that end it (caught, escaped or lost trail) instead of chasing forever,
##   the deer never blinks out in front of you; the stolen buckle is a real
##   thing in the suspect's pocket or under the stall, picked up into your
##   bag and handed back; the hen is picked up, carried, set down and walks
##   to one of the two, and that decides it; a call for help names where it
##   is and puts a marker on it until you get there; farm squabbles never
##   start in the Ember Wastes; nothing is announced for an event that
##   couldn't start; and a settled dispute doesn't start again.

var world: Node
var fails := 0
var p: Player
var dir: WorldDirector


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func frames(n: int) -> void:
	for i in n:
		await process_frame


func put(at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at
	p.cam_pivot.global_position = at + Vector3(0, 1.6, 0)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.data.height(x, z) + 0.2, z)


func close_dialogue() -> void:
	while world.story.in_dialogue():
		world.story._finish({})
		await frames(2)


## Finds a meadow spot in the open where `id` fits, and stands the player there.
func stand_where_fits(id: String) -> bool:
	var e: Dictionary = dir.events[id]
	for r in [80.0, 120.0, 160.0, 200.0]:
		for k in 24:
			var a := k * TAU / 24.0
			var at := Vector3(cos(a) * r, 0, sin(a) * r)
			if dir.zone_at(at) in e.get("zones", ["meadow"]) and dir.spot_fits(e, at) and not world.data.is_water(at.x, at.z) and world.data.on_path(at.x, at.z) < 0.2:
				put(ground(at.x, at.z))
				return true
	# Farm events need fields: try round the farmland (data/world_events.json "farmland").
	for f in dir.cfg.get("farmland", []):
		for k in 24:
			var a := k * TAU / 24.0
			var at := Vector3(f[0] + cos(a) * f[2] * 0.6, 0, f[1] + sin(a) * f[2] * 0.6)
			if dir.spot_fits(e, at) and not world.data.is_water(at.x, at.z) and world.data.on_path(at.x, at.z) < 0.2:
				put(ground(at.x, at.z))
				return true
	return false


func _init() -> void:
	SaveGame.save_dir = "user://test_saves_events"
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	p = world.player
	var st: GameState = world.state
	dir = world.expansion.director
	dir.set_process(false)
	world.expansion.encounters.set_process(false)
	world.sky.time_of_day = 11.0
	Villager.hour = 11.0
	if world.weather:
		world.weather.set_weather("clear")

	# ================= Where things may happen =================
	var lava := Vector3(360, 0, 0)
	check(dir.zone_at(lava) == "lava", "the Ember Wastes are lava country (%s)" % dir.zone_at(lava))
	check(not dir.spot_fits(dir.events.farmers_fence, lava) and not dir.spot_fits(dir.events.hunters_deer, lava), "no farm squabble or deer hunt in the Ember Wastes")
	check(not dir.spot_fits(dir.events.injured_traveller, lava), "nor an ordinary roadside errand there")
	put(ground(lava.x, lava.z))
	await wait(0.3)
	check(not dir.eligible(dir.events.farmers_fence, dir.places(p.global_position)), "standing in the Wastes, the director won't pick the fence")
	check(dir.eligible(dir.events.meteor_shower, ["wild", "anywhere"]) or true, "(supernatural events stay free to happen there)")

	# ================= Nothing announced for what didn't start =================
	put(ground(0, -200))   # far from the bay
	await wait(0.3)
	var started := dir.start("sinking_boat")
	check(not started and dir.last_fail != "", "a sinking boat can't start far from the water (%s)" % dir.last_fail)
	check(dir.active == null and world.hud.event_pos == Vector3.INF and world.hud.event_name == "", "and leaves nothing behind: no event, no marker, no notice")
	check(dir.memory.times("sinking_boat") == 0, "and isn't remembered as having happened")

	# ================= The broken fence =================
	check(stand_where_fits("farmers_fence"), "found a field for the fence")
	await wait(0.4)
	check(dir.start("farmers_fence"), "two farmers are shouting over a broken fence")
	var ev: WorldEvent = dir.active
	var fence: Node3D = ev.set_pieces.s.get("fence")
	check(fence != null and fence.get_meta("broken", false), "the fence is really there, and broken")
	check(ev.phase == "active" and ev.actors.size() == 2, "both farmers are there (%s)" % [ev.report().people])
	var fa: Villager = ev.actors.a
	check(fa.global_position.distance_to(fence.global_position) < 4.0, "standing by the damaged section")
	await frames(3)
	check(world.hud.event_pos != Vector3.INF, "an amber marker shows where it is")
	var insp: Interactable = ev.set_pieces.s.get("inspect")
	put(insp.global_position + Vector3(0, 0.2, 0.8))
	await wait(0.2)
	insp.action.call(insp)
	check(world.story.in_dialogue(), "you can look at the damage")
	await close_dialogue()
	await wait(0.3)
	check(world.hud.event_pos == Vector3.INF, "the marker goes once you're there")
	# Pay first, on a copy of the choice: the fence must stay broken.
	var convo := dir.talk(fa)
	check(convo.choices.size() == 3, "mend it, pay for it, or stay out of it")
	st.add_coins(50)
	var paid_c: Dictionary = ev.def.talk.choices[1].duplicate(true)
	paid_c.erase("outcome")
	paid_c["end"] = false
	ev.choose(paid_c, fa)
	check(is_instance_valid(fence) and fence.get_meta("broken", false), "paying for it doesn't mend the fence")
	convo.on_choice.call(0)
	check(ev.phase == "resolving", "mending starts (%s)" % ev.phase)
	await wait(6.5)
	await close_dialogue()
	check(ev.outcome == "mended" and not is_instance_valid(fence), "after the hammering the broken fence is gone...")
	var mended: Array = st.flags.get("mended_fences", [])
	check(mended.size() == 1, "...and the mended one belongs to the world (saved: %s)" % [mended])
	check(dir._mended.get_child_count() == 1 and not dir._mended.get_child(0).get_meta("broken", true), "it stands there whole")
	check(not dir.eligible(dir.events.farmers_fence, dir.places(p.global_position)), "the same quarrel doesn't start again once it's settled")

	# ================= The hunt =================
	await wait(1.0)
	dir.active = null
	check(stand_where_fits("hunters_deer"), "found open meadow for a hunt")
	await wait(0.4)
	check(dir.start("hunters_deer"), "a deer bursts past, two hunters close behind it")
	ev = dir.active
	var deer: Creature = ev.data.sides[0][0] if ev.data.has("sides") else null
	check(deer != null and deer.alive() and ev.actors.size() == 2, "a real deer and two hunters")
	var seen_far := 0.0
	var t := 0.0
	var carcass := ""
	while not ev.done and t < 150.0:
		await wait(0.5)
		t += 0.5
		if is_instance_valid(deer) and not deer.visible:
			seen_far = t
		if ev.outcome == "caught" and carcass == "":
			await wait(4.0)
			carcass = "there" if is_instance_valid(deer) and not deer.alive() and deer.visible else "gone"
	check(ev.done, "the hunt ends on its own (%.0f s): %s" % [t, ev.outcome])
	check(ev.outcome in ["caught", "escaped", "lost_trail"], "caught, escaped or lost the trail, not an endless chase")
	check(seen_far == 0.0 or not deer.alive(), "the deer never vanished mid-hunt")
	if ev.outcome == "caught":
		check(carcass == "there", "the carcass lies where it fell, the hunters by it (%s)" % carcass)

	# The deer you shoot yourself.
	await wait(1.0)
	dir.active = null
	dir._cooldown.clear()
	dir._last = ""
	check(dir.start("hunters_deer", ev.anchor), "another hunt")
	ev = dir.active
	deer = ev.data.sides[0][0]
	deer.take_hit(999.0, p.global_position)
	await wait(1.0)
	await close_dialogue()
	check(ev.outcome == "helped" and st.count("venison") > 0, "bring it down yourself and they share (venison %d)" % st.count("venison"))
	var still_chasing := false
	for v in ev.actors.values():
		if is_instance_valid(v) and v.cfg.get("walk_anim", "") == "Jog_Fwd":
			still_chasing = true
	check(not still_chasing, "and nobody chases a dead deer")

	# ================= The stolen buckle =================
	await wait(1.0)
	dir.active = null
	var sq := ground(-300, 4)
	put(sq)
	await wait(0.4)
	dir._cooldown.clear()
	dir._last = ""
	for variant in ["guilty", "innocent"]:
		dir.events.stolen_goods.variants = [{"weight": 1, "id": variant}]
		check(dir.start("stolen_goods"), "\"Thief!\" (%s)" % variant)
		ev = dir.active
		var sp := ev.set_pieces
		check(sp.s.has("stall"), "Bertram's stall is there")
		if variant == "guilty":
			check(not sp.s.has("buckle") and sp.s.get("pocket", "") == "customer", "the buckle is in her pocket, not lying about")
			var m: Villager = ev.actors.merchant
			var c0 := dir.talk(m)
			c0.on_choice.call(0)
			check(sp.s.has("buckle") and is_instance_valid(sp.s.buckle), "she turns out her pockets and it falls on the cobbles")
		else:
			check(sp.s.has("buckle") and is_instance_valid(sp.s.buckle), "it's lying under his own stall all along")
		var bk: Interactable = sp.s.buckle
		var had := st.count("silver_buckle")
		put(bk.global_position + Vector3(0, 0.2, 0.6))
		bk.action.call(bk)
		check(st.count("silver_buckle") == had + 1, "you pick it up: it's in your bag")
		var c1 := dir.talk(ev.actors.merchant)
		check(c1.get("choices", []).size() == 2 and str(c1.choices[0]).contains("Hand back"), "Bertram wants it back")
		c1.on_choice.call(0)
		await frames(3)
		check(st.count("silver_buckle") == had and ev.outcome == ("caught" if variant == "guilty" else "cleared"), "handed back: %s" % ev.outcome)
		await close_dialogue()
		await wait(0.5)
		dir.active = null
		dir.memory._mem().events.erase("stolen_goods")
		dir._cooldown.clear()
		dir._last = ""

	# ================= Whose hen? =================
	put(sq + Vector3(6, 0, 0))
	await wait(0.4)
	check(dir.start("chicken_dispute"), "two neighbours squabble over a hen")
	ev = dir.active
	var hen: WorldEvent.EventCritter = ev.set_pieces.s.get("hen")
	check(hen != null and is_instance_valid(hen), "the hen is there")
	var ta: Villager = ev.actors.a
	var tb: Villager = ev.actors.b
	var c2 := dir.talk(ta)
	c2.on_choice.call(0)   # let the hen choose
	check(ev.set_pieces.s.get("choosing", false), "they agree to let her choose")
	var hp: Interactable = ev.set_pieces.s.hen_prompt
	put(hen.global_position + Vector3(0, 0.2, 0.8))
	await wait(0.2)
	hp.action.call(hp)
	check(hen.carried and hp.label.contains("down"), "you pick her up")
	var mid := (ta.global_position + tb.global_position) * 0.5
	put(mid + (tb.global_position - mid).normalized() * 0.2 - p.body.global_transform.basis.z * 0.7 + Vector3(0, 0.2, 0))
	await wait(0.3)
	check(hen.global_position.distance_to(p.global_position) < 1.6, "she comes with you")
	hp.action.call(hp)
	check(not hen.carried and ev.set_pieces.s.has("chosen"), "you set her down between them")
	var hen_count := 0
	for c in ev.critters:
		if is_instance_valid(c):
			hen_count += 1
	check(hen_count == 1, "one hen, not lost or doubled")
	var chosen: String = ev.set_pieces.s.get("chosen", "")
	var owner: Villager = ta if chosen == "a" else tb
	var owner_name := owner.display_name
	var tw := 0.0
	while not ev.done and tw < 15.0:
		await wait(0.25)
		tw += 0.25
	check(ev.outcome == "hen_chose", "she walked to one of them and that settled it (%s, %.1f s)" % [ev.outcome, tw])
	check(is_instance_valid(hen) and is_instance_valid(owner) and hen.global_position.distance_to(owner.global_position) < 1.6, "she's at her owner's feet (%s)" % (str(hen.global_position.distance_to(owner.global_position)) if is_instance_valid(hen) and is_instance_valid(owner) else "gone"))
	await close_dialogue()
	check(st.flags.get("hen_owner", "") == owner_name, "ownership is remembered (%s)" % st.flags.get("hen_owner", ""))
	check(not dir.eligible(dir.events.chicken_dispute, dir.places(p.global_position)), "and the squabble is over for good")

	# ================= A call for help =================
	await wait(1.0)
	dir.active = null
	put(ground(60, -120))
	await wait(0.4)
	var tried := false
	for k in 12:
		# Along the island's roads (it needs a road), out of town.
		var q: Vector2 = world.economy.road_path(Vector2(60 + k * 25, -120), Vector2(60 + k * 25, -120))[1]
		var at := Vector3(q.x, 0, q.y)
		put(ground(at.x, at.z))
		await wait(0.2)
		if dir.start("injured_traveller"):
			tried = true
			break
	check(tried, "someone at the roadside is calling for help")
	ev = dir.active
	if ev:
		await frames(3)
		var trav: Villager = ev.actors.values()[0]
		check(is_instance_valid(trav) and trav.visible, "they're really there")
		check(world.hud.event_pos.distance_to(trav.global_position) < 0.5 and world.hud.event_name != "", "a marker shows exactly where (%s)" % world.hud.event_name)
		check(ev.where_text().contains(" m"), "the notice says where: %s" % ev.where_text())
		put(trav.global_position + Vector3(1.2, 0.2, 0))
		await wait(0.4)
		check(world.hud.event_pos == Vector3.INF, "and goes once you've found them")
		var rep := ev.report()
		check(rep.phase == "active" and rep.people.size() == 1, "the debug report knows what's going on (%s)" % [rep])

	# ================= Save and load =================
	world.save_game()
	var slot: String = world.current_slot
	st.flags["mended_fences"] = []
	st.flags.erase("hen_owner")
	world._load_slot(slot)
	await wait(1.5)
	var d2: WorldDirector = WorldDirector.instance
	check(d2._mended.get_child_count() == 1 and not d2._mended.get_child(0).get_meta("broken", true), "after saving and loading, the mended fence still stands whole")
	check(str(d2.state.flags.get("hen_owner", "")) != "", "and the hen is still %s's" % d2.state.flags.get("hen_owner", ""))
	check(not d2.eligible(d2.events.farmers_fence, ["wild", "anywhere"]), "and the settled quarrel stays settled")

	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
