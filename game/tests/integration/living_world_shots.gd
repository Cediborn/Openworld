extends SceneTree
## Screenshots of the Living World expansion in the running game, for QA
## evidence (needs a display, not --headless):
##   xvfb-run -s "-screen 0 1600x900x24" godot --path game --rendering-method gl_compatibility \
##     -s res://tests/integration/living_world_shots.gd -- [shot ...]
## Shots: drinking, slide, swim, lake, grotto, combat, events, legendary, mira, settings, chateau, outer, palace,
## hanakawa, upstairs, mill, kwaeso, physical, cottage, brickton_night, sites (default: all).
## Files go to ../production/qa/evidence/.

const OUT := "res://../production/qa/evidence/"

var world: Node
var p: Player
var cam: Camera3D


func frames(n: int) -> void:
	for i in n:
		await process_frame


func wait(s: float) -> void:
	await create_timer(s).timeout


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await frames(30)
	p = world.player
	world.expansion.director.set_process(false)
	world.expansion.encounters.set_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var shots := OS.get_cmdline_user_args()
	if shots.is_empty():
		shots = ["drinking", "slide", "swim", "lake", "grotto", "combat", "events", "legendary", "mira", "settings", "chateau", "outer", "palace", "hanakawa", "upstairs", "mill", "kwaeso", "physical", "cottage", "brickton_night", "towns", "sites"]
	for shot in shots:
		if has_method("_shot_" + shot):
			await call("_shot_" + shot)
			_clear_dialogue()
			await frames(5)
	quit(0)


func _save(name: String, keep_banner := false) -> void:
	_clear_dialogue()
	if not keep_banner:   # stale banners from earlier shots would cover this one
		world.hud.banner_time = 0.0
		for n in [world.hud.banner, world.hud.banner_sub, world.hud.banner_rule]:
			n.modulate.a = 0.0
	await frames(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT + name + ".png")
	img.save_png(path)
	print("saved ", path)


func _clear_dialogue() -> void:
	while world.story.in_dialogue():
		world.story._finish({})


func put(at: Vector3, yaw := 0.0, pitch := -0.2) -> void:
	p.velocity = Vector3.ZERO
	at.y = world.data.height(at.x, at.z) + 0.15 if at.y == 0.0 else at.y
	p.global_position = at
	p.cam_pivot.global_position = at + Vector3(0, 1.6, 0)
	p.yaw = yaw
	p.pitch = pitch


func hour(h: float) -> void:
	world.sky.time_of_day = h
	Villager.hour = h


func free_cam(at: Vector3, look: Vector3) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.far = 3000.0
		world.add_child(cam)
	cam.global_position = at
	cam.look_at(look)
	cam.current = true


func player_cam() -> void:
	if cam:
		cam.current = false
	p.camera.current = true


func ground(x: float, z: float) -> float:
	return world.data.height(x, z)


## Faces the camera (looking along -Z of yaw) at a point from the player.
func yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


# ---------------------------------------------------------------- Phase 1

func _shot_drinking() -> void:
	var tav: Tavern = world.expansion.tavern
	hour(20.0)
	var inn: int = world.expansion.interiors.find("inn")
	var b: Dictionary = world.expansion.village.buildings[inn]
	var at: Vector3 = b.root.to_global(b.door_local + Vector3(0, 0, 3.0))
	put(at)
	await frames(30)
	var g: Tavern.Contest = tav.start_contest(Tavern.REGULARS[0])
	g.sway_override = 0.05
	await wait(1.4)
	await _save("drinking_contest_tutorial")
	for i in 6:
		p.attack_pressed = true
		await wait(0.25)
	g.sway_override = 0.8
	p.attack_pressed = true
	await wait(0.2)
	g.head = 0.6
	await wait(0.4)
	await _save("drinking_contest_spill_blur")
	g._end(false, "")
	await frames(10)


# ---------------------------------------------------------------- Phase 2

func _shot_slide() -> void:
	# Find a steep snowy slope in the Frost Peaks.
	var best := Vector3.INF
	for i in 4000:
		var x := randf_range(-200, 200)
		var z := randf_range(-420, -200)
		var n: Vector3 = world.data.normal(x, z)
		if n.y < cos(deg_to_rad(36.0)) and n.y > cos(deg_to_rad(50.0)) and world.data.zone(x, z)[1] > 0.6:
			best = Vector3(x, 0, z)
			break
	if best == Vector3.INF:
		print("no snow slope found")
		return
	hour(11.0)
	var n2: Vector3 = world.data.normal(best.x, best.z)
	var down := Vector3(n2.x, 0, n2.z).normalized()
	put(best - down * 6.0)
	await wait(1.2)
	p.yaw = atan2(down.x, down.z) + PI * 0.65
	p.pitch = -0.15
	await wait(0.8)
	print("sliding: ", p.sliding, " surface ", p.slide_surface)
	await _save("sliding_snow_slope")
	await wait(1.0)


# ---------------------------------------------------------------- Phase 3

