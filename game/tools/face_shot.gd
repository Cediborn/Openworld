extends SceneTree
## Evidence: the explorer, the Pit fighters and some townsfolk with their photo
## faces, head and shoulders. Run (needs a display):
## godot --path game -s res://tools/face_shot.gd -- out.png [wide]
func _init() -> void:
	var r := Node3D.new(); root.add_child(r)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.45, 0.47, 0.52)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	r.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-30, 20, 0); sun.light_energy = 1.4; r.add_child(sun)
	var outfits: Array = [ExplorerBody.EXPLORER]
	var fc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fight_club.json"))
	var who: Array = fc.fighters
	if OS.get_cmdline_user_args().has("kwaeso"):
		outfits = []
		var tf: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/townsfolk.json"))
		who = tf.kwaeso
	for f in who:
		var o := {}
		for k in f.outfit:
			var v = f.outfit[k]
			o[k] = Color(v[0], v[1], v[2]) if v is Array and v.size() == 3 else v
		outfits.append(o)
	for i in (4 if not OS.get_cmdline_user_args().has("kwaeso") else 0):
		outfits.append({"model": "male" if i % 2 == 0 else "female", "kit": "peasant", "seed": 11 + i, "jacket": Color(0.4, 0.3, 0.2), "pants": Color(0.25, 0.22, 0.2), "boots": Color(0.2, 0.14, 0.1)})
	var wide := OS.get_cmdline_user_args().has("wide")
	for i in outfits.size():
		var b := ExplorerBody.new()
		b.outfit = outfits[i]
		b.outfit["seed"] = hash(str(i) + "kw")
		r.add_child(b)
		b.position = Vector3((i - outfits.size() * 0.5) * (0.62 if not wide else 0.9), 0, 0)
	var cam := Camera3D.new(); r.add_child(cam); cam.current = true
	cam.fov = 30 if not wide else 45
	cam.position = Vector3(-2.3, 1.64 if not wide else 1.1, 1.1 if not wide else 9.0)
	cam.look_at(Vector3(-2.3, 1.6 if not wide else 1.0, 0))
	for i in 20:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
