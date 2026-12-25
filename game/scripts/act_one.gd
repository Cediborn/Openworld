class_name ActOne
extends ActStage
## The second half of Act 1, "The Law": the people in it, where they are at each step of its six
## quests (tools/content/act1_law.py), and the scenes between the steps. Lines, places and
## numbers: data/act_one.json. Design: design/narrative/act-1-the-law.md.
##
## The long scenes have scripts of their own: RollCall (the night the forty are let go),
## ValcourtWays (the book, the pay, the captain) and IronCrown (Lord Odran, and who wears it).

static var instance: ActOne

const GOLD := Color(1.0, 0.72, 0.3)

var bird: Falcon
var mews: OldMews
var roll: RollCall
var ways: ValcourtWays
var crown: IronCrown
var _riders: Array[Soldier] = []
var _wave: Array = []         # waves of light on their way: [node, direction, how far it has run]


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node) -> void:
	begin(w, "res://data/act_one.json")
	mews = OldMews.new()
	add_child(mews)
	mews.setup(w, cfg.mews)
	roll = RollCall.new()
	add_child(roll)
	roll.setup(self)
	ways = ValcourtWays.new()
	add_child(ways)
	ways.setup(self)
	crown = IronCrown.new()
	add_child(crown)
	crown.setup(self)


## What stands over the scene that is being played: [title, how much is left 0..1], or [].
func bar() -> Array:
	return roll.bar() if roll.reading else crown.bar()


# ---------- Who is where ----------


func _spot_named(name: String) -> Dictionary:
	match name:
		"mews":
			var at := mews.spot(1.5, 4.7)
			return {"at": at, "yaw": yaw_to(at, mews.spot(16.0, 20.0)), "anim": "Falcon_Fist"}
		"perrin":
			var at := mews.spot(8.6, 11.4)
			var free := state.has_flag("perrin_free")
			return {"at": at, "yaw": yaw_to(at, mews.spot(1.5, 4.7)), "anim": "Idle" if free else ("Sword_Idle" if at_step("the_falconer", ["falcon", "riders"]) else "Yield")}
		"muster", "camp":
			return roll.maelis_post(name)
		"road_post":
			var at := ways.post_spot(1.0, -1.9)
			return {"at": at, "yaw": yaw_to(at, ways.post_spot(4.0, 3.0)), "anim": "Arms_Folded"}
	return crown.post(name)


func _dress(id: String, b: ExplorerBody) -> void:
	if id == "perrin" and b.sword_hand and b.sword_hand.visible == state.has_flag("perrin_free"):
		b.set_sword_drawn(not state.has_flag("perrin_free"))
		if state.has_flag("perrin_free"):
			b.sword_hip.visible = false


func _carries(p: Person) -> String:
	return "Falcon_Fist" if p.id == "maelis" and bird and is_instance_valid(bird) and bird.on_fist() else super(p)


func _clear_set() -> void:
	for s in _riders:
		if is_instance_valid(s):
			s.queue_free()
	_riders.clear()
	_clear_waves()
	crown.clear()


func _forget() -> void:
	ways.clear()
	_drop_bird()


## What they say when no quest has the word.
func _small_talk(id: String) -> Dictionary:
	if id == "maelis":
		var c: Dictionary = roll.small_talk()
		if c.is_empty():
			c = crown.small_talk()
		if not c.is_empty():
			return c
	if id == "marr":
		return ways.marr_talk()
	return {}


# ---------- Every frame ----------

func _run(delta: float) -> void:
	_run_waves(delta)


func _beat() -> void:
	# She has packed.
	if quests.is_active("the_mark") and not state.has_flag("companion_ready"):
		state.set_flag("companion_ready")
		if Companion.instance:
			Companion.instance.join()
	_elara_comes()
	_hart_waits()
	_fly_bird()
	_cues()