func _shot_swim() -> void:
	hour(10.5)
	var lvl := -3.6
	put(Vector3(-30, lvl - 1.3, 140), 0.9, -0.25)
	await wait(1.0)
	p.move_input = Vector2(0, -1)
	await wait(1.2)
	await _save("swimming_breaststroke")
	p.sprint_held = true
	await wait(1.0)
	await _save("swimming_front_crawl")
	p.sprint_held = false
	p.move_input = Vector2.ZERO
	await wait(0.6)
	await _save("swimming_treading_water")
	# Diving under: the murk, the breath bar.
	put(Vector3(-46, lvl - 1.3, 186), 0.3, -0.5)
	await wait(0.8)
	p.dodge_pressed = true
	await frames(3)
	p.move_input = Vector2(0, -1)
	await wait(1.6)
	p.move_input = Vector2.ZERO
	await _save("swimming_underwater_dive")
	p._leave_water()
	put(Vector3(-20, 0, 150))
	await wait(0.5)


func _shot_lake() -> void:
	hour(15.5)
	free_cam(Vector3(30, 55, 235), Vector3(-45, -4, 150))
	await wait(1.5)
	await _save("vermilion_lake_overview")
	hour(17.7)
	free_cam(Vector3(-5, 2.0, 160), Vector3(-90, 4, 140))
	await wait(1.0)
	await _save("vermilion_lake_sunset")
	hour(10.0)
	free_cam(Vector3(-8, 1.6, 176), Vector3(-27, 1, 165))
	await wait(1.0)
	await _save("vermilion_lake_willow_isle")
	free_cam(Vector3(-28, 0.5, 126), Vector3(-50, -1, 118))
	await wait(1.0)
	await _save("vermilion_lake_moon_bridge")
	free_cam(Vector3(-8, 0.4, 150), Vector3(-22, -3.5, 158))
	await wait(1.0)
	await _save("vermilion_lake_skiffs_jetty")
	hour(5.6)
	if world.weather:
		world.weather.set_weather("fog")
	free_cam(Vector3(-15, 1.2, 140), Vector3(-60, -3, 150))
	await wait(2.0)
	await _save("vermilion_lake_morning_mist")
	if world.weather:
		world.weather.set_weather("clear")
	player_cam()


## Swanmere Castle: from the air, the bridge and gate, the courtyard and rooms.
func _shot_chateau() -> void:
	var c: Chateau = world.expansion.chateau
	c.furnish()
	var at := func(x: float, y: float, z: float) -> Vector3: return c.to_global(Vector3(x, c.isle + y, z))
	hour(16.0)
	free_cam(at.call(-55, 38, 70), at.call(0, 2, 0))
	await wait(1.5)
	await _save("chateau_overview")
	free_cam(at.call(-9, 3.0, 52), at.call(0, 6, 16))
	await wait(1.0)
	await _save("chateau_bridge_gate")
	free_cam(at.call(0, 2.0, 7.0), at.call(0, 1.5, -9))
	await wait(1.0)
	await _save("chateau_courtyard")
	# Rooms: the player stands inside so the room lights come on.
	for r in c.rooms:
		var rr: Node3D = r.root
		p.global_position = rr.to_global(Vector3(r.door.x, 0.2, 1.0))
		free_cam(rr.to_global(Vector3(r.door.x, 1.7, r.door.z - 0.3)), rr.to_global(Vector3(0, 1.0, -1.5)))
		await wait(1.0)
		await _save("chateau_room_" + str(r.name).to_lower().replace(" ", "_"))
	hour(21.5)
	free_cam(at.call(30, 8, 48), at.call(0, 6, 0))
	await wait(1.5)
	await _save("chateau_night")
	player_cam()


## The 2 km world: the east pass and the outer lands beyond it.
func _shot_outer() -> void:
	hour(15.0)
	var d: WorldData = world.data
	var at := func(x: float, z: float, up: float) -> Vector3: return Vector3(x, d.height(x, z) + up, z)
	free_cam(at.call(-200, 0, 260), at.call(700, 0, 0))
	await wait(2.0)
	await _save("outer_from_above")
	free_cam(at.call(430, 6, 3), at.call(700, 0, 2))
	await wait(1.5)
	await _save("outer_east_pass")
	free_cam(at.call(720, -60, 6), at.call(500, 300, 10))
	await wait(1.5)
	await _save("outer_lands_ring_road")
	player_cam()


## Valcourt Palace: from the air, the gate and forecourt, the rooms, at night.
func _shot_palace() -> void:
	var c: Palace = world.expansion.palace
	c.furnish()
	var at := func(x: float, y: float, z: float) -> Vector3: return c.to_global(Vector3(x, c.isle + y, z))
	hour(16.5)
	free_cam(at.call(-80, 45, 110), at.call(0, 4, 0))
	await wait(1.5)
	await _save("palace_overview")
	free_cam(at.call(6, 2.2, 66), at.call(0, 6, 10))
	await wait(1.0)
	await _save("palace_gate_forecourt")
	free_cam(at.call(-14, 2.0, 22), at.call(4, 7, 0))
	await wait(1.0)
	await _save("palace_facade")
	free_cam(at.call(40, 22, 40), at.call(0, 12, 0))
	await wait(1.0)
	await _save("palace_roofs")
	for r in c.rooms:
		var rr: Node3D = r.root
		p.global_position = rr.to_global(Vector3(r.door.x, 0.2, 1.0))
		free_cam(rr.to_global(Vector3(r.door.x, 1.7, r.door.z - 0.3)), rr.to_global(Vector3(0, 1.4, -2.0)))
		await wait(1.0)
		await _save("palace_room_" + str(r.name).to_lower().replace(" ", "_").replace("'", ""))
	hour(21.5)
	free_cam(at.call(-30, 10, 70), at.call(0, 5, 0))
	await wait(1.5)
	await _save("palace_night")
	player_cam()


