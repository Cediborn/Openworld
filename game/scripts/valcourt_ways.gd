class_name ValcourtWays
extends Node3D
## "The House of Valcourt": three ways to leave Lord Odran with fewer people behind him. One is
## enough; each one takes swords away from the last fight (IronCrown.guards).
##
##   The Book     Nell the maid lets you in by the servants' door at night. Three men walk about the
##                house with lanterns; what they see, they take by the arm and put out at the gate.
##                The book the oaths are written in lies in the Royal Study, past his bed.
##   The Pay      by day a wagon of tax money goes along the road with a sergeant and two men.
##   The Captain  Thessaly Marr stands at the west road post, counting.
##
## Everything here is there only while you are near and the quest is at that step. Numbers and
## places: data/act_one.json, "ways".

var act: ActOne
var cfg: Dictionary = {}
var _check := 0.0
# The Book
var watch: Array[Watchman] = []
var _book: Node3D
var _elara_waits := false
# The Pay
var wagon: Node3D
var escort: Array[Soldier] = []
var _horse: WorldEvent.EventCritter
var _route: Array[Vector3] = []
var _run := 0.0
var _length := 0.0
var _next_wagon := 0
var _halted := false
var _fight := false
var _chest: Interactable
var _roll_t := 0.0
# The Captain
var _camp: Node3D
var _men: Array[Villager] = []


func setup(a: ActOne) -> void:
	act = a
	cfg = a.cfg.ways


func palace() -> Palace:
	return act.world.expansion.palace


## A point of Valcourt's own (x, z from the middle of the house, +z towards the gate; y from the
## ground floor) in the world.
func hall(x: float, y: float, z: float) -> Vector3:
	var p := palace()
	return p.to_global(p._p(x, y, z))


## Where a point of the world is in Valcourt.
func in_house(at: Vector3) -> Vector3:
	var p := palace()
	var l := p.to_local(at)
	return Vector3(l.x, l.y - p.isle, l.z)


func hall_yaw(x: float, z: float) -> float:
	var d := palace().global_transform.basis * Vector3(x, 0, z)
	return atan2(d.x, d.z)


## Within the walls of the main block or the kitchen wing?
func indoors(at: Vector3) -> bool:
	var l := in_house(at)
	return l.y > -0.4 and (absf(l.x) < Palace.MW * 0.5 and absf(l.z) < Palace.MD * 0.5 or Palace.WING.has_point(Vector2(l.x, l.z)))


func open(what: String) -> bool:
	return act.at_step("house_of_valcourt", ["ways"]) and not act.state.has_flag(what)


func late() -> bool:
	var h: float = act.world.sky.time_of_day
	return h >= float(cfg.book.hours[0]) or h < float(cfg.book.hours[1])


func _process(delta: float) -> void:
	if act == null or not act.world.booted:
		return
	if wagon:
		_drive_wagon(delta)
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.3
	_keep_house()
	_keep_wagon()
	_keep_post()


## Everything away (a load, a death, a step that is over).
func clear() -> void:
	_no_watch()
	_no_wagon()
	_no_post()


# ---------- The Book ----------

func _keep_house() -> void:
	var p := palace()
	var near_ := p != null and act.player.global_position.distance_to(p.global_position) < 95.0
	if not (near_ and open("valcourt_book")):
		if not watch.is_empty() or _book or act.cast.has("vc_maid") and act.cast["vc_maid"].borrowed and not act.quests.is_active("who_wears_it"):
			if not (near_ and act.state.has_flag("valcourt_book") and indoors(act.player.global_position)):   # (you still have to get out)
				_no_watch()
		return
	if not act.cast.has("vc_maid"):
		act.borrow("vc_maid", {"at": hall(22.0, -0.6, -50.4), "yaw": hall_yaw(-0.35, -1.0), "anim": "Arms_Folded"}, _nell)
	var night := late()
	p.dark = night
	if not watch.is_empty() and watch[0].night != night:
		for w in watch:
			w.queue_free()
		watch.clear()
	if watch.is_empty() and p.furnished:
		_set_watch(night)
	if _book == null and p.furnished:
		_lay_book()
	# She stays with Nell: one pair of feet is enough on those stairs.
	var in_ := indoors(act.player.global_position)
	if Companion.with_you() and act.scene == "":
		if in_ and night and not _elara_waits:
			_elara_waits = true
			Companion.instance.stand(hall(18.2, -0.6, -50.6), hall_yaw(0.4, -1.0), "Idle")
		elif not in_ and _elara_waits:
			_elara_waits = false
			Companion.instance.let_go()


