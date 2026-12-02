extends SceneTree
## Sliding and swimming test (run: godot --headless --path game -s res://tests/integration/movement_water_test.gd).
## Sliding: a steep snow slope starts a slide on its own and it speeds up
## downhill; a gentle grass slope doesn't, but crouching from a downhill
## sprint does; never uphill or on a horse; jumping ends it; a wall at speed
## stumbles you; a monster in the way is knocked down once, not every frame.
## Swimming: deep water floats you (dry -> swim), weapons are sheathed and
## the sword won't swing; swimming drains stamina (a sprint more), treading
## water gives it back; out of stamina you sink; diving goes under, the stick
## swims where you look, breath runs down and then health drains a little at
## a time (never all at once); jumping surfaces; pushing at a pier climbs out;
## swimming into shallows puts you back on your feet.

var fails := 0
var player: Player


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func box(size: Vector3, at: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	root.add_child(b)
	b.global_position = at
	b.rotation = rot
	return b


func _init() -> void:
	await process_frame
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	var sl: Dictionary = config.slide
	player = Player.new()
	player.setup(config)
	root.add_child(player)

	# ---------------- Sliding ----------------
	# A 40-degree slope running down towards +z, 60 m long, onto flat ground.
	var ang := deg_to_rad(40.0)
	var ramp_len := 60.0
	box(Vector3(20, 1, ramp_len), Vector3(0, sin(ang) * ramp_len * 0.5 - 0.5 / cos(ang), 0), Vector3(ang, 0, 0))
	var flat_z := cos(ang) * ramp_len * 0.5
	box(Vector3(20, 1, 300), Vector3(0, -0.5, flat_z + 150.0))
	var h0 := sin(ang) * ramp_len * 0.5   # slope surface height at z = 0
	var top_z := -cos(ang) * ramp_len * 0.5 + 6.0
	var top := Vector3(0, h0 - tan(ang) * top_z + 0.3, top_z)
	player.slide_surface_override = "snow"
	player.global_position = top
	await frames(30)
	check(player.sliding, "a steep snow slope starts a slide on its own")
	var v0 := Vector3(player.velocity.x, 0, player.velocity.z).length()
	await frames(40)
	var v1 := Vector3(player.velocity.x, 0, player.velocity.z).length()
	check(player.sliding and v1 > v0 + 2.0 and player.velocity.z > 0.0, "the slide picks up speed downhill (%.1f -> %.1f m/s)" % [v0, v1])
	check(player.body.current == "Slide", "sliding plays the surfing crouch (%s)" % player.body.current)
	check(v1 <= float(sl.max_speed) + 0.01, "speed stays within the limit")
	# Steering: push across the slope and the slide turns (and loses a little speed).
	player.yaw = PI   # camera looks +z
	player.move_input = Vector2(1, 0)
	await frames(20)
	check(absf(player.velocity.x) > 1.0, "the stick steers the slide (sideways %.1f m/s)" % player.velocity.x)
	player.move_input = Vector2.ZERO
	# Jump cancels.
	player.jump_pressed = true
	await frames(2)
	check(not player.sliding and player.velocity.y > 2.0, "jumping ends the slide")
	await frames(60)

	# A monster in the way is knocked down once.
	player.global_position = top
	player.velocity = Vector3.ZERO
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json"))
	var wc: Dictionary = cfg.species.wolf.duplicate()
	wc.aggro_radius = 0.0
	var wolf := Creature.new()
	root.add_child(wolf)
	wolf.setup(wc, 3)
	var wz := top.z + 12.0
	wolf.global_position = Vector3(0, h0 - tan(ang) * wz, wz)
	wolf.set_process(false)
	await frames(5)
	var hp0: float = wolf.health
	var hits := 0
	var last_hp := hp0
	for i in 120:
		await physics_frame
		if wolf.health < last_hp:
			hits += 1
			last_hp = wolf.health
	check(hits == 1 and wolf.health < hp0, "sliding into a wolf knocks it down once (hit %d time(s), %.0f -> %.0f)" % [hits, hp0, wolf.health])
	wolf.queue_free()
	for i in 900:
		await physics_frame
		if not player.sliding:
			break
	check(not player.sliding, "the slide runs out on the flat (z %.0f, speed %.1f)" % [player.global_position.z, player.velocity.length()])

	# A wall at speed: stumble.
	var wall := box(Vector3(20, 4, 1), Vector3(0, 1.5, flat_z + 6.0))
	player.global_position = top
	player.velocity = Vector3.ZERO
	await frames(5)
	var stumbled := false
	for i in 400:
		await physics_frame
		if player.body.current == "Hit_Chest" and not player.sliding:
			stumbled = true
			break
	check(stumbled, "hitting a wall at speed stumbles you out of the slide")
	wall.queue_free()
	await frames(60)

	# Gentle grass slope: no slide by itself; crouch from a downhill sprint does; uphill never.
	var g_ang := deg_to_rad(16.0)
	var gx := 60.0
	box(Vector3(20, 1, 80), Vector3(gx, sin(g_ang) * 40.0 - 0.5, 0), Vector3(g_ang, 0, 0))
	player.slide_surface_override = "grass"
	player.global_position = Vector3(gx, sin(g_ang) * 40.0 + 0.5 + sin(g_ang) * 20.0, -20.0 * cos(g_ang))
	player.velocity = Vector3.ZERO
	await frames(30)
	check(not player.sliding, "a gentle grass slope doesn't slide you by itself")
	player.yaw = PI
	player.sprint_held = true
	player.move_input = Vector2(0, -1)   # downhill (+z)
	await frames(40)
	player.crouch_pressed = true
	await frames(3)
	check(player.sliding, "crouching from a sprint downhill starts a slide")
	player.move_input = Vector2.ZERO
	player.sprint_held = false
	await frames(150)
	player.global_position = Vector3(gx, sin(g_ang) * 40.0 + 0.5, 0)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	player.sprint_held = true
	player.move_input = Vector2(0, -1)   # uphill (-z)
	await frames(40)
	player.crouch_pressed = true
	await frames(3)
	check(not player.sliding, "no sliding uphill")
	player.sprint_held = false
	player.move_input = Vector2.ZERO
	player.slide_surface_override = ""
	await frames(20)

	# ---------------- Swimming ----------------
	# A pool 5 m deep (surface y = 100, bottom 95) with a pier on its east side
	# and a shallow shelf to the west.
	var base := Vector3(200, 100, 0)
	box(Vector3(60, 1, 60), base + Vector3(0, -5.5, 0))
	box(Vector3(8, 1, 10), base + Vector3(12, 0.4 - 0.5, 0))   # the pier deck top at surface + 0.4
	box(Vector3(10, 1, 20), base + Vector3(-16, -0.8 - 0.5, 0))   # shelf: 0.8 m of water
	var water := Water.new()
	root.add_child(water)
	water.build({"lakes": [{"name": "Test Pool", "center": [base.x, base.z], "radius": 28.0, "level": base.y}]},
		func(x: float, _z: float) -> float: return base.y - (0.8 if x < base.x - 11.0 else 5.0))
	player.global_position = base + Vector3(0, 1.5, 0)
	player.velocity = Vector3.ZERO
	player.body.set_sword_drawn(true)
	await frames(60)
	check(player.swim_state == "swim", "deep water: swimming (%s)" % player.swim_state)
	check(absf(player.global_position.y - (base.y - float(config.swim.float_offset))) < 0.25, "floating with the chest at the surface (y %.2f)" % player.global_position.y)
	check(player.body.sword_hand == null or not player.body.sword_hand.visible, "the sword is sheathed in deep water")
	player.attack_pressed = true
	await frames(3)
	check(player.swing < 0, "no sword fighting while swimming")
	check(player.body.current == "Swim_Idle", "treading water when still (%s)" % player.body.current)
	# Strokes cost stamina; a sprint more.
	player.yaw = PI
	var st0 := player.stamina_swim
	player.move_input = Vector2(0, -1)
	await frames(60)
	var st1 := player.stamina_swim
	check(player.body.current == "Swim_Fwd" and st1 < st0, "breaststroke drains stamina (%.1f -> %.1f)" % [st0, st1])
	player.sprint_held = true
	await frames(60)
	var st2 := player.stamina_swim
	check(player.body.current == "Swim_Crawl" and (st1 - st2) > (st0 - st1) * 2.0, "front crawl at a sprint drains more (%.1f)" % (st1 - st2))
	player.sprint_held = false
	player.move_input = Vector2.ZERO
	await frames(60)
	check(player.stamina_swim > st2, "treading water gets stamina back")
	# Out of stamina: you sink.
	player.global_position = base + Vector3(0, -1.32, 0)
	player.stamina_swim = 0.0
	var y0 := player.global_position.y
	await frames(120)
	check(player.global_position.y < y0 - 0.3, "out of stamina you slowly sink (%.2f m)" % (y0 - player.global_position.y))
	player.stamina_swim = 100.0
	await frames(120)
	# Dive: roll goes under; look down and swim down.
	player.dodge_pressed = true
	await frames(2)
	check(player.swim_state == "dive", "the roll button dives")
	player.pitch = -0.9
	player.move_input = Vector2(0, -1)
	await frames(60)
	check(player.global_position.y < base.y - 2.4, "under water the stick swims where you look (y %.2f)" % player.global_position.y)
	player.move_input = Vector2.ZERO
	var br0 := player.breath
	await frames(60)
	check(player.breath < br0, "breath runs down under water")
	player.breath = 0.2
	var hpa := player.health
	await frames(30)
	var hpb := player.health
	await frames(60)
	var hpc := player.health
	check(hpb < hpa and hpc < hpb and (hpa - hpc) < 25.0 and not player.dead, "out of breath, health drains a little at a time (%.0f -> %.0f -> %.0f)" % [hpa, hpb, hpc])
	# Jump swims up and surfaces.
	player.pitch = -0.2
	for i in 200:
		player.jump_pressed = true
		await physics_frame
		if player.swim_state == "swim":
			break
	check(player.swim_state == "swim", "jump swims up to the surface")
	await frames(30)
	check(player.breath > 0.5, "at the surface you breathe again")
	player.health = player.max_health
	# Pushing at the pier climbs out on to it.
	player.global_position = base + Vector3(5.0, -1.32, 0)
	player.yaw = -PI * 0.5   # camera looks +x (towards the pier)
	player.move_input = Vector2(0, -1)
	var climbed := false
	for i in 300:
		await physics_frame
		if player.swim_state == "dry" and player.global_position.y > base.y + 0.2:
			climbed = true
			break
	check(climbed, "swimming into the pier climbs out on to its deck (y %.2f, %s)" % [player.global_position.y, player.swim_state])
	player.move_input = Vector2.ZERO
	await frames(20)
	# Swim to the shallow shelf: back on your feet.
	player.global_position = base + Vector3(-6, -1.32, 0)
	player.velocity = Vector3.ZERO
	await frames(5)
	player._enter_water()
	player.yaw = PI * 0.5   # camera looks -x
	player.move_input = Vector2(0, -1)
	var stood := false
	for i in 400:
		await physics_frame
		if player.swim_state == "dry":
			stood = true
			break
	player.move_input = Vector2.ZERO
	check(stood, "swimming into the shallows puts you back on your feet")
	await frames(30)
	check(player.is_on_floor() and player.body.rotation.x == 0.0, "standing in the shallows, upright")
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