func _shot_grotto() -> void:
	var lake: VermilionLake = world.expansion.lake
	var gc: Vector3 = lake.grotto_center
	hour(12.0)
	put(gc + Vector3(-1.5, 1.0, -3.0), 0.0, -0.25)
	p._enter_water()
	p.swim_state = "dive"
	p.yaw = yaw_to(p.global_position, gc + Vector3(0, 0, 2.2)) + 0.4
	await wait(1.5)
	await _save("underwater_lantern_grotto")
	free_cam(gc + Vector3(0, -3.6 - gc.y + 6.0, -14.0), gc + Vector3(0, 1.5, 0))
	await wait(1.0)
	await _save("underwater_lantern_grotto_entrance")
	player_cam()
	p._leave_water()
	put(Vector3(-20, 0, 150))
	await wait(0.5)


# ---------------------------------------------------------------- Phase 4

func _shot_combat() -> void:
	hour(11.0)
	var at := Vector3(40, 0, 20)
	put(at, PI, -0.2)
	p.body.rotation.y = 0.0
	await wait(0.6)
	var t: Creature = world.features.spawn_creature("ice_troll", at + Vector3(0, 0, 2.6), "shot", {})
	t.cfg.aggro_radius = 0.0
	t.state = Creature.State.IDLE
	await wait(0.4)
	p.yaw = PI + 0.9
	p.heavy_pressed = true
	await wait(0.55)
	await _save("sword_combo_heavy")
	await wait(1.0)
	t.stagger()
	p.attack_pressed = true
	await wait(0.5)
	await _save("sword_combo_finisher")
	await wait(1.2)
	var ring: Array = []
	for k in 3:
		var c: Creature = world.features.spawn_creature("wolf", at + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 2.2, "shot", {})
		c.cfg.aggro_radius = 0.0
		ring.append(c)
	await wait(0.3)
	p._spin_cd = 0.0
	p.combo_seq = ""
	p.attack_pressed = true
	await wait(0.4)
	await _save("sword_combo_spin")
	for c in ring + [t]:
		if is_instance_valid(c):
			c.queue_free()
	await wait(1.0)


# ---------------------------------------------------------------- Phase 5

func _event_shot(id: String, at: Vector3, name: String, after := 2.0, h := 12.0, keep_banner := false) -> WorldEvent:
	var dir: WorldDirector = world.expansion.director
	if dir.active and is_instance_valid(dir.active):
		dir.active.finish("shot")
	dir.active = null
	dir._last = ""
	hour(h)
	put(at)
	await wait(0.6)
	if not dir.start(id):
		print("could not start ", id)
		return null
	var ev: WorldEvent = dir.active
	p.yaw = yaw_to(p.global_position, ev.anchor) + 0.25
	p.pitch = -0.18
	await wait(after)
	await _save(name, keep_banner)
	return ev


func _shot_events() -> void:
	var sq := Vector3(-300, 0, 4)
	var ev: WorldEvent = await _event_shot("street_performer", sq, "event_street_performer", 3.0)
	ev = await _event_shot("tavern_brawl", sq + Vector3(10, 0, 0), "event_tavern_brawl", 3.0, 21.0)
	ev = await _event_shot("wedding_procession", sq + Vector3(-6, 0, 6), "event_wedding_procession", 5.0)
	ev = await _event_shot("pickpocket", sq + Vector3(4, 0, -6), "event_pickpocket_chase", 1.5)
	ev = await _event_shot("escaped_chickens", sq + Vector3(0, 0, 10), "event_escaped_chickens", 2.0)
	ev = await _event_shot("children_playing", sq + Vector3(-10, 0, -2), "event_children_playing", 2.5)
	ev = await _event_shot("caravan_ambush", Vector3(-150, 0, 10), "event_caravan_ambush", 2.5)
	ev = await _event_shot("knights_honour", Vector3(-120, 0, 0), "event_knights_honour", 2.5)
	ev = await _event_shot("monster_territory", Vector3(60, 0, -40), "event_monsters_fighting", 4.0)
	ev = await _event_shot("beach_party", Vector3(-20, 0, 150), "event_lantern_bay_celebration", 3.0, 19.0)
	ev = await _event_shot("sinking_boat", Vector3(-18, 0, 150), "event_sinking_boat", 2.0)
	if ev:
		ev.finish("shot")


