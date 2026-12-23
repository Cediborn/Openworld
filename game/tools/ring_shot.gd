extends SceneTree
## The Hart's Ring in the finished world, from the avenue to the end of the fight: the
## real script runs, the fight is only pushed from stage to stage. Needs a display.
## godot --path game -s res://tools/ring_shot.gd -- <outdir> [--mobile] stage[,stage...]
## stages: road, avenue, asleep, awake, charge, broken, fallen, pull, free, night
var w: Node
var cam: Camera3D
var out := ""


func _init() -> void:
	var stages := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			continue
		if out == "":
			out = a
		else:
			stages = a.split(",")
	DirAccess.make_dir_recursive_absolute(out)
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	# Nothing is drawn in 3D until the camera is there: software Vulkan compiles every
	# material it meets, and the start place alone costs it over 2 GB.
	root.disable_3d = true
	while not w.booted:
		await process_frame
	w._new_game("shots")
	await create_timer(0.5).timeout
	if w.opening and is_instance_valid(w.opening):
		w.opening.queue_free()
	if w.weather:
		w.weather.set_weather("clear", 1000.0)
	var ring: HartRing = HartRing.instance
	var p: Player = w.player
	var f := Vector3(cos(ring._way_in()), 0, sin(ring._way_in()))
	var mid := ring.middle
	_put(mid + f * 60.0)
	w.sky.time_of_day = 9.0
	while not ring.is_streamed_in() or ring.hart == null:
		await process_frame
	cam = Camera3D.new()
	root.add_child(cam)
	cam.fov = 60
	cam.far = 1200
	var side := f.cross(Vector3.UP)
	for n in w.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	cam.global_position = mid + f * 60.0 + Vector3(0, 3, 0)
	cam.look_at(mid)
	cam.current = true
	root.disable_3d = false
	for s: String in stages:
		w.sky.time_of_day = 23.0 if s == "night" else 9.0
		match s:
			"road":
				_put(mid + f * 98.0)
				await _shot(s, mid + f * 104.0 + side * 5.0, 2.6, mid, 3.0)
			"avenue":
				_put(mid + f * 60.0)
				await _shot(s, mid + f * 70.0, 2.2, mid, 3.0)
			"asleep":
				_put(mid + f * 16.0)
				p.in_conversation = true      # (it sleeps on while you talk)
				await _shot(s, mid + f * 24.0 + side * 9.0, 3.4, mid, 2.2)
				await _shot("asleep_near", mid + f * 7.5 + side * 5.0, 1.8, mid, 1.6)
				await _shot("top", mid + f * 20.0, 34.0, mid, 0.0)
				p.in_conversation = false
			"awake":
				ring.hart._go("stalk")
				ring.hart.engaged = true
				_put(mid + f * 11.0)
				await _shot(s, mid + f * 17.0 + side * 5.0, 2.2, mid, 3.4, 1.2)
			"charge", "broken":
				var i := 1
				var st: Vector3 = ring.stones[i].root.global_position
				var way := ((st - mid) * Vector3(1, 0, 1)).normalized()
				ring.hart.global_position = st - way * 9.0
				ring.hart.rotation.y = atan2(-way.x, -way.z)
				ring.hart.stage = 1
				ring.hart._begin("charge")
				_put(st + way * 4.0)
				ring.hart.mt = 1.4
				await _shot(s, st + way.cross(Vector3.UP) * 9.0 - way * 1.0, 2.4, st, 2.4, 0.45 if s == "charge" else 4.5)
			"fallen", "pull", "free":
				if ring.hart.mode != "fallen" and ring.hart.mode != "peace":
					ring.hart.global_position = mid
					ring.hart.restore(3, false)
					ring._ask_shard()
				for i in [0, 3]:
					if not ring.stones[i].broken:
						ring.break_stone(i, f)
				_put(ring.hart.shard_node().global_position + f * 2.0)
				if s == "fallen":
					await _shot(s, mid + f * 9.0 + side * 4.0, 2.0, mid + f * 2.0, 1.6, 2.0)
					var at := ring.hart.shard_node().global_position
					print("shard at ", at - p.global_position, " above ground ", at.y - w.data.height(at.x, at.z))
				elif s == "pull":
					ring.pull_shard()
					for t in [1.2, 1.4, 0.7, 1.5, 2.0, 2.5, 3.0, 3.0]:
						await create_timer(t).timeout
						await process_frame
						root.get_viewport().get_texture().get_image().save_png("%s/pull_%d.png" % [out, Time.get_ticks_msec() / 100 % 10000])
						print("pull: hart ", ring.hart.mode, " ", snappedf(ring.hart.mt, 0.1), " glow ", snappedf(ring._glow, 0.01))
				else:
					await create_timer(6.0).timeout
					await _shot(s, mid + f * 26.0 + side * 6.0, 2.4, mid, 3.4)
			"night":
				await _shot(s, mid + f * 26.0 + side * 6.0, 2.4, mid, 3.4)
	quit()


func _put(at: Vector3) -> void:
	at.y = w.data.height(at.x, at.z) + 0.1
	w.player.global_position = at
	w.player.velocity = Vector3.ZERO
	var to: Vector3 = HartRing.instance.middle - at
	w.player.body.rotation.y = 0.0
	w.player.rotation.y = atan2(to.x, to.z)


func _shot(name: String, eye: Vector3, up: float, look: Vector3, look_up: float, wait := 2.5) -> void:
	eye.y = w.data.height(eye.x, eye.z) + up
	cam.global_position = eye
	cam.look_at(Vector3(look.x, w.data.height(look.x, look.z) + look_up, look.z) + Vector3(0.01, 0, 0))
	cam.current = true
	var hour: float = w.sky.time_of_day
	var t := 0.0
	while t < wait:
		await process_frame
		t += w.get_process_delta_time()
		w.sky.time_of_day = hour
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)
