extends SceneTree
## godot --path game -s res://tools/fungus_shot.gd -- out.png  (near and far version side by side, dusk)
func _init() -> void:
	var r := Node3D.new(); root.add_child(r)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.1, 0.12, 0.13)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.4, 0.45, 0.5)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.glow_enabled = true
	r.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 35, 0); sun.light_energy = 0.7; r.add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); g.mesh = pm; g.material_override = Structures.tex_mat_any(["forest_floor"], Color(0.6, 0.65, 0.55), 0.3); r.add_child(g)
	for i in 2:
		var rng := RandomNumberGenerator.new(); rng.seed = hash("mushroom")
		var tris := 0
		for p in Glow.mushroom(rng, 1.0 - i):
			var mi := MeshInstance3D.new(); mi.mesh = p[0]; mi.material_override = p[1]; mi.position.x = -5.5 + i * 11.0; r.add_child(mi)
			tris += p[0].surface_get_array_len(0) / 3
		print("triangles ", tris)
	var man := ExplorerBody.new(); r.add_child(man); man.position = Vector3(-1.2, 0, 3.0)
	var cam := Camera3D.new(); r.add_child(cam); cam.position = Vector3(0, 3.0, 17); cam.look_at(Vector3(0, 4.0, 0)); cam.fov = 48; cam.current = true
	for i in 30:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); quit()
