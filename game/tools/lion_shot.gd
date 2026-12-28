extends SceneTree
## First and Last in each of their poses, with somebody beside them for size.
## godot --path game -s res://tools/lion_shot.gd -- <outdir> [--who=shiori] [pose[:first|last|both][:side|front|q|near|far]] ...
## Poses: statue, sit, yield, bow, crouch, fly, paw_l, paw_l2, paw_r, paw_r2, rear, slam, back, bite, word, down, held, walk.
var stage: Node3D
var cam: Camera3D
var man: Player


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	stage = Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.30, 0.40, 0.56)
	sky.sky_horizon_color = Color(0.66, 0.68, 0.70)
	sky.ground_bottom_color = Color(0.20, 0.20, 0.18)
	sky.ground_horizon_color = Color(0.48, 0.48, 0.45)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, 214, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	stage.add_child(sun)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	col.shape = box
	col.position.y = -0.5
	body.add_child(col)
	stage.add_child(body)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.35, 0.33)
	gm.roughness = 1.0
	ground.material_override = gm
	stage.add_child(ground)
	man = Player.new()
	man.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json")))
	stage.add_child(man)
	var lions := {}
	for w in ["first", "last"]:
		var l := StoneLion.new()
		stage.add_child(l)
		l.height_at = func(_x: float, _z: float) -> float: return 0.0
		l.setup_lion(w, man, Vector3.ZERO, 0.0)
		lions[w] = l
	cam = Camera3D.new()
	cam.fov = 36
	stage.add_child(cam)
	await process_frame
	man.set_physics_process(false)
	man.global_position = Vector3(60, 0, 60)
	var beside: ExplorerBody
	var shots := []
	for s in a.slice(1):
		if s.begins_with("--who="):
			var looks: Dictionary = (load("res://scripts/cast.gd") as Script).get_script_constant_map()
			beside = ExplorerBody.new()
			beside.outfit = (looks[s.get_slice("=", 1).to_upper()] as Dictionary).duplicate(true)
			stage.add_child(beside)
			beside.play("Idle", 0.0)
		else:
			shots.append(s)
	for s: String in shots:
		var part := s.split(":")
		var n := part[0]
		var who := part[1] if part.size() > 1 else "first"
		var view := part[2] if part.size() > 2 else "q"
		for w: String in lions:
			var l: StoneLion = lions[w]
			l.visible = who == w or who == "both"
			l.global_position = Vector3(0, 0, 0) if who != "both" else Vector3(-2.6 if w == "first" else 2.6, 0, 0)
			l.rotation.y = 0.0
			l.prey = man
			l.mode = "statue" if n == "statue" else "hold"
			l._rest = 1.0e9
			l.gold = 0.55
			l.gold_to = 0.55
			l.violet = 1.0 if w == "last" and n != "statue" else 0.0
			l.violet_to = l.violet
			l._pose_to("" if n in ["statue", "walk"] else n, 60.0)
			if n == "walk":
				l.mode = "stalk"
				l.prey = man
				man.global_position = Vector3(0, 0, -400)
				l.centre = Vector3.ZERO
				l.half = Vector2(9999, 9999)
				l._rest = 1.0e9
		if beside:
			beside.global_position = Vector3(0, 0, -1.3) if who == "both" else Vector3(-1.7, 0, -1.5)
			beside.rotation.y = PI
		for i in 24:
			await process_frame
			if n == "walk":
				for w: String in lions:
					lions[w].global_position = Vector3(0, 0, 0) if who != "both" else Vector3(-2.6 if w == "first" else 2.6, 0, 0)
		var at: Vector3 = {"side": Vector3(-9.0, 1.9, 0.0), "front": Vector3(0.6, 1.7, -9.5), "q": Vector3(5.6, 1.8, -7.0), "q2": Vector3(-5.6, 1.8, -7.0), "near": Vector3(1.6, 1.9, -4.2), "far": Vector3(3.0, 1.7, -12.5), "back": Vector3(5.0, 2.6, 7.0)}[view]
		cam.global_position = at
		cam.look_at(Vector3(0, 1.35 if view != "near" else 1.7, 0))
		cam.make_current()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [a[0], n, who, view])
		print("shot ", s)
	quit()
