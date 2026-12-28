class_name Expansion
extends Node3D
## Wires the expansion into the world: your house (white stone, by the south
## gardens), the Church of the Mended Isle, walk-in interiors for Brickton
## (Interiors), the shotgun and its HUD, the horse whistle, hunting drops,
## resting in your own bed and the town's night lights (LightPool).
## world.gd calls build_landmarks() during boot (before villagers spawn, so
## people inside the church stand on its floor) and wire() once the rest of
## the world exists.

var world: Node
var data: WorldData
var player: Player
var village: Village
var church: Church
var fortress: Fortress
var chateau: Chateau
var palace: Palace
var hanakawa: Hanakawa
var kwaeso: Kwaeso
var old_town: OldTown
var tsukimi: Tsukimi
var terraces: Terraces
var bearer: Bearer
## Places modelled whole in Blender (Kesargarh, Whitecrest Castle).
var sites: Array[BlenderSite] = []
## The people of the other towns (Hanakawa, Kwaeso, Lantern Bay).
var townsfolk: Townsfolk
var farm: BricktonFarm
var barrow: OldBarrow
## Elara, when she travels with you.
var companion: Companion
var ring: HartRing
var gate: LionGate
var scars: Array[BlightScar] = []
var muster: LastMuster
var act_one: ActOne
var act_two: ActTwo
var act_three: ActThree
var act_four: ActFour
var interiors: Interiors
var house_index := -1
var weapon_hud: CanvasLayer
var crosshair: Control
var ammo_label: Label
var tech_mark: Control
var _mark_icons := {}
var lamps: LightPool
var night := 0.0
## A soft light near the camera at night so you can always see your explorer
## (no outline or glow; just enough fill to read the figure against the dark).
var fill: OmniLight3D
var siege: Siege
var fishing: Fishing
var festival: Festival
## Whitecrest Downs, the racecourse below Whitecrest Castle.
var race: HorseRace
var rep: Reputation
var gear: Gear
var encounters: Encounters
var tavern: Tavern
var lake: VermilionLake
var director: WorldDirector
var mira: Mira


## What raises your standing (see Reputation; data/reputation.json "gains").
func _wire_reputation(w: Node) -> void:
	var st: GameState = w.state
	if festival:
		festival.on_win = func() -> void: rep.add("keep", rep.gain("festival_game"), "festival game")
	fishing.caught.connect(func(id: String, _where: String) -> void:
		var seen: Array = st.flags.get("fish_seen", [])
		if not seen.has(id):
			seen.append(id)
			st.flags["fish_seen"] = seen
			rep.add("bay", rep.gain("fish_new_species"), "a new kind of fish")
		else:
			rep.add("bay", rep.gain("fish_catch")))
	if w.services:
		w.services.on_fish_sold = func(id: String, _shop: String) -> void:
			rep.add("bay", rep.gain("fish_sold_coins") * w.services.sell_price(id))
	var scan := func() -> void:
		# Finished jobs: the siege, the keep captain's contracts; the bay's places.
		var paid: Array = st.flags.get("rep_paid", [])
		for id in w.quests.q:
			if paid.has(id) or w.quests.q[id].state != "completed":
				continue
			var d: Dictionary = w.quests.defs.get(id, {})
			if id == "siege_keep":
				rep.add("keep", rep.gain("siege"))
			elif str(d.get("from", "")).begins_with("keep_"):
				rep.add("keep", rep.gain("keep_contract"), "garrison contract")
			paid.append(id)
		for p in ["d_lantern_pier", "d_heron_rock", "d_smugglers_islet", "d_lantern_grotto"]:
			if st.has_flag("disc:" + p) and not paid.has(p):
				paid.append(p)
				rep.add("bay", rep.gain("bay_place"), "explored the bay")
		st.flags["rep_paid"] = paid
	w.quests.quest_changed.connect(scan)
	st.changed.connect(scan)
	scan.call()


## Places the game can run without, if loading one has stopped it twice running
## (BootGuard): every landmark but your own house, and the farm and the barrow.
static func can_leave_out() -> Array:
	var out := ["the farm and the wood", "the old barrow", "the standing stones"]
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	if cfg is Dictionary:
		for e: Dictionary in cfg.landmarks:
			if e.kind != "player_house":
				out.append(str(e.get("name", e.get("id", e.kind))))
	return out