func _no_watch() -> void:
	for w in watch:
		if is_instance_valid(w):
			w.queue_free()
	watch.clear()
	if _book:
		_book.queue_free()
	_book = null
	if palace():
		palace().dark = false
	if act.cast.has("vc_maid") and act.cast["vc_maid"].borrowed and not act.quests.is_active("who_wears_it"):
		act.give_back("vc_maid")
	if _elara_waits:
		_elara_waits = false
		if Companion.with_you():
			Companion.instance.let_go()


## Nell, at the servants' door.
func _nell() -> Dictionary:
	if not open("valcourt_book"):
		return {}
	if not late():
		return {"lines": act.lines("nell_day"), "choices": ["Wait until the lamps are out.", "I'll come back tonight."],
			"on_choice": func(i: int) -> Dictionary:
				if i == 0:
					act.sit_until(float(cfg.book.dark), "The lamps are out")
				return {}}
	act.state.set_flag("nell_in")
	return {"lines": act.lines("nell_night")}


func _set_watch(night: bool) -> void:
	var beats: Array = cfg.book.night if night else cfg.book.day
	for k in beats.size():
		var b: Dictionary = beats[k]
		var w := Watchman.new()
		var pts: Array[Vector3] = []
		for q: Array in b.beat:
			pts.append(hall(q[0], Palace.PH1 if b.up else 0.0, q[1]))
		w.build(act.player, pts, night, 60 + k, b.get("face", INF) if not b.has("face") else hall_yaw(b.face[0], b.face[1]))
		add_child(w)
		w.global_position = pts[0]
		w.saw.connect(_caught.bind(w))
		watch.append(w)


func _lay_book() -> void:
	_book = Node3D.new()
	add_child(_book)
	_book.global_position = hall(28.35, Palace.PH1 + 0.80, 0.35)
	_book.rotation.y = hall_yaw(1, 0.25)
	var red := Structures.plain(Color(0.34, 0.05, 0.05), 0.7)
	var page := Structures.plain(Color(0.82, 0.76, 0.62), 0.95)
	Structures.box(_book, Vector3(0.36, 0.012, 0.50), Vector3(0, 0.006, 0), red)
	Structures.box(_book, Vector3(0.33, 0.065, 0.47), Vector3(0.008, 0.045, 0), page)
	Structures.box(_book, Vector3(0.36, 0.012, 0.50), Vector3(0, 0.084, 0), red)
	Structures.box(_book, Vector3(0.016, 0.088, 0.50), Vector3(-0.176, 0.046, 0), red)
	for z in [-0.23, 0.23]:
		Structures.box(_book, Vector3(0.05, 0.096, 0.05), Vector3(0.158, 0.046, z), Structures.plain(Color(0.62, 0.46, 0.2), 0.4, 0.8))
	var it := Interactable.new("Take the book of oaths", 1.9, func(_i: Interactable) -> void: act.play("book", _take_book))
	_book.add_child(it)
	it.position.y = 0.2


func _take_book(t: int) -> void:
	act.player.body.play_once("PickUp_Table", 0.1, 1.2)
	if act.world.audio:
		act.world.audio.sfx("page_turn", -2.0)
	if _book:
		_book.queue_free()
		_book = null
	if not await act.talk(t, act.lines("book")):
		_lay_book()
		return
	act.state.set_flag("valcourt_book")
	act.hud.toast("The book of oaths is under your coat. Now out again.", "quest")


## Seen: he takes you by the arm, and you are on the road again.
func _caught(w: Watchman) -> void:
	if act.scene != "" or act.player.dead or act.player.in_conversation:
		return
	act.play("caught", _put_out.bind(w))


func _put_out(t: int, w: Watchman) -> void:
	var player := act.player
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	if is_instance_valid(w):
		w.stop_and_face()
	var said := "caught" if late() else "caught_day"
	if act.state.has_flag("valcourt_book"):
		said = "caught_book"
	if not await act.talk(t, act.lines(said)):
		return
	player.in_conversation = true
	await act.hud.fade(true, 0.6)
	if not act.on(t):
		act.hud.fade(false, 0.2)
		return
	var at := hall(0.0, -0.6, 63.0)
	at.y = act.data.height(at.x, at.z) + 0.1
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.body.rotation.y = hall_yaw(0, 1)
	player.yaw = hall_yaw(0, 1) + PI
	if _elara_waits:
		_elara_waits = false
		Companion.instance.let_go()
	await get_tree().create_timer(0.5).timeout
	await act.hud.fade(false, 0.7)
	if not act.on(t):
		return
	player.in_conversation = false
	for k in watch:
		if is_instance_valid(k):
			k.doubt = 0.0
			k.halted = false


