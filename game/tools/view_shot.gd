extends SceneTree
## Screenshots of the world from given viewpoints at midday, for checking ground,
## grass and biome edges. Each view: name:x,up,z:lx,ly,lz (eye `up` metres
## above the ground at x, z, looking at lx, ly + ground, lz).
## Run (needs a display; lavapipe works):
##   godot --path game -s res://tools/view_shot.gd -- <out_dir> lava_edge:120,3,0:220,0,0

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	# For speed on a software GPU, write user://skip_steps.json (and skip_version.txt) to leave out the towns.
	var world: Node = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	world._new_game()
	world.sky.time_of_day = 11.5
	world.sky.day_minutes = 100000.0
	if world.weather:
		world.weather.set_weather("clear")
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.far = 1500.0
	for v in args.slice(1):
		var parts: PackedStringArray = v.split(":")
		var e := parts[1].split(",")
		var l := parts[2].split(",")
		var eye := Vector3(float(e[0]), 0, float(e[2]))
		eye.y = world.data.height(eye.x, eye.z) + float(e[1])
		var look := Vector3(float(l[0]), 0, float(l[2]))
		look.y = world.data.height(look.x, look.z) + float(l[1])
		world.player.global_position = eye + Vector3(0, -float(e[1]) + 0.3, 0)
		world.player.velocity = Vector3.ZERO
		cam.global_position = eye
		cam.look_at(look)
		cam.make_current()
		for k in 60:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, parts[0]])
		print("saved ", parts[0])
	quit()
