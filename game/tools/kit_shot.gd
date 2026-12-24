extends SceneTree
## Pieces of the modelled kits (HouseKit.piece) stood on a green, with a man beside them for size.
## godot --path game -s res://tools/kit_shot.gd -- <outdir> "piece,piece:eye x;y;z:look x;y;z[:gap]" ...
## "den/Den" or "barrow/Door" shows a carved one (assets/sites/crowns/, wild_places.py),
## "tree/OakA_near", "_lite" or "_far" a tree (Trees).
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
	sky.sky_top_color = Color(0.28, 0.42, 0.66)
	sky.sky_horizon_color = Color(0.66, 0.72, 0.78)
	sky.ground_bottom_color = Color(0.14, 0.15, 0.10)
	sky.ground_horizon_color = Color(0.45, 0.47, 0.42)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 38, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	stage.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ground.mesh = pm
	ground.material_override = Structures.tex_mat_any(["leafy_grass", "sparse_grass"], Color(0.6, 0.66, 0.45), 0.35)
	stage.add_child(ground)
	var man := ExplorerBody.new()
	stage.add_child(man)
	var cam := Camera3D.new()
	cam.fov = 45
	stage.add_child(cam)
	cam.make_current()
	await process_frame
	var held: Array[Node] = []
	for s: String in a.slice(1):
		for n in held:
			n.queue_free()
		held.clear()
		var part := s.split(":")
		var gap := float(part[3]) if part.size() > 3 else 2.4
		var names := part[0].split(",")
		for i in names.size():
			var at := Transform3D(Basis(), Vector3((i - (names.size() - 1) * 0.5) * gap, 0, 0))
			if names[i].begins_with("tree/"):
				held.append(_tree(names[i].get_slice("/", 1), stage, at.origin))
			else:
				held.append(_carved(names[i], stage, at) if "/" in names[i] else HouseKit.piece(names[i], stage, at))
		man.position = Vector3(-(names.size() - 1) * 0.5 * gap - gap * 0.75, 0, 0.4)
		var e := part[1].split_floats(";")
		var l := part[2].split_floats(";")
		cam.position = Vector3(e[0], e[1], e[2])
		cam.look_at(Vector3(l[0], l[1], l[2]))
		Trees.look_from(cam.position, 0.0)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "%s_%d" % [names[0].get_file(), a.find(s)]
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a[0], file])
		print("shot ", file)
	quit()


func _tree(what: String, stage: Node3D, at: Vector3) -> Node3D:
	var which := Trees.NAMES.find(what.get_slice("_", 0))
	if not what.ends_with("_far"):
		return Trees.stand(stage, which, at, 0.0, Trees.HEIGHT[which], Color.WHITE, what.ends_with("_lite"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Trees.far_mesh()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	mm.set_instance_custom_data(0, Color(0, 0.5, which, 1))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 22, 20))
	mmi.position = at
	stage.add_child(mmi)
	return mmi


func _carved(what: String, stage: Node3D, at: Transform3D) -> Node3D:
	var dir := "res://assets/sites/crowns/" + what.get_slice("/", 0)
	var from: Node3D = load(dir + ".glb").instantiate()
	var mi := MeshInstance3D.new()
	mi.mesh = (from.find_child(what.get_slice("/", 1), true, false) as MeshInstance3D).mesh
	from.free()
	mi.material_override = CarvedStone.material(what.get_slice("/", 0))
	stage.add_child(mi)
	mi.transform = at
	return mi