## She is in all of this, even if you have sent her home: she turns up where something is about
## to happen.
func _elara_comes() -> void:
	if Companion.instance == null or Companion.with_you() or not state.has_flag("companion_ready") or player.dead or scene != "" or story.in_dialogue():
		return
	for e: Array in cfg.with_elara:
		if at_step(e[0], e[1]) and near(_named_place(e[2]), 48.0):
			Companion.instance.join(true)
			var pool: Array = lines("elara_comes")
			get_tree().create_timer(2.0, false).timeout.connect(func() -> void:
				if scene == "" and not story.in_dialogue():
					call_out(pool[rng.randi() % pool.size()]))
			return


func _named_place(what: String) -> Vector3:
	match what:
		"ring":
			return HartRing.instance.middle if HartRing.instance else Vector3.INF
		"mews":
			return mews.middle
		"muster":
			return roll.muster().middle
		"valcourt":
			return ways.hall(0.0, 0.0, 26.0) if ways.palace() else Vector3.INF
		"library":
			return Vector3(cfg.library[0], player.global_position.y, cfg.library[1])
	return Vector3.INF


## Which scene your being here begins.
func _cues() -> void:
	if not ready_for_scene():
		return
	if at_step("the_mark", ["ring"]) and cast.has("scholar") and near(who("scholar").global_position, 9.0) and HartRing.instance.hart and HartRing.instance.hart.resting():
		play("hart", _the_hart)
	elif at_step("the_mark", ["lesson"]) and near(HartRing.instance.middle, 3.6):
		play("lesson", _the_lesson)
	elif at_step("the_falconer", ["falcon"]) and cast.has("maelis") and near(who("maelis").global_position, 7.5):
		play("mews", _the_mews)
	elif at_step("the_falconer", ["riders"]) and near(mews.middle, 38.0):
		play("riders", _the_riders)


func _on_event(what: String) -> void:
	match what:
		"aldric_leaves":
			send_off("scholar", Vector3(1.0, 0, 0.2))
		"gauntlet":
			_the_gauntlet()
		"perrin_goes":
			send_off("perrin", mews.spot(24.0, 30.0) - mews.spot(8.6, 11.4))
		"promise":
			weigh("promise", 1 if state.flags.get("maelis_promise", "") == "given" else 0)
		"act_ends":
			_the_end()


## The Law is told. (The next act is not in the game yet, and it says so.)
func _the_end() -> void:
	await get_tree().create_timer(1.2, false).timeout
	hud.show_banner("The end of Act One", "She went east.")
	await get_tree().create_timer(6.0, false).timeout
	hud.toast("The story goes on in a later version. Until then the west is yours to wander.", "quest")


# ---------- The Mark: Aldric ----------

## While he wants to see it, the Hart lies at the far side of its ring and waits.
func _hart_waits() -> void:
	var ring := HartRing.instance
	if ring == null or ring.hart == null:
		return
	if at_step("the_mark", ["ring", "lesson", "after"]):
		if ring.hart.mode == "peace":
			var way := Vector3(cos(ring._way_in()), 0, sin(ring._way_in()))
			var bed: Vector3 = ring.middle - way * 9.5 + Vector3(way.z, 0, -way.x) * 1.5
			var out := way if at_step("the_mark", ["ring"]) else -way
			ring.hart.lie_at(ground(bed.x, bed.z), atan2(-out.x, -out.z), not near(ring.middle, 45.0))
	elif ring.hart.mode == "rest":
		ring.hart.let_go()