# ---------- The Pay ----------

func _daytime() -> bool:
	var h: float = act.world.sky.time_of_day
	return h > float(cfg.pay.hours[0]) and h < float(cfg.pay.hours[1])


func _keep_wagon() -> void:
	var c: Dictionary = cfg.pay
	var here := Vector2(act.player.global_position.x, act.player.global_position.z)
	if wagon == null:
		act.quests.moved.erase("tax_pay")
		if open("tax_pay") and _daytime() and here.distance_to(Vector2(c.at[0], c.at[1])) < 130.0 and act.scene == "" and Time.get_ticks_msec() > _next_wagon:
			_send_wagon()
		return
	if open("tax_pay"):
		act.quests.moved["tax_pay"] = wagon.global_position      # the marker goes with it
	var far := act.player.global_position.distance_to(wagon.global_position)
	if far > 190.0 or act.state.has_flag("tax_pay") and far > 60.0 or _run >= _length and not _halted and not act._seen(wagon.global_position):
		_no_wagon()
		_next_wagon = Time.get_ticks_msec() + 20000
		return
	if _fight and act.scene == "" and act.player.dead:
		_no_wagon()


func _no_wagon() -> void:
	for s in escort:
		if is_instance_valid(s):
			s.queue_free()
	escort.clear()
	if wagon:
		wagon.queue_free()
	wagon = null
	_horse = null
	_chest = null
	_fight = false
	_halted = false


func _send_wagon() -> void:
	var c: Dictionary = cfg.pay
	_route.clear()
	_length = 0.0
	for q: Array in c.route:
		_route.append(act.ground(q[0], q[1]))
		if _route.size() > 1:
			_length += _route[-1].distance_to(_route[-2])
	# It is already on its way when you first see it: from the nearest place that you can't see.
	var from := -1.0
	var run := _length * 0.72
	while run >= 0.0:
		var p := _along(run)
		var d := p.distance_to(act.player.global_position)
		if d > 46.0 and d < 120.0 and run < _run_at(Vector2(c.at[0], c.at[1])) and not act._seen(p):
			from = run
			break
		run -= 5.0
	if from < 0.0:
		return
	_run = from
	_halted = false
	_fight = false
	wagon = Node3D.new()
	add_child(wagon)
	wagon.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Structures.wagon(wagon, Vector3(0, 0, -2.4), 0.0, false)
	HouseKit.piece("Chest", wagon, Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.05, 0.86, -2.1)))
	for e: Array in [[-0.42, -3.1, 0.3], [0.4, -3.2, 0.9], [0.0, -3.6, 0.1]]:
		Structures.sphere(wagon, 0.27, Vector3(e[0], 1.02, e[1]), Structures.plain(Color(0.52, 0.42, 0.28), 0.95), Vector3(1.0, 0.82, 0.9)).rotation.y = e[2]
	_horse = WorldEvent.EventCritter.new()
	wagon.add_child(_horse)
	_horse.build("horse")
	_horse.still = true
	_horse.position = Vector3(0, 0, 0.6)
	_place_wagon(true)
	var kinds: Array = c.who
	for i in kinds.size():
		var s := act.recruit(str(kinds[i]), 3 + i, wagon.global_position, wagon.rotation.y, 70 + i)
		s.marching = true
		escort.append(s)
	_line_up(1.0)


## Where the wagon is after so many metres of its road.
func _along(run: float) -> Vector3:
	var left := clampf(run, 0.0, _length)
	for i in _route.size() - 1:
		var l := _route[i].distance_to(_route[i + 1])
		if left <= l or i == _route.size() - 2:
			var p := _route[i].lerp(_route[i + 1], minf(left / l, 1.0))
			p.y = act.data.height(p.x, p.z)
			return p
		left -= l
	return _route[0]


## How many metres of the road lie before the point nearest to this one.
func _run_at(at: Vector2) -> float:
	var best := 0.0
	var gap := INF
	var run := 0.0
	while run < _length:
		var p := _along(run)
		var d := Vector2(p.x, p.z).distance_to(at)
		if d < gap:
			gap = d
			best = run
		run += 4.0
	return best


