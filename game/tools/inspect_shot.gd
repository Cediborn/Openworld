extends SceneTree
## Four views of one creature species (side, front, top, three-quarter close)
## in one image, standing still. For checking anatomy and materials.
## Run (needs a display): godot --path game -s res://tools/inspect_shot.gd -- <species> <out.png>
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var r := Node3D.new(); root.add_child(r)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.5, 0.52, 0.56)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	r.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, -50, 0); sun.light_energy = 2.0; sun.shadow_enabled = true; r.add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); g.mesh = pm; r.add_child(g)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.35, 0.4, 0.28); g.material_override = gm
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json"))
	var cfg: Dictionary
	if args[0].begins_with("Horse"):
		var hc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/horses.json"))
		cfg = hc.gait.duplicate()
		cfg.model = "res://assets/creatures/%s.glb" % args[0]
		cfg.walk_speed = 1.5
	else:
		cfg = data.species[args[0]].duplicate()
	cfg.scale = [1.0, 1.0]; cfg.idle_time = [999.0, 999.0]; cfg.graze_chance = 0.0; cfg.temper = "flee"; cfg.flee_radius = -1.0; cfg.aggro_radius = 0.0
	var c := Creature.new(); r.add_child(c); c.setup(cfg, 3)
	var aabb := AABB()
	for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		aabb = mi.get_aabb()
	var size := maxf(aabb.size.length(), 0.5)
	var mid := aabb.get_center()
	var cam := Camera3D.new(); r.add_child(cam); cam.current = true; cam.fov = 40
	var views := [Vector3(-1, 0.15, 0), Vector3(0, 0.15, -1), Vector3(0.001, 1, 0), Vector3(-0.5, 0.25, -0.7)]
	var shots: Array[Image] = []
	for i in 4:
		await process_frame
	for k in 4:
		var d: Vector3 = views[k].normalized()
		var dist := size * (1.3 if k < 3 else 0.75)
		cam.position = mid + d * dist
		cam.look_at(mid + (Vector3(0, 0, -aabb.size.z * 0.3) if k == 3 else Vector3.ZERO), Vector3.UP if k != 2 else Vector3.FORWARD)
		for i in 3:
			await process_frame
		shots.append(root.get_viewport().get_texture().get_image())
	var w := shots[0].get_width() / 2
	var h := shots[0].get_height() / 2
	var out := Image.create(w * 2, h * 2, false, shots[0].get_format())
	for i in 4:
		shots[i].resize(w, h)
		out.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
	out.save_png(args[1])
	quit()
