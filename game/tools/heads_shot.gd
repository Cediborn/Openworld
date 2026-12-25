extends SceneTree
## Close pictures of people, turned: godot --path game -s res://tools/heads_shot.gd -- <outdir> rowan,elara [face|body] [anim]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var r := Node3D.new(); root.add_child(r)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.36, 0.40, 0.44)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.62, 0.68, 0.78); env.environment.ambient_light_energy = 0.42
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	r.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 32, 0); sun.light_energy = 0.85; sun.light_color = Color(1.0, 0.95, 0.87); sun.shadow_enabled = true; r.add_child(sun)
	var body := a.has("body")
	var turns := [0.0, 0.65, PI * 0.5, PI + 0.5] if not body else [0.0, 0.7, PI * 0.5, PI]
	var gap := 0.42 if not body else 0.92
	var people := JSON.parse_string(FileAccess.get_file_as_string("res://assets/character/faces/faces.json")) as Dictionary
	var cam := Camera3D.new(); r.add_child(cam); cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.52 if not body else 2.06
	cam.position = Vector3(0, 1.62 if not body else 0.96, 6)
	DirAccess.make_dir_recursive_absolute(a[0])
	for id in a[1].split(","):
		var all := []
		for k in turns.size():
			var o := {}
			match id:
				"rowan": o = Cast.ROWAN.duplicate(true)
				"elara": o = Cast.ELARA.duplicate(true)
				"guard": o = Cast.GUARD.duplicate(true)
				_: o = {"model": people[id].model, "kit": "peasant", "photo_face": id, "accessories": []}
			if Cast.ALL.has(id):
				o = Cast.ALL[id].duplicate(true)
			var b := ExplorerBody.new()
			b.outfit = o
			r.add_child(b)
			b.position = Vector3((k - (turns.size() - 1) * 0.5) * gap, 0, 0)
			b.rotation.y = turns[k]
			if id == "guard":
				b.set_armour([{"set": "watch", "slot": "head", "level": 2}])
			b.play(a[3] if a.size() > 3 else "Idle", 0.0)
			all.append(b)
		for i in 20:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], id, "body" if body else "face"])
		for b in all:
			b.free()
	quit()
