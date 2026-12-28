extends SceneTree
## One animal from all round, standing, walking, running and striking, with no world loaded.
##   ~/tools/shot.sh beast_shot.gd <log> <species> <out dir> [shots=side,front,back,face,walk,run,strike] [move=pounce] [r=1.2] [scale=1]
## r: how far the camera stands, in lengths of it.


func _init() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var opt := {"shots": "side,front,back,face,walk,run,strike", "move": "", "r": "1.0", "hour": "15", "scale": "1", "tint": ""}
	for e in a:
		if "=" in e:
			opt[e.get_slice("=", 0)] = e.substr(e.find("=") + 1)
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.70)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.66, 0.74)
	env.environment.ambient_light_energy = 0.75
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -50, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	w.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.36, 0.25)
	ground.material_override = gm
	w.add_child(ground)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json"))
	var cfg: Dictionary = data.species[a[0]].duplicate(true)
	cfg.scale = [float(opt.scale), float(opt.scale)]
	cfg.idle_time = [999.0, 999.0]
	cfg.graze_chance = 0.0
	cfg.aggro_radius = 0.0
	cfg.temper = "flee"
	cfg.flee_radius = -1.0
	var c := Creature.new()
	w.add_child(c)
	c.setup(cfg, 3)
	var cam := Camera3D.new()
	cam.fov = 32
	w.add_child(cam)
	cam.current = true
	await process_frame
	var box := AABB()
	for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		var b := m.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	var s: float = maxf(box.size.z, maxf(box.size.y, box.size.x)) * float(opt.r)
	var mid := Vector3(0, box.size.y * 0.48, 0)
	print("size ", box.size)
	var from := {"side": Vector3(-2.3, 0.35, 0.0), "front": Vector3(-1.1, 0.5, -2.0), "back": Vector3(1.2, 0.8, 2.0), "face": Vector3(-0.35, 0.25, -1.6), "walk": Vector3(-2.2, 0.4, -0.6), "run": Vector3(-2.2, 0.4, -0.6), "strike": Vector3(-1.9, 0.5, -1.2), "top": Vector3(-1.0, 2.0, -0.6)}
	for shot: String in opt.shots.split(","):
		c.state = Creature.State.IDLE
		c.speed = 0.0
		c.timer = 999.0
		for i in 26:
			c.position = Vector3.ZERO
			c.rotation.y = 0.0
			if shot == "walk" or shot == "run":
				c.state = Creature.State.WALK if shot == "walk" else Creature.State.FLEE
				c.speed = float(cfg.walk_speed if shot == "walk" else cfg.run_speed)
				c.run_mix = 1.0 if shot == "run" else 0.0
				c.target = Vector3(0, 0, -1000)
			if shot == "strike" and i == 4:
				for m: Dictionary in cfg.get("attacks", []):
					if opt.move == "" or m.name == opt.move:
						c.atk = m
						c.atk_t = 0.0
						c.state = Creature.State.ATTACK
						break
			cam.look_at_from_position(mid + (from[shot] as Vector3) * s, mid + (Vector3(0, box.size.y * 0.22, -box.size.z * 0.34) if shot == "face" else Vector3.ZERO))
			await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [a[1], shot])
		print("shot ", shot)
	quit()