## Your house and the church (they reserve their ground in data/landmarks.json).
## A coroutine: it waits a frame between landmarks (await it).
func build_landmarks(w: Node) -> void:
	world = w
	data = w.data
	village = w.village
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	for e: Dictionary in cfg.landmarks:
		# One landmark per frame, so the loading screen keeps drawing (and says which).
		if w.has_method("sub_step") and not await w.sub_step(str(e.get("name", e.get("id", e.kind)))):
			continue
		var h := e.duplicate()
		h["y"] = data.terrain_height(float(e.x), float(e.z))
		match str(e.kind):
			"player_house":
				h["y"] = float(h.y) + 0.35   # sit the floor clear of the grass on the high side
				village.build_house(h)
				house_index = village.buildings.size() - 1
				_garden(village.buildings[house_index].root, h)
			"church":
				church = Church.new()
				add_child(church)
				church.setup(data, h, village)
			"fortress":
				fortress = Fortress.new()
				add_child(fortress)
				await fortress.setup(data, h, true)
				fortress.enable_streaming("vermilion_keep")
			"chateau":
				chateau = Chateau.new()
				chateau.small = w.get("lite") == true
				add_child(chateau)
				chateau.setup_chateau(data, h, village)
			"palace":
				palace = Palace.new()
				palace.small = w.get("lite") == true
				add_child(palace)
				palace.setup_palace(data, h, village)
			"edo_town":
				hanakawa = Hanakawa.new()
				add_child(hanakawa)
				await hanakawa.setup_town(data, h, village, true)
				hanakawa.enable_streaming("hanakawa")
				terraces = Terraces.new()
				add_child(terraces)
				terraces.setup(data, w.get("lite") == true)
			"african_village":
				kwaeso = Kwaeso.new()
				add_child(kwaeso)
				kwaeso.setup_village(data, h, village)
			"hidden_valley":
				tsukimi = Tsukimi.new()
				add_child(tsukimi)
				tsukimi.setup(data, w.get("lite") == true)
			"blender_site":
				var s := BlenderSite.new()
				add_child(s)
				s.setup(data, h)
				sites.append(s)
				if str(e.get("id", "")) == "red_fort" and not Desert.config().is_empty():
					# (what walks through its desert)
					bearer = Bearer.new()
					add_child(bearer)
					bearer.setup(data, w.get("lite") == true)
				elif str(e.get("id", "")) == "old_town":
					old_town = OldTown.new()
					add_child(old_town)
					old_town.setup(data, s, w.get("lite") == true)
	# Nothing may still be loading in the background past this point.
	await Preloader.finish(get_tree())
	if FileAccess.file_exists("res://data/horse_race.json"):
		race = HorseRace.new()
		add_child(race)
		race.setup(data)