## The Hart looks at him, and turns its back.
func _the_hart(t: int) -> void:
	var ring := HartRing.instance
	var hart := ring.hart
	var man := who("scholar")
	var at := hart.global_position
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var way := (man.global_position - at) * Vector3(1, 0, 1)
	var side := way.normalized().cross(Vector3.UP)
	if side.dot(player.global_position - at) < 0.0:
		side = -side
	stage("elara", ground(player.global_position.x + side.x * 1.6, player.global_position.z + side.z * 1.6), yaw_to(player.global_position, at))
	# From far behind him with a long lens: his back, and the Hart as big as it is.
	var eye := man.global_position + way.normalized() * 8.5 + side * 3.0
	eye.y = data.height(eye.x, eye.z) + 1.9
	cam.shot(eye, at + Vector3.UP * 1.2 + side * 1.5, 1.8, 21.0)
	hart.eyes = player
	if not await wait(t, 1.0):
		return
	sound("hart_hum", at + Vector3.UP * 3.0, -2.0)
	var said: Array = lines("hart_turns")
	get_tree().create_timer(2.6, false).timeout.connect(func() -> void:
		if on(t) and is_instance_valid(hart):
			hart.eyes = man)
	if not await talk(t, [said[0]], {"no_camera": true}):
		return
	hart.turn_its_back(man.global_position)
	if not await talk(t, [said[1]], {"no_camera": true}):
		return
	player.in_conversation = true
	if not await until(t, hart.resting, 14.0):
		return
	if not await talk(t, said.slice(2)):
		return
	cam.done()
	player.in_conversation = false
	state.set_flag("hart_turned")


## Three words said in time. The old stones throw a light at you, and you say what you will not let happen.
func _the_lesson(t: int) -> void:
	var L: Dictionary = cfg.lesson
	var ring := HartRing.instance
	var middle := ring.middle
	stage("elara", ground(middle.x - 1.2, middle.z + 0.9), yaw_to(middle, who("scholar").global_position))
	if not state.has_flag("oath_lesson_begun"):
		if not await talk(t, lines("lesson_start")):
			return
		state.set_flag("oath_lesson_begun")
	Skills.grant(state, "o_guard")
	state.oath_power = "oathguard"
	state.changed.emit()
	hud.show_banner("Oathguard", "Tap the mark when the light reaches you" if story.touch else "Press O when the light reaches you")
	player.oath.brief = float(L.hold)
	var good := 0
	var missed := 0
	var rounds: Array = L.rounds
	while good < rounds.size():
		if not await wait(t, float(L.gap)):
			return
		if not near(middle, 11.0):
			if not near(middle, 45.0):      # you have walked off
				cut()
				return
			continue
		var held := await _one_light(t, int(rounds[good]))
		if not on(t):
			return
		if held == "yes":
			good += 1
			if good < rounds.size():
				if not await wait(t, 0.8):
					return
				call_out((lines("lesson_one") if good == 1 else lines("lesson_two"))[0])
				if not await wait(t, 3.2):
					return
		else:
			missed += 1
			var pool: Array = lines("lesson_early" if held == "early" else "lesson_late")
			call_out(pool[(missed - 1) % pool.size()])
			if not await wait(t, 2.6):
				return
	player.oath.brief = 0.0
	player.oath.wanted = false
	if not await wait(t, 1.2):
		return
	if not await talk(t, lines("lesson_done")):
		return
	state.set_flag("oathguard_learned")