## The rebuilt events, as they look in the world: the broken fence and the
## mended one, the hen carried and choosing, the buckle under the stall, the hunt.
func _shot_physical() -> void:
	var dir: WorldDirector = world.expansion.director
	var ev: WorldEvent = await _event_shot("farmers_fence", Vector3(80, 0, 0), "event_fence_broken", 1.5)
	if ev:
		var f: Node3D = ev.set_pieces.s.fence
		put(f.global_position + f.global_transform.basis.z * 5.5 + f.global_transform.basis.x * 1.5, 0.0, -0.25)
		p.yaw = yaw_to(p.global_position, f.global_position)
		await wait(0.5)
		await _save("event_fence_broken")
		ev.choose(ev.def.talk.choices[0], ev.actors.a)
		await wait(2.5)
		await _save("event_fence_mending")
		await wait(4.0)
		_clear_dialogue()
		await wait(0.5)
		await _save("event_fence_mended")
	var sq := Vector3(-300, 0, 4)
	ev = await _event_shot("chicken_dispute", sq + Vector3(6, 0, 0), "event_hen_dispute", 1.0)
	if ev:
		ev.choose(ev.def.talk.choices[0], ev.actors.a)
		_clear_dialogue()
		var hen = ev.set_pieces.s.hen
		put(hen.global_position + Vector3(0, 0, 1.0))
		ev.set_pieces.s.hen_prompt.action.call(ev.set_pieces.s.hen_prompt)
		var mid: Vector3 = (ev.actors.a.global_position + ev.actors.b.global_position) * 0.5
		put(mid + (mid - ev.anchor).normalized() * 2.5, 0.0, -0.3)
		p.yaw = yaw_to(p.global_position, mid)
		await wait(0.6)
		await _save("event_hen_carried")
		put(mid + (mid - ev.anchor).normalized() * 0.8, 0.0, -0.3)
		p.yaw = yaw_to(p.global_position, mid)
		await frames(3)
		ev.set_pieces.s.hen_prompt.action.call(ev.set_pieces.s.hen_prompt)
		put(mid + (mid - ev.anchor).normalized() * 4.0, 0.0, -0.3)
		p.yaw = yaw_to(p.global_position, mid)
		await wait(4.0)
		await _save("event_hen_chose")
	dir.events.stolen_goods.variants = [{"weight": 1, "id": "innocent"}]
	ev = await _event_shot("stolen_goods", sq + Vector3(-6, 0, 8), "event_buckle", 1.0)
	if ev:
		var b: Node3D = ev.set_pieces.s.buckle
		put(b.global_position + Vector3(1.6, 0, 1.6), 0.0, -0.55)
		p.yaw = yaw_to(p.global_position, b.global_position)
		await wait(0.5)
		await _save("event_buckle_under_stall")
	ev = await _event_shot("hunters_deer", Vector3(80, 0, 0), "event_hunt", 3.0)
	if ev:
		ev.finish("shot")


## Mira's cottage on the Lantern Bay shore: outside by day, and inside by
## night with her by the fire.
func _shot_cottage() -> void:
	var mira: Mira = world.expansion.mira
	var c: Node3D = mira.cottage
	hour(10.5)
	var front := c.global_transform.basis.z
	put(c.global_position + front * 11.0 + c.global_transform.basis.x * 4.0, 0.0, -0.08)
	p.yaw = yaw_to(p.global_position, c.global_position)
	await wait(1.5)
	await _save("mira_cottage_day")
	hour(22.5)
	await wait(1.5)
	mira.v.global_position = mira.fireside
	mira.v.home = mira.fireside
	mira._inside = true
	mira.v.mode = "sit"
	mira.set_door(true, true)
	put(mira.door_in + front * -0.4, 0.0, -0.12)
	p.yaw = yaw_to(p.global_position, mira.fireside) - 0.35
	await wait(2.0)
	await _save("mira_cottage_night_inside")
	put(c.global_position + front * 9.0 - c.global_transform.basis.x * 3.0, 0.0, -0.05)
	p.yaw = yaw_to(p.global_position, c.global_position)
	await wait(1.0)
	await _save("mira_cottage_night")


## Before the cottage (run with the old scripts/mira.gd): the same view of the old solid hut.
func _shot_cottage_before() -> void:
	var mira: Mira = world.expansion.mira
	var c := Vector3(mira.cfg.cottage[0], 0, mira.cfg.cottage[1])
	var b := Basis(Vector3.UP, deg_to_rad(float(mira.cfg.stall_yaw)))
	hour(10.5)
	put(c + b.z * 11.0 + b.x * 4.0, 0.0, -0.08)
	p.yaw = yaw_to(p.global_position, c)
	await wait(1.5)
	await _save("mira_cottage_before")