func _place_wagon(at_once := false) -> void:
	var p := _along(_run)
	var back := _along(maxf(_run - 3.0, 0.0))
	var ahead := _along(minf(_run + 1.5, _length))
	var way := (ahead - back) * Vector3(1, 0, 1)
	wagon.global_position = p
	if way.length() > 0.1:
		wagon.rotation.y = atan2(way.x, way.z) if at_once else lerp_angle(wagon.rotation.y, atan2(way.x, way.z), 0.06)
	wagon.rotation.x = atan2(back.y - p.y, 3.0)


## The sergeant at the horse's head, the others behind.
func _line_up(k: float) -> void:
	for i in escort.size():
		var s := escort[i]
		if not is_instance_valid(s) or not s.marching:
			continue
		var off: Vector3 = [Vector3(-1.05, 0, 1.6), Vector3(1.5, 0, -3.0), Vector3(-1.5, 0, -4.4)][i % 3]
		var at := wagon.global_transform * off
		at.y = act.data.height(at.x, at.z)
		s.global_position = s.global_position.lerp(at, k)
		s.rotation.y = lerp_angle(s.rotation.y, wagon.rotation.y, k)
		s.post = s.global_position


func _drive_wagon(delta: float) -> void:
	var c: Dictionary = cfg.pay
	var d := act.player.global_position.distance_to(wagon.global_position)
	var done: bool = act.state.has_flag("tax_pay")
	if not _halted and not done:
		_run = minf(_run + float(c.speed) * delta, _length)
		_place_wagon()
		_line_up(1.0 - exp(-6.0 * delta))
		_horse._t += delta * 0.8
		_horse._step(0.75)
		_roll_t -= delta
		if _roll_t <= 0.0:
			_roll_t = 2.9
			act.sound("wagon_roll", wagon.global_position, -6.0, 60.0)
		if d < float(c.halt) and open("tax_pay"):
			_halted = true
			_horse._step(0.0)
			for s in escort:
				s.marching = false
				s.post = s.global_position
				s.post_yaw = s.rotation.y
			if is_instance_valid(escort[0]):
				escort[0].say(act.lines("wagon_call")[1], 4.0)
			act.hud.say("Sergeant", act.lines("wagon_call")[1])
			act.sound("horse_whinny", wagon.global_position, -4.0)
	elif _halted and not _fight and not done:
		if d < float(c.near) or escort.any(func(s: Soldier) -> bool: return is_instance_valid(s) and s.hunting()):
			_fight = true
			for s in escort:
				if is_instance_valid(s):
					s._wake()
		elif d > float(c.halt) + 14.0:       # you have got out of their way
			_halted = false
			for s in escort:
				s.marching = true
	if _fight and _chest == null and not done and escort.all(func(s: Variant) -> bool: return not is_instance_valid(s) or s.given_up() or not s.alive() or s.state == "gone"):
		_chest = Interactable.new("Open the tax chest", 2.4, func(_i: Interactable) -> void: act.play("pay", _open_chest))
		wagon.add_child(_chest)
		_chest.position = Vector3(1.1, 0.5, -2.1)
		act.quests.moved["tax_pay"] = wagon.global_position
		act.hud.toast("Nobody is guarding the wagon any more.", "quest")


func _open_chest(t: int) -> void:
	act.player.body.play_once("PickUp_Table", 0.1, 1.2)
	if act.world.audio:
		act.world.audio.sfx("chest", -4.0)
	act.sound("coins_pour", wagon.global_position + Vector3.UP, -4.0)
	var i := await act.ask(t, act.lines("wagon_chest"), ["Take it back to the farms it came from.", "Give it to his guard. They haven't been paid since summer."])
	if i < 0:
		return
	act.state.flags["tax_pay"] = "farms" if i == 0 else "guard"
	act.quests.moved.erase("tax_pay")
	act.weigh("tax_pay", 1 if i == 0 else 0)
	if i == 0:
		act.state.add_reputation(6)
	if _chest:
		_chest.queue_free()
	act.state.changed.emit()
	await act.talk(t, act.lines("pay_farms" if i == 0 else "pay_guard"))


# ---------- The Captain ----------

func post_spot(x: float, z: float) -> Vector3:
	return act.ground(float(cfg.post.at[0]) + x, float(cfg.post.at[1]) + z)


func _keep_post() -> void:
	var d := Vector2(act.player.global_position.x, act.player.global_position.z).distance_to(Vector2(cfg.post.at[0], cfg.post.at[1]))
	var want := act.at_step("house_of_valcourt", ["ways"]) and d < 130.0
	if want and _camp == null:
		_pitch_post()
	elif not want and _camp and d > 60.0:
		_no_post()


