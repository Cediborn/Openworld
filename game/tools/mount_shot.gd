extends SceneTree
## Evidence strip of getting on and off a horse: a horse and the explorer
## posed at several moments of Mount and Dismount.
## Run (needs a display): godot --path game -s res://tools/mount_shot.gd -- out.png
var shots: Array[Image] = []

func _init() -> void:
	var root3 := Node3D.new()
	root.add_child(root3)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.55, 0.6, 0.68)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	root3.add_child(env)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.4; sun.shadow_enabled = true; root3.add_child(sun)
	sun.rotation = Vector3(-0.9, 0.6, 0)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); g.mesh = pm; root3.add_child(g)
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/horses.json"))
	var h := Horse.new(); root3.add_child(h)
	h.setup_horse(cfg.horses[2], cfg.gait, cfg.ride, 3)
	h.rotation.y = PI * 0.5   # faces -X
	h.rider = h   # stand still
	var b := ExplorerBody.new(); root3.add_child(b)
	# Left side of a horse facing -X is +Z... the camera looks from that side.
	var left := Vector3(-cos(h.rotation.y), 0, sin(h.rotation.y))
	b.position = left * 0.75
	b.rotation.y = h.rotation.y + PI
	var cam := Camera3D.new(); cam.fov = 22; root3.add_child(cam); cam.current = true
	cam.position = left * 6.5 + Vector3(0, 1.6, 0); cam.look_at(Vector3(0, 1.2, 0))
	for i in 4:
		await process_frame
	for spec in [["Mount", [0.0, 0.35, 0.7, 1.0, 1.34]], ["Dismount", [0.3, 0.65, 0.95, 1.15, 1.44]]]:
		for t: float in spec[1]:
			b.play_once(spec[0], 0.0)
			b.anim.seek(t, true)
			for i in 3:
				await process_frame
			shots.append(root.get_viewport().get_texture().get_image())
	var w := shots[0].get_width() / 2
	var hh := shots[0].get_height() / 2
	var out := Image.create(w * 5, hh * 2, false, shots[0].get_format())
	for i in shots.size():
		var s := shots[i]; s.resize(w, hh)
		out.blit_rect(s, Rect2i(0, 0, w, hh), Vector2i((i % 5) * w, (i / 5) * hh))
	out.save_png(OS.get_cmdline_user_args()[0])
	quit()