## The other towns with their people: Hanakawa's street, Kwaeso's ring path,
## Lantern Bay's fishers' cottages and net racks, by day; and a Hanakawa
## resident at home at night, seen from the street.
func _shot_towns() -> void:
	var tf: Townsfolk = world.expansion.townsfolk
	if world.weather:
		world.weather.set_weather("clear", 6.0)
	hour(11.0)
	var h: Hanakawa = world.expansion.hanakawa
	var at := func(x: float, y: float, z: float) -> Vector3: return h.to_global(Vector3(x, h.base + y, z))
	p.global_position = at.call(0, 0.2, -20)
	await wait(1.5)
	free_cam(at.call(2.5, 1.9, -46), at.call(-1.0, 1.6, 0))
	await wait(1.5)
	await _save("hanakawa_street_people")
	var k: Kwaeso = world.expansion.kwaeso
	var ak := func(phi: float, r: float, y: float) -> Vector3: return k.to_global(k.at(phi, r, y))
	p.global_position = ak.call(10.0, 24.0, 0.2)
	for i in 31:
		free_cam(ak.call(10.0, 24.0, 2).lerp(ak.call(-14.0, 31.0, 2.2), i / 30.0), ak.call(22.0, 20.0, 1.4))
		await frames(2)
	await wait(1.5)
	await _save("kwaeso_people")
	if tf.cottages.size() > 0:
		var c: Cottage = tf.cottages[0]
		var front := c.global_transform.basis.z
		p.global_position = c.door_out + Vector3(0, 0.3, 0)
		for i in 31:
			free_cam((c.door_out + Vector3(0, 2, 0)).lerp(c.door_out + front * 9.0 + c.global_transform.basis.x * 5.0 + Vector3(0, 2.2, 0), i / 30.0), c.global_position + Vector3(0, 1.5, 0))
			await frames(2)
		await wait(1.5)
		await _save("lantern_bay_fishers")
		hour(22.0)
		await wait(2.0)
		await _save("lantern_bay_fishers_night")
	# Night in Hanakawa: one of the residents at home, just inside the entrance.
	hour(23.0)
	var res: Array = tf.people.hanakawa.filter(func(v: Villager) -> bool: return v.cfg.has("house"))
	if not res.is_empty():
		var v: Villager = res[0]
		var di: int = v._home_door_index()
		p.global_position = Villager.doors[di] + Vector3(0, h.base + 0.3, 0)
		var t := 0.0
		while not v.indoors and t < 60.0:
			await wait(1.0)
			t += 1.0
		await wait(6.0)
		var door: Vector3 = Villager.doors[di] + Vector3(0, v.global_position.y, 0)
		p.global_position = door + (door - v.global_position).normalized().cross(Vector3.UP) * 3.0 + Vector3(0, 0.3, 0)   # out of the doorway
		await wait(0.5)
		free_cam(door + (door - v.global_position).normalized() * 1.5 + Vector3(0, 1.7, 0), v.global_position + Vector3(0, 1.2, 0))
		await wait(1.0)
		await _save("hanakawa_resident_home_night")


## Brickton at night: townsfolk at home behind lit windows, one seen through an open door.
func _shot_brickton_night() -> void:
	hour(10.0)
	put(Vector3(-300, 0, 12), 0.0, -0.1)
	p.yaw = yaw_to(p.global_position, Vector3(-300, 0, -10))
	await wait(1.5)
	await _save("brickton_day_materials")
	hour(23.0)
	await wait(25.0)
	var ex: Expansion = world.expansion
	var who: Villager = null
	for v in world.story.villagers:
		if v.indoors and v.visible:
			who = v
			break
	if who:
		var di: int = who._home_door_index()
		Villager.door_use.call(di, true)
		var door: Vector3 = Villager.doors[di]
		var out: Vector3 = (door - (Villager.insides[di] as Vector3)).normalized()
		put(door + out * 2.2, 0.0, -0.1)
		p.yaw = yaw_to(p.global_position, who.global_position)
		await wait(1.0)
		await _save("brickton_night_villager_home")


func _shot_legendary() -> void:
	var ev: WorldEvent = await _event_shot("blood_moon", Vector3(50, 0, -30), "blood_moon_event", 3.5, 22.5, true)
	if ev:
		ev.finish("shot")
	ev = await _event_shot("sky_shadow", Vector3(-280, 0, 10), "sky_shadow_event", 0.1, 12.0)
	if ev:
		for i in 18:
			await wait(1.0)
			if ev.done:
				break
			if i == 16:
				p.pitch = 0.45
				await _save("sky_shadow_event")
	ev = await _event_shot("black_stag", Vector3(60, 0, -60), "black_stag_event", 2.0, 23.0)
	if ev:
		ev.finish("shot")
	ev = await _event_shot("forgotten_village", Vector3(-235, 0, 175), "forgotten_village_event", 3.0, 23.0)
	if ev:
		ev.finish("shot")
	ev = await _event_shot("ghost_ship", Vector3(-30, 0, 178), "ghost_ship_event", 3.0, 23.5)
	if ev:
		var ship: Node3D = ev.set_pieces.s.ship
		free_cam(ship.global_position + Vector3(14, 6, 16), ship.global_position + Vector3(0, 3, 0))
		await wait(1.0)
		await _save("ghost_ship_event")
		player_cam()
		ev.finish("shot")
	hour(12.0)


# ---------------------------------------------------------------- Phase 6

