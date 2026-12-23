extends SceneTree
## godot --path game -s res://tools/combat_fx_shot.gd -- outdir : a parry, a heavy blow and a pack circling.
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await process_frame
	var config = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	var species = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json")).species
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.36, 0.42, 0.48)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.5, 0.52, 0.58)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; env.environment.glow_enabled = true
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.shadow_enabled = true; sun.light_energy = 0.9; root.add_child(sun)
	var g := StaticBody3D.new(); var col := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(200, 1, 200); col.shape = b; col.position.y = -0.5; g.add_child(col); root.add_child(g)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); fl.mesh = pm; fl.material_override = Structures.tex_mat_any(["forest_floor"], Color(0.6, 0.62, 0.52), 0.3); root.add_child(fl)
	var p := Player.new(); p.setup(config); root.add_child(p); p.position = Vector3(0, 0.05, 0); p.yaw = PI
	for i in 10: await physics_frame
	var hero := {"origin": "western_crowns", "class": "knight", "sex": "male"}
	p.body.set_outfit(Hero.look(hero)); p.body.set_sword_model("hero_sword"); p.body.set_shield(Hero.shield(hero)); p.has_shield = true; p.perks = {"parry": 0.4, "block": 0.12}
	p.max_health = 1e6; p.health = 1e6
	var pack := []
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var w := Creature.new(); root.add_child(w); var sc = species.wolf.duplicate(true); sc.merge({"temper": "threaten", "aggro_radius": 30.0, "chase_time": 90.0, "leash": 90.0, "health": 1e6}, true); w.setup(sc, i + 1)
		w.global_position = Vector3(cos(a) * 5.0, 0, sin(a) * 5.0); w.home = w.global_position; w.threat = p; w.state = Creature.State.CHASE; w.timer = 90.0; pack.append(w)
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 50; cam.position = Vector3(4.6, 2.6, 5.2); cam.look_at(Vector3(0, 0.9, 0)); cam.current = true
	for i in 110: await physics_frame
	cam.current = true
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/pack.png")
	p.block_held = true
	for i in 200:
		await physics_frame
		p.block_held = i % 24 < 14
		if p.riposte_t > 1.2:
			break
	for i in 2: await process_frame
	cam.current = true
	root.get_viewport().get_texture().get_image().save_png(out + "/parry.png")
	p.block_held = false
	for i in 12: await physics_frame
	p.heavy_pressed = true
	for i in 90:
		await physics_frame
		if p._hold_t > 0.0: break
	for i in 2: await process_frame
	cam.current = true
	root.get_viewport().get_texture().get_image().save_png(out + "/riposte.png")
	print("done")
	quit()