## Everything that needs the player, HUD, sound, quests and story.
## A coroutine: it lets the loading screen draw between its parts (await it).
func wire(w: Node) -> void:
	world = w
	player = w.player
	var hud: Hud = w.hud
	var audio: GameAudio = w.audio
	var sfx := func(n: String, db := -4.0, pitch := 1.0) -> void:
		if audio:
			audio.sfx(n, db, pitch)
	# Interiors (after the house exists, so it is furnished too).
	if world.has_method("sub_step"):
		await world.sub_step("the furniture")
	interiors = Interiors.new()
	add_child(interiors)
	interiors.setup(data, village, player)
	interiors.play_sfx = sfx
	interiors.on_rest = sleep
	interiors.state = w.state
	interiors.cfg = w.config.get("interiors", {})
	if w.story:
		interiors.open_text = func(c: Dictionary) -> void: w.story.open(c)
	# Townsfolk routines: home doors (not yours), the tavern front, the church steps.
	Villager.doors.clear()
	Villager.insides.clear()
	Villager.approaches.clear()
	Villager.door_hooks.clear()
	interiors.villager_doors.clear()
	for i in village.buildings.size():
		if i != house_index:
			var b: Dictionary = village.buildings[i]
			Villager.doors.append(b.root.to_global(b.door_local + Vector3(0, 0, 0.6)) * Vector3(1, 0, 1))
			# A spot well inside, on the ground floor: they're home, and you'll find them there.
			Villager.insides.append(b.root.to_global(b.door_local + Vector3(0, 0, -minf(2.4, float(b.d) * 0.35))) * Vector3(1, 0, 1))
			interiors.villager_doors.append(i)
	# A plain method callable (no lambda) in a static: safe to outlive the scene at exit.
	Villager.door_use = interiors.villager_door
	var tavern_i := interiors.find("inn")
	if tavern_i >= 0:
		var b: Dictionary = village.buildings[tavern_i]
		Villager.places["tavern"] = b.root.to_global(b.door_local + Vector3(0, 0, 3.0)) * Vector3(1, 0, 1)
	if church:
		Villager.places["church"] = church.to_global(Vector3(0, 0, church.d * 0.5 + 7.0)) * Vector3(1, 0, 1)
	if chateau:
		chateau.player = player
	if palace:
		palace.player = player
	if kwaeso:
		kwaeso.player = player
	if tsukimi:
		tsukimi.player = player
	if terraces:
		terraces.player = player
	if bearer:
		bearer.player = player
		bearer.foot_down.connect(func(at: Vector3, near: float) -> void:
			if near > 0.0:
				player.shake = maxf(player.shake, 0.16 * near * near)
				if audio:
					audio.play_at("hart_step", at, 2.0, randf_range(0.42, 0.50), 95.0))
	for s in sites:
		s.player = player
	if race:
		race.player = player
		race.state = w.state
		race.hud = hud
		race.sfx = sfx
	if hanakawa:
		hanakawa.player = player
		hanakawa.play_sfx = sfx
		hanakawa.notify = func(t: String) -> void: hud.toast(t, "info")
	if fortress:
		fortress.player = player
		fortress.state = w.state
		fortress.play_sfx = sfx
		fortress.notify = func(t: String) -> void: hud.toast(t, "warn")
		if fortress.fight_club:
			fortress.fight_club.wire(player, w.state, hud, sfx)
		if fortress.hero_room:
			KeepRoom.furnish(fortress.hero_room, interiors, w)
		siege = Siege.new()
		add_child(siege)
		siege.sfx = sfx
		siege.setup(fortress, w)
		festival = Festival.new()
		add_child(festival)
		festival.sfx = sfx
		festival.setup(fortress, w)
	# Fishing, boats and the islands of Lantern Bay.
	if world.has_method("sub_step"):
		await world.sub_step("fishing and the lake")
	fishing = Fishing.new()
	fishing.add_to_group("fishing")
	add_child(fishing)
	fishing.sfx = sfx
	fishing.setup(w)
	# Vermilion Lake: the bay's new basins, isle, bridges, skiffs and the drowned grotto.
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	for e: Dictionary in lm.landmarks:
		if e.has("bay") and e.bay.has("lobes"):
			lake = VermilionLake.new()
			add_child(lake)
			lake.setup(w, e.bay)
	# Standing with the keep, Brickton, the bay and the Pit, and what it opens up;
	# the blacksmith's gear, the road's encounters and sparring, the tavern.
	if world.has_method("sub_step"):
		await world.sub_step("the roads and the tavern")
	rep = Reputation.new()
	add_child(rep)
	rep.setup(w)
	gear = Gear.new()
	add_child(gear)
	gear.setup(w, rep)
	encounters = Encounters.new()
	add_child(encounters)
	encounters.setup(w, rep)
	tavern = Tavern.new()
	add_child(tavern)
	tavern.setup(w, rep)
	tavern.sfx = sfx
	# The World Director (random events, the world's memory) and Mira Vale.
	if world.has_method("sub_step"):
		await world.sub_step("world events")
	director = WorldDirector.new()
	add_child(director)
	director.setup(w, rep)
	if w.settings is Dictionary and not w.settings.is_empty():
		var s: Dictionary = w.settings
		director.set_settings(str(s.get("event_frequency", "normal")), bool(s.get("events_rare", true)), bool(s.get("events_combat", true)), bool(s.get("events_ambient", true)))
	if world.has_method("sub_step"):
		await world.sub_step("the townsfolk")
	mira = Mira.new()
	add_child(mira)
	mira.setup(w)
	# The people of Hanakawa, Kwaeso and Lantern Bay, each with a home (after Mira's cottage stands).
	townsfolk = Townsfolk.new()
	add_child(townsfolk)
	townsfolk.populate(self)
	# Hollow Farm, the wood behind it and the Old Barrow (the first story of the First Oath).
	if not world.has_method("sub_step") or await world.sub_step("the farm and the wood"):
		farm = BricktonFarm.new()
		add_child(farm)
		farm.setup(w)
		companion = Companion.new()
		add_child(companion)
		companion.setup(w, farm.people[Companion.WHO])
		if w.sky:
			w.sky.time_skipped.connect(func(_h: float) -> void: companion.on_rest())
	if not world.has_method("sub_step") or await world.sub_step("the old barrow"):
		barrow = OldBarrow.new()
		add_child(barrow)
		barrow.setup(w)
	# The Hart's Ring, west of the road between Valcourt and Whitecrest: the first guardian.
	if not world.has_method("sub_step") or await world.sub_step("the standing stones"):
		ring = HartRing.new()
		add_child(ring)
		ring.setup(w)
		# What the broken seal has let out over the western meadows, and who still stands guard there.
		for d: Dictionary in BlightScar.config().scars:
			var scar := BlightScar.new()
			add_child(scar)
			scar.setup(w, d)
			scars.append(scar)
		muster = LastMuster.new()
		add_child(muster)
		muster.setup(w)
	# The two old lions at the temple above Tsukimi: the second guardian.
	if tsukimi and (not world.has_method("sub_step") or await world.sub_step("the temple gate")):
		gate = LionGate.new()
		add_child(gate)
		gate.setup(w, tsukimi)
	# The rest of Act 1: who is in it, the Old Mews, and the scenes at Valcourt.
	if farm and ring and muster:
		act_one = ActOne.new()
		add_child(act_one)
		act_one.setup(w)
		if hanakawa and gate:
			act_two = ActTwo.new()
			add_child(act_two)
			act_two.setup(w)
			act_three = ActThree.new()
			add_child(act_three)
			act_three.setup(w)
			act_four = ActFour.new()
			add_child(act_four)
			act_four.setup(w)
	fishing.rep = rep
	if w.services:
		w.services.rep = rep
		w.services.gear = gear
		w.services.encounters = encounters
		w.services.tavern = tavern
	_wire_reputation(w)
	if w.journal:
		w.journal.standing = rep.report
	if church:
		church.player = player
		church.sky = w.sky
		if w.story:
			church.open_text = func(c: Dictionary) -> void: w.story.open(c)
	# The shotgun.
	if world.has_method("sub_step"):
		await world.sub_step("your gear")
	var gun := Firearm.new()
	player.add_child(gun)
	gun.setup(player, w.state, w.config.get("firearm", {}))
	gun.play_sfx = sfx
	gun.message.connect(func(t: String) -> void: hud.toast(t, "warn"))
	player.gun = gun
	var bow := Bow.new()
	player.add_child(bow)
	bow.setup(player, w.state, w.config.get("bow", {}))
	bow.play_sfx = sfx
	bow.message.connect(func(t: String) -> void: hud.toast(t, "warn"))
	player.bow = bow
	player.guns = [bow, gun]
	_build_weapon_hud()
	gun.ammo_changed.connect(_update_weapon_hud)
	bow.ammo_changed.connect(_update_weapon_hud)
	w.state.changed.connect(_update_weapon_hud)
	if world.has_method("sub_step"):
		await world.sub_step("your horse")
	# Whistle for your horse.
	if w.stable:
		w.stable.notify = func(t: String) -> void: hud.toast(t, "item")
		w.stable.play_sfx = sfx
		w.stable.ensure_nav()
		player.whistled.connect(func() -> void: w.stable.whistle())
	# Hunting: animals and monsters drop meat, hides and materials.
	if w.features:
		w.features.on_kill = _on_kill
	for c in get_tree().get_nodes_in_group("creatures"):
		if c is Creature and not c is Horse and not (w.features and c.get_parent() == w.features):
			c.killed.connect(_on_kill)
	if world.has_method("sub_step"):
		await world.sub_step("the lamps")
	# Street lamps and lanterns share a few real lights (nearest to you, at night).
	lamps = LightPool.new()
	add_child(lamps)
	lamps.setup(player, w.lite)
	_trail_lanterns(w)
	_collect_lamps(w)
	fill = OmniLight3D.new()
	fill.light_color = Color(0.85, 0.88, 1.0)
	fill.omni_range = 7.0
	fill.omni_attenuation = 1.6
	fill.shadow_enabled = false
	fill.light_specular = 0.1
	fill.visible = false
	player.cam_pivot.add_child(fill)
	fill.position = Vector3(0.4, 0.6, 1.6)
	# Occlusion culling: houses, walls and the church hide what's behind them (PC).
	if not w.mobile:
		get_viewport().use_occlusion_culling = true
	# Ambient sound in the tavern and the church.
	if audio:
		var inn := interiors.find("inn")
		if inn >= 0:
			_ambience("tavern", village.buildings[inn].root.global_position + Vector3(0, 1.5, 0), 10.0, -12.0)
		if church:
			_ambience("church", church.global_position + Vector3(0, 3, 0), 22.0, -14.0)
	_update_weapon_hud()