func _shot_mira() -> void:
	var mira: Mira = world.expansion.mira
	hour(11.0)
	await wait(1.5)
	var mv: Villager = mira.v
	put(mv.global_position + Vector3(-2.2, 0, 2.6))
	p.yaw = yaw_to(p.global_position, mv.global_position) + 0.3
	await wait(1.0)
	world.story.open(mira.talk(mv), mv)
	await frames(10)
	await _save("mira_stall_meeting")
	_clear_dialogue()
	# The journal page, fond and together.
	mira.m().stage = "friend"
	mira.m().affection = 72
	mira.m().milestones = ["met", "lens", "red_lantern", "invited"]
	world.state.flags["met:mira"] = true
	world.journal.open_journal("people")
	await frames(10)
	world.journal._show_person("mira_vale")
	get_root().get_tree().paused = false
	await frames(10)
	await _save("mira_journal_affection")
	world.journal.close_journal()
	get_root().get_tree().paused = false
	await frames(5)
	# The festival date.
	var fest: Festival = world.expansion.festival
	world.sky.day = world.sky.day + fest.days_until(world.sky.day)
	mira.m().invited_day = world.sky.day
	mira.m().date_met = true
	hour(21.2)
	fest.begin()
	await wait(1.5)
	var court := Vector3(-112, 0, 140)
	put(court, 0.0, -0.05)
	mv.global_position = Vector3(court.x + 1.2, ground(court.x + 1.2, court.z + 0.5), court.z + 0.5)
	await wait(2.0)
	_clear_dialogue()
	# Look past the two of you at the lanterns: camera behind and to the side.
	p.yaw = yaw_to(p.global_position, mv.global_position) - 0.7
	p.pitch = 0.05
	await wait(1.5)
	await _save("mira_lantern_festival")
	mira.m().affection = 70
	mira._become_couple()
	mira.kiss()
	await wait(1.8)
	await _save("mira_kiss")
	await wait(3.0)
	fest.end()
	hour(18.6)
	await wait(1.6)
	put(mv.global_position + Vector3(0, 0, -1.5))
	await wait(0.5)


func _shot_settings() -> void:
	world._pause()
	get_root().get_tree().paused = false
	world.menu._open_settings("pause")
	await frames(10)
	var tabs: TabContainer = world.menu.settings_tabs
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) == "Gameplay":
			tabs.current_tab = i
	await frames(10)
	await _save("settings_event_frequency")
	world._resume()


func _shot_hanakawa() -> void:
	var t: Hanakawa = world.expansion.hanakawa
	var at := func(x: float, y: float, z: float) -> Vector3: return t.to_global(Vector3(x, t.base + y, z))
	t.player = p
	if world.weather:
		world.weather.set_weather("clear", 6.0)
	hour(15.5)
	# As in the reference picture: high over the river, looking up the main street to the mountains.
	p.global_position = at.call(0, 0.2, -60)
	free_cam(at.call(0, 32, -96), at.call(0, 0, -10))
	await wait(1.5)
	await _save("hanakawa_like_reference")
	free_cam(at.call(-70, 60, -110), at.call(5, 0, 0))
	await wait(1.0)
	await _save("hanakawa_overview")
	free_cam(at.call(2.0, 1.8, -50), at.call(0, 4.0, 40))
	await wait(1.0)
	await _save("hanakawa_main_street")
	free_cam(at.call(-10, 2.5, -80), at.call(0, 0.5, -66))
	await wait(1.0)
	await _save("hanakawa_bridge_square")
	free_cam(at.call(Hanakawa.LANE_B, 1.8, -44), at.call(Hanakawa.LANE_B, 2.5, 0))
	await wait(1.0)
	await _save("hanakawa_back_lane")
	free_cam(at.call(-14, 4.0, 22), at.call(0, 12, 74))
	await wait(1.0)
	await _save("hanakawa_kasumi_keep")
	var e: Dictionary = t.buildings[1]
	var r: Node3D = e.root
	p.global_position = r.global_position
	t._check_t = 0.0
	await wait(1.0)
	free_cam(r.to_global(Vector3(2.4, 1.6, 4.0)), r.to_global(Vector3(-2.0, 1.0, -3.0)))
	await wait(1.0)
	await _save("hanakawa_shop_ground_floor")
	free_cam(r.to_global(Vector3(2.6, float(e.h1) + 1.6, 3.6)), r.to_global(Vector3(-1.5, float(e.h1) + 0.6, -3.0)))
	await wait(1.0)
	await _save("hanakawa_shop_upper_floor")
	for b in t.buildings:
		if b.kind == "kura":
			p.global_position = (b.root as Node3D).global_position
			await wait(1.0)
			free_cam((b.root as Node3D).to_global(Vector3(1.0, 1.7, float(b.d) * 0.5 + 6.0)), (b.root as Node3D).to_global(Vector3(0, 2.5, 0)))
			await wait(1.0)
			await _save("hanakawa_storehouse")
			break
	var tw: Vector3 = t.towers[0].lookout
	free_cam(t.to_global(tw + Vector3(0, 1.7, 0)), at.call(0, 2, 10))
	await wait(1.0)
	await _save("hanakawa_watchtower_lookout")
	var top := t._k(0, Hanakawa.BASE_H + 6.6, 0)
	p.global_position = t.to_global(top)
	free_cam(t.to_global(t._k(3.0, Hanakawa.BASE_H + 6.6 + 1.7, 3.0)), t.to_global(t._k(-2.0, Hanakawa.BASE_H + 6.8, -3.0)))
	await wait(1.0)
	await _save("hanakawa_keep_top_storey")
	hour(21.5)
	free_cam(at.call(-4, 6, -62), at.call(0, 2, -10))
	await wait(1.5)
	await _save("hanakawa_night")
	player_cam()