## One stone wakes and throws its light, `n` waves of it. Answers "yes", "early" or "late".
func _one_light(t: int, n: int) -> String:
	var L: Dictionary = cfg.lesson
	var ring := HartRing.instance
	var who_can := ring.stones.filter(func(s: Dictionary) -> bool: return not s.broken and is_instance_valid(s.root))
	if who_can.is_empty():
		return "yes"
	var stone: Node3D = who_can[rng.randi() % who_can.size()].root
	var from := stone.global_position
	var lamp := OmniLight3D.new()
	lamp.light_color = GOLD
	lamp.omni_range = 11.0
	lamp.light_energy = 0.0
	add_child(lamp)
	lamp.global_position = from.lerp(ring.middle, 0.09) + Vector3.UP * 2.2
	sound("hart_hum", from + Vector3.UP * 2.0, 0.0, 90.0, 1.5)
	if player.fx:
		player.fx.ring(from + Vector3.UP * 2.2, 2.6, Color(GOLD, 0.9))
	var up := create_tween()
	up.tween_property(lamp, "light_energy", 5.0, 0.9)
	if not await wait(t, 1.0):
		lamp.queue_free()
		return "cut"
	var tries := [0]
	var count := func(_id: String) -> void: tries[0] += 1
	player.oath.used.connect(count)
	player.oath.cd["oathguard"] = 0.0
	var way := ((player.global_position - from) * Vector3(1, 0, 1)).normalized()
	var hits := [0]
	var stopped := [0]
	for i in n:
		_wave.append({"node": _light_wall(), "from": from, "way": way, "run": 1.2, "t": t, "met": false, "answer": func(ok: bool) -> void:
			if ok:
				stopped[0] += 1
			else:
				hits[0] += 1})
		sound("oath_turn", from + Vector3.UP, -2.0, 90.0, 0.7)
		if i < n - 1 and not await wait(t, 0.55):
			break
	var down := create_tween()
	down.tween_property(lamp, "light_energy", 0.0, 1.2)
	down.tween_callback(lamp.queue_free)
	await until(t, func() -> bool: return hits[0] + stopped[0] >= n, 9.0)
	player.oath.used.disconnect(count)
	player.oath.wanted = false
	player.oath.cd["oathguard"] = float(L.again)
	if not on(t):
		return "cut"
	return "yes" if hits[0] == 0 else ("early" if tries[0] > 0 else "late")


func _light_wall() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	for i in n + 1:
		var a := lerpf(-0.62, 0.62, float(i) / n)
		for y in 2:
			st.set_uv(Vector2(float(i) / n, y))
			st.add_vertex(Vector3(sin(a), y, cos(a)))
	for i in n:
		for k in [i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 2, i * 2 + 1, i * 2 + 3]:
			st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/spatial_light_wave.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.top_level = true
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return mi


func _clear_waves() -> void:
	for w in _wave:
		if is_instance_valid(w.node):
			w.node.queue_free()
	_wave.clear()


## The light runs out from its stone; where you stand it meets you, or your word.
func _run_waves(delta: float) -> void:
	if _wave.is_empty():
		return
	var L: Dictionary = cfg.lesson
	var close := false
	for w: Dictionary in _wave.duplicate():
		if not on(w.t) or not is_instance_valid(w.node):
			_wave.erase(w)
			continue
		w.run += float(L.speed) * delta
		var n: MeshInstance3D = w.node
		var gap: float = ((player.global_position - w.from) * Vector3(1, 0, 1)).length() - w.run
		var foot: Vector3 = w.from + w.way * w.run
		n.global_transform = Transform3D(Basis(Vector3.UP, atan2(w.way.x, w.way.z)).scaled(Vector3(w.run, 1.9, w.run)), Vector3(w.from.x, data.height(foot.x, foot.z) - 0.1, w.from.z))
		var fade: float = clampf((float(L.reach) - w.run) / 3.0, 0.0, 1.0)
		if not w.met and gap < float(L.call) and gap > 0.0:
			close = true
		if not w.met and gap <= (1.9 if player.oath.guard_t > 0.0 else 0.25):
			w.met = true
			var held := player.oath.guard_t > 0.0
			if held:
				player.oath.stops(w.from)
				w.run = float(L.reach)
			else:
				player.shake = maxf(player.shake, 0.4)
				player.velocity += w.way * 4.0
				player.health = maxf(1.0, player.health - float(L.hurt))
				player.since_damage = 0.0
				player.health_changed.emit(player.health, player.max_health)
				player.body.play_once("Hit_Chest", 0.05, 1.1)
				sound("oath_break", player.global_position, -4.0)
			(w.answer as Callable).call(held)
		(n.material_override as ShaderMaterial).set_shader_parameter("fade", fade)
		if w.run >= float(L.reach):
			n.queue_free()
			_wave.erase(w)
	player.oath.wanted = close and player.oath.guard_t <= 0.0


