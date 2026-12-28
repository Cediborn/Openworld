extends SceneTree
## Pictures of you climbing the Bearer (act 3), played as a player does it. Needs a display.
## godot --path game -s res://tools/ride_shot.gd -- <outdir> [--mobile] [--hour=16] [--at=metres along its round] name,name...
## names: chain, saddle, steps, porch, room, terrace, king, driver, kneel, own (the game's own camera on the terrace)

var w: Node
var p: Player
var b: Bearer
var cam: Camera3D


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


## A camera at a place on its back (its own coordinates), looking at another.
func look(from: Vector3, at: Vector3) -> void:
	cam.global_position = b.back.global_transform * from
	cam.look_at(b.back.global_transform * at)


func stand(on: Vector3, face := 0.0) -> void:
	p.respawn(b.back.global_transform * (on + Vector3(0, 0.25, 0)))
	p.body.rotation.y = b.back.global_rotation.y + deg_to_rad(face)


func _init() -> void:
	var out := ""
	var names := PackedStringArray()
	var hour := 16.0
	var along := 300.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hour="):
			hour = float(a.substr(7))
		elif a.begins_with("--at="):
			along = float(a.substr(5))
		elif a.begins_with("--"):
			pass
		elif out == "":
			out = a
		else:
			names = a.split(",")
	DirAccess.make_dir_recursive_absolute(out)
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	root.disable_3d = true
	while not w.booted:
		await process_frame
	w._new_game("shots")
	await create_timer(0.5).timeout
	if w.opening and is_instance_valid(w.opening):
		w.opening.queue_free()
	for n in w.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	w.weather.set_weather("clear", 1000.0)
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	w.expansion.encounters.set_process(false)
	w.expansion.director.set_process(false)
	p = w.player
	b = w.expansion.bearer
	b.put(along)
	p.respawn(b.global_position + Vector3(7, 1, 0))
	w.sky.time_of_day = hour
	Villager.hour = hour
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	cam.fov = 58
	cam.far = 1200
	await create_timer(9.0).timeout
	for name in names:
		w.sky.time_of_day = hour
		paused = false
		match name:
			"chain", "saddle":
				var end: Vector3 = b._grips[2].global_position
				if name == "saddle":
					var horse: Horse = w.stable.horses[0] if w.stable.horses is Array else w.stable.horses.values()[0]
					horse.global_position = Vector3(end.x, w.data.height(end.x, end.z), end.z)
				p.respawn(Vector3(end.x, w.data.height(end.x, end.z) + 0.2, end.z))
				await ticks(20)
				b._grips[2].use()
				p.move_input = Vector2(0, -1)
				await ticks(130)
				p.move_input = Vector2.ZERO
				look(Vector3(11.5, 3.6, -8.6), Vector3(2.6, 6.6, -1.6))
			"steps":
				stand(Vector3(b._steps, 9.0, 1.6), 180.0)
				await ticks(20)
				p.yaw = b.back.global_rotation.y
				p.move_input = Vector2(0, -1)
				await ticks(24)
				look(Vector3(7.6, 11.2, 4.2), Vector3(2.8, 10.9, -0.6))
			"porch":
				stand(Vector3(0.7, 11.55, -3.2), 200.0)
				await ticks(30)
				look(Vector3(-4.2, 13.6, -8.4), Vector3(0.3, 13.0, -2.0))
			"room":
				stand(Vector3(-0.4, 12.25, -0.5), 20.0)
				await ticks(30)
				look(Vector3(1.75, 13.9, -1.8), Vector3(-0.9, 13.0, 1.2))
			"terrace":
				stand(Vector3(0.75, 15.1, -1.25), 180.0)
				await ticks(30)
				look(Vector3(-1.15, 17.35, 1.75), Vector3(0.7, 15.7, -4.0))
			"king":
				stand(Vector3(0.0, 15.1, -1.2), 180.0)
				await ticks(20)
				b._sit("king")
				await ticks(60)
				look(Vector3(-0.35, 16.5, -3.3), Vector3(0.05, 16.0, -0.2))
			"driver", "kneel":
				if p.seat == null:
					stand(Vector3(0.0, 11.3, -4.1), 180.0)
					await ticks(20)
					b._sit("driver")
				await ticks(60 if name == "driver" else 420)
				if name == "driver":
					look(Vector3(3.4, 13.6, -8.2), Vector3(-0.3, 12.5, -4.2))
				else:
					look(Vector3(11.5, 2.6, -17.0), Vector3(0.3, 7.2, -1.5))
			"ear", "ear_right":
				var side := 1.0 if name == "ear" else -1.0
				look(Vector3(side * 9.5, 8.6, -9.0), Vector3(side * 2.6, 9.2, -4.0))
			"own":
				stand(Vector3(0.0, 15.1, -1.2), 180.0)
				p.yaw = b.back.global_rotation.y
				await ticks(60)
				cam.global_transform = p.camera.global_transform
		cam.current = true
		paused = true
		root.disable_3d = false
		for i in 7:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
		print("shot ", name)
		root.disable_3d = true
		p.move_input = Vector2.ZERO
	quit()