func set_night(amount: float) -> void:
	night = amount
	if interiors:
		interiors.set_night(amount)
	if church:
		church.set_night(amount)
	if fortress:
		fortress.set_night(amount)
	if chateau:
		chateau.set_night(amount)
	if palace:
		palace.set_night(amount)
	if hanakawa:
		hanakawa.set_night(amount)
	if kwaeso:
		kwaeso.set_night(amount)
	if old_town:
		old_town.set_night(amount)
	if tsukimi:
		tsukimi.set_night(amount)
	for s in sites:
		s.set_night(amount)
	if lamps:
		lamps.set_night(amount)
	if fill:
		fill.light_energy = 0.55 * smoothstep(0.2, 0.8, amount)
		fill.visible = fill.light_energy > 0.02


## New game: the shotgun and a box of shells.
func on_new_game() -> void:
	_give_kit(true)


## Loaded save: older saves get the shotgun once, with a note. A flintlock and
## pistol shot from before are swapped for the shotgun and as many shells.
func on_loaded() -> void:
	_give_kit(false)


func _give_kit(quiet: bool) -> void:
	var state: GameState = world.state
	# A hunter from before there were bows is owed one.
	if state.hero.get("class", "") == "hunter" and not state.hero.get("legacy", false) and state.ranged == "" and not state.has_flag("got_bow"):
		state.set_flag("got_bow")
		state.add_item("hunting_bow", 1, true)
		state.add_item(Bow.ARROW_ITEM, 40, true)
	if state.has_flag("got_shotgun"):
		return
	state.set_flag("got_shotgun")
	var old_shot := state.count(Firearm.OLD_AMMO_ITEM)
	var had_flintlock := state.count(Firearm.OLD_GUN_ITEM) > 0 or state.has_flag("got_flintlock")
	state.remove_item(Firearm.OLD_GUN_ITEM, state.count(Firearm.OLD_GUN_ITEM))
	state.remove_item(Firearm.OLD_AMMO_ITEM, old_shot)
	var shells := old_shot if had_flintlock else int(world.config.get("firearm", {}).get("start_shells", 12))
	state.add_item(Firearm.GUN_ITEM, 1, true)
	if shells > 0:
		state.add_item(Firearm.AMMO_ITEM, shells, true)
	if player and player.gun:
		player.gun.shells = player.gun.capacity()
	if not quiet:
		var what := "swapped your flintlock for a pump-action shotgun (your %d shots are now shells)" % old_shot if had_flintlock else "sent you a pump-action shotgun and %d shells" % shells
		world.hud.show_notice("Brann the hunter %s.\nS to shoot (it draws itself), right mouse to aim, R to reload, A to go back to the sword." % what)


