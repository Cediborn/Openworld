extends SceneTree
## The Bearer on a bare plain, walking: pictures of its gait and of its parts, without building the world.
## godot --path game -s res://tools/bearer_shot.gd -- <outdir> gait | "name:eye x;y;z:look x;y;z[:fov][:seconds]" ...
## (its own coordinates: it looks to -z; a man stands beside it for size)
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var stage := Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.34, 0.46, 0.62)
	sky.sky_horizon_color = Color(0.80, 0.74, 0.64)
	sky.ground_bottom_color = Color(0.45, 0.34, 0.22)
	sky.ground_horizon_color = Color(0.74, 0.62, 0.48)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -62, 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.92, 0.80)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	stage.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2600, 2600)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = load("res://assets/ground/sand.jpg")
	gm.uv1_scale = Vector3.ONE * 560.0
	gm.albedo_color = Color(0.86, 0.80, 0.74)
	ground.material_override = gm
	stage.add_child(ground)
	var b := Bearer.new()
	stage.add_child(b)
	await process_frame
	b.setup(null, "--lite" in a)
	b.set_physics_process(false)
	var man := ExplorerBody.new()
	b.add_child(man)
	man.position = Vector3(4.4, 0, -3.0)
	var cam := Camera3D.new()
	b.add_child(cam)
	cam.make_current()
	await process_frame
	for k in 400:
		b.gone += b.speed / 60.0
		b.step(1.0 / 60.0)
	for s: String in a.slice(1):
		if s.begins_with("--"):
			continue
		if s == "gait":
			cam.position = Vector3(-24, 6.5, -3)
			cam.look_at(b.to_global(Vector3(0, 8.6, -1.5)))
			cam.fov = 48
			for i in 8:
				for k in int(Bearer.STRIDE / b.speed * 60.0 / 8.0):
					b.gone += b.speed / 60.0
					b.step(1.0 / 60.0)
				await _snap(a[0] + "/gait_%d.png" % i)
			continue
		var part := s.split(":")
		var e := part[1].split_floats(";")
		var l := part[2].split_floats(";")
		cam.fov = float(part[3]) if part.size() > 3 else 50.0
		cam.position = Vector3(e[0], e[1], e[2])
		cam.look_at(b.to_global(Vector3(l[0], l[1], l[2])))
		await _snap(a[0] + "/" + part[0] + ".png")
	quit()


func _snap(file: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(file)
	print("shot ", file)