func _no_post() -> void:
	if _camp:
		_camp.queue_free()
	_camp = null
	for v in _men:
		if is_instance_valid(v):
			act.story.remove_villager(v.id)
	_men.clear()


func _pitch_post() -> void:
	_camp = Node3D.new()
	add_child(_camp)
	BricktonFarm.patch(_camp, act.data, Vector2(cfg.post.at[0], cfg.post.at[1]), Vector2(5.2, 3.8), 0.3, Structures.earth(Color(0.52, 0.51, 0.47)), 0.9)
	Structures.tent(_camp, post_spot(-4.6, -1.6), 1.2, Color(0.42, 0.09, 0.08))
	Structures.tent(_camp, post_spot(-3.4, 4.2), 2.2, Color(0.46, 0.38, 0.29))
	Structures.campfire(_camp, post_spot(-0.4, 3.0))
	HouseKit.piece("Bench", _camp, Transform3D(Basis(Vector3.UP, 0.4), post_spot(-1.9, 1.7)))
	Structures.crate(_camp, post_spot(1.6, -2.6), 0.4)
	Structures.barrel(_camp, post_spot(2.5, -2.4))
	# Her table, with the book she counts in.
	var tb := Node3D.new()
	_camp.add_child(tb)
	tb.global_position = post_spot(0.7, -0.9)
	tb.rotation.y = 0.35
	var wood := Structures.wood(Color(0.46, 0.35, 0.25))
	Structures.box(tb, Vector3(1.35, 0.06, 0.72), Vector3(0, 0.74, 0), wood, Vector3.ZERO, true)
	for s in [-1.0, 1.0]:
		Structures.box(tb, Vector3(0.07, 0.74, 0.6), Vector3(s * 0.52, 0.37, 0), wood)
	Structures.box(tb, Vector3(0.44, 0.03, 0.30), Vector3(0.1, 0.785, 0), Structures.plain(Color(0.82, 0.76, 0.62), 0.95))
	HouseKit.piece("Lantern", tb, Transform3D(Basis(), Vector3(-0.45, 0.77, 0.1)))
	act.crown.flag(_camp, post_spot(3.1, 1.4), 0.2, "valcourt")
	for i in 2:
		var at := post_spot([-2.6, 3.6][i], [0.4, -0.2][i])
		var look: Dictionary = Cast.GUARD.duplicate(true)
		look["skin"] = [1, 3][i]
		if i == 0:
			look["model"] = "female"
			look["hair_style"] = "buns"
		look["accessories"] = ["sword"]
		var v := act.story.spawn_villager({"id": "post_guard_%d" % i, "name": ["Hanne", "Big Peter"][i], "home": [at.x, at.z], "role": "story", "mode": "work", "keep": true, "wander": 0.0,
			"idle_anim": ["Arms_Folded", "Idle"][i], "face": [60, 100][i], "outfit": look, "lines": {"default": [act.lines("post_guards")[i]]}}, 610 + i)
		v.body.set_armour([{"set": "watch", "slot": "head", "level": 1, "wear": 0.25}])
		_men.append(v)


## Captain Marr: you can't talk her into it. You can only get her to say it.
func marr_talk() -> Dictionary:
	if not open("marr_turned"):
		return {}
	return _marr("marr_start", {})


const ASK := {"taller": "People keep telling me that.", "count": "How many are left, Captain?", "fight": "Then draw your sword."}
const PRESS := {"sworn": "You swore to look after them.", "say": "What is happening to them?"}

## One turn of the conversation. been: what has been said already.
func _marr(said: String, been: Dictionary) -> Dictionary:
	var now := been.duplicate()
	now[said] = true
	var out := {"lines": act.lines(said)}
	var ways_ := {}
	if said == "marr_yes":
		out["on_end"] = func() -> void:
			act.state.set_flag("marr_turned")
			act.weigh("marr", 1)
		return out
	if said == "marr_say":
		ways_ = {"yes": "Nothing. Only don't raise it.", "yes_": "Stand still, when it matters."}
	elif now.has("marr_count"):
		ways_ = PRESS
	else:
		ways_ = ASK
	var ids := ways_.keys().filter(func(k: String) -> bool: return not now.has("marr_" + k))
	out["choices"] = ids.map(func(k: String) -> String: return ways_[k])
	out["on_choice"] = func(i: int) -> Dictionary: return _marr("marr_" + str(ids[clampi(i, 0, ids.size() - 1)]).trim_suffix("_"), now)
	return out