# ---------- Fast travel (from the journal's map) ----------

## Why you can't fast travel right now ("" = you can): in a fight, in the ring, in a boat, with
## words on the screen or a scene being played, dead or in the middle of the siege.
func travel_block() -> String:
	if player.dead:
		return "Not now."
	if not player.brawl.is_empty() or FightClub.match_on:
		return "Not in the middle of a fight in the Pit."
	if player.controller != null:
		return "Get out of the boat first."
	if player.in_conversation:
		return "Finish the conversation first."
	if siege and siege.step() in [Siege.S_GATE, Siege.S_COURT, Siege.S_BOSS]:
		return "The keep is under attack. You can't leave now."
	for c in get_tree().get_nodes_in_group("creatures"):
		if c is Creature and c.alive() and c.threat == player and c.state in [Creature.State.CHASE, Creature.State.ATTACK] \
				and c.global_position.distance_to(player.global_position) < 45.0:
			return "Something is hunting you. Deal with it first."
	return ""


## A clear spot to arrive near `at` (world x, z): on solid ground or a deck,
## out of water and lava, not inside a wall, furniture, a person or a creature.
func arrival_spot(at: Vector2) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	for ring in 9:
		var r := ring * 2.0
		for k in (1 if ring == 0 else 12):
			var a := k * TAU / 12.0 + ring * 0.4
			var x := at.x + cos(a) * r
			var z := at.y + sin(a) * r
			var top: float = world.data.height(x, z) + 40.0
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 80.0, z))
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.75:
				continue
			var p: Vector3 = hit.position
			if Water.depth_at(p) > 0.15 or (p.y < WorldData.LAVA_LEVEL + 0.3 and float(world.data.zone(x, z)[2]) > 0.3):
				continue
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = cap
			sq.transform = Transform3D(Basis(), p + Vector3(0, 1.05, 0))
			sq.exclude = [player.get_rid()]
			if not space.intersect_shape(sq, 1).is_empty():
				continue
			var crowded := false
			for c in get_tree().get_nodes_in_group("creatures"):
				if c is Creature and c.alive() and c.is_hostile_to_player() and c.global_position.distance_to(p) < 20.0:
					crowded = true
					break
			if not crowded:
				return p + Vector3(0, 0.1, 0)
	return Vector3.INF