# ---------- The King's Falconer ----------

func _drop_bird() -> void:
	if bird and is_instance_valid(bird):
		bird.queue_free()
	bird = null


func _need_bird() -> Falcon:
	if bird == null or not is_instance_valid(bird):
		bird = Falcon.new()
		add_child(bird)
		bird.play_at = func(name: String, at: Vector3, db: float) -> void: sound(name, at, db, 70.0, rng.randf_range(0.95, 1.05))
	return bird


## Her falcon: on the old marks while it leads you up the hill, on her fist, or by her.
func _fly_bird() -> void:
	if at_step("the_falconer", ["falcon"]):
		var i := int(state.flags.get("mews_lead", 0))
		var marks: Array = cfg.mews.marks
		if i < marks.size() and near(mews.middle, 30.0):
			i = marks.size()      # you have found your own way up
			state.flags["mews_lead"] = i
			_drop_bird()
		if i < marks.size():
			var at := mews.perch(i)
			quests.moved["mews_found"] = at
			if player.global_position.distance_to(at) > 170.0:
				_drop_bird()
				return
			var b := _need_bird()
			if b.global_position == Vector3.ZERO or not b.flying and b.global_position.distance_to(at) > 1.0:
				b.sit(at, rng.randf() * TAU)
			if b.flying:
				return
			var d := ((player.global_position - at) * Vector3(1, 0, 1)).length()
			if d < 34.0 and i in [0, 2] and not state.has_flag("bird_said_%d" % i) and not hud.saying():
				state.set_flag("bird_said_%d" % i)
				b.call_out()
				call_out(lines("falcon_seen" if i == 0 else "falcon_waits")[0])
			if d < 11.0:
				i += 1
				state.flags["mews_lead"] = i
				if i < marks.size():
					var on_to := mews.perch(i)
					quests.moved["mews_found"] = on_to
					b.call_out(0.0)
					b.fly_to(on_to, ActOne.yaw_to(on_to, at) + 0.5)
				else:
					quests.moved["mews_found"] = mews.spot(1.5, 4.7)
					b.call_out(0.0)
					var fist := mews.spot(1.9, 5.0) + Vector3.UP * 1.25
					b.fly_to(fist, 0.0, func() -> void: _to_fist(b))
			return
		quests.moved["mews_found"] = mews.spot(1.5, 4.7)
	var her: Person = cast.get("maelis")
	if her == null or not is_instance_valid(her.v) or her.v.global_position.distance_to(player.global_position) > 90.0 or her.v.body.is_asleep():
		if bird and not bird.flying:
			_drop_bird()
		return
	var fresh := bird == null or not is_instance_valid(bird)
	var b := _need_bird()
	if b.flying:
		return
	if her.post.get("anim", "") == "Falcon_Fist" and her.stage.is_empty():
		if not b.on_fist():
			_to_fist(b)
	else:
		var spot := roll.bird_spot() if at_step("word_from_the_crown", ["night", "roll", "maelis"]) or quests.is_active("house_of_valcourt") else crown.bird_spot()
		if spot == Vector3.INF:
			spot = mews.home_perch()
		if fresh or b.global_position.distance_to(spot) > 60.0:
			b.sit(spot, rng.randf() * TAU)
		elif b.global_position.distance_to(spot) > 0.6 or b.on_fist():
			b.fly_to(spot, rng.randf() * TAU, Callable(), 2.0, 8.0)


func _to_fist(b: Falcon) -> void:
	var v := who("maelis")
	if v and v.body and v.body.skeleton:
		b.sit_on(v.body)