# ---------- A man with a lantern ----------

## One of Lord Odran's night watch, walking the same rooms he walked last night. He has to take
## you if he sees you; he is very polite about it.
class Watchman extends Node3D:
	signal saw
	const FAR := 9.0

	var player: Player
	var body: ExplorerBody
	var beat: Array[Vector3] = []
	var night := true
	## 0 .. 1: how sure he is that somebody is there.
	var doubt := 0.0
	var halted := false
	var _face := INF
	var _i := 0
	var _dir := 1
	var _rest := 0.0
	var _lamp: OmniLight3D
	var _mark: Label3D
	var _look := 0.0
	var _seen := 0.0

	func build(hero: Player, points: Array[Vector3], at_night: bool, seed_value: int, face: float) -> void:
		player = hero
		beat = points
		night = at_night
		_face = face
		body = ExplorerBody.new()
		var o: Dictionary = Cast.GUARD.duplicate(true)
		o["skin"] = seed_value % 4
		o["seed"] = seed_value * 17
		body.outfit = o
		body.armour = [{"set": "watch", "slot": "head", "level": 1, "wear": 0.2}]
		add_child(body)

	func _ready() -> void:
		_mark = Villager.make_marker()
		_mark.position.y = 2.3
		add_child(_mark)
		if not night:
			return
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.76, 0.42)
		_lamp.omni_range = 6.5
		_lamp.light_energy = 1.5
		_lamp.omni_attenuation = 1.2
		_lamp.shadow_enabled = false
		add_child(_lamp)
		_lamp.position = Vector3(0.3, 1.15, 0.4)
		if body.skeleton:
			var h := body._attach("LeftHand")
			HouseKit.piece("Lantern", h, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0.0, 0.42, 0.02)))

	func stop_and_face() -> void:
		halted = true
		_turn(player.global_position - global_position, 1.0)
		body.play("Idle", 0.3)

	func _turn(way: Vector3, k: float) -> void:
		if (way * Vector3(1, 0, 1)).length() > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), k)

	## How fast he grows sure, just now.
	func _notices() -> float:
		if player.dead or player.in_conversation:
			return 0.0
		var to := player.global_position - global_position
		if absf(to.y) > 2.4:
			return 0.0       # another floor
		var flat := to * Vector3(1, 0, 1)
		var d := flat.length()
		if d > FAR:
			return 0.0
		var front := Vector3(sin(rotation.y), 0, cos(rotation.y)).dot(flat.normalized())
		var loud := Vector2(player.velocity.x, player.velocity.z).length() > 3.4 and d < 5.5
		if front < 0.42 and not loud and d > 1.2:
			return 0.0
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.6, player.global_position + Vector3.UP * 1.2)
		q.exclude = [player.get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return 0.45 if loud else 0.0
		return lerpf(3.4, 0.75, d / FAR)

	func _process(delta: float) -> void:
		if player == null or body == null or beat.is_empty():
			return
		_look -= delta
		if _look <= 0.0:
			_look = 0.12
			_seen = _notices()
		doubt = clampf(doubt + (_seen if _seen > 0.0 else -0.35) * delta, 0.0, 1.0)
		Villager.paint_marker(_mark, "" if doubt < 0.12 or player.in_conversation else ("?" if doubt < 0.8 else "!"))
		if halted:
			return
		if doubt >= 1.0:
			saw.emit()
			return
		if doubt > 0.4:
			_turn(player.global_position - global_position, 1.0 - exp(-4.0 * delta))
			body.play("Idle", 0.3)
			return
		if _rest > 0.0 or beat.size() < 2:
			_rest -= delta
			body.play("Idle", 0.4)
			if _face != INF and beat.size() < 2:
				rotation.y = lerp_angle(rotation.y, _face + 0.35 * sin(Time.get_ticks_msec() * 0.0004 + _face), 1.0 - exp(-2.0 * delta))
			return
		var to := (beat[_i] - global_position) * Vector3(1, 0, 1)
		if to.length() < 0.25:
			if _i + _dir < 0 or _i + _dir >= beat.size():
				_dir = -_dir
				_rest = 2.6
			_i += _dir
			return
		_turn(to, 1.0 - exp(-4.0 * delta))
		global_position += to.normalized() * minf(1.15 * delta, to.length())
		body.play("Walk", 0.3, 1.15 / 1.4)
