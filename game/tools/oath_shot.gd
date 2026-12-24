extends SceneTree
## The powers of the First Oath, each at a few moments, among wolves and two of the old king's guard.
## godot --path game -s res://tools/oath_shot.gd -- <outdir> [power ...]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var want: Array = args.slice(1) if args.size() > 1 else ["oathguard", "binding_law", "edict"]
	await process_frame
	var config = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	var species = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json")).species
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.37, 0.44)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.42, 0.45, 0.52)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.glow_enabled = true
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 40, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.7
	root.add_child(sun)
	var g := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(200, 1, 200)
	col.shape = b
	col.position.y = -0.5
	g.add_child(col)
	root.add_child(g)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	fl.mesh = pm
	fl.material_override = Structures.tex_mat_any(["forest_floor"], Color(0.42, 0.46, 0.36), 0.3)
	root.add_child(fl)
	var p := Player.new()
	p.setup(config)
	root.add_child(p)
	p.position = Vector3(0, 0.05, 0)
	p.yaw = PI
	await physics_frame
	var hero := {"origin": "western_crowns", "class": "knight", "sex": "male"}
	p.body.set_outfit(Hero.look(hero))
	p.body.set_sword_model("hero_sword")
	p.body.set_shield(Hero.shield(hero))
	p.body.set_mark(true)
	p.max_health = 1e6
	p.health = 1e6
	p.oath.known = ["oathguard", "binding_law", "edict"]
	var all := []
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var w := Creature.new()
		root.add_child(w)
		var sc = species.wolf.duplicate(true)
		sc.merge({"temper": "threaten", "aggro_radius": 30.0, "chase_time": 90.0, "leash": 90.0, "health": 1e6}, true)
		w.setup(sc, i + 1)
		w.global_position = Vector3(cos(a) * 4.0, 0, sin(a) * 4.0)
		w.home = w.global_position
		w.threat = p
		w.state = Creature.State.CHASE
		w.timer = 90.0
		all.append(w)
	for i in 2:
		var o := Oathless.new()
		o.setup("guard", p, Vector3(-3.4 + 6.0 * i, 0, 3.6), PI, 5 + i)
		o.health = 1e6
		root.add_child(o)
		all.append(o)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 52
	cam.position = Vector3(5.6, 3.4, 7.4)
	cam.look_at(Vector3(0, 0.9, 0))
	for i in 130:
		await physics_frame
	for id: String in want:
		p.oath.current = id
		p.oath.cd.clear()
		p.oath_pressed = true
		var n := 0
		for at in {"oathguard": [14, 44, 110], "binding_law": [24, 34, 90], "edict": [26, 60, 200]}[id]:
			while n < at:
				await physics_frame
				n += 1
			cam.current = true
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [out, id, at])
			print("shot ", id, " ", at)
		for i in 300:
			await physics_frame
	quit()