func _the_mews(t: int) -> void:
	var her := who("maelis")
	player.body.set_sword_drawn(false)
	var said: Array = lines("mews")
	if not await talk(t, said.slice(0, 5)):
		return
	var from := ground(cfg.riders.from[0], cfg.riders.from[1])
	sound("riders_near", from, 6.0, 220.0)
	sound("soldier_horn", from, 2.0, 220.0)
	if bird and bird.on_fist():
		bird._puff = 1.0
	# Down the path, past her shoulder.
	if her:
		var eye := her.global_position + (her.global_position - from).normalized() * 1.7 + Vector3(-0.5, 0, 0.5)
		eye.y = data.height(eye.x, eye.z) + 1.75
		cam.shot(eye, from + Vector3.UP * 1.4, 0.7, 40.0)
	player.in_conversation = true
	if not await talk(t, [said[5]], {"no_camera": true}):
		return
	if not await talk(t, said.slice(6)):
		return
	cam.done()
	if her:
		her.body.play_once("Reach_Out", 0.2)
	state.set_flag("mews_found")


## Lord Odran's men on foot up the last of the path: they fight like people who would rather not.
func _the_riders(t: int) -> void:
	var c: Dictionary = cfg.riders
	stage("maelis", mews.spot(-0.9, 3.4), yaw_to(mews.spot(-0.9, 3.4), mews.spot(9, 14)), "Falcon_Fist", 2.6)
	var from := ground(c.from[0], c.from[1])
	for i in (c.who as Array).size():
		var at := ground(from.x + 1.7 * (i % 2) - 0.8, from.z + 1.8 * i)
		var s := recruit(str(c.who[i]), i, at, yaw_to(at, mews.middle), 40 + i)
		s.post = mews.spot(7.0 + i, 12.0)
		s.way_home = ground(c.home[0] + 3.0 * i, c.home[1])
		_riders.append(s)
	sound("soldier_horn", from, 4.0, 220.0, 1.06)
	if not await wait(t, 0.5):
		return
	for s in _riders:
		s._wake()
	_riders[0].say(lines("riders_call")[1], 4.0)
	hud.say("Sergeant", lines("riders_call")[1])
	var told := 5.0
	while on(t):
		await get_tree().process_frame
		if not on(t):
			return
		var up := _riders.filter(func(s: Soldier) -> bool: return is_instance_valid(s) and s.alive() and not s.given_up())
		if up.is_empty():
			break
		told -= get_process_delta_time()
		if told <= 0.0 and not hud.saying():
			told = 14.0
			bark("riders")
		if not near(mews.middle, 95.0):
			cut()
			return
	_riders.clear()        # (whoever is still on his knees gets up and goes by himself)
	if not await wait(t, 1.2):
		return
	var boy := who("perrin")
	if boy:
		boy.body.play_once("Hit_Chest", 0.2, 0.7)
	state.set_flag("riders_beaten")


## One of Lord Odran's men (or women), with a name of their own: number n of the list of names.
## What becomes of them is counted, and those with you have something to say about it.
func recruit(kind: String, n: int, at: Vector3, yaw: float, seed_value: int, steadfast := false) -> Soldier:
	var names: Array = cfg.soldiers
	var s := Soldier.new()
	s.steadfast = steadfast
	s.called = names[n % names.size()]
	s.woman = s.called in cfg.women
	s.setup(kind, player, at, yaw, seed_value)
	add_child(s)
	s.noise.connect(soldier_noise.bind(s))
	s.yielded.connect(func(_s: Soldier) -> void: bark("yielded"))
	s.murdered.connect(func(_s: Soldier) -> void:
		tally("soldiers_killed", -1)
		bark("murdered"))
	s.left.connect(func(_s: Soldier) -> void: tally("soldiers_spared", 1))
	return s


## "Let the boy go", and the iron does.
func _the_gauntlet() -> void:
	var boy := who("perrin")
	state.set_flag("perrin_free")
	if boy:
		drop_sword(boy.body)
		sound("sword_drop", boy.global_position, 0.0)
	quests.narrate_soon(lines("gauntlet"))