## The new upper floors: a Brickton home, Swanmere's gallery, Valcourt's upper hall.
func _shot_upstairs() -> void:
	hour(15.0)
	var ins: Interiors = world.expansion.interiors
	for i in world.village.buildings.size():
		var b: Dictionary = world.village.buildings[i]
		if int(b.floors) > 1 and not b.h.has("name"):
			var r: Node3D = b.root
			p.global_position = r.to_global(Village.stair_foot(b.w, b.d))
			free_cam(r.to_global(Village.stair_foot(b.w, b.d) + Vector3(2.5, 2.2, -3.5)), r.to_global(Village.stair_landing(b.w, b.d)))
			await wait(1.2)
			await _save("brickton_back_stair")
			p.global_position = r.to_global(Vector3(0, Village.UPPER_Y, 0))
			ins._check = 0.0
			await wait(1.0)
			free_cam(r.to_global(Vector3(-b.w * 0.5 + 1.0, Village.UPPER_Y + 1.6, -b.d * 0.5 + 0.8)), r.to_global(Vector3(b.w * 0.3, Village.UPPER_Y + 0.6, b.d * 0.3)))
			await wait(1.0)
			await _save("brickton_upper_floor")
			break
	var c: Chateau = world.expansion.chateau
	c.furnish()
	p.global_position = c.to_global(Vector3(0, c.isle + Chateau.H1, -12.5))
	free_cam(c.to_global(Vector3(-11, c.isle + 1.8, 9.0)), c.to_global(Vector3(-12.3, c.isle + 3.0, 1.0)))
	await wait(1.0)
	await _save("swanmere_courtyard_stair")
	free_cam(c.to_global(Vector3(-12, c.isle + Chateau.H1 + 1.7, -12.5)), c.to_global(Vector3(10, c.isle + Chateau.H1 + 1.0, -12.5)))
	await wait(1.0)
	await _save("swanmere_long_gallery")
	var pal: Palace = world.expansion.palace
	pal.furnish()
	p.global_position = pal.to_global(Vector3(0, pal.isle + Palace.PH1, 2.0))
	free_cam(pal.to_global(Vector3(0, pal.isle + 1.7, 3.0)), pal.to_global(Vector3(0, pal.isle + 4.0, -7.0)))
	await wait(1.0)
	await _save("valcourt_foyer_stairs")
	free_cam(pal.to_global(Vector3(-6, pal.isle + Palace.PH1 + 1.7, 6.0)), pal.to_global(Vector3(2, pal.isle + Palace.PH1 + 0.5, -5.0)))
	await wait(1.0)
	await _save("valcourt_upper_hall")
	free_cam(pal.to_global(Vector3(12, pal.isle + Palace.PH1 + 1.7, 6.0)), pal.to_global(Vector3(18, pal.isle + Palace.PH1 + 0.6, -6.0)))
	await wait(1.0)
	await _save("valcourt_kings_bedchamber")
	player_cam()


## The old mill: its doorway, and the "!" inside.
func _shot_mill() -> void:
	hour(11.0)
	var g: float = world.data.height(60, 62)
	var d := Vector3(sin(WorldFeatures.MILL_DOOR), 0, cos(WorldFeatures.MILL_DOOR))
	p.global_position = Vector3(60, g, 62) + d * 9.0
	free_cam(Vector3(60, g + 2.0, 62) + d * 11.0 + Vector3(2, 0, 0), Vector3(60, g + 2.0, 62))
	await wait(1.2)
	await _save("old_mill_doorway")
	free_cam(Vector3(60, g + 1.7, 62) + d * 2.6, Vector3(60, g + 1.2, 62) - d * 1.0)
	await wait(1.0)
	await _save("old_mill_inside")
	player_cam()


