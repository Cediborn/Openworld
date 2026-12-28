extends SceneTree
## Pictures of places as a player meets them: the player is put there and the world
## is left to load whatever it loads (nothing is forced in). Needs a display.
## godot --path game -s res://tools/place_shot.gd -- <outdir> [--mobile] [--leave-out="part,part"] name[,name...]
## (or name:x;height;z;look x;height;z;hour for a spot of your own)
## --flags=oath_mark,... sets story flags first; --wait=seconds before each picture (9);
## --stand="kaizen;x;z;degrees;clip[;size]|kage;..." puts people of the cast there;
## "@name:..." counts the heights from the sea instead of the ground.
## --bearer=metres puts the Bearer that far along its round for each picture;
## --sharp draws at full size with smooth edges, whatever the settings say (pictures to show people).
const SHOTS := {
	# name: [eye x, height above ground, z, look x, look height, z, hour]
	"farm": [-372, 7.5, 150, -372, 1.0, 100, 9.5],
	"den": [-371, 2.0, 208, -384, 1.0, 216, 11.0],
	"church": [-268, 6.0, 192, -290, 7.0, 148, 11.0],
	"church_near": [-290, 2.0, 184, -290, 7.0, 160, 11.0],
	"valcourt": [-632, 9.0, -6, -632, 8.0, -90, 11.0],
	"valcourt_near": [-632, 2.2, -40, -632, 6.0, -80, 11.0],
	"valcourt_front": [-722, 5.0, -100, -632, 8.0, -112, 15.0],
	"valcourt_court": [-672, 2.2, -106, -632, 8.0, -116, 15.0],
	"valcourt_dusk": [-722, 5.0, -100, -632, 8.0, -112, 19.6],
	"swanmere": [-90, 8.0, -20, -90, 9.0, -80, 11.0],
	"barrow": [-334, 3.2, 234, -322, 2.6, 254, 9.5],
	"elara": [-352, 2.0, 146, -337, 1.8, 160, 11.0],
	"kesargarh": [500, 9.0, 206, 620, 8.0, 206, 11.0],
	"whitecrest": [-388, 9.0, -420, -388, 16.0, -520, 11.0],
	"kwaeso": [470, 7.0, 380, 470, 3.0, 450, 11.0],
	"hanakawa": [-452, 7.0, 372, -452, 4.0, 440, 11.0],
	"keep": [-130, 8.0, 60, -130, 9.0, 130, 11.0],
	"glow": [-150, 3.0, 330, -116, 5.0, 311, 20.5],
	"ring": [-742, 5.0, -304, -790, 2.5, -320, 9.0],
	"field": [-612, 4.0, 58, -640, 0.5, 70, 17.5],
	"hollow": [-690, 4.0, 240, -663, 1.0, 250, 17.5],
	"muster": [-640, 4.0, -318, -615, 1.0, -335, 17.0],
}


func _init() -> void:
	var out := ""
	var names := []
	var flags := PackedStringArray()
	var wait := 9000
	var sharp := false
	var stand := ""
	var bearer := NAN
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flags="):
			flags = a.substr(8).split(",")
		elif a.begins_with("--wait="):
			wait = int(float(a.substr(7)) * 1000.0)
		elif a.begins_with("--stand="):
			stand = a.substr(8)
		elif a.begins_with("--bearer="):
			bearer = float(a.substr(9))
		elif a == "--sharp":
			sharp = true
		elif a.begins_with("--"):
			pass
		elif out == "":
			out = a
		else:
			names = a.split(",")
	var t0 := Time.get_ticks_msec()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	# Nothing is drawn in 3D until the camera is there: software Vulkan compiles every
	# material it meets, and the start place alone costs it over 2 GB.
	root.disable_3d = true
	DirAccess.make_dir_recursive_absolute(out)
	while not w.booted:
		await process_frame
	print("booted in %.1f s; stopped before in: %s; left out: %s" % [(Time.get_ticks_msec() - t0) / 1000.0, w.guard.stopped_in, w.guard.left_out])
	w._new_game("shots")
	await create_timer(0.5).timeout
	if w.opening and is_instance_valid(w.opening):
		w.opening.queue_free()
	for n in w.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	if w.weather:
		w.weather.set_weather("clear", 1000.0)
	if sharp:
		root.scaling_3d_scale = 1.0
		root.msaa_3d = Viewport.MSAA_4X
	for f in flags:
		w.state.set_flag(f)
	w.player.process_mode = Node.PROCESS_MODE_DISABLED
	w.player.body.visible = false
	var people := []
	for e: String in stand.split("|", false):
		var q := e.split(";")
		var b := ExplorerBody.new()
		if not Cast.ALL.has(q[0]):
			push_error("nobody is called " + q[0])
			continue
		b.outfit = Cast.ALL[q[0]]
		w.add_child(b)
		b.position = Vector3(float(q[1]), 0, float(q[2]))
		b.rotation.y = deg_to_rad(float(q[3]))
		if q.size() > 5:
			b.scale = Vector3.ONE * float(q[5])
		people.append([b, q[4]])
	if "--court" in OS.get_cmdline_user_args():        # what stands in the Weighing Court in act 3
		for t: BlenderSite in w.expansion.sites:
			if t.name == "weighing_court":
				var c := WeighingCourt.make(w, t, w.player, w.audio, w.mobile)
				c.fill(true)
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	cam.fov = 62
	cam.far = 1200
	for name in names:
		# "any name:eye x;height;z;look x;height;z;hour" for a spot of your own.
		var s: Array = SHOTS.get(name, [])
		if ":" in name:
			s = Array(name.get_slice(":", 1).split_floats(";"))
			name = name.get_slice(":", 0)
		w.sky.time_of_day = s[6]
		Villager.hour = s[6]
		var sea: bool = name.begins_with("@")          # its heights are over the sea, not over the ground (in a pit, a storey)
		var at := Vector3(s[0], (0.0 if sea else w.data.height(s[0], s[2])) + s[1], s[2])
		w.player.global_position = at - Vector3(0, s[1], 0)
		cam.global_position = at
		cam.look_at(Vector3(s[3], (0.0 if sea else w.data.height(s[3], s[5])) + s[4], s[5]))
		cam.current = true
		# Let everything near stream in by itself, with nothing to draw meanwhile.
		root.disable_3d = true
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 90000 and get_nodes_in_group("streamed").any(func(n: Node) -> bool:
				return not n.is_streamed_in() and Vector2(n.stream_center().x - at.x, n.stream_center().z - at.z).length() < n.stream_radius()):
			await process_frame
		root.disable_3d = false
		if not is_nan(bearer) and w.expansion.bearer:
			w.expansion.bearer.put(bearer)
		t = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < wait:
			w.sky.time_of_day = s[6]
			for p: Array in people:
				p[0].position.y = w.data.height(p[0].position.x, p[0].position.z)
				p[0].play(p[1], 0.0)
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
		print("shot %s, %d MB, video %d MB" % [name, OS.get_static_memory_usage() / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	quit()
