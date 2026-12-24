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
	print("shot %s, %d MB, video %d MB (pictures %d, shapes %d), %d draws, %d k triangles" % [name, OS.get_static_memory_usage() / 1048576, _info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, _info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, _info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576, _info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), _info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _info(what: RenderingServer.RenderingInfo) -> int:
	return RenderingServer.get_rendering_info(what)


func wait(secs: float) -> void:
	await create_timer(secs).timeout


func go(x: float, z: float, hour: float, yaw := INF) -> void:
	# Nothing is drawn on the way: software Vulkan compiles every material it meets, and
	# the place you start from alone costs it over 2 GB.
	root.disable_3d = true
	while w.story.in_dialogue():      # (whatever the last picture was in the middle of)
		w.story._finish({})
	w.sky.time_of_day = hour
	p.respawn(Vector3(x, w.data.height(x, z) + 0.1, z))
	if yaw != INF:
		p.yaw = yaw
		p.body.rotation.y = yaw + PI
	await wait(0.3)
	await w.streamer.load_around(p.global_position)
	root.disable_3d = false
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
	for d in w.features.cfg.discoveries:
		w.features.discovered[d.id] = true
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


# ---------- The story, from the shard to the crown ----------

const ROAD := ["last_quiet_day", "empty_pen", "under_the_hill", "empty_watch", "stone_hart", "the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt", "the_iron_crown", "who_wears_it"]

## Puts the main story at this step of this quest, with everything before it behind you.
func story_at(quest: String, step: String) -> void:
	var q: Quests = w.quests
	RegionStore.put("western_crowns", "ring.free", true)
	RegionStore.put("western_crowns", "ring.broken", [])
	RegionStore.put("western_crowns", "ring.stage", 3)
	p.max_health = 1e5
	p.health = 1e5
	w.state.set_flag("hart_free")
	w.state.set_flag("muster_roll")
	w.state.set_flag("companion_ready")
	for id: String in ROAD:
		if id == quest:
			break
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	if ROAD.find(quest) > ROAD.find("the_mark"):
		Skills.grant(w.state, "o_guard")
		w.state.oath_power = "oathguard"
	var i := 0
	for s: Dictionary in q.defs[quest].steps:
		if s.get("id", "") == step:
			break
		i += 1
	for id in q.active_ids():
		q._leave_step(id)
		q.q[id].state = "completed"
	q.q[quest] = {"state": "active", "step": i, "prog": {}, "rewarded": false, "rev": 1}
	q.tracked = quest
	q._enter_step(quest)
	if not Companion.with_you():
		Companion.instance.join(true)
	await wait(0.6)


## Taps through whatever is being said, taking a picture of the pages asked for (page: name).
func read(pages := {}, each := 0.9, most := 60) -> void:
	var n := 0
	var quiet := 0
	while quiet < 8 and n < most:
		if not w.story.in_dialogue():
			quiet += 1
			await wait(0.25)
			continue
		quiet = 0
		await wait(each)
		if pages.has(n):
			await shot(pages[n])
		n += 1
		if w.hud.has_choices():
			w.story._choose(0)
		else:
			w.story._advance()


func _forge() -> void:
	await story_at("the_mark", "bram")
	await go(-255.0, -5.0, 10.0)
	await wait(2.5)
	var v: Villager = w.story.by_id.get("scholar")
	print("scholar ", v, " ", v.global_position if v else "")
	face(v.global_position.x, v.global_position.z)
	p.pitch = -0.08
	await wait(1.0)
	await shot("forge")
	w.story._start_dialogue(w.story.by_id.smith)
	await read({4: "forge_who"})
	w.story._start_dialogue(v)
	await read({2: "forge_aldric"})


func _hart() -> void:
	await story_at("the_mark", "ring")
	await go(-745.0, -311.0, 9.2)
	await wait(4.0)
	face(-790, -320)
	await shot("hart_far")
	var a := ActOne.instance
	print("cast ", a.cast.keys(), " hart ", HartRing.instance.hart.mode, " at ", HartRing.instance.hart.global_position)
	p.respawn(Vector3(-769.0, w.data.height(-769, -316) + 0.1, -316))
	face(-790, -320)
	await wait(2.2)
	await shot("hart_0")
	while not w.story.in_dialogue():
		await wait(0.2)
	await wait(1.0)
	await shot("hart_1")
	await wait(2.4)
	w.story._advance()
	await wait(2.5)
	await shot("hart_2")
	w.story._advance()
	await wait(3.5)
	await shot("hart_3")
	await wait(4.5)
	await shot("hart_4")
	await read({1: "hart_5", 3: "hart_6"}, 1.6)
	print("turned ", w.state.has_flag("hart_turned"))


func _lesson() -> void:
	await story_at("the_mark", "lesson")
	await go(-788.0, -320.0, 9.2)
	await wait(2.0)
	face(-783, -314)
	await wait(1.0)
	await read({1: "lesson_talk"})
	p.pitch = -0.12
	var a := ActOne.instance
	var n := 0
	while w.quests.at_step("the_mark", ["lesson"]) and n < 6:
		while a._wave.is_empty() and w.quests.at_step("the_mark", ["lesson"]) and not w.story.in_dialogue():
			await process_frame
		if w.story.in_dialogue():
			break
		var f: Vector3 = a._wave[0].from
		face(f.x, f.z)
		while not p.oath.wanted and not a._wave.is_empty():
			await process_frame
		await shot("lesson_wave_%d" % n)
		p.oath_pressed = true
		while p.oath.guard_t <= 0.0 and not a._wave.is_empty():
			await process_frame
		await wait(0.12)
		await shot("lesson_dome_%d" % n)
		n += 1
		await wait(1.5)
	await read()
	print("learned ", w.state.has_flag("oathguard_learned"), " powers ", p.oath.known)


func _falcon() -> void:
	await story_at("the_falconer", "falcon")
	await go(-505.0, -592.0, 10.0)
	await wait(2.0)
	face(-516, -606)
	p.pitch = 0.12
	await wait(1.0)
	await shot("falcon_0")
	var a := ActOne.instance
	print("bird ", a.bird, " ", a.bird.global_position if a.bird else "", " cast ", a.cast.keys())
	p.respawn(Vector3(-512, w.data.height(-512, -599) + 0.1, -599))
	await wait(1.2)
	face(-548, -640)
	await wait(0.7)
	await shot("falcon_1")
	await wait(5.0)
	await go(-540.0, -630.0, 10.0)
	face(-548, -640)
	p.pitch = -0.1
	await wait(0.6)
	print("bird ", a.bird.global_position if a.bird else "", " flying ", a.bird.flying if a.bird else "")
	await shot("falcon_2")


func _mews() -> void:
	await story_at("the_falconer", "falcon")
	w.state.flags["mews_lead"] = 4
	await go(-612.0, -682.0, 9.6)
	await wait(3.0)
	face(-629, -703)
	p.pitch = -0.02
	await wait(0.5)
	await shot("mews_0")
	await go(-622.0, -694.5, 9.6)
	face(-630, -704)
	await wait(1.0)
	await shot("mews_1")
	var a := ActOne.instance
	print("cast ", a.cast.keys(), " bird ", a.bird)
	p.respawn(Vector3(-625.0, w.data.height(-625, -698) + 0.1, -698))
	face(-628, -701)
	await wait(1.4)
	await read({0: "mews_2", 3: "mews_3", 5: "mews_4"}, 1.5)
	print("found ", w.state.has_flag("mews_found"))


func _riders() -> void:
	await story_at("the_falconer", "riders")
	await go(-625.0, -696.0, 9.6)
	face(-617, -676)
	p.pitch = -0.1
	await wait(4.5)
	await shot("riders_0")
	var a := ActOne.instance
	print("riders ", a._riders.size(), " cast ", a.cast.keys(), " scene ", a.scene)
	p.blocking = false
	await wait(2.5)
	await shot("riders_1")
	for s in a._riders:
		if is_instance_valid(s):
			s.give_up()
			await wait(0.7)
	await wait(1.0)
	await shot("riders_2")
	await wait(2.5)
	var v: Villager = w.story.by_id.get("perrin")
	print("beaten ", w.state.has_flag("riders_beaten"), " perrin ", v)
	if v:
		p.respawn(v.global_position + Vector3(-1.2, 0.1, -1.6))
		face(v.global_position.x, v.global_position.z)
		await wait(1.5)
		w.story._start_dialogue(v)
		await read({0: "perrin_0", 4: "perrin_1"}, 1.4)
		await wait(1.0)
		await read({0: "perrin_2"}, 1.4)
		w.story._start_dialogue(v)
		await read({}, 0.8)
	print("step ", w.quests.current_step("the_falconer").get("id", "?"))


func _roll() -> void:
	await story_at("word_from_the_crown", "night")
	await go(-612.0, -330.0, 13.0)
	await wait(3.0)
	face(-622, -352)
	p.pitch = -0.04
	await wait(1.0)
	await shot("roll_day")
	var at: Vector3 = ActOne.instance.who("maelis").global_position
	p.respawn(at + Vector3(2.4, 0.1, 1.6))
	w.sky.time_of_day = 21.4
	face(-622, -352)
	await wait(2.6)
	await shot("roll_0")
	await read({1: "roll_1"}, 1.6)
	var r: RollCall = ActOne.instance.roll
	print("reading ", r.reading, " figures ", r.figures.size())
	await wait(9.0)
	await shot("roll_2")
	r.read = 24
	for i in 24:
		r.figures[i].called = true
		r.figures[i].to = 1.0
		r._let_go(i)
	await wait(6.0)
	face(-622, -352)
	await wait(0.4)
	await shot("roll_3")
	r.read = 37
	for i in 37:
		r.figures[i].called = true
		r.figures[i].to = 1.0
		r._let_go(i)
	var n := 0
	while not w.story.in_dialogue() and n < 60:
		await wait(0.3)
		n += 1
	await read({0: "roll_4", 2: "roll_5"}, 1.8)
	await wait(2.4)
	await shot("roll_6")
	await wait(4.0)
	print("called ", w.state.has_flag("roll_called"))


func _book() -> void:
	await story_at("house_of_valcourt", "ways")
	await go(-580.0, -86.0, 21.0)
	await wait(4.0)
	var a := ActOne.instance
	var nell: Villager = a.who("vc_maid")
	print("nell ", nell.global_position, " borrowed ", a.cast.has("vc_maid"), " watch ", a.ways.watch.size(), " book ", a.ways._book)
	w.sky.time_of_day = 22.4
	face(nell.global_position.x, nell.global_position.z)
	p.pitch = -0.05
	await wait(1.4)
	await shot("book_0")
	w.story._start_dialogue(nell)
	await read({0: "book_1"}, 1.5)
	print("watch ", a.ways.watch.size(), " night ", a.ways.watch.map(func(x: Variant) -> bool: return x.night))
	p.respawn(a.ways.hall(20.0, 0.1, -44.0))
	p.yaw = a.ways.hall_yaw(0, 1) + PI
	await wait(1.5)
	await shot("book_2")
	var m: Node3D = a.ways.watch[1]
	print("watchman ", a.ways.in_house(m.global_position))
	p.respawn(a.ways.hall(-7.0, Palace.PH1 + 0.1, -6.5))
	p.yaw = a.ways.hall_yaw(0.3, 1) + PI
	await wait(1.0)
	await shot("book_3")
	p.respawn(a.ways.hall(26.6, Palace.PH1 + 0.1, 1.8))
	p.yaw = a.ways.hall_yaw(1, -0.7) + PI
	p.pitch = -0.25
	await wait(0.8)
	await shot("book_4")
	print("in ", a.ways.indoors(p.global_position), " elara waits ", a.ways._elara_waits, " scene ", a.scene)
	if a.scene == "":
		a.play("book", a.ways._take_book)
		await read({0: "book_5"}, 1.2)
	print("have it ", w.state.has_flag("valcourt_book"))
	var n := 0
	while a.scene != "caught" and n < 80:
		await wait(0.25)
		n += 1
		if n == 12:
			var k: Node3D = a.ways.watch[2]
			p.respawn(k.global_position + Vector3(sin(k.rotation.y), 0.05, cos(k.rotation.y)) * 3.2)
	await wait(0.6)
	await shot("book_6")
	await read({}, 0.6)
	await wait(2.0)
	await shot("book_7")
	print("out at ", p.global_position)


## The servants' door from outside, and what the camera sees of Nell.
func _door() -> void:
	await story_at("house_of_valcourt", "ways")
	await go(-580.0, -86.0, 12.0)
	await wait(4.0)
	var a := ActOne.instance
	var nell: Villager = a.who("vc_maid")
	var at := nell.global_position
	var out_ := Vector3(sin(nell.rotation.y), 0, cos(nell.rotation.y))
	var side := out_.cross(Vector3.UP)
	print("nell at ", a.ways.in_house(at), " looks ", out_)
	a.cam.shot(at + out_ * 5.0 + side * 1.5 + Vector3.UP * 1.8, at + Vector3.UP * 1.1, 0.0, 50.0)
	await wait(0.4)
	await shot("door_out")
	a.cam.shot(at + side * 4.0 + out_ * 1.0 + Vector3.UP * 1.8, at + Vector3.UP * 1.1, 0.0, 50.0)
	await wait(0.4)
	await shot("door_side")
	a.cam.drop()
	for k in 3:
		var from := at + out_.rotated(Vector3.UP, [0.0, 0.7, -0.7][k]) * 1.8
		p.respawn(from + Vector3.UP * 0.1)
		face(at.x, at.z)
		await wait(0.6)
		w.story._start_dialogue(nell)
		await wait(1.0)
		var tc: TalkCamera = w.story.talk_cam
		print("camera ", a.ways.in_house(tc.global_position), " off ", tc._off, " player ", a.ways.in_house(p.global_position))
		await shot("door_talk_%d" % k)
		await read({}, 0.25)


func _pay() -> void:
	await story_at("house_of_valcourt", "ways")
	await go(-704.0, 3.0, 10.0)
	face(-660, -3)
	p.pitch = -0.06
	await wait(5.0)
	var a := ActOne.instance
	print("wagon ", a.ways.wagon.global_position if a.ways.wagon else "none", " escort ", a.ways.escort.size())
	await shot("pay_0")
	var n := 0
	while not a.ways._halted and n < 260:
		if a.ways.wagon and n % 20 == 0:
			face(a.ways.wagon.global_position.x, a.ways.wagon.global_position.z)
			print("  wagon ", a.ways.wagon.global_position, " run ", a.ways._run)
		await wait(0.3)
		n += 1
	face(a.ways.wagon.global_position.x, a.ways.wagon.global_position.z)
	await wait(0.8)
	await shot("pay_1")
	p.respawn(a.ways.wagon.global_position + Vector3(-5.5, 0.2, 4.0))
	face(a.ways.wagon.global_position.x, a.ways.wagon.global_position.z)
	await wait(2.4)
	await shot("pay_2")
	for s in a.ways.escort:
		s.give_up()
	await wait(1.0)
	p.respawn(a.ways.wagon.global_position + Vector3(1.6, 0.2, 2.2))
	face(a.ways.wagon.global_position.x + 2.0, a.ways.wagon.global_position.z)
	await wait(1.0)
	await shot("pay_3")
	print("chest ", a.ways._chest)
	if a.ways._chest:
		a.ways._chest.use()
		await read({0: "pay_4", 1: "pay_5"}, 1.2)
	print("pay ", w.state.flags.get("tax_pay"))


func _captain() -> void:
	await story_at("house_of_valcourt", "ways")
	await go(-707.0, -203.0, 11.0)
	face(-716, -209)
	p.pitch = -0.06
	await wait(5.0)
	await shot("marr_0")
	var a := ActOne.instance
	print("cast ", a.cast.keys())
	var v: Villager = a.who("marr")
	p.respawn(v.global_position + Vector3(1.4, 0.1, 1.6))
	face(v.global_position.x, v.global_position.z)
	await wait(1.4)
	w.story._start_dialogue(v)
	await read({0: "marr_1", 1: "marr_2", 4: "marr_3"}, 1.1)
	print("turned ", w.state.has_flag("marr_turned"))


# ---------- The iron crown ----------

func hall(x: float, y: float, z: float) -> Vector3:
	return ActOne.instance.ways.hall(x, y, z)


## In front of the steps at dusk. ready: the things done before ("valcourt_book", "tax_pay", "marr_turned").
func _dusk(ready: Array) -> void:
	for f in ["valcourt_book", "tax_pay", "marr_turned", "court_entered", "odran_beaten", "law_taken", "crown", "crown_settled"]:
		w.state.flags.erase(f)
	for f: String in ready:
		w.state.flags[f] = true if f != "tax_pay" else "guard"
	await story_at("the_iron_crown", "gate")
	var at := hall(0.0, 0.0, 58.0)
	await go(at.x, at.z, 16.9)
	p.yaw = ActOne.instance.ways.hall_yaw(0, -1) + PI
	p.body.rotation.y = p.yaw + PI
	p.pitch = -0.03
	await wait(5.0)


func _court() -> void:
	await _dusk(["valcourt_book", "marr_turned"])
	await shot("court_gate")
	var a := ActOne.instance
	print("cast ", a.cast.keys(), " guards ", a.crown.guards())
	p.respawn(hall(0.0, -0.5, 30.0))
	await wait(1.4)
	await shot("court_0")
	p.respawn(hall(0.0, -0.5, 22.6))
	await wait(1.6)
	await shot("court_1")
	await wait(1.0)
	await read({0: "court_2", 1: "court_3", 2: "court_4", 4: "court_5", 14: "court_6", 15: "court_7", 17: "court_8"}, 1.3)
	print("entered ", w.state.has_flag("court_entered"), " stage ", a.crown.stage, " men ", a.crown.men.size())


## The guard, and his decree.
func _guards() -> void:
	await _dusk(["valcourt_book"])
	w.state.set_flag("court_entered")
	var a := ActOne.instance
	p.respawn(hall(0.0, -0.5, 27.0))
	p.yaw = a.ways.hall_yaw(0, -1) + PI
	await wait(2.0)
	print("scene ", a.scene, " men ", a.crown.men.size())
	await wait(3.0)
	await shot("guard_0")
	while a.crown._decree_t > 0.4 and a.crown.stage == "guard":
		await process_frame
	await wait(0.95)
	p.yaw = a.ways.hall_yaw(0, -1) + PI
	await shot("guard_1")
	await wait(5.0)
	await shot("guard_2")
	for s in a.crown.men:
		if is_instance_valid(s):
			s.decreed = 0.0
			s.give_up()
			await wait(0.3)
	await wait(1.0)
	p.yaw = a.ways.hall_yaw(0.3, -1) + PI
	await shot("guard_3")
	print("stage ", a.crown.stage)


## Straight on from _guards: the man himself.
func _marshal() -> void:
	var a := ActOne.instance
	var n := 0
	while not w.story.in_dialogue() and n < 40:
		await wait(0.25)
		n += 1
	await read({0: "marshal_0"}, 1.4)
	await wait(1.6)
	var o: Odran = a.crown.odran
	print("odran ", o, " at ", a.ways.in_house(o.global_position), " stage ", a.crown.stage)
	p.respawn(hall(0.0, -0.5, 20.5))
	face(o.global_position.x, o.global_position.z)
	await wait(0.6)
	await shot("marshal_1")
	o._order_t = 0.0
	while o.state != "order":
		await process_frame
	await wait(0.75)
	await shot("marshal_2")
	while p.bound_t <= 0.0 and o.state == "order":
		await process_frame
	await wait(0.3)
	await shot("marshal_3")
	print("held ", p.bound_t, " ", o._held)
	p.oath_pressed = true
	await wait(0.4)
	await shot("marshal_4")
	print("dark ", o.dark_t, " state ", o.state)
	await wait(1.2)
	face(o.global_position.x, o.global_position.z)
	await wait(0.3)
	await shot("marshal_5")
	await wait(9.0)
	face(o.global_position.x, o.global_position.z)
	while o.strike == "":
		await process_frame
	await wait(0.35)
	await shot("marshal_6")
	o.take_hit(1e5, p.global_position)
	o.dark_t = 5.0
	o.take_hit(1e5, p.global_position)
	print("low ", o.health, " ", o.low, " state ", o.state)


## Straight on: the crown.
func _tyranny() -> void:
	var a := ActOne.instance
	var n := 0
	while not w.story.in_dialogue() and n < 60:
		await wait(0.25)
		n += 1
	await wait(0.8)
	await shot("tyranny_0")
	await read({}, 0.6)
	await wait(2.0)
	await shot("tyranny_1")
	await wait(2.4)
	print("ghosts ", a.crown.ghosts.size(), " stage ", a.crown.stage)
	face(hall(0, 0, 12).x, hall(0, 0, 12).z)
	await shot("tyranny_2")
	await wait(3.5)
	await shot("tyranny_3")
	a.crown._name_t = 0.0
	await wait(0.7)
	await shot("tyranny_4")
	for g in a.crown.ghosts:
		if is_instance_valid(g):
			g.let_go()
	while a.crown.stage != "last":
		await process_frame
	await wait(2.0)
	var o: Odran = a.crown.odran
	face(o.global_position.x, o.global_position.z)
	await wait(0.4)
	await shot("last_0")
	o.dark_t = 5.0
	o.take_hit(1e5, p.global_position)


## Straight on: Kneel.
func _kneel() -> void:
	var a := ActOne.instance
	var n := 0
	while not w.story.in_dialogue() and n < 60:
		await wait(0.25)
		n += 1
	await wait(1.2)
	await shot("kneel_0")
	w.story._advance()
	await wait(1.2)
	await shot("kneel_1")
	n = 0
	while not w.story.in_dialogue() and n < 60:
		await wait(0.25)
		n += 1
	await read({0: "kneel_2", 1: "kneel_3", 3: "kneel_4", 4: "kneel_5", 6: "kneel_6"}, 1.5)
	await wait(1.5)
	await shot("kneel_7")
	print("beaten ", w.state.has_flag("odran_beaten"), " step ", w.quests.current_step("the_iron_crown").get("id"), " cast ", a.cast.keys())


## From the steps on: the stone, and who wears the crown (how: "asked", "plain", "broken", "odran", "council").
func _after(how: String) -> void:
	await _dusk(["valcourt_book", "marr_turned"])
	w.state.set_flag("court_entered")
	w.state.set_flag("odran_beaten")
	w.state.flags["maelis_promise"] = "given" if how != "plain" else "refused"
	await story_at("the_iron_crown", "stone")
	await wait(1.0)
	var a := ActOne.instance
	p.respawn(hall(0.6, -0.5, 16.6))
	p.yaw = a.ways.hall_yaw(0.2, -1) + PI
	p.pitch = -0.2
	await wait(2.5)
	await shot(how + "_stone")
	print("cast ", a.cast.keys(), " crown ", a.crown._crown)
	a.crown._stone_ask.use()
	await read({0: how + "_law"}, 1.2)
	await wait(1.5)
	await story_at("who_wears_it", "hear")
	await wait(1.0)
	await shot(how + "_hear")
	a.crown._crown_ask.use()
	await wait(1.4)
	await shot(how + "_choose")
	w.story._advance()
	var i: int = {"asked": 0, "broken": 1, "plain": 1, "odran": 2, "council": 3}[how]
	await wait(0.5)
	w.story._choose(i)
	await wait(2.2)
	await read({0: how + "_said_0", 1: how + "_said_1", 3: how + "_said_3"}, 1.5)
	await wait(2.6)
	await shot(how + "_settled")
	print("crown ", w.state.flags.get("crown"), " ", w.state.flags.get("crown_how"), " step ", w.quests.current_step("who_wears_it").get("id", "?"))
	p.respawn(hall(-6.0, -0.5, 33.0))
	p.yaw = a.ways.hall_yaw(0.3, -1) + PI
	p.pitch = 0.05
	await wait(1.6)
	await shot(how + "_front")
	var nell: Villager = a.who("vc_maid")
	print("nell ", a.ways.in_house(nell.global_position) if nell else "none")
	p.respawn(nell.global_position + Vector3(1.2, 0.1, 1.2))
	face(nell.global_position.x, nell.global_position.z)
	await wait(1.6)
	w.story._start_dialogue(nell)
	await read({0: how + "_nell_0", 4: how + "_nell_4"}, 0.9)
	await wait(3.0)
	await shot(how + "_end")
	print("done ", w.quests.q.who_wears_it.state)
	p.respawn(hall(24.0, 0.1, 0.6))
	p.yaw = a.ways.hall_yaw(1, 0) + PI
	p.pitch = -0.05
	w.sky.time_of_day = 11.0
	await wait(4.0)
	await shot(how + "_throne")
	print("cast ", a.cast.keys(), " bird ", a.ways.in_house(a.bird.global_position) if a.bird and is_instance_valid(a.bird) else "none")


func _asked() -> void:
	await _after("asked")


func _broken() -> void:
	await _after("broken")


func _odran() -> void:
	await _after("odran")


func _council() -> void:
	await _after("council")


## Why a ring of light can't be seen on the paving.
func _ringtest() -> void:
	await _dusk(["valcourt_book"])
	var a := ActOne.instance
	for z: float in [20.5, 24.0, 17.0]:
		p.respawn(hall(0.0, -0.5, z))
		p.yaw = a.ways.hall_yaw(0, -1) + PI
		p.pitch = -0.5
		await wait(1.0)
		var u := p.oath._under(p.global_position)
		var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.5, p.global_position + Vector3.DOWN * 3.0)
		q.exclude = [p.get_rid()]
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		print("z ", z, " player ", p.global_position, " under ", u, " ground ", w.data.height(u.x, u.z), " hit ", hit.get("position"), " ", hit.get("collider"))
		var c := OathPowers.circle(a, u, 2.2, "order_seal", Odran.IRON, w.data, 7)
		(c.material_override as ShaderMaterial).set_shader_parameter("grow", 1.0)
		(c.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0)
		await wait(0.5)
		await shot("ring_%d" % int(z))


## Another save loaded while somebody is talking: before, the map meanwhile, and after.
func _left_off() -> void:
	var here: String = w.current_slot
	w._new_game("shots two", {"origin": "western_crowns", "class": "hunter", "sex": "female", "name": "Wren"})
	await wait(0.5)
	if w.opening and is_instance_valid(w.opening):
		w.opening.queue_free()
	for d in w.features.cfg.discoveries:
		w.features.discovered[d.id] = true
	var v: Villager = w.story.by_id["elder"]
	await go(v.global_position.x + 1.6, v.global_position.z, 10.0)
	face(v.global_position.x, v.global_position.z)
	w.story._start_dialogue(v)
	await wait(1.2)
	await shot("left_off_1_talking")
	w.journal.open_journal("map")
	await wait(0.4)
	for pt in w.features.map_points():
		if pt[0] == "Lantern Bay Pier":
			w.journal.map_sel = pt
	w.journal._show_place()
	await wait(0.3)
	await shot("left_off_2_map")
	w.journal.close_journal()
	w._pause()
	await wait(0.3)
	w._load_slot(here)
	await wait(1.5)
	await shot("left_off_3_loaded")