## Kwaeso, the palm-forest village, framed like the user's two reference pictures.
func _shot_kwaeso() -> void:
	var k: Kwaeso = world.expansion.kwaeso
	var at := func(x: float, y: float, z: float) -> Vector3: return k.to_global(Vector3(x, k.base + y, z))
	k.player = p
	if world.weather:
		world.weather.set_weather("clear", 6.0)
	hour(16.0)
	p.global_position = at.call(0, 0.2, 24)
	# Glide up to the view: a camera that jumps far can leave a ground tile between its LODs.
	for i in 31:
		free_cam(at.call(0, 2, 24).lerp(at.call(8, 70, -52), i / 30.0), at.call(0, 0, 0))
		await frames(2)
	await wait(1.5)
	await _save("kwaeso_aerial_like_reference")
	free_cam(at.call(-5, 2.5, 24.5), at.call(0, 3.0, 0))
	await wait(1.0)
	await _save("kwaeso_hall_and_ring_path")
	free_cam(at.call(0, 1.7, 11.5), at.call(6, 2.5, -4))
	await wait(1.0)
	await _save("kwaeso_hall_gallery")
	var h: Dictionary = k.houses[0]
	var xf: Transform3D = k.global_transform * (h.xf as Transform3D)
	p.global_position = xf * Vector3(0, Kwaeso.FLOOR, 2.6)
	free_cam(xf * Vector3(0, 1.5, -3.4), xf * Vector3(0, 1.3, 3.0))
	await wait(1.0)
	await _save("kwaeso_house_interior_like_reference")
	free_cam(xf * Vector3(3.0, 1.6, 10.0), xf * Vector3(0, 2.2, 0))
	await wait(1.0)
	await _save("kwaeso_round_house")
	var s: Dictionary = k.stalls[1]
	var sx: Transform3D = k.global_transform * (s.xf as Transform3D)
	free_cam(sx * Vector3(1.5, 1.7, 6.5), sx * Vector3(0, 1.2, 0))
	await wait(1.0)
	await _save("kwaeso_stall")
	hour(21.0)
	k.set_night(1.0)
	free_cam(xf * Vector3(0, 1.5, -3.4), xf * Vector3(0, 1.3, 3.0))
	await wait(1.5)
	await _save("kwaeso_house_night")
	player_cam()


## Kesargarh and Whitecrest Castle (BlenderSite): aerial views like the reference pictures, then inside.
func _shot_sites() -> void:
	if world.weather:
		world.weather.set_weather("clear", 6.0)
	hour(15.5)
	for site: BlenderSite in world.expansion.sites:
		site.player = p
		var B := func(x: float, y: float, z: float) -> Vector3: return site.to_global(Vector3(x, z, -y))
		var tag := str(site.name)
		var front: Vector3 = B.call(0, -60, 0)
		p.global_position = front + Vector3(0, 0.2, 0)
		var aerial: Vector3 = B.call(0, -200, 140) if tag == "red_fort" else B.call(70, -150, 95)
		for i in 41:   # glide out: a camera that jumps far can leave a ground tile between its LODs
			free_cam(front.lerp(aerial, i / 40.0) + Vector3(0, 2, 0), B.call(0, -5, 0))
			await frames(2)
		await wait(2.0)
		await _save(tag + "_aerial_like_reference")
		var views: Array = [[[-25, -120, 12], [0, -80, 7], "gate"], [[30, -62, 10], [0, -30, 0], "charbagh"], [[0, 10, 3.4], [0, 32, 2.6], "throne_hall"], [[-12.5, 10.5, 2.9], [-12.5, 20, 1.2], "bedchamber"]] \
			if tag == "red_fort" else [[[12, -80, 6], [0, -58, 7], "gate"], [[0, -36, 12], [0, 0, 14], "keep"], [[34.3, -12.5, 6.6], [33.7, 10, 5.5], "great_hall"], [[-34, -12, 6.5], [-34, 13, 5], "chapel"]]
		for v in views:
			p.global_position = B.call(v[1][0], v[1][1], v[1][2])
			free_cam(B.call(v[0][0], v[0][1], v[0][2]), B.call(v[1][0], v[1][1], v[1][2]))
			await wait(1.5)
			await _save(tag + "_" + v[2])
	hour(21.5)
	for site: BlenderSite in world.expansion.sites:
		site.set_night(1.0)
		var B := func(x: float, y: float, z: float) -> Vector3: return site.to_global(Vector3(x, z, -y))
		p.global_position = B.call(0, 20, 1.2) if site.name == "red_fort" else B.call(33, -2, 4.7)
		await wait(1.0)
		free_cam(B.call(0, 10, 3.4) if site.name == "red_fort" else B.call(34.3, -12.5, 6.6), B.call(0, 32, 2.6) if site.name == "red_fort" else B.call(33.7, 10, 5.5))
		await wait(1.5)
		await _save(str(site.name) + "_night")
	player_cam()


# ---------------------------------------------------------------- Realism pass

func _shot_landscape() -> void:
	if world.weather:
		world.weather.set_weather("clear")
	var views := [
		["land_meadow", Vector3(60, 0, -20), Vector3(-200, 0, -120), 9.5],
		["land_hills", Vector3(0, 0, 0), Vector3(250, 0, -250), 16.5],
		["land_lake", Vector3(-5, 0, 160), Vector3(-90, 0, 140), 8.0],
		["land_overview", Vector3(40, 60, 40), Vector3(-200, 0, -200), 17.5],
	]
	for v in views:
		var at: Vector3 = v[1]
		at.y = ground(at.x, at.z) + 1.7 if at.y == 0.0 else ground(at.x, at.z) + at.y
		var look: Vector3 = v[2]
		look.y = ground(look.x, look.z) + 4.0
		put(Vector3(at.x, 0, at.z) + Vector3(0, 0, 3))
		hour(v[3])
		free_cam(at, look)
		await wait(2.5)
		await _save(v[0])
	player_cam()
