extends SceneTree
## The Weaver from all round, walking and rearing, with no world.  ~/tools/shot.sh weaver_shot.gd <log> <out dir> [shots=...]


func _init() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var shots := "side,front,back,face,walk,run,rear,gold,hang".split(",")
	for e in a:
		if e.begins_with("shots="):
			shots = e.substr(6).split(",")
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.70)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.66, 0.74)
	env.environment.ambient_light_energy = 0.8
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -50, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	w.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.36, 0.25)
	ground.material_override = gm
	w.add_child(ground)
	var man := ExplorerBody.new()
	w.add_child(man)
	man.set_outfit(Cast.BOADU)
	var s := Weaver.new()
	w.add_child(s)
	var g := Weaver.new(true)
	w.add_child(g)
	g.visible = false
	var cam := Camera3D.new()
	cam.fov = 38
	w.add_child(cam)
	cam.current = true
	await process_frame
	var from := {"side": Vector3(-9, 2.6, 0.3), "front": Vector3(-2.4, 2.6, -9.5), "back": Vector3(5, 4.4, 8), "face": Vector3(-1.4, 2.6, -5.0), "walk": Vector3(-8, 3.4, -5), "run": Vector3(-8, 3.4, -5), "rear": Vector3(-6, 1.6, -9), "gold": Vector3(-6, 3.0, -8), "hang": Vector3(-7, 1.5, -8)}
	for shot in shots:
		var b := g if shot == "gold" else s
		s.visible = b == s
		g.visible = b == g
		b.stand(Vector3(0, 3.0 if shot == "hang" else 0.0, 0), 0.0)
		b.hanging = shot == "hang"
		b.rear = 0.0
		for i in 50:
			if shot == "walk" or shot == "run":
				b.walk(Vector3(0, 0, -100), 2.2 if shot == "walk" else 8.0, 1.0 / 30.0)
			if shot == "rear":
				b.rear = minf(b.rear + 0.05, 1.0)
			if i > 44:
				cam.look_at_from_position(b.position + (from[shot] as Vector3), b.position + Vector3(0, 2.2 if shot != "face" else 2.4, 0))
				man.position = b.position + Vector3(-2.7, -b.position.y, -1.6)
			await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [a[0], shot])
		print("shot ", shot)
	quit()
