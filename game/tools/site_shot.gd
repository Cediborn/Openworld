extends SceneTree
## Screenshots of the rebuilt shrines, ruins and caves in the real world (and a
## cave from inside), plus the hero's sword and a bandit camp, for QA evidence.
## Run (needs a display; lavapipe works): godot --path game -s res://tools/site_shot.gd -- <out_dir> [name ...]

var world: Node


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "/tmp"
	var only: Array = Array(args.slice(1)).filter(func(a: String) -> bool: return not a.begins_with("--"))
	# For speed on a software GPU, write user://skip_steps.json (and skip_version.txt) to leave out the towns.
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	world._new_game()
	world.sky.time_of_day = 10.5
	world.sky.day_minutes = 100000.0
	if world.weather:
		world.weather.set_weather("clear")
	var p: Player = world.player
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.far = 2000.0
	var names := []
	for n: AncientSite in world.features.find_children("*", "AncientSite", true, false):
		if not n.site in names and (only.is_empty() or n.site in only):
			names.append(n.site)
	for name in names:
		# Looked up each time: shrines are rebuilt after loading.
		var s: AncientSite = null
		for n: AncientSite in world.features.find_children("*", "AncientSite", true, false):
			if n.site == name:
				s = n
		if s == null:
			continue
		var at := s.global_position
		var fwd := s.global_basis.z
		p.global_position = at + fwd * 25.0 + Vector3(0, 3, 0)
		p.velocity = Vector3.ZERO
		s.load_now()
		var dist := 15.0 if s.site.begins_with("shrine") else 24.0
		var eye := at + (fwd * 0.8 + s.global_basis.x * 0.6).normalized() * dist + Vector3(0, dist * 0.45, 0)
		eye.y = maxf(eye.y, world.data.height(eye.x, eye.z) + 2.0)
		cam.global_position = eye
		cam.look_at(at + Vector3(0, 2.0, 0))
		cam.make_current()
		await _settle(40)
		root.get_viewport().get_texture().get_image().save_png("%s/site_%s.png" % [out, s.site])
		print("saved ", s.site)
		if s.site.begins_with("cave"):
			# From the mouth, looking in.
			cam.global_position = at + fwd * 6.0 + Vector3(0, 1.7, 0)
			cam.look_at(at - fwd * 6.0 + Vector3(0, 1.2, 0))
			await _settle(30)
			root.get_viewport().get_texture().get_image().save_png("%s/site_%s_inside.png" % [out, s.site])
			print("saved ", s.site, " inside")
	quit()


func _settle(n: int) -> void:
	for k in n:
		await process_frame
