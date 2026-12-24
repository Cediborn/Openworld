extends SceneTree
## Pictures of Act 1 as it is played: Elara on the road, conversations close up, the powers, and
## the story's scenes. Each name below is a little staging of its own. Needs a display.
## godot --path game -s res://tools/act_shot.gd -- <outdir> [--mobile] [--leave-out="part,part"] name[,name...]
var w: Node
var p: Player
var out := ""


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func wait(secs: float) -> void:
	await create_timer(secs).timeout


func go(x: float, z: float, hour: float, yaw := INF) -> void:
	w.sky.time_of_day = hour
	p.respawn(Vector3(x, w.data.height(x, z) + 0.1, z))
	if yaw != INF:
		p.yaw = yaw
		p.body.rotation.y = yaw + PI
	await wait(0.3)
	await w.streamer.load_around(p.global_position)
	await wait(1.0)


## Looks from the player towards a point.
func face(x: float, z: float) -> void:
	p.yaw = atan2(p.global_position.x - x, p.global_position.z - z)
	p.body.rotation.y = p.yaw + PI


func _init() -> void:
	var names := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			continue
		if out == "":
			out = a
		else:
			names = a.split(",")
	DirAccess.make_dir_recursive_absolute(out)
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	root.disable_3d = true
	while not w.booted:
		await process_frame
	w._new_game("shots", {"origin": "western_crowns", "class": "knight", "sex": "male", "name": "Rowan"})
	await wait(0.5)
	if w.opening and is_instance_valid(w.opening):
		w.opening.queue_free()
	w.weather.set_weather("clear", 1000.0)
	w.expansion.director.set_process(false)
	p = w.player
	p.max_health = 1e5
	p.health = 1e5
	w.state.set_flag("oath_mark")
	w.state.set_flag("act1_begun")
	w.quests.overtaken("last_quiet_day")
	root.disable_3d = false
	for n: String in names:
		print("scene ", n)
		await call("_" + n)
	quit()


# ---------- Elara ----------

func _road() -> void:
	await go(-520, 64, 9.4)
	Companion.instance.join(true)
	face(-450, 30)
	await wait(1.5)
	p.move_input = Vector2(0, -0.5)
	await wait(4.0)
	p.move_input = Vector2.ZERO
	p.yaw += 0.7
	await wait(0.4)
	await shot("road")


func _talk() -> void:
	await go(-345, 140, 9.6)
	Companion.instance.join(true)
	await wait(2.5)
	var v: Villager = w.story.by_id.elara
	face(v.global_position.x, v.global_position.z)
	await wait(0.3)
	w.story._start_dialogue(v)
	await wait(1.4)
	var tc: TalkCamera = w.story.talk_cam
	print("talk camera: current %s off %s k %.2f who %s at %s, her head %s, view %s, active %s" % [tc.current, tc._off, tc._k, tc.who, tc.global_position, TalkCamera._head(v), p.camera.global_position, root.get_viewport().get_camera_3d()])
	await shot("talk")
	while w.story.in_dialogue():
		if w.hud.has_choices():
			await shot("talk_choices")
			w.story._choose(1)
		else:
			w.story._advance()
		await wait(0.3)


func _ride() -> void:
	await go(-690, -60, 16.5)
	Companion.instance.join(true)
	var h: Horse
	for x in get_nodes_in_group("horses"):
		if x is Horse and x.rider == null:
			h = x
			break
	h.global_position = Vector3(p.global_position.x + 1.4, w.data.height(p.global_position.x + 1.4, p.global_position.z), p.global_position.z)
	p.mount(h)
	await wait(4.0)
	p.move_input = Vector2(0, -1)
	await wait(1.6)
	p.yaw += 1.0
	p.pitch = -0.1
	await wait(0.2)
	await shot("ride")
	p.move_input = Vector2.ZERO
	p.dismount()
	await wait(1.0)


func _mercy() -> void:
	await go(-430, 80, 17.4)
	Companion.instance.join(true)
	await wait(1.5)
	Companion.instance.mercy()
	await wait(0.75)
	await shot("mercy_a")
	await wait(1.2)
	await shot("mercy_b")