## Travels to a known place: a short fade, the clock moves on for the road
## (an hour per 400 m, two at most), your horse comes too.
func fast_travel(place: String, at: Vector2) -> String:
	var why := travel_block()
	if why != "":
		return why
	var dest := arrival_spot(at)
	if dest == Vector3.INF:
		return "There's nowhere safe to arrive there."
	var hours := minf(Vector2(player.global_position.x, player.global_position.z).distance_to(at) / 400.0, 2.0)
	var hud: Hud = world.hud
	await hud.fade(true, 0.5)
	var h = player.horse
	if h:
		player.dismount()
	player.stand_up(true)
	player.global_position = dest
	player.velocity = Vector3.ZERO
	if RegionStreamer.instance:
		await RegionStreamer.instance.load_around(dest)   # (behind the fade)
	if h and is_instance_valid(h):
		var hs := arrival_spot(Vector2(dest.x + 3.0, dest.z + 3.0))
		if hs != Vector3.INF:
			h.global_position = hs
	if world.sky:
		world.sky.time_of_day = fmod(world.sky.time_of_day + hours, 24.0)
		Villager.hour = world.sky.time_of_day
	await get_tree().create_timer(0.3).timeout
	hud.show_banner(place, "You travel %s." % ("a short way" if hours < 0.4 else "for %d hour%s" % [ceili(hours), "s" if ceili(hours) > 1 else ""]))
	await hud.fade(false, 0.5)
	return ""


## Sleeping in your own bed until `hour` (7 = morning, 18 = evening): the
## screen fades, the clock and the day move on (routines, weather and quests
## follow the clock), you wake fully rested and the game is saved.
func sleep(hour := 7.0) -> void:
	var hud: Hud = world.hud
	if world.audio:
		world.audio.sfx("bed", -6.0)
	await hud.fade(true, 0.8)
	var sky: SkyCycle = world.sky
	if sky:
		sky.skip_to(hour)
		Villager.hour = sky.time_of_day
	player.health = player.max_health
	player.health_changed.emit(player.health, player.max_health)
	world.save_game()
	await get_tree().create_timer(0.4).timeout
	hud.show_banner("You sleep in your own bed", ("Morning." if hour < 12.0 else "Evening.") + " You feel fully rested.")
	await hud.fade(false, 0.8)


## The gate of your own front garden, where the lane to Hollow Farm begins
## (Vector3.INF if you have no house).
func home_gate() -> Vector3:
	if house_index < 0:
		return Vector3.INF
	var b: Dictionary = village.buildings[house_index]
	var p: Vector3 = b.root.to_global(b.door_local + Vector3(0, 0, 7.4))
	return Vector3(p.x, data.height(p.x, p.z), p.z)


func _on_kill(c: Creature) -> void:
	if director and c.temper != "flee":
		director.memory.add("monsters", 1)
	world.state.add_xp(int(c.cfg.get("xp", 0)))
	var drops: Dictionary = c.cfg.get("drops", {})
	if drops.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for id in drops:
		var r: Array = drops[id]
		var n := rng.randi_range(int(r[0]), int(r[1]))
		if n > 0:
			world.state.add_item(id, n + int(world.player.perk("loot", 0.0)))


# ---------- Your house's garden ----------

func _garden(root: Node3D, h: Dictionary) -> void:
	var w: float = h.w
	var d: float = h.d
	var g: float = h.get("garden", 6.0)
	var white := village._tex_mat("plastered_stone_wall", Color(1.25, 1.24, 1.2), 0.3)
	# A low white wall round a front courtyard, with a gap at the path.
	var front := d * 0.5 + g
	var gap := 2.0
	var door_x := -w * 0.15
	for seg in [[Vector3(-w * 0.5 - 1.0, 0, d * 0.5), Vector3(-w * 0.5 - 1.0, 0, front)],
			[Vector3(w * 0.5 + 1.0, 0, d * 0.5), Vector3(w * 0.5 + 1.0, 0, front)],
			[Vector3(-w * 0.5 - 1.0, 0, front), Vector3(door_x - gap * 0.5, 0, front)],
			[Vector3(door_x + gap * 0.5, 0, front), Vector3(w * 0.5 + 1.0, 0, front)]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var mid := (a + b) * 0.5
		var gp := root.to_global(mid)
		var y := data.terrain_height(gp.x, gp.z) - root.global_position.y
		var len := a.distance_to(b)
		var dir := (b - a).normalized()
		Structures.box(root, Vector3(len, 0.8, 0.35), mid + Vector3(0, y + 0.2, 0), white, Vector3(0, atan2(dir.x, dir.z) + PI * 0.5, 0), true)
	# Flower beds, a bench, a small tree in a tub, lanterns and the name board.
	var cols := [Color(0.9, 0.3, 0.35), Color(0.95, 0.85, 0.3), Color(0.6, 0.4, 0.9), Color(0.95, 0.95, 0.95)]
	for k in 8:
		var x := -w * 0.5 + 0.2 + (k % 4) * 0.9
		var z := d * 0.5 + 1.6 + (k / 4) * 2.4
		Structures.box(root, Vector3(0.8, 0.15, 0.6), Vector3(x, 0.05, z), Structures.plain(Color(0.25, 0.18, 0.1), 1.0))
		for f in 3:
			if not _plant(root, "flower_empodium", Vector3(x - 0.25 + f * 0.25, 0.12, z + 0.08 * (f % 2)), 1.7 + 0.2 * ((k + f) % 3), k * 1.3 + f * 2.1):
				Structures.sphere(root, 0.09, Vector3(x - 0.25 + f * 0.25, 0.22, z), Structures.plain(cols[(k + f) % 4], 0.8))
	Structures.bench(root, Vector3(w * 0.3, 0, d * 0.5 + 2.2), PI)
	Structures.cyl(root, 0.3, 0.25, 0.5, Vector3(w * 0.42, 0.25, d * 0.5 + 4.5), Structures.wood(Color(0.45, 0.32, 0.2)))
	_tub_tree(root, Vector3(w * 0.42, 0.45, d * 0.5 + 4.5))
	var lit := village.window_mat
	for sx in [-1.0, 1.0]:
		Structures.lamp_post(root, Vector3(door_x + sx * (gap * 0.5 + 0.4), 0, front), lit)
	# Name board on two posts by the gate.
	var sx := door_x + gap * 0.5 + 1.4
	for px in [-0.6, 0.6]:
		Structures.box(root, Vector3(0.1, 1.7, 0.1), Vector3(sx + px, 0.85, front + 0.4), Structures.wood(Color(0.4, 0.28, 0.18)))
	Structures.box(root, Vector3(1.5, 0.55, 0.06), Vector3(sx, 1.45, front + 0.4), Structures.wood(Color(0.55, 0.4, 0.26)))
	Structures.label(root, "Your House", Vector3(sx, 1.45, front + 0.45), 40, Color(0.98, 0.92, 0.7))
	# A carved crest over the door marks the owner.
	Structures.box(root, Vector3(0.9, 0.9, 0.08), Vector3(door_x, Village.FLOOR_Y + 2.75, d * 0.5 + 0.05), Structures.plain(Color(0.2, 0.32, 0.6), 0.7))
	Structures.sphere(root, 0.22, Vector3(door_x, Village.FLOOR_Y + 2.75, d * 0.5 + 0.1), Structures.plain(Color(0.9, 0.75, 0.3), 0.3, 0.9), Vector3(1, 1, 0.3))


## Sets one of the meadow's own plant models in the garden (false if it isn't there).
func _plant(parent: Node3D, model: String, pos: Vector3, size: float, yaw: float) -> bool:
	var path: String = Vegetation.PH_MODELS + model + "/" + model + ".gltf"
	if not ResourceLoader.exists(path):
		return false
	var n: Node3D = load(path).instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * size
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 45.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return true


## A little leafy tree for the tub by the wall.
func _tub_tree(parent: Node3D, pos: Vector3) -> void:
	Trees.stand(parent, Trees.OAK + 1, pos, 0.7, 2.3, Color(1.1, 1.1, 1.0), true, 90.0)


# ---------- HUD ----------

func _build_weapon_hud() -> void:
	weapon_hud = CanvasLayer.new()
	weapon_hud.layer = 6
	add_child(weapon_hud)
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(func() -> void:
		var c := Color(1, 1, 1, 0.85)
		var gun: Firearm = player.gun
		var r := 6.0 if gun and gun.aiming else 12.0
		if gun is Bow:   # it closes as the bow is drawn
			r = lerpf(20.0, 4.0, (gun as Bow).draw_t)
		for v in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			crosshair.draw_line(v * r, v * (r + 9.0), Color(0, 0, 0, 0.5), 4.0)
			crosshair.draw_line(v * r, v * (r + 9.0), c, 2.0)
		crosshair.draw_circle(Vector2.ZERO, 1.6, c))
	weapon_hud.add_child(crosshair)
	ammo_label = Label.new()
	ammo_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ammo_label.position = Vector2(-160, -70)
	ammo_label.size = Vector2(320, 40)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ammo_label.add_theme_font_override("font", UiTheme.title_font())
	ammo_label.add_theme_color_override("font_color", UiTheme.CREAM)
	ammo_label.add_theme_font_size_override("font_size", 22)
	ammo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	ammo_label.add_theme_constant_override("outline_size", 6)
	weapon_hud.add_child(ammo_label)
	# The technique, with its key and what is left of the wait (phones have a button for it).
	tech_mark = Control.new()
	tech_mark.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tech_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tech_mark.draw.connect(func() -> void:
		var t := Skills.technique(player.technique)
		if not t.is_empty():
			_draw_mark(Vector2(214, -56), t.icon, player.tech_cd, float(t.get("cooldown", 10.0)), "Z")
		if player.oath and player.oath.current != "":
			_draw_mark(Vector2(294 if not t.is_empty() else 214, -56), Skills.power(player.oath.current).icon, player.oath.wait(), player.oath.whole_wait(), "O"))
	weapon_hud.add_child(tech_mark)
	world.hud.visibility_changed.connect(func() -> void: weapon_hud.visible = world.hud.visible)   # not over the pause menu


## A round mark with a picture, what is left of its wait, and its key.
func _draw_mark(at: Vector2, icon: String, wait: float, whole: float, key: String) -> void:
	tech_mark.draw_circle(at, 25, Color(Brand.BASALT, 0.72))
	tech_mark.draw_arc(at, 25, -PI / 2, -PI / 2 + TAU * (1.0 - clampf(wait / maxf(1.0, whole), 0.0, 1.0)), 40, UiTheme.GOLD, 2.0, true)
	if not _mark_icons.has(icon):
		_mark_icons[icon] = load("res://assets/ui/touch/%s.svg" % icon)   # (kept: a texture nobody holds draws as a white square)
	tech_mark.draw_texture_rect(_mark_icons[icon], Rect2(at - Vector2(15, 15), Vector2(30, 30)), false, Color(UiTheme.CREAM, 0.35 if wait > 0.0 else 1.0))
	var txt := str(ceili(wait)) if wait > 0.0 else key
	var f := UiTheme.bold_font()
	tech_mark.draw_string_outline(f, at + Vector2(30, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color.BLACK)
	tech_mark.draw_string(f, at + Vector2(30, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiTheme.CREAM)


func _process(_delta: float) -> void:
	if crosshair and player and player.gun:
		crosshair.visible = player.gun.drawn and world.hud.visible
		ammo_label.visible = crosshair.visible and not world.touch   # on phones the buttons carry the numbers
		crosshair.queue_redraw()
	if tech_mark and player:
		tech_mark.visible = not world.touch and (player.technique != "" or player.oath and player.oath.current != "") and player.brawl.is_empty()
		if tech_mark.visible:
			tech_mark.queue_redraw()


func _update_weapon_hud() -> void:
	if ammo_label == null or player == null or player.gun == null:
		return
	var gun: Firearm = player.gun
	if gun is Bow:
		ammo_label.text = "Arrows × %d" % gun.ammo()
		return
	var tube := "●".repeat(gun.shells) + "○".repeat(maxi(gun.capacity() - gun.shells, 0))
	var state_txt := "Loading..." if gun.reloading() else ("Pumping..." if gun.pumping() else ("" if gun.shells > 0 else "Empty (R)"))
	ammo_label.text = "Shotgun   %s  %s   Shells × %d" % [tube, state_txt, gun.ammo()]


# ---------- Lights and ambience ----------

func _collect_lamps(w: Node) -> void:
	# Every lamp post's lantern (Structures.lamp_post) in the town and here.
	for root in [w.town, self, village]:
		if root == null:
			continue
		for n in root.find_children("*", "MeshInstance3D", true, false):
			if n.has_meta("lamp"):
				lamps.add_spot(n.global_position)


func _ambience(name: String, at: Vector3, size: float, db: float) -> void:
	var path := "res://assets/audio/ambience/%s.ogg" % name
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	var s: AudioStreamOggVorbis = load(path)
	s.loop = true
	p.stream = s
	p.volume_db = db
	p.unit_size = size
	p.max_distance = size * 3.0
	p.bus = "Ambience"
	p.autoplay = true
	add_child(p)
	p.global_position = at


## A few lanterns beside the meadow trails (every ~60 m), lit at night.
func _trail_lanterns(w: Node) -> void:
	var placed: Array[Vector2] = []
	var lit := village.window_mat
	for z in range(-240, 241, 12):
		for x in range(-170, 241, 12):
			var p := Vector2(x, z)
			if p.length() > 235.0 or data.on_path(p.x, p.y) < 0.6 or data.is_lava(p.x, p.y):
				continue
			if placed.any(func(q: Vector2) -> bool: return q.distance_to(p) < 60.0):
				continue
			# Step off the trail to its edge.
			var side := Vector2.INF
			for a in 8:
				var off := Vector2(cos(a * TAU / 8.0), sin(a * TAU / 8.0)) * 3.2
				if data.on_path(p.x + off.x, p.y + off.y) < 0.15:
					side = p + off
					break
			if side == Vector2.INF:
				continue
			placed.append(p)
			Structures.lamp_post(self, Vector3(side.x, data.height(side.x, side.y), side.y), lit)
