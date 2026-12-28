class_name ActFour
extends ActStage
## Act 4, "Kinship": six quests at Kwaeso, from a supper with one stool too many to the question when they go
## (tools/content/act4_kinship.py). The people in it, where they are at each step, and the scenes between the steps. Lines,
## places and numbers: data/act_four.json (act_four_data.py). Design: design/narrative/act-4-kinship.md.
##
## The longer things have scripts of their own: KinYard (Auntie Yaa's table), WeaverHunt, BadSupper (the man in the black
## coat), StoolFight (Opanyin Boadu), OldTown (the great tree, the stool house, eleven stools).
##
## When they go is yours to say, and it shows: prices (price()), who still sits at which table, what walks in the forest at
## night, how grey everybody is (_keep_grey), and one white streak in your own hair (flag "white_streak").

static var instance: ActFour

## Whose stool is which, in the ring (OldTown.stools).
const WHOSE := ["d_kwadwo", "d_akosua", "d_kwesi", "d_ntim", "d_kwaku", "nana_asare", "serwaa", "d_rafi", "d_maame", "d_tawiah", "ato"]
## Who is whose: the thread runs from the one to the other.
const KIN := {"d_kwadwo": "kw_akua", "d_akosua": "kw_abena", "d_ntim": "kw_yaw", "d_kwaku": "kw_kofi", "d_maame": "kw_esi", "d_tawiah": "kw_ama", "ato": "afia", "nana_asare": "kw_yaa", "serwaa": "boadu"}
## Where those who aren't out with you wait while this act lasts: in the yard. x, y, degrees, what they do; or a seat.
const HOME := {"elara": [-0.7, -1.2, -80.0, "Idle"], "kaizen": [8.3, -1.5, 40.0, "Arms_Folded"], "osei": 2, "asare": 0, "hero": [0.6, -2.4, 180.0, "Idle"]}
const LIVING := ["kw_abena", "kw_kwame", "kw_yaw", "kw_akua", "kw_kojo", "kw_ama", "kw_chief", "kw_esi", "kw_kofi", "kw_healer", "kw_hunter", "kw_storyteller", "kw_yaa"]
const GREEN := Color(0.62, 0.95, 0.74)
const VIOLET := Color(0.62, 0.28, 1.0)
const OLD_AT := Vector2(511.0, 703.0)
const OLD_TURN := -2.601
const BAOBAB := Vector2(526.65, 588.31)

var yard: KinYard
var hunt: WeaverHunt
var supper: BadSupper
var fight: StoolFight
var _drums: Node3D
var _drum_t := 0.0
var _mat_: Node3D                 # the mat with Boadu's supper on it
var _left: Node3D                 # the net and the grave
var _ties := {}
var _tie_t := 0.0
var _greyed := {}
var _night: Array = []
var _night_t := 6.0
var _stools_are := ""
var _wait: Interactable
var _stone: Interactable
var _stone_model: Node3D
var _bark_in := 20.0
var _spirit: KinSpirit
var _going := {}                  # who is running, and where to


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node) -> void:
	begin(w, "res://data/act_four.json")
	quests.looking.connect(_look_at_it)
	quests.looked.connect(func() -> void: cam.done(0.7))
	hunt = WeaverHunt.new()
	add_child(hunt)
	hunt.setup(self)
	supper = BadSupper.new()
	add_child(supper)
	supper.setup(self)
	fight = StoolFight.new()
	add_child(fight)
	fight.setup(self)
	_wait = Interactable.new("Wait until dark", 3.2, func(_i: Interactable) -> void: _wait_for_dark())
	add_child(_wait)
	_wait.enabled = false
	_stone = Interactable.new("Pick up the stone", 2.6, func(_i: Interactable) -> void: play("when", _when))
	add_child(_stone)
	_stone.enabled = false


# ---------- Places ----------

func kwaeso() -> Kwaeso:
	return world.expansion.kwaeso if world.expansion else null


func town() -> OldTown:
	return OldTown.instance


## A place on one of the plans: "yard" (KinYard), "kw" (bearing, radius of the village), "old" (old_town.py's x, y).
func on_plan(plan: String, x: float, y: float) -> Vector3:
	var p := Vector3.ZERO
	match plan:
		"yard":
			p = kwaeso().to_global(Vector3(x, 0.0, -KinYard.OUT - y))
		"kw":
			p = kwaeso().to_global(Vector3(sin(deg_to_rad(x)) * y, 0.0, cos(deg_to_rad(x)) * y))
		"old":
			var c := cos(OLD_TURN)
			var s := sin(OLD_TURN)
			p = Vector3(OLD_AT.x + x * c - y * s, 0.0, OLD_AT.y - x * s - y * c)
	return Vector3(p.x, data.height(p.x, p.z), p.z)


## Which way that is there. 0 looks: in the yard and the village at the round hall (from bearing `x`); in the old town at the tree.
func facing(plan: String, degrees: float, x := 0.0) -> float:
	match plan:
		"yard":
			return kwaeso().rotation.y + deg_to_rad(degrees)
		"kw":
			return kwaeso().rotation.y + deg_to_rad(x + degrees) + PI
	return OLD_TURN + PI + deg_to_rad(degrees)


## Closer to the thing by the river, and to the hat on the grave: past the hero's shoulder.
func _look_at_it(at: Vector3, how: Vector3) -> void:
	var to := (player.global_position - at) * Vector3(1, 0, 1)
	to = to.normalized() if to.length() > 0.2 else Vector3.BACK
	cam.shot(at + to.rotated(Vector3.UP, 0.75) * how.x + Vector3.UP * how.y, at + Vector3.UP * how.z, 1.0, 42.0)


func _place_of(e: Variant) -> Dictionary:
	if e is Array and e[0] is String:
		return {"at": on_plan(e[0], e[1], e[2]), "yaw": facing(e[0], e[3], e[1]), "anim": str(e[4])}
	return super(e)


func _spot_named(what: String) -> Dictionary:
	var n := what.get_slice("_", what.get_slice_count("_") - 1).to_int()
	if what.begins_with("dance_"):      # round the drums, before the hall
		var a := TAU * n / 9.0
		var c := on_plan("kw", 0.0, 24.6)
		var p := ground(c.x + sin(a) * 3.1, c.z + cos(a) * 3.1)
		return {"at": p, "yaw": yaw_to(p, c) + 0.5, "anim": "Dance"}
	if what.begins_with("outside_"):
		var x := -2.6 + 1.35 * n
		return {"at": on_plan("yard", x, -6.3 - 0.25 * absf(x)), "yaw": facing("yard", 180.0 - x * 6.0), "anim": "Idle"}
	if what.begins_with("inside_"):
		return {"at": on_plan("yard", [2.1, 3.4, 5.2, 0.6][n % 4], [-2.4, -2.9, -2.5, -1.4][n % 4]), "yaw": facing("yard", -40.0 + 30.0 * n), "anim": "Hands_Behind"}
	if what.begins_with("edge_"):
		var s := StoolFight.stool_spot([0, 1, 2, 3, 4, 5, 7, 8, 9, 10][n], 10.3)
		return {"at": on_plan("old", s[0].x, s[0].y), "yaw": yaw_to(on_plan("old", s[0].x, s[0].y), on_plan("old", 0, -8)), "anim": "Idle"}
	match what:
		"grandfathers", "his_seat":
			return KinYard.seat(kwaeso(), KinYard.HIS)
		"keeper":
			return _place_of(["old", -1.9, 0.5, 200.0, "Interact"])
		"ring_middle":
			return _place_of(["old", 0.0, -5.6, 180.0, "Hands_Behind"])
		"sits":
			return _place_of(["old", 0.0, -5.2, 180.0, "Yield"])
		"net_side":
			return {"at": ground(542.9, 597.9), "yaw": yaw_to(Vector3(542.9, 0, 597.9), Vector3(541.5, 0, 599.5)), "anim": "Hands_Behind"}
		"baobab":
			var b := ground(BAOBAB.x + 2.9, BAOBAB.y + 2.3)
			return {"at": b, "yaw": yaw_to(b, Vector3(BAOBAB.x, 0, BAOBAB.y)) + 2.4, "anim": "Hands_Behind"}
	return {}


func near_far(at: Vector3, r: float) -> bool:
	return ((player.global_position - at) * Vector3(1, 0, 1)).length() < r


func short_name(id: String) -> String:
	var v := who(id)
	return Quests.short_name(v.display_name) if is_instance_valid(v) else id


## Where one of them stands once their stool has been laid down.
func edge_spot(id: String) -> Dictionary:
	var i := WHOSE.find(id)
	return _spot_named("edge_%d" % (i if i < 6 else i - 1))


func look_of(id: String) -> Dictionary:
	var d: Dictionary = cfg.people[id]
	var o: Dictionary = (_looks[d.cast] as Dictionary).duplicate(true) if d.has("cast") else (d.outfit as Dictionary).duplicate(true)
	for k: String in o:
		if o[k] is Array and (o[k] as Array).size() == 3 and (o[k][0] is float or o[k][0] is int):
			o[k] = Color(o[k][0], o[k][1], o[k][2])
	if d.has("wan"):
		o["wan"] = float(d.wan)
	return o


# ---------- Whose act it is ----------

## Is the twins' yard where people wait just now, instead of the camp by the dry river?
func at_home() -> bool:
	return yard != null and state.has_flag("table_sat") and not state.has_flag("act4_shell")


func home_spot(id: String) -> Dictionary:
	var h: Variant = HOME[id]
	if h is int:
		return KinYard.seat(kwaeso(), h)
	return {"at": on_plan("yard", h[0], h[1]), "yaw": facing("yard", h[2]), "anim": h[3]}


## These are for all of you: nobody stays behind.
func all_go() -> bool:
	return at_step("one_place", ["ride", "table"]) or at_step("visitor", ["back", "out"]) or at_step("stool_house", ["fight"]) or at_step("when_they_go", ["decide", "morning"])


func _everybody() -> bool:
	return Camp.instance.folk().all(func(id: String) -> bool: return Companion.of(id).on and is_instance_valid(Companion.of(id).v))


func _all_together() -> void:
	if scene != "" or story.in_dialogue() or player.dead or Camp.instance == null:
		return
	if all_go() and not _everybody():
		Camp.instance.take(Camp.instance.folk())
	elif at_step("only_story", ["hunt", "gun"]) and (near_far(ground(503.5, 635.0), 60.0) or near_far(ground(BAOBAB.x, BAOBAB.y), 60.0)) and not hunt.on():
		var now: Array = Companion.party().map(func(c: Companion) -> String: return c.who_id())
		if not ("osei" in now and "asare" in now):
			Camp.instance.take(["osei", "asare"])


## What stands over the scene.
func bar() -> Array:
	var b := supper.bar() if supper else []
	return b if not b.is_empty() else (fight.bar() if fight else [])


# ---------- What the choice does ----------

## "now", "dawn", "theirs", or "" while nobody has said.
static func said(s: GameState) -> String:
	return str(s.flags.get("kinship", "")) if s else ""


## Asare, on the day after "now": he doesn't come along until tomorrow.
static func stays_home(s: GameState, id: String) -> bool:
	return id == "asare" and s != null and s.has_flag("act4_shell") and instance != null and instance.world.sky != null and int(s.flags.get("asare_away", -1)) == int(instance.world.sky.day)


static func in_south(at: Vector3) -> bool:
	return Savanna.here(at.x, at.z) > 0.5


static func price(s: GameState, town_ := "") -> float:
	return {"now": 1.25, "theirs": 0.72}.get(said(s), 1.0) if town_ == "kwaeso" else 1.0


static func roads(s: GameState, at: Vector3) -> float:
	return {"now": 0.7, "dawn": 1.15, "theirs": 0.8}.get(said(s), 1.0) if in_south(at) else 1.0


static func gossip(at: Vector3) -> Array:
	if instance == null or instance.state == null or Vector2(at.x, at.z).distance_to(Vector2(470.2, 470.2)) > 70.0:
		return []
	var w := said(instance.state)
	if w == "" and not instance.state.has_flag("home_seen"):
		return []
	return (instance.cfg.gossip.get(w if w != "" else "before", []) as Array).duplicate()


## How grey somebody of Kwaeso is: x all over, y at the temples (ExplorerBody "age").
func age_of(id: String) -> Vector3:
	var w := said(state)
	if id == "afia":
		return Vector3(0.88, 1.0, 0.0) if w == "" and state.has_flag("act3_letter") else (Vector3(0.0, 0.9, 0.0) if w == "dawn" else Vector3.ZERO)
	match w:
		"dawn":
			return Vector3(0.10, 0.95, 0.0)
		"theirs":      # (each time you come by, somebody has got older)
			var i := LIVING.find(id)
			var gone := int(world.sky.day) - int(state.flags.get("kin_day", world.sky.day)) if world.sky else 0
			return Vector3(clampf(0.10 * (gone - i % 4), 0.0, 0.75), clampf(0.3 * (gone - i % 3), 0.0, 1.0), 0.0) if i % 2 == 0 else Vector3.ZERO
		"now":
			return Vector3.ZERO
	return Vector3(0.28, 0.85, 0.0) if state.has_flag("home_seen") else Vector3.ZERO


func _keep_grey() -> void:
	if not near_far(on_plan("kw", 0, 0), 130.0):
		return
	for id: String in LIVING + ["afia"]:
		var v: Villager = story.by_id.get(id)
		if v == null or v.body == null or v.body.is_asleep() or v.talking or id == "kw_chief" or id == "kw_ama":
			continue
		var want := age_of(id)
		var is_: Vector3 = v.body.outfit.get("age", Vector3.ZERO) if v.body.outfit.get("age") is Vector3 else Vector3.ZERO
		if is_.is_equal_approx(want):
			continue
		var o := v.body.outfit.duplicate()
		o["age"] = want
		v.body.set_outfit(o)
		return      # (one at a time: a head costs a moment)


# ---------- Every frame ----------

var _in_thick := false

## In the thick of it nobody has time to talk.
func _no_chat() -> void:
	var now: bool = scene == "" and (supper.on or fight.on or hunt.on())
	if not now and not _in_thick or scene != "":
		return
	_in_thick = now
	for id: String in cast:
		if is_instance_valid(cast[id].v):
			cast[id].v.deaf = now
	for id: String in Companion.all:
		var c := Companion.of(id)
		if c and is_instance_valid(c.v):
			c.v.deaf = now


## Bowls of oil round the open ground before the stool house, on the nights when somebody is out there.
func _keep_fires() -> void:
	var t := town()
	if t:
		t.light_fires(world.sky.night > 0.1 and (at_step("left_behind", ["supper"]) or at_step("stool_house", ["fight"]) or at_step("when_they_go", ["decide"])))
		t.set_night(world.sky.night)


func _run(delta: float) -> void:
	hunt.tick(delta)
	supper.tick(delta)
	fight.tick(delta)
	_keep_ties(delta)
	_no_chat()
	if is_instance_valid(_drums):
		_drum_t -= delta
		if _drum_t <= 0.0:
			_drum_t = 48.0 * 0.158
			sound("drums_feast", _drums.global_position + Vector3.UP, 5.0, 130.0)
	_bark_in -= delta
	if _bark_in <= 0.0:
		_bark_in = 24.0
		if scene == "" and not hud.saying() and not story.in_dialogue():
			if at_step("one_place", ["ride"]) and player.global_position.distance_to(on_plan("kw", 0, 0)) > 110.0:
				_say_one("road")
			elif at_step("left_behind", ["healer", "stools", "things"]) and near_far(on_plan("kw", 0, 0), 60.0):
				_say_one("village")
	for id: String in _going.keys():
		var v := who(id)
		if not is_instance_valid(v) or ((v.global_position - (_going[id] as Vector3)) * Vector3(1, 0, 1)).length() < 1.0:
			_going.erase(id)


func _beat() -> void:
	_keep_yard()
	if yard == null and not near_far(ground(OLD_AT.x, OLD_AT.y), 240.0):
		if not _night.is_empty():
			_keep_forest()
		return
	_all_together()
	_keep_drums()
	_keep_left()
	_keep_stools()
	_keep_fires()
	_keep_living()
	_keep_grey()
	_keep_forest()
	_keep_waiting()
	_keep_stone()
	quests.moved["weaver_caught"] = hunt.at() if hunt.on() else ground(507.0, 645.0)
	_cues()


func _cues() -> void:
	if at_step("one_place", ["ride"]) and near(on_plan("kw", 0.0, 34.0), 13.0) and player.horse != null and scene == "":
		player.dismount()
		return
	if not ready_for_scene():
		return
	if at_step("one_place", ["ride"]) and near(on_plan("kw", 0.0, 33.0), 12.0) and _everybody() and cast.has("d_ntim"):
		play("home", _homecoming)
	elif at_step("one_place", ["table"]) and near(on_plan("yard", 2.0, -2.0), 9.0) and _everybody() and cast.has("nana_asare") and cast.has("afia"):
		play("table", _one_too_many)
	elif at_step("left_behind", ["house"]) and near(on_plan("old", 0.0, 4.4), 2.4):
		play("stools", _the_stools)
	elif at_step("left_behind", ["supper"]) and near(on_plan("old", 1.0, -3.0), 6.5) and cast.has("serwaa"):
		play("supper", _boadus_supper)
	elif at_step("only_story", ["hunt"]) and not hunt.on() and _dark() and near(ground(504.5, 638.0), 13.0) and Companion.of("osei").on and Companion.of("asare").on:
		play("hunt", _the_thread)
	elif at_step("only_story", ["story"]):
		play("caught", caught)
	elif at_step("only_story", ["gun"]) and near(ground(BAOBAB.x, BAOBAB.y), 9.0) and cast.has("nana_asare") and Companion.of("osei").on:
		play("gun", _the_gun)
	elif at_step("visitor", ["back"]) and near(on_plan("yard", 1.4, -5.0), 7.0) and _everybody() and cast.has("man"):
		play("guest", _the_guest)
	elif at_step("visitor", ["out"]) and not supper.on and near(on_plan("yard", 1.0, -1.0), 13.0) and _everybody():
		play("dreams", _dreams_again)
	elif at_step("stool_house", ["fight"]) and not fight.on and _dark() and near(on_plan("old", 0.0, -9.0), 9.5) and _everybody() and cast.has("boadu") and town():
		play("ring", _the_ring)
	elif at_step("when_they_go", ["morning"]) and near(on_plan("yard", 1.4, -2.0), 8.0) and cast.has("kw_yaa"):
		play("shell", _the_shell)


func _dark() -> bool:
	return in_hours(cfg.hunt.hours)


func _clear_set() -> void:
	hunt.clear()
	supper.clear()
	fight.clear()
	_going.clear()
	if is_instance_valid(_mat_):
		_mat_.queue_free()
	_mat_ = null
	if is_instance_valid(_spirit):
		_spirit.queue_free()
	_spirit = null
	if player.seat != null and yard and player.seat in yard.stools:
		player.stand_up(true)
	for id in ["man", "nana_asare", "boadu", "serwaa"]:
		hide_person(id, false)
	_stools_are = ""


func _forget() -> void:
	for n in _night:
		if is_instance_valid(n):
			n.queue_free()
	_night.clear()
	for id: String in _ties:
		if is_instance_valid(_ties[id]):
			_ties[id].queue_free()
	_ties.clear()
	for n in [_drums, _left, yard]:
		if is_instance_valid(n):
			n.queue_free()
	_drums = null
	_left = null
	yard = null
	fight.laid.clear()
	_stools_are = ""


func _small_talk(id: String) -> Dictionary:
	match id:
		"scholar":
			return {"lines": [["I'm quite all right here. One sees more from the road.", "Listen to them in there. Isn't it... No. I'm all right here."][rng.randi() % 2]]}
		"boadu":
			if said(state) == "theirs":
				return {"lines": [["I ask first now. It takes much longer.", "Ama came on Tuesday. She said 'when the yams are in'. So: when the yams are in."][rng.randi() % 2]]}
			if said(state) == "now":
				return {"lines": [["I brought back salt.", "Nobody's come. That's as it should be. ...Would you like some soup? I burn it a little. On purpose."][rng.randi() % 2]]}
		"d_maame":
			if said(state) == "theirs":
				return {"lines": ["One more week. She's nearly got the hang of the rice."]}
	return {}


var _shows := false      # (he has the stone in his hand, at supper)

func _dress(id: String, b: ExplorerBody) -> void:
	match id:
		"boadu":
			b.hold("stone" if _shows and scene != "" or at_step("stool_house", ["fight"]) else "")
		"nana_asare":
			if state.has_flag("pierce_given") and b.outfit.get("costume", "") == "nana_asare":
				pass


## Somebody who lives here is wanted in the story for now.
func _keep_living() -> void:
	var want := {}
	for e: Dictionary in cfg.borrow:
		if at_step(e.quest, e.steps):
			want.merge(e.at)
	for id: String in want:
		var post := _place_of(want[id])
		if cast.has(id):
			if cast[id].stage.is_empty():
				cast[id].post = post
		elif story.by_id.has(id):
			borrow(id, post, _small_talk.bind(id))
	for id: String in cast.keys():
		if cast[id].borrowed and not want.has(id) and cast[id].stage.is_empty():
			give_back(id)


# ---------- What stands about ----------

func _keep_yard() -> void:
	var k := kwaeso()
	var wanted: bool = k != null and state.has_flag("act3_letter") and near_far(on_plan("kw", 0, 0), 230.0 if yard == null else 270.0)
	if wanted and yard == null:
		yard = KinYard.make(self, k, world.mobile)
		yard.hearth = Interactable.new("Sit down by the fire", 2.4, func(_i: Interactable) -> void: Camp.instance.sit())
		yard.add_child(yard.hearth)
		yard.hearth.position = Vector3(KinYard.HEARTH.x + 1.5, 0.7, -KinYard.HEARTH.y + 0.4)
	elif not wanted and yard:
		yard.queue_free()
		yard = null
	if yard:
		yard.hearth.enabled = scene == "" and not supper.on and state.has_flag("table_sat")


## The drums before the hall: the day you come home.
func _keep_drums() -> void:
	var wanted: bool = at_step("one_place", ["ride"]) or scene in ["home", "dawn"]
	if wanted == (_drums != null):
		return
	if not wanted:
		_drums.queue_free()
		_drums = null
		return
	_drums = Node3D.new()
	add_child(_drums)
	_drums.global_position = on_plan("kw", 0.0, 24.6)
	_drums.rotation.y = facing("kw", 0.0, 0.0)
	for e: Array in [["DrumPair", Vector3(0.0, 0, 0.5)], ["DrumTall", Vector3(-0.85, 0, 0.2)], ["DrumSmall", Vector3(0.9, 0, 0.1)]]:
		var d := KinYard.thing(e[0])
		_drums.add_child(d)
		d.position = e[1]
	Structures.collider(_drums, Vector3(1.4, 1.1, 0.7), Vector3(-0.2, 0.55, 0.45))
	_drum_t = 0.2


## The net by the river, half new; the stranger's grave, and his hat until you take it.
func _keep_left() -> void:
	var wanted: bool = state.has_flag("act3_letter")
	if wanted == (_left != null):
		if _left and _left.has_node("Hat"):
			(_left.get_node("Hat") as Node3D).visible = not state.has_flag("thing_hat")
			(_left.get_node("NetPoles") as Node3D).visible = not state.has_flag("thing_net")
		return
	if not wanted:
		_left.queue_free()
		_left = null
		return
	_left = Node3D.new()
	add_child(_left)
	var n := KinYard.thing("NetPoles")
	_left.add_child(n)
	n.global_position = ground(541.5, 599.5)
	n.rotation.y = 0.62
	var g := KinYard.thing("Grave")
	_left.add_child(g)
	g.global_position = ground(556.0, 455.0)
	g.rotation.y = 0.9
	var h := KinYard.thing("Hat")
	h.name = "Hat"
	_left.add_child(h)
	h.global_position = ground(556.0, 455.0) + Vector3(-0.1, 0.20, 0.05)
	h.rotation = Vector3(0.05, 1.1, -0.06)
	n.name = "NetPoles"


## Eleven stools: on their sides before all this, upright while he calls them, out in the ring for the fight.
func _keep_stools(again := false) -> void:
	var t := town()
	if t == null:
		_stools_are = ""
		return
	var want := "lie"
	if at_step("stool_house", ["fight"]) or at_step("when_they_go", ["decide"]):
		want = "ring"
	elif said(state) == "theirs":
		want = "some"
	elif said(state) == "" and state.has_flag("act3_letter"):
		want = "up"
	if want == _stools_are and not again or fight.on:
		return
	_stools_are = want
	match want:
		"ring":
			if state.has_flag("boadu_down"):
				fight.laid.assign(WHOSE)
			fight.set_ring()
		"up":
			t.stools_home(0.0)
		"some":      # (two of them stand in the houses still)
			t.stools_home(1.0, [WHOSE.find("d_maame"), WHOSE.find("d_tawiah")])
		_:
			t.stools_home(1.0)


## Once he has shown you, you see them: a grey thread from each of the dead to whoever pays for them.
func _keep_ties(delta: float) -> void:
	var on_: bool = state != null and state.has_flag("story_told") and not state.has_flag("boadu_down") and not fight.on and scene != "ring" and not supper.on
	_tie_t -= delta
	for id: String in _ties.keys():
		var a := who(id)
		var b := who(KIN[id])
		if not on_ or not is_instance_valid(a) or not is_instance_valid(b) or a.body == null or a.body.is_asleep() or not near_far(a.global_position, 55.0):
			if is_instance_valid(_ties[id]):
				_ties[id].let_go()
			_ties.erase(id)
			continue
		_ties[id].between(a.global_position + Vector3.UP * 1.0 * a.body.scale.y, b.global_position + Vector3.UP * 1.1 * (b.body.scale.y if b.body else 1.0))
	if not on_ or _tie_t > 0.0:
		return
	_tie_t = 0.8
	for id: String in KIN:
		if _ties.has(id):
			continue
		var a := who(id)
		var b := who(KIN[id])
		if is_instance_valid(a) and is_instance_valid(b) and a.body and not a.body.is_asleep() and near_far(a.global_position, 45.0) and a.global_position.distance_to(b.global_position) < 26.0:
			var tie := KinTie.new(KinTie.GREY, 0.007, 0.30)
			add_child(tie)
			_ties[id] = tie


## What comes out of the forest after dark, while the door stands open.
func _keep_forest() -> void:
	_night = _night.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.alive())
	var c: Dictionary = cfg.night
	var open: bool = said(state) == "dawn" or said(state) == "" and state.has_flag("boadu_supper") and not at_step("stool_house", ["fight"])
	var here: bool = open and in_hours(c.hours) and Savanna.forest(player.global_position.x, player.global_position.z) > 0.4 and scene == "" and not hunt.on() and not fight.on and not player.dead
	if not here:
		for n in _night:
			if n is Uninvited and (not in_hours(c.hours) or not near_far(n.global_position, 55.0) or scene != ""):
				n.sink()
			elif n is Creature and not near_far(n.global_position, 90.0):
				n.queue_free()
		return
	_night_t -= 0.4
	if _night_t > 0.0 or _night.size() >= int(c.most_mobile if world.mobile else c.most):
		return
	_night_t = rng.randf_range(float(c.every[0]), float(c.every[1]))
	var a := rng.randf() * TAU
	var r := rng.randf_range(float(c.from[0]), float(c.from[1]))
	var at := ground(player.global_position.x + cos(a) * r, player.global_position.z + sin(a) * r)
	if data.is_water(at.x, at.z) or absf(at.y - player.global_position.y) > 6.0:
		return
	if rng.randf() < float(c.hanging):
		var s: Creature = world.spawn_creature_at("sasabonsam", at) if world.has_method("spawn_creature_at") else (quests.spawn_creature.call("sasabonsam", at, "act4", {}) if quests.spawn_creature.is_valid() else null)
		if s:
			_night.append(s)
			sound("blight_snarl", at + Vector3.UP * 4.0, 0.0, 60.0, 0.8)
		return
	var u := Uninvited.make(self, player, at, yaw_to(at, player.global_position), rng.randi() % 900)
	u.noise.connect(foe_noise.bind(u))
	_night.append(u)


func _keep_waiting() -> void:
	var at_ := Vector3.INF
	if scene == "" and not _dark():
		if at_step("only_story", ["hunt"]) and not hunt.on() and near_far(ground(503.5, 635.0), 30.0):
			at_ = ground(506.5, 641.5)
		elif at_step("stool_house", ["fight"]) and near_far(on_plan("old", 0, -8), 30.0):
			at_ = on_plan("old", 0.0, -14.5)
	_wait.enabled = at_ != Vector3.INF
	if _wait.enabled:
		_wait.global_position = at_ + Vector3.UP * 0.8


func _wait_for_dark() -> void:
	if not ready_for_scene():
		return
	play("wait", func(t: int) -> void:
		var i := await ask(t, lines("dark_wait") if at_step("only_story", ["hunt"]) else ["@- He won't come out while it's light. He's sweeping."], ["Wait until it's dark.", "Not yet."])
		if i == 0:
			await sit_until(20.6, "Night"))


## The stone of Kinship lies on the ground before him, and beats.
func _keep_stone() -> void:
	var wanted: bool = at_step("when_they_go", ["decide"]) and scene != "when"
	if wanted and _stone_model == null:
		_stone_model = KinYard.thing("Stone")
		add_child(_stone_model)
		_stone_model.global_position = on_plan("old", 0.35, -6.9) + Vector3.UP * 0.09
		_stone_model.scale = Vector3.ONE * 2.6
		_stone_model.rotation = Vector3(0.2, 0.7, 1.4)
		var l := OmniLight3D.new()
		l.light_color = Color(0.35, 1.0, 0.55)
		l.omni_range = 3.2
		l.light_energy = 1.0
		l.position.y = 0.12
		_stone_model.add_child(l)
	elif not wanted and _stone_model and scene != "when":
		_stone_model.queue_free()
		_stone_model = null
	_stone.enabled = wanted and scene == ""
	if _stone.enabled:
		_stone.global_position = on_plan("old", 0.35, -6.9) + Vector3.UP * 0.5
		if fmod(Time.get_ticks_msec() * 0.001, 2.4) < 0.42:
			sound("kin_beat", _stone.global_position, -4.0, 26.0)


# ---------- Voices and other small things ----------

const FOE_VOICES := {"lost_wake": ["lost_wake", 0.0], "lost_wail": ["lost_wail", 0.0], "lost_fall": ["lost_fall", 2.0], "lost_reach": ["cast", -14.0], "guard": ["footstep_cloth", -10.0]}

func foe_noise(kind: String, s: Node3D) -> void:
	if not is_instance_valid(s):
		return
	if FOE_VOICES.has(kind):
		sound(FOE_VOICES[kind][0], s.global_position + Vector3.UP * 1.3, FOE_VOICES[kind][1], 50.0, rng.randf_range(0.92, 1.08))
	elif s is BadDream:
		soldier_noise(kind, s)


## One of a list of barks, by somebody who is with you.
func _say_one(kind: String) -> void:
	var pool: Array = cfg.barks[kind]
	for k in 6:
		var got := Story.pick([pool[rng.randi() % pool.size()]])
		if not got.is_empty():
			call_out(got[0])
			return


func bark_with(kind: String, i: int) -> void:
	var got := Story.pick([cfg.barks[kind][mini(i, cfg.barks[kind].size() - 1)]])
	if not got.is_empty():
		call_out(got[0], 4.0)


## One of those who are being made to stand in your way.
func bark_of_the_called(dead: Dictionary) -> void:
	if hud.saying():
		return
	var pool := (cfg.barks.called as Array).filter(func(l: String) -> bool:
		var id := l.get_slice(" ", 0).trim_prefix("@")
		return dead.has(id) and is_instance_valid(dead[id]) and dead[id].hunting())
	if pool.is_empty():
		bark("keeper")
	else:
		var l: String = pool[rng.randi() % pool.size()]
		var id := l.get_slice(" ", 0).trim_prefix("@")
		hud.say(Quests.short_name(cfg.people[id].name), l.substr(id.length() + 2), 0.0)
		dead[id].body.speak(l)


func lines(name_: String) -> Array:
	var f := "Farmgirl" if str(state.hero.get("sex", "male")) == "female" else "Farmboy"
	return (cfg.scenes[name_] as Array).map(func(l: Variant) -> Variant: return (l as String).replace("{farm}", f) if l is String else l)


static var _beam: ShaderMaterial

## A pale light standing over a stool that may be laid down.
static func beam_mat() -> ShaderMaterial:
	if _beam == null:
		_beam = ShaderMaterial.new()
		_beam.shader = load("res://shaders/spatial_kin_beam.gdshader")
	return _beam


## Somebody runs there and stays.
func run_to(id: String, to: Vector3) -> void:
	if cast.has(id):
		cast[id].stage = {"at": to, "yaw": yaw_to(to, on_plan("kw", 0, 0)), "anim": "Idle", "pace": 5.2}
		_going[id] = to


## Everybody who is with you, here and on their feet: a scene that needs them doesn't wait for who is still on the road.
func _gather(places: Dictionary, look: Vector3, anims := {}) -> void:
	for id: String in places:
		var c := Companion.of(id)
		if c == null or not c.on or not is_instance_valid(c.v):
			continue
		var to: Vector3 = places[id]
		stage(id, to, yaw_to(to, look), anims.get(id, "Idle"))
		c.v.process_mode = Node.PROCESS_MODE_INHERIT
		c.v.visible = true
		c.v.body.wake()
		c.v.body.visible = true
		if c.v.global_position.distance_to(to) > 3.0:
			c.v.global_position = to
			c.v.rotation.y = yaw_to(to, look)


func _set_hero(at: Vector3, look: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at + Vector3.UP * 0.05
	player.body.rotation.y = yaw_to(at, look)
	player.yaw = player.body.rotation.y + PI


## Somebody of the act on a stool of the table: at once, behind a dark screen.
func _seat(id: String, i: int) -> void:
	var s := KinYard.seat(kwaeso(), i)
	if cast.has(id):
		move_person(id, s)
		stage(id, s.at, s.yaw, s.anim)
		cast[id].stage["floor"] = true
	else:
		var c := Companion.of(id)
		if c and c.on and is_instance_valid(c.v):
			c.v.global_position = s.at
			c.v.rotation.y = s.yaw
			stage(id, s.at, s.yaw, s.anim)


# ---------- 1. One Place Too Many ----------

func _homecoming(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var mid := on_plan("kw", 0.0, 24.6)
	var out := (on_plan("kw", 0.0, 34.0) - mid).normalized()
	var side := out.cross(Vector3.UP)
	var me := mid + out * 7.4
	_set_hero(ground(me.x, me.z), mid)
	await hud.fade(true, 0.35)
	if not on(t):
		hud.fade(false, 0.2)
		return
	for id: String in cast:      # (everybody in the ring, whoever was still on his way there)
		if str(cast[id].post.get("anim", "")) in ["Dance", "Interact"]:
			move_person(id, cast[id].post)
			cast[id].v.body.wake()
			cast[id].v.body.play(cast[id].post.anim, 0.0)
			cast[id].v.body.anim.seek(rng.randf() * 2.0, true)
	hud.fade(false, 0.7)
	var by := {}
	for e: Array in [["osei", 5.6, 1.5], ["asare", 6.6, 2.8], ["elara", 7.0, -1.7], ["kaizen", 8.4, -3.1]]:
		var p := mid + out * float(e[1]) + side * float(e[2])
		by[e[0]] = ground(p.x, p.z)
	_gather(by, mid)
	cam.shot(mid + out * 6.2 + side * 4.6 + Vector3.UP * 2.3, mid + Vector3.UP * 0.9, 1.6, 52.0, -side * 0.16)
	if not await wait(t, 2.2):
		return
	var l := lines("home")
	if not await talk(t, l.slice(0, 1), {"no_camera": true}):
		return
	cam.done(0.8)
	# Kofi has seen them.
	if cast.has("kw_kofi"):
		var k := mid + out * 3.9 + side * 1.2
		stage("kw_kofi", ground(k.x, k.z), yaw_to(k, by.osei), "Idle", 2.6)
	if cast.has("kw_esi"):
		var k2 := mid + out * 4.0 + side * 2.3
		stage("kw_esi", ground(k2.x, k2.z), yaw_to(k2, by.asare), "Idle", 2.4)
	if not await talk(t, l.slice(1, 7)):
		return
	player.in_conversation = true
	cam.shot(mid + out * 4.6 - side * 3.4 + Vector3.UP * 1.5, mid + Vector3.UP * 1.05 + side * 0.5, 0.9, 44.0, side * 0.14)
	if not await talk(t, l.slice(7, 8), {"no_camera": true}):
		return
	cam.done(0.8)
	if not await talk(t, l.slice(8)):
		return
	state.set_flag("home_seen")


func _one_too_many(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	await hud.fade(true, 0.6)
	if not on(t):
		hud.fade(false, 0.2)
		return
	if in_hours([4.0, 17.3]) or in_hours([22.5, 4.0]):      # (the last hour of the sun)
		world.sky.skip_to(17.3)
		Villager.hour = world.sky.time_of_day
	var table := on_plan("yard", KinYard.TABLE.x, KinYard.TABLE.y)
	for e: Array in [["nana_asare", 6], ["osei", 5], ["asare", 2], ["elara", 0], ["kw_hunter", 3]]:
		_seat(e[0], e[1])
	_gather({"kaizen": on_plan("yard", 2.0, -2.2)}, table)
	move_person("kw_yaa", {"at": on_plan("yard", 5.9, 1.9), "yaw": facing("yard", 20.0), "anim": "Stand_Clasp"})
	stage("kw_yaa", on_plan("yard", 5.9, 1.9), facing("yard", -20.0), "Stand_Clasp")
	var a_at := on_plan("yard", 1.0, 1.0)
	move_person("afia", {"at": a_at, "yaw": yaw_to(a_at, table), "anim": "Idle"})
	stage("afia", a_at, yaw_to(a_at, table), "Idle")
	_set_hero(on_plan("yard", KinYard.TABLE.x, -1.6), table)
	player.sit_on(yard.stools[1])
	await get_tree().create_timer(0.9).timeout
	hud.show_banner("Auntie Yaa's table", "")
	cam.shot(on_plan("yard", 0.7, -3.6) + Vector3.UP * 2.3, table + Vector3.UP * 0.75, 0.0, 50.0, (table - on_plan("yard", 0.7, -3.6)).normalized() * 0.12)
	await hud.fade(false, 0.9)
	if not on(t):
		return
	if not await wait(t, 1.2):
		return
	cam.done(0.8)
	if not await talk(t, lines("table")):
		return
	# And there, at the end of the table, he is.
	player.in_conversation = true
	var n := who("nana_asare")
	var head := n.global_position + Vector3.UP * 1.12
	var fwd := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	cam.shot(head + fwd * 2.3 + Vector3.UP * 0.35 + fwd.cross(Vector3.UP) * 0.5, head, 1.1, 34.0, -fwd * 0.05)
	cam.light_on(head + fwd * 1.3 + Vector3.UP * 0.7, 0.8)
	if not await wait(t, 1.3):
		return
	if not await talk(t, lines("nana").slice(0, 1), {"no_camera": true}):
		return
	cam.done(0.6)
	if not await talk(t, lines("nana").slice(1) + lines("soup")):
		return
	# Seven. And her hair is grey.
	player.in_conversation = true
	var f := who("afia")
	if f:
		var at := f.global_position + Vector3.UP * 1.08
		var way := (player.global_position - f.global_position) * Vector3(1, 0, 1)
		way = way.normalized()
		stage("afia", f.global_position, atan2(way.x, way.z), "Idle")
		cam.shot(at + way * 0.95 + Vector3.UP * 0.20 + way.cross(Vector3.UP) * 0.22, at + Vector3.UP * 0.04, 1.0, 32.0)
		cam.light_on(at + way * 0.8 + Vector3.UP * 0.55, 0.9, Color(1.0, 0.86, 0.68))
	if not await wait(t, 1.8):
		return
	if not await talk(t, lines("hair"), {"no_camera": true}):
		return
	cam.done(0.8)
	player.stand_up(true)
	state.set_flag("table_sat")


# ---------- 2. What They Left Behind ----------

func _the_stools(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var ot := town()
	if ot == null:
		return
	var ring := on_plan("old", 0.0, 6.15)
	cam.shot(on_plan("old", 1.5, 3.5) + Vector3.UP * 2.0, ring + Vector3.UP * 0.3, 1.4, 60.0, Vector3(0, 0.02, 0))
	if not await wait(t, 1.7):
		return
	if not await talk(t, lines("stools"), {"no_camera": true}):
		return
	# You lay one down.
	player.in_conversation = true
	var i := 1
	var s: Node3D = ot.stools[i]
	var from := (on_plan("old", 0.0, 4.0) - s.global_position).normalized()
	_set_hero(level(s.global_position + (ring - s.global_position).normalized() * 0.95), s.global_position)
	cam.shot(ring + Vector3.UP * 1.25 + from * 0.6, s.global_position + Vector3.UP * 0.35, 0.7, 48.0)
	player.body.play_once("PickUp_Table", 0.1, 1.2)
	if not await wait(t, 0.5):
		return
	sound("stool_down", s.global_position, 0.0, 30.0)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(ot):
			ot.lay_stool(i, k * k), 0.0, 1.0, 0.45)
	if not await wait(t, 1.5):
		ot.lay_stool(i, 0.0)
		return
	_set_hero(player.global_position, on_plan("old", 0.0, 2.4))
	cam.shot(on_plan("old", 1.7, 7.4) + Vector3.UP * 1.6, player.global_position + Vector3.UP * 1.2, 0.5, 46.0)
	if not await wait(t, 1.1):
		ot.lay_stool(i, 0.0)
		return
	ot.lay_stool(i, 0.0)
	sound("stool_up", s.global_position, 0.0, 30.0)
	cam.shot(ring + Vector3.UP * 1.0 + from * 0.4, s.global_position + Vector3.UP * 0.30, 0.0, 40.0)
	if not await wait(t, 0.8):
		return
	if not await talk(t, lines("stools_up"), {"no_camera": true}):
		return
	# And somebody stands in the door.
	player.in_conversation = true
	var door := on_plan("old", 0.0, 2.9)
	move_person("boadu", {"at": door, "yaw": yaw_to(door, ring), "anim": "Hands_Behind"})
	stage("boadu", door, yaw_to(door, ring), "Hands_Behind")
	player.body.rotation.y = yaw_to(player.global_position, door)
	cam.done(0.4)
	if not await talk(t, lines("boadu_in")):
		return
	state.set_flag("stools_seen")


func _boadus_supper(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	await hud.fade(true, 0.7)
	if not on(t):
		hud.fade(false, 0.2)
		return
	world.sky.skip_to(18.9 if in_hours([4.0, 18.9]) else 19.6)
	Villager.hour = world.sky.time_of_day
	# On a mat before the door, by the fire.
	var c := on_plan("old", 2.6, -3.4)
	_mat_ = Node3D.new()
	add_child(_mat_)
	_mat_.global_position = c
	_mat_.rotation.y = OLD_TURN
	var m := KinYard.thing("SupperMat")
	_mat_.add_child(m)
	# A bowl of oil hung over them, or nobody sees what he's eating.
	Structures.flame_light(_mat_, Vector3(0.0, 1.95, 0.0), Color(1.0, 0.72, 0.42), 2.1, 7.5)
	var seats: Array[Node3D] = []
	for i in 5:
		var a := TAU * i / 5.0 + 0.35
		var s := KinYard.stool(i + 1)
		_mat_.add_child(s)
		s.position = Vector3(sin(a), 0, cos(a)) * 1.42
		s.rotation.y = a + PI
		s.set_meta("seat_h", KinYard.SEAT_H)
		seats.append(s)
	var put := func(id: String, i: int) -> void:
		var at := seats[i].global_position + seats[i].global_basis.z * 0.09
		var yaw := seats[i].global_rotation.y
		if cast.has(id):
			move_person(id, {"at": at + Vector3.UP * 0.02, "yaw": yaw, "anim": "Sit_Rest"})
			cast[id].stage = {"at": at + Vector3.UP * 0.02, "yaw": yaw, "anim": "Sit_Rest", "floor": true}
		else:
			Companion.of(id).v.global_position = at
			stage(id, at, yaw, "Sit_Rest")
	put.call("boadu", 0)
	put.call("serwaa", 2)
	var with := Companion.party()
	for i in mini(with.size(), 2):
		put.call(with[i].who_id(), [3, 4][i])
	_set_hero(seats[1].global_position + seats[1].global_basis.z * 0.5, c)
	player.sit_on(seats[1])
	await get_tree().create_timer(0.9).timeout
	cam.shot(c + (c - on_plan("old", 0.0, 6.0)).normalized() * 4.4 + Vector3.UP * 1.9, c + Vector3.UP * 0.9, 0.0, 46.0, Vector3(0.05, 0.0, 0.05))
	await hud.fade(false, 0.9)
	if not on(t):
		return
	if not await wait(t, 1.4):
		return
	if not await talk(t, lines("supper").slice(0, 1), {"no_camera": true}):
		return
	cam.done(0.8)
	if not await talk(t, lines("supper").slice(1)):
		return
	player.in_conversation = true
	var b := who("boadu")
	var sits: Dictionary = cast.boadu.stage
	sits.anim = "Sit_Give"
	_shows = true
	sound("kin_beat", b.global_position + Vector3.UP, 2.0, 30.0)
	if not await wait(t, 0.5):
		return
	var hand := _left_hand(b.body)
	var face := (player.global_position - b.global_position).normalized()
	cam.shot(hand + face * 0.72 + Vector3.UP * 0.36, hand + Vector3.UP * -0.05, 0.7, 36.0)
	if not await wait(t, 1.2):
		return
	if not await talk(t, lines("stone").slice(0, 1), {"no_camera": true}):
		return
	_shows = false
	sits.anim = "Sit_Rest"
	cam.done(0.7)
	if not await talk(t, lines("stone").slice(1)):
		return
	# Round the corner of the house, where he doesn't hear.
	await hud.fade(true, 0.5)
	if not on(t):
		hud.fade(false, 0.2)
		return
	player.stand_up(true)
	var by := on_plan("old", 5.9, 1.4)
	var her := on_plan("old", 6.5, 2.4)
	_set_hero(by, her)
	move_person("serwaa", {"at": her, "yaw": yaw_to(her, by), "anim": "Stand_Clasp"})
	stage("serwaa", her, yaw_to(her, by), "Stand_Clasp")
	await get_tree().create_timer(0.3).timeout
	await hud.fade(false, 0.5)
	if not on(t):
		return
	if not await talk(t, lines("aside")):
		return
	await hud.fade(true, 0.5)
	if is_instance_valid(_mat_):
		_mat_.queue_free()
	_mat_ = null
	if on(t):
		state.set_flag("boadu_supper")
	hud.fade(false, 0.7)


static func _left_hand(b: ExplorerBody) -> Vector3:
	var i := b.skeleton.find_bone("LeftHand") if b.skeleton else -1
	return b.skeleton.global_transform * b.skeleton.get_bone_global_pose(i).origin if i >= 0 else b.global_position + Vector3.UP


# ---------- 3. The Only Story He Hasn't Got ----------

func _the_thread(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	hunt.begin()
	var reed := hunt._trail_pts[0]
	var to := hunt._trail_pts[1]
	cam.shot(reed.lerp(to, 0.3) + (to - reed).cross(Vector3.UP).normalized() * 1.5 + Vector3.UP * 0.25, to.lerp(hunt._trail_pts[2], 0.3), 1.0, 44.0, Vector3(0.05, 0, 0))
	sound("thread_hum", to, 2.0, 40.0)
	if not await wait(t, 1.4):
		return
	if not await talk(t, lines("hunt").slice(0, 1), {"no_camera": true}):
		return
	cam.done(0.6)
	if not await talk(t, lines("hunt").slice(1)):
		return
	# He has been sitting there the whole time.
	player.in_conversation = true
	var w := hunt.weaver
	var out := ((player.global_position - w.global_position) * Vector3(1, 0, 1)).normalized()
	w.rotation.y = atan2(-out.x, -out.z)
	player.body.rotation.y = atan2(-out.x, -out.z)
	cam.shot(w.global_position + out * 6.0 + Vector3.UP * 1.5 + out.cross(Vector3.UP) * 1.2, w.global_position + Vector3.UP * 1.75, 0.9, 50.0, Vector3(0, 0.05, 0))
	cam.light_on(w.global_position + out * 3.4 + Vector3.UP * 3.4 + out.cross(Vector3.UP) * 1.2, 4.5, Color(1.0, 0.80, 0.50), 10.0)
	sound("weaver_laugh", w.global_position + Vector3.UP * 2.0, 4.0, 60.0)
	var tw := create_tween()
	tw.tween_property(w, "rear", 1.0, 0.6)
	if not await wait(t, 1.2):
		return
	if not await talk(t, lines("hunt_see"), {"no_camera": true}):
		return
	create_tween().tween_property(w, "rear", 0.0, 0.3)
	cam.done(0.4)
	hunt.run()
	hud.toast("Follow the golden thread. Don't let him out of your sight.", "quest")


## You have him by the foot.
func caught(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var ot := town()
	if ot == null:
		await wait(t, 0.5)
		return
	if not is_instance_valid(hunt.weaver) or hunt.stage != "caught":      # (come back to: a death, a load)
		await hud.fade(true, 0.4)
		if not on(t):
			hud.fade(false, 0.2)
			return
		if not _dark():
			world.sky.skip_to(21.5)
			Villager.hour = world.sky.time_of_day
		hunt.clear()
		hunt.weaver = hunt._make(false)
		hunt._mat = GoldenThread.material(0.012, 1.1)
		hunt.weaver.stand(ot.place(WeaverHunt.SPOT.x, WeaverHunt.SPOT.y, WeaverHunt.HIGH - 1.4), 0.0)
		hunt._up_the_tree()
		hunt.stage = "caught"
	var bough := ot.place(-6.9, 12.24, 11.40)
	var w := hunt.weaver
	player.velocity = Vector3.ZERO
	player.global_position = bough + Vector3.UP * 0.06
	var to := w.global_position + Vector3.UP * 1.6
	player.body.rotation.y = yaw_to(bough, to)
	player.yaw = player.body.rotation.y + PI
	hud.fade(false, 0.5)
	state.set_flag("weaver_caught")
	var out := ((bough - w.global_position) * Vector3(1, 0, 1)).normalized()
	var side := out.cross(Vector3.UP)
	sound("weaver_glad", w.global_position + Vector3.UP * 2.0, 4.0, 60.0)
	create_tween().tween_property(w, "rear", 1.0, 0.8)
	cam.shot(w.global_position + out * 6.4 + side * 1.5 + Vector3.UP * 1.5, w.global_position + Vector3.UP * 1.5, 1.2, 52.0, side * -0.06)
	cam.light_on(w.global_position + out * 3.0 + Vector3.UP * 3.4, 4.5, Color(1.0, 0.80, 0.50), 10.0)
	if not await wait(t, 2.0):
		return
	if not await talk(t, lines("caught"), {"no_camera": true}):
		return
	create_tween().tween_property(w, "rear", 0.25, 0.8)
	# His price: three questions.
	var true_ := 0
	for q: Array in [["ask_west", "west", _west()], ["ask_east", "east", ActTwo.written(state)], ["ask_gold", "gold", ActThree.paid(state)]]:
		var a: Dictionary = cfg.story[q[1]]
		var mine: String = a.get(q[2], a.values()[0])
		var i := await ask_here(t, lines(q[0]), [mine, a.pretty])
		if i < 0:
			return
		true_ += 1 if i == 0 else 0
		var pool: Array = lines("told_true" if i == 0 else "told_pretty")
		if not await talk(t, [pool[["ask_west", "ask_east", "ask_gold"].find(q[0]) % pool.size()]], {"no_camera": true}):
			return
	state.flags["weaver_truth"] = true_
	weigh("weaver", 1 if true_ == 3 else 0)
	if not await talk(t, lines("all_true" if true_ == 3 else ("all_pretty" if true_ == 0 else "some_true")) + lines("ending"), {"no_camera": true}):
		return
	# Somebody has been walking behind you.
	player.in_conversation = true
	var back := _along_the_bough(ot, 2.1)
	_spirit = KinSpirit.come(player, self, back, yaw_to(back, bough))
	_spirit.idle = true
	sound("kin_come", back + Vector3.UP, 0.0, 50.0)
	if not await talk(t, lines("kit").slice(0, 1), {"no_camera": true}):
		return
	player.body.rotation.y = yaw_to(bough, back)
	var way := (back - bough).normalized()
	cam.shot(bough + way * 0.2 + out * 1.0 + Vector3.UP * 1.65, back + Vector3.UP * 1.15, 0.8, 44.0)
	if not await talk(t, lines("kit").slice(1), {"no_camera": true}):
		return
	Skills.grant(state, "n_companion", true)
	hud.show_banner("Spirit Companion", "Tap the oath button when you need him" if story.touch else "Press O when you need him")
	state.set_flag("story_told")
	await hud.fade(true, 1.0)
	if is_instance_valid(_spirit):
		_spirit.queue_free()
	_spirit = null
	if not on(t):
		hud.fade(false, 0.2)
		return
	hunt.clear()
	world.sky.skip_to(6.3)
	Villager.hour = world.sky.time_of_day
	_set_hero(on_plan("old", 1.0, -12.5), on_plan("old", 0.0, -20.0))
	for e: Array in [["osei", 2.3], ["asare", -0.6]]:
		var c := Companion.of(e[0])
		if c and c.on:
			c.v.global_position = on_plan("old", e[1], -11.6)
	await get_tree().create_timer(0.7).timeout
	hud.show_banner("Morning", "")
	await hud.fade(false, 1.0)


## A little way along the low bough from where you stand on it.
func _along_the_bough(ot: OldTown, far: float) -> Vector3:
	var w: Array = ot.tree.walk
	for i in range(w.size() - 1, 0, -1):
		if absf(float(w[i][0]) + 6.9 + far) < 0.8:
			return ot.to_global(Vector3(w[i][0], w[i][1] + 0.05, w[i][2]))
	return ot.place(-6.9 - far, 12.1, 11.35)


## A question whose asker has no body the camera could look at.
func ask_here(t: int, what: Array, options: Array) -> int:
	var got := [-1]
	var ok := await talk(t, what, {"choices": options, "no_camera": true, "on_choice": func(i: int) -> Dictionary:
		got[0] = i
		return {}})
	return got[0] if ok else -1


func _west() -> String:
	return ActThree.instance.west() if ActThree.instance else "maelis"


func _the_gun(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var tree := Vector3(BAOBAB.x, 0, BAOBAB.y)
	var n := who("nana_asare")
	var way := ((n.global_position - tree) * Vector3(1, 0, 1)).normalized()
	var side := way.cross(Vector3.UP)
	var n_at := ground((tree + way * 3.6).x, (tree + way * 3.6).z)
	var o_at := ground((tree + way * 3.9 + side * 1.35).x, (tree + way * 3.9 + side * 1.35).z)
	var a_at := ground((tree + way * 5.6 + side * 1.9).x, (tree + way * 5.6 + side * 1.9).z)
	var me := ground((tree + way * 6.2 - side * 0.5).x, (tree + way * 6.2 - side * 0.5).z)
	stage("nana_asare", n_at, yaw_to(n_at, o_at), "Idle")
	_gather({"osei": o_at, "asare": a_at}, n_at)
	_set_hero(me, n_at)
	if not await wait(t, 0.8):
		return
	if not await talk(t, lines("gun")):
		return
	player.in_conversation = true
	var o := Companion.of("osei")
	o.v.body.set_gun_drawn(true)
	Osei.pierce_look(o.v.body, true)
	stage("osei", o_at, yaw_to(o_at, n_at), "Pistol_Idle")
	n.body.play("Reach_Out", 0.3)
	sound("oath_turn", o_at + Vector3.UP * 1.2, 0.0, 40.0, 0.6)
	var mid := (n_at + o_at) * 0.5 + Vector3.UP * 1.25
	cam.shot(mid + way * 1.9 + Vector3.UP * 0.25, mid, 0.8, 42.0)
	if not await talk(t, lines("gun_given"), {"no_camera": true}):
		o.v.body.set_gun_drawn(false)
		return
	cam.done(0.8)
	o.v.body.set_gun_drawn(false)
	state.set_flag("pierce_given")
	state.set_flag("asare_leopard")
	hud.show_banner("Oathpiercer", "It hits what he means.")
	get_tree().create_timer(5.0, false).timeout.connect(func() -> void:
		hud.toast("Osei's big shot comes sooner and goes deeper now. And Asare has seen a leopard in the grass, and smiled.", "quest"))


# ---------- 4. A Visitor for Supper ----------

func _the_guest(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	await hud.fade(true, 0.5)
	if not on(t):
		hud.fade(false, 0.2)
		return
	if in_hours([3.0, 17.7]):
		world.sky.skip_to(17.7)
		Villager.hour = world.sky.time_of_day
	var table := on_plan("yard", KinYard.TABLE.x, KinYard.TABLE.y)
	_set_hero(on_plan("yard", 0.4, -4.4), on_plan("yard", 0.4, -7.0))
	_gather({"asare": on_plan("yard", -0.7, -4.7), "osei": on_plan("yard", 1.5, -4.2), "elara": on_plan("yard", 2.6, -4.3), "kaizen": on_plan("yard", -1.9, -4.0)}, on_plan("yard", 0.4, -7.0))
	for i in 6:
		var id: String = ["nana_asare", "ato", "d_kwadwo", "d_akosua", "d_ntim", "d_kwaku"][i]
		move_person(id, _spot_named("outside_%d" % i))
	move_person("man", _spot_named("his_seat"))
	for e: Array in [["kw_yaa", 2.3, 1.2, 100.0, "Stand_Clasp"], ["afia", 6.7, 1.1, -150.0, "Idle"], ["kw_hunter", 3.0, 2.0, 60.0, "Idle"], ["kw_ama", 1.0, 2.2, 80.0, "Stand_Clasp"], ["kw_kofi", 7.6, -1.2, -100.0, "Idle"]]:
		var p := {"at": on_plan("yard", e[1], e[2]), "yaw": facing("yard", e[3]), "anim": e[4]}
		if cast.has(e[0]):
			move_person(e[0], p)
			stage(e[0], p.at, p.yaw, p.anim)
	await get_tree().create_timer(0.5).timeout
	await hud.fade(false, 0.7)
	if not on(t):
		return
	if not await talk(t, lines("outside")):
		return
	# And there he sits.
	player.in_conversation = true
	var m := who("man")
	if m == null:
		return
	m.body.wake()
	var head := m.global_position + Vector3.UP * 1.14
	var fwd := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y))
	var side := fwd.cross(Vector3.UP)
	cam.shot(head + fwd * 5.2 + Vector3.UP * 0.9 + side * 1.4, head + Vector3.UP * 0.05, 0.0, 40.0, -fwd * 0.35)
	cam.light_on(head + fwd * 1.4 + Vector3.UP * 0.7, 0.9)
	_set_hero(on_plan("yard", 1.7, -1.7), m.global_position)
	_gather({"osei": on_plan("yard", 2.4, -2.5), "asare": on_plan("yard", 0.8, -2.5), "elara": on_plan("yard", 0.9, -0.9), "kaizen": on_plan("yard", 0.0, -1.8)}, m.global_position)
	if not await wait(t, 2.6):
		return
	var close := func() -> void:
		cam.shot(head + fwd * 1.55 + side * 0.35 + Vector3.UP * 0.12, head + Vector3.UP * 0.02, 0.5, 34.0)
		cam.light_on(head + fwd * 1.1 + side * 0.7 + Vector3.UP * 0.6, 0.8)
	close.call()
	if not await _with_him(t, lines("guest") + lines("scar"), close):
		return
	var i := await ask(t, ["@- He is waiting, with his spoon in the air. He really does want to know."], ["Leave her out of it.", "What do you want?", "Get up. That's his stool."])
	if i < 0:
		return
	state.flags["man_said"] = ["leave", "want", "up"][i]
	if not await _with_him(t, lines(["say_leave", "say_want", "say_up"][i]) + lines("doors"), close):
		return
	# Osei fires. This time he catches it.
	player.in_conversation = true
	var o := Companion.of("osei")
	var o_at := o.v.global_position
	o.v.body.set_gun_drawn(true)
	stage("osei", o_at, yaw_to(o_at, m.global_position), "Pistol_Aim")
	cam.shot(o_at + (head - o_at).normalized() * 1.9 + Vector3.UP * 1.3 + side * -0.5, o_at + Vector3.UP * 1.45, 0.25, 34.0)
	if not await wait(t, 0.9):
		o.v.body.set_gun_drawn(false)
		return
	o.v.body.play_once("Pistol_Shoot", 0.04)
	var muzzle: Vector3 = o.v.body.muzzle_position()
	(o as Osei)._flash_at(muzzle, Osei.SOUL)
	sound("rifle_soul", muzzle, 6.0, 260.0)
	if player.fx:
		player.fx.streak(muzzle, head + fwd * 0.42, Osei.SOUL)
	if not await wait(t, 0.12):
		o.v.body.set_gun_drawn(false)
		return
	m.body.cancel_action()
	m.body.upper_pose = "Reach_Out"
	m.body.upper_time = 0.62
	sound("two_fingers", head, 4.0, 80.0)
	cam.shot(head + fwd * 1.25 - side * 0.35 + Vector3.UP * 0.10, head + fwd * 0.25, 0.0, 34.0)
	cam.light_on(head + fwd * 0.55, 1.1, Osei.SOUL)
	if player.fx:
		player.fx.ring(head + fwd * 0.45, 0.8, Color(Osei.SOUL, 0.9))
	if not await wait(t, 1.7):
		o.v.body.set_gun_drawn(false)
		m.body.upper_pose = ""
		return
	o.v.body.set_gun_drawn(false)
	stage("osei", o_at, yaw_to(o_at, m.global_position), "Idle")
	m.body.upper_pose = ""
	if not await _with_him(t, lines("caught_it") + lines("dreams"), close):
		return
	state.set_flag("guest_met")
	if not await _the_dreams(t):
		return


## Let out into the yard: once, or again after a death.
func _the_dreams(t: int) -> bool:
	player.in_conversation = true
	sound("page_turn", player.global_position + Vector3.UP, 4.0, 40.0)
	cam.shot(on_plan("yard", 2.6, -8.6) + Vector3.UP * 3.4, on_plan("yard", -0.4, -1.4) + Vector3.UP * 0.8, 0.5, 58.0, Vector3(0, 0.05, 0))
	if not await wait(t, 0.5):
		return false
	supper.let_out()
	if not await wait(t, 0.7):
		return false
	# One after the other: you know all three.
	var from := player.global_position + Vector3.UP * 1.5
	for b: BadDream in supper.dreams.duplicate():
		if not is_instance_valid(b):
			continue
		var d := ((from - b.global_position) * Vector3(1, 0, 1)).normalized()
		var tall := b.body.scale.y
		cam.shot(b.global_position + d * 3.2 * tall + d.cross(Vector3.UP) * 0.7 + Vector3.UP * 0.8, b.global_position + Vector3.UP * 1.3 * tall, 0.0, 46.0, -d * 0.25)
		if not await wait(t, 1.15):
			return false
	cam.shot(on_plan("yard", 2.6, -8.0) + Vector3.UP * 2.6, on_plan("yard", -0.2, -1.8) + Vector3.UP * 0.9, 0.0, 56.0, Vector3(0, 0.04, 0))
	if not await talk(t, lines("shades"), {"no_camera": true}):
		return false
	cam.done(0.5)
	supper.begin()
	return true


func _dreams_again(t: int) -> void:
	player.in_conversation = true
	supper.clear()
	for e: Array in [["kw_yaa", 2.3, 1.2, 100.0], ["afia", 6.7, 1.1, -150.0], ["kw_hunter", 3.0, 2.0, 60.0], ["kw_ama", 1.0, 2.2, 80.0], ["kw_kofi", 7.6, -1.2, -100.0]]:
		if cast.has(e[0]):
			stage(e[0], on_plan("yard", e[1], e[2]), facing("yard", e[3]), "Idle")
			cast[e[0]].v.global_position = on_plan("yard", e[1], e[2])
	if not await _the_dreams(t):
		return


## A talk with him: his face when he speaks, theirs when they do.
func _with_him(t: int, what: Array, close: Callable) -> bool:
	for l: Variant in Story.pick(what):
		var his: bool = (l as String).begins_with("@man")
		if his:
			close.call()
		else:
			cam.done(0.35)
		if not await talk(t, [l], {"no_camera": his}):
			return false
		player.in_conversation = true
	return true


## Those who wouldn't come in do: they stand between him and theirs.
func dead_come_in() -> void:
	for i in 4:
		var id: String = ["nana_asare", "d_kwadwo", "d_akosua", "ato"][i]
		if cast.has(id):
			var s := _spot_named("inside_%d" % i)
			stage(id, s.at, s.yaw, s.anim, 3.4)


func he_leaves(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var m := who("man")
	supper.fold()
	sound("page_turn", player.global_position + Vector3.UP, 5.0, 60.0, 0.8)
	if m:
		m.body.wake()
		var up := on_plan("yard", 5.6, -2.0)
		move_person("man", {"at": up, "yaw": yaw_to(up, player.global_position), "anim": "Hands_Behind"})
		stage("man", up, yaw_to(up, player.global_position), "Hands_Behind")
		var head := up + Vector3.UP * 1.68
		var fwd := ((player.global_position - up) * Vector3(1, 0, 1)).normalized()
		player.body.rotation.y = atan2(-fwd.x, -fwd.z)
		cam.shot(head + fwd * 2.0 + fwd.cross(Vector3.UP) * 0.4 + Vector3.UP * 0.05, head - Vector3.UP * 0.08, 0.6, 36.0, -fwd * 0.05)
		cam.light_on(head + fwd * 1.3 + Vector3.UP * 0.5, 0.8)
	if not await wait(t, 1.0):
		return
	if not await talk(t, lines("leaves"), {"no_camera": true}):
		return
	player.in_conversation = true
	hud.fade(true, 0.06)
	sound("boy_goes", player.global_position + Vector3.UP, 4.0, 200.0, 0.8)
	if not await wait(t, 0.4):
		hud.fade(false, 0.2)
		return
	hide_person("man", true)
	var mid := on_plan("yard", 0.6, -2.0)
	for e: Array in [["kw_yaa", 0.2, -3.4], ["afia", -0.4, -3.0]]:
		if cast.has(e[0]):
			var p := on_plan("yard", e[1], e[2])
			move_person(e[0], {"at": p, "yaw": yaw_to(p, mid), "anim": "Idle"})
			stage(e[0], p, yaw_to(p, mid), "Idle")
	hud.fade(false, 0.6)
	cam.done(0.6)
	if not await talk(t, lines("gone")):
		return
	let_go_of("man")
	state.set_flag("yard_empty")


# ---------- 5. The Stool House ----------

func _the_ring(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var again := state.has_flag("ring_seen")
	fight.clear()
	fight.set_ring()
	var b := who("boadu")
	var at := on_plan("old", 0.0, -5.6)
	move_person("boadu", {"at": at, "yaw": facing("old", 180.0), "anim": "Hands_Behind"})
	stage("boadu", at, facing("old", 180.0), "Hands_Behind")
	_set_hero(on_plan("old", 0.0, -12.2), at)
	_gather({"osei": on_plan("old", 2.2, -12.8), "asare": on_plan("old", -2.2, -12.8), "elara": on_plan("old", 1.2, -13.8), "kaizen": on_plan("old", -1.2, -13.9)}, at)
	cam.shot(on_plan("old", 7.4, -16.4) + Vector3.UP * 5.2, on_plan("old", -0.4, -5.6) + Vector3.UP * 0.8, 1.8 if not again else 0.8, 54.0, Vector3(0.0, -0.04, 0.0))
	if not await wait(t, 2.6 if not again else 1.0):
		return
	cam.done(1.0)
	if not await talk(t, lines("ring") if not again else lines("again") + [lines("ring")[-1]]):
		return
	state.set_flag("ring_seen")
	b.body.play_once("Fist_Raise", 0.2, 1.0)
	if not await talk(t, lines("ring_come"), {"no_camera": true}):
		return
	fight.begin()


## The grandfather's stool is Osei's to lay down.
func nana_lets_go(t: int) -> void:
	player.in_conversation = true
	var ot := town()
	if ot == null:
		return
	var i := WHOSE.find("nana_asare")
	var s: Node3D = ot.stools[i]
	var out := (s.global_position - on_plan("old", 0, -8)).normalized()
	var n_at := level(s.global_position + out * 1.0)
	if not cast.has("nana_asare"):
		_bring("nana_asare", {"at": n_at, "yaw": yaw_to(n_at, on_plan("old", 0, -8)), "anim": "Idle"})
		cast.nana_asare.v.body.wake()
	move_person("nana_asare", {"at": n_at, "yaw": yaw_to(n_at, on_plan("old", 0, -8)), "anim": "Idle"})
	stage("nana_asare", n_at, yaw_to(n_at, on_plan("old", 0, -8)), "Idle")
	var o_at := level(s.global_position - out * 1.1)
	_gather({"osei": o_at, "asare": level(s.global_position - out * 1.6 + out.cross(Vector3.UP) * 1.5)}, n_at)
	var o := Companion.of("osei")
	o.v.global_position = o_at
	o.v.body.set_gun_drawn(true)
	stage("osei", o_at, yaw_to(o_at, n_at), "Pistol_Idle")
	if not await talk(t, cfg.nana_lets_go):
		o.v.body.set_gun_drawn(false)
		return
	o.v.body.set_gun_drawn(false)
	player.in_conversation = true
	cam.shot(s.global_position - out * 1.4 + out.cross(Vector3.UP) * 1.9 + Vector3.UP * 1.3, s.global_position + Vector3.UP * 0.35, 0.6, 44.0)
	o.v.body.play_once("PickUp_Table", 0.1, 1.1)
	if not await wait(t, 0.5):
		return
	sound("stool_down", s.global_position, 2.0, 60.0)
	create_tween().tween_method(func(k: float) -> void:
		if is_instance_valid(ot):
			ot.lay_stool(i, k * k), 0.0, 1.0, 0.45)
	if not await wait(t, 1.3):
		return
	fight.nana_laid()
	var e := edge_spot("nana_asare")
	cast.nana_asare.post = {"at": e.at, "yaw": e.yaw, "anim": "Idle"}
	# He has only her left, and he shouts for everybody.
	var b := who("boadu")
	cam.done(0.6)
	if not await talk(t, lines("forgotten").slice(0, 1)):
		return
	player.in_conversation = true
	b.body.play_once("Fist_Raise", 0.15, 0.9)
	cam.shot(on_plan("old", 2.0, -2.0) + Vector3.UP * 2.2, on_plan("old", -3.0, -20.0) + Vector3.UP * 2.0, 0.8, 60.0)
	sound("lost_feet", on_plan("old", 0, -22.0), 8.0, 160.0)
	if not await wait(t, 2.4):
		return
	if not await talk(t, lines("forgotten").slice(1, 2), {"no_camera": true}):
		return
	cam.done(0.8)
	if not await talk(t, lines("forgotten").slice(2)):
		return
	fight.call_the_lost()


func last_stool(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	player.health = maxf(player.health, player.max_health * 0.5)
	var ot := town()
	if ot == null:
		return
	var i := WHOSE.find("serwaa")
	var s: Node3D = ot.stools[i]
	var mid := on_plan("old", 0, -8)
	var inn := (mid - s.global_position).normalized()
	var b_at := level(s.global_position + inn * 0.95)
	await hud.fade(true, 0.4)
	if not on(t):
		hud.fade(false, 0.2)
		return
	move_person("boadu", {"at": b_at, "yaw": atan2(inn.x, inn.z), "anim": "Idle"})
	stage("boadu", b_at, atan2(inn.x, inn.z), "Idle")
	var b := who("boadu")
	b.body.upper_pose = "Reach_Out"
	b.body.upper_time = 0.5
	var h := level(s.global_position + inn * 3.6)
	_set_hero(h, s.global_position)
	var side := inn.cross(Vector3.UP)
	_gather({"osei": level(h + side * 1.6 + inn * 0.5), "asare": level(h + side * 2.9 + inn * 0.9), "elara": level(h - side * 1.5 + inn * 0.4), "kaizen": level(h - side * 2.8 + inn * 0.2)}, s.global_position)
	var w_at := level(s.global_position - inn * 1.1 + side * 0.9)
	move_person("serwaa", {"at": w_at, "yaw": yaw_to(w_at, b_at), "anim": "Stand_Clasp"})
	stage("serwaa", w_at, yaw_to(w_at, b_at), "Stand_Clasp")
	cam.shot(h + Vector3.UP * 1.7 + side * 1.3, b_at + Vector3.UP * 1.1, 0.0, 44.0, -inn * 0.08)
	hud.fade(false, 0.8)
	if not await wait(t, 1.8):
		return
	if not await talk(t, lines("last").slice(0, 1), {"no_camera": true}):
		return
	cam.done(0.6)
	if not await talk(t, lines("last").slice(1, 5)):
		return
	b.body.upper_pose = ""
	stage("boadu", b_at, yaw_to(b_at, w_at), "Idle")
	if not await talk(t, lines("last").slice(5)):
		return
	player.in_conversation = true
	stage("boadu", b_at, yaw_to(b_at, w_at), "Yield")
	cam.shot(b_at + inn * 2.0 + side * 1.2 + Vector3.UP * 1.2, b_at + Vector3.UP * 0.5, 0.8, 42.0)
	sound("kin_beat", b_at, 2.0, 40.0)
	if not await wait(t, 1.4):
		return
	if not await talk(t, lines("sits"), {"no_camera": true}):
		return
	# She lays it down herself.
	sound("stool_down", s.global_position, 0.0, 50.0)
	create_tween().tween_method(func(k: float) -> void:
		if is_instance_valid(ot):
			ot.lay_stool(i, k * k), 0.0, 1.0, 0.6)
	fight.laid.assign(WHOSE)
	if not await wait(t, 1.0):
		return
	if not await talk(t, lines("drain"), {"no_camera": true}):
		return
	cam.done(0.8)
	Skills.grant(state, "n_drain", true)
	hud.show_banner("Life Drain", "What they lose comes to you.")
	for id: String in fight.dead:
		if is_instance_valid(fight.dead[id]):
			fight.dead[id].queue_free()
	fight.dead.clear()
	state.set_flag("boadu_down")


# ---------- 6. When Do They Go? ----------

func _when(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var mid := on_plan("old", 0.0, -8.0)
	_set_hero(on_plan("old", 0.3, -8.2), on_plan("old", 0.0, -4.0))
	player.body.play_once("PickUp_Table", 0.1, 1.2)
	if _stone_model:
		_stone_model.visible = false
	player.body.hold("stone")
	_gather({"osei": on_plan("old", 2.3, -9.6), "asare": on_plan("old", 3.4, -8.6), "elara": on_plan("old", -2.0, -9.8), "kaizen": on_plan("old", -3.3, -9.0)}, mid)
	sound("kin_beat", mid + Vector3.UP, 4.0, 40.0)
	cam.shot(on_plan("old", 4.8, -14.6) + Vector3.UP * 3.4, on_plan("old", -0.4, -6.2) + Vector3.UP * 0.9, 1.4, 58.0, Vector3(0, -0.03, 0))
	if not await wait(t, 1.8):
		player.body.hold("")
		return
	var i := await ask_here(t, lines("ask"), ["Now.", "At dawn.", "That's for them to say.", "Not yet."])
	player.body.hold("")
	if i < 0 or i > 2:
		cam.done(0.6)
		if _stone_model:
			_stone_model.visible = true
		return
	var what: String = ["now", "dawn", "theirs"][i]
	player.in_conversation = true
	sound("drum_one", mid + Vector3.UP, 6.0, 80.0)
	var ok := false
	match what:
		"now":
			ok = await _they_go_now(t)
		"dawn":
			ok = await _one_evening(t)
		"theirs":
			ok = await _they_say(t)
	if not ok:
		if _stone_model:
			_stone_model.visible = true
		return
	weigh("kinship", {"now": 0, "dawn": -1, "theirs": 2}[what])
	state.flags["kinship"] = what
	state.flags["kin_day"] = int(world.sky.day)
	if what == "dawn":
		state.set_flag("white_streak")
		state.apply_stats()
	state.changed.emit()
	await hud.fade(true, 0.8)
	if not on(t):
		hud.fade(false, 0.2)
		return
	world.sky.hold_at = INF
	world.sky.skip_to(7.2)
	Villager.hour = world.sky.time_of_day
	for id: String in WHOSE + ["boadu"]:
		let_go_of(id)
	if _stone_model:
		_stone_model.queue_free()
		_stone_model = null
	_stools_are = ""
	quests.nudge()
	if what == "now":
		state.flags["asare_away"] = int(world.sky.day)      # (until tomorrow)
	_set_hero(on_plan("kw", 180.0, 27.0), on_plan("yard", 1.0, 0.0))
	for c in Companion.party():
		c.v.global_position = on_plan("kw", 180.0 + 5.0 * (Companion.party().find(c) - 1.5), 25.6)
	await world.streamer.load_around(player.global_position)
	await get_tree().create_timer(0.8).timeout
	hud.show_banner(cfg.settled[what][0], cfg.settled[what][1])
	await hud.fade(false, 1.0)


## They go out one after the other, like lights.
func _go_out(t: int, ids: Array, gap := 0.45) -> bool:
	for id: String in ids:
		var v := who(id)
		if is_instance_valid(v):
			if player.fx:
				player.fx.hit(v.global_position + Vector3.UP, Vector3.UP, "smoke", 0.3)
				player.fx.ring(v.global_position + Vector3.UP * 0.9, 0.9, Color(GREEN, 0.7))
			sound("stool_down", v.global_position, -8.0, 40.0, rng.randf_range(0.9, 1.1))
			hide_person(id, true)
		if not await wait(t, gap):
			return false
	return true


func _they_go_now(t: int) -> bool:
	var l := lines("ans_now")
	if not await talk(t, l.slice(0, 1), {"no_camera": true}):
		return false
	cam.done(0.6)
	if not await talk(t, l.slice(1)):
		return false
	player.in_conversation = true
	cam.shot(on_plan("old", 6.4, -15.8) + Vector3.UP * 4.6, on_plan("old", 0.0, -7.0) + Vector3.UP * 0.6, 0.8, 60.0)
	if not await _go_out(t, ["d_akosua", "d_kwadwo", "d_ntim", "d_kwaku", "d_kwesi", "d_rafi", "d_maame", "d_tawiah", "ato", "nana_asare"]):
		return false
	cam.done(0.8)
	var b := lines("ans_now_2")
	if not await talk(t, b.slice(0, 2)):
		return false
	if not await _go_out(t, ["serwaa"], 1.6):
		return false
	return await talk(t, b.slice(2))


func _one_evening(t: int) -> bool:
	cam.done(0.6)
	if not await talk(t, lines("ans_dawn")):
		return false
	player.in_conversation = true
	await hud.fade(true, 0.8)
	if not on(t):
		hud.fade(false, 0.2)
		return false
	# The round drums before the hall again, and everybody.
	scene = "dawn"
	world.sky.skip_to(23.4)
	world.sky.hold_at = INF
	Villager.hour = world.sky.time_of_day
	var mid := on_plan("kw", 0.0, 24.6)
	var out := (on_plan("kw", 0.0, 34.0) - mid).normalized()
	var side := out.cross(Vector3.UP)
	_set_hero(ground((mid + out * 6.4).x, (mid + out * 6.4).z), mid)
	await world.streamer.load_around(player.global_position)
	_keep_yard()
	_keep_drums()
	var ring := ["serwaa", "boadu", "d_akosua", "d_ntim", "d_kwaku", "d_maame", "d_kwadwo", "ato", "nana_asare"]
	for i in ring.size():
		var s := _spot_named("dance_%d" % i)
		if not cast.has(ring[i]):
			_bring(ring[i], s)
		move_person(ring[i], s)
		stage(ring[i], s.at, s.yaw, s.anim)
		if who(ring[i]):
			who(ring[i]).body.wake()
	for e: Array in [["kw_kofi", -4.4, -1.0], ["kw_esi", -4.2, 0.4], ["kw_yaw", 0.0, -1.3], ["kw_chief", -4.6, 2.0], ["kw_abena", -3.9, -2.4]]:
		var p := ground((mid + side * float(e[1]) + out * float(e[2])).x, (mid + side * float(e[1]) + out * float(e[2])).z)
		if not cast.has(e[0]) and story.by_id.has(e[0]):
			borrow(e[0], {"at": p, "yaw": yaw_to(p, mid), "anim": "Dance"})
		if cast.has(e[0]):
			move_person(e[0], {"at": p, "yaw": yaw_to(p, mid), "anim": "Interact" if e[0] == "kw_yaw" else "Dance"})
			stage(e[0], p, yaw_to(p, mid), "Interact" if e[0] == "kw_yaw" else "Dance")
			who(e[0]).body.wake()
	_gather({"osei": ground((mid + out * 5.0 + side * 2.6).x, (mid + out * 5.0 + side * 2.6).z), "asare": ground((mid + out * 4.4 + side * 3.9).x, (mid + out * 4.4 + side * 3.9).z), "elara": ground((mid + out * 5.2 - side * 2.0).x, (mid + out * 5.2 - side * 2.0).z), "kaizen": ground((mid + out * 6.8 - side * 3.4).x, (mid + out * 6.8 - side * 3.4).z)}, mid, {"elara": "Dance", "osei": "Dance"})
	await get_tree().create_timer(0.8).timeout
	cam.shot(mid + out * 6.8 + side * 5.2 + Vector3.UP * 2.6, mid + Vector3.UP * 0.9, 0.0, 54.0, -side * 0.2)
	hud.show_banner("One evening", "")
	await hud.fade(false, 1.0)
	if not on(t):
		return false
	if not await wait(t, 2.6):
		return false
	var l := lines("dawn_hall")
	if not await talk(t, l.slice(0, 1), {"no_camera": true}):
		return false
	cam.done(0.8)
	if not await talk(t, l.slice(1, 2)):
		return false
	cam.shot(mid + out * 4.2 - side * 3.6 + Vector3.UP * 1.6, mid + Vector3.UP * 1.0, 1.0, 46.0, side * 0.12)
	if not await talk(t, l.slice(2), {"no_camera": true}):
		return false
	# And then the sky is grey.
	await hud.fade(true, 1.0)
	if not on(t):
		hud.fade(false, 0.2)
		return false
	if is_instance_valid(_drums):
		_drums.queue_free()
		_drums = null
	scene = "when"
	world.sky.skip_to(5.5)
	Villager.hour = world.sky.time_of_day
	for i in ring.size():
		var s := _spot_named("dance_%d" % i)
		stage(ring[i], s.at, yaw_to(s.at, player.global_position), "Idle")
	for id in ["kw_kofi", "kw_esi", "kw_yaw", "kw_chief", "kw_abena"]:
		if cast.has(id):
			cast[id].stage["anim"] = "Idle"
	_gather({"osei": ground((mid + out * 4.4 + side * 1.7).x, (mid + out * 4.4 + side * 1.7).z), "asare": ground((mid + out * 4.6 + side * 2.9).x, (mid + out * 4.6 + side * 2.9).z)}, mid)
	await get_tree().create_timer(0.8).timeout
	await hud.fade(false, 1.2)
	if not on(t):
		return false
	var d := lines("dawn_door")
	if not await talk(t, d.slice(0, 1), {"no_camera": true}):
		return false
	if not await _go_out(t, ["d_akosua", "d_ntim", "d_kwaku", "d_maame", "d_kwadwo", "ato"], 0.35):
		return false
	if not await talk(t, d.slice(1, 2)):
		return false
	if not await _go_out(t, ["nana_asare"], 1.2):
		return false
	if not await talk(t, d.slice(2, 3)):
		return false
	player.in_conversation = true
	# He goes out of the door with her.
	var away := mid - side * 16.0 + out * 3.0
	for e: Array in [["boadu", 0.0], ["serwaa", 0.75]]:
		if cast.has(e[0]):
			var p := ground((away + out * float(e[1])).x, (away + out * float(e[1])).z)
			stage(e[0], p, yaw_to(who(e[0]).global_position, p), "Idle", 1.15)
	cam.shot(mid + side * 4.6 + out * 2.4 + Vector3.UP * 1.5, mid - side * 5.0 + out * 1.0 + Vector3.UP * 1.1, 1.0, 40.0)
	if not await wait(t, 2.6):
		return false
	if not await talk(t, d.slice(3), {"no_camera": true}):
		return false
	if not await _go_out(t, ["boadu", "serwaa"], 0.05):
		return false
	cam.done(0.8)
	state.set_flag("white_streak")
	state.apply_stats()
	state.changed.emit()
	return await talk(t, lines("dawn_cost"))


func _they_say(t: int) -> bool:
	cam.done(0.6)
	if cast.has("kw_esi") == false and story.by_id.has("kw_esi"):
		var p := on_plan("old", -7.2, -7.0)
		borrow("kw_esi", {"at": p, "yaw": yaw_to(p, edge_spot("d_maame").at), "anim": "Stand_Clasp"})
		move_person("kw_esi", cast.kw_esi.post)
		stage("kw_esi", p, yaw_to(p, on_plan("old", 0, -8)), "Stand_Clasp")
		who("kw_esi").body.wake()
	if not await talk(t, lines("ans_theirs")):
		return false
	player.in_conversation = true
	var l := lines("ans_theirs_2")
	if not await talk(t, l.slice(0, 1)):
		return false
	for id in ["osei", "asare"]:
		var c := Companion.of(id)
		if c and c.on:
			stage(id, c.v.global_position, yaw_to(edge_spot("nana_asare").at, c.v.global_position), "Hands_Behind")
	cam.shot(on_plan("old", 1.0, -13.4) + Vector3.UP * 1.7, on_plan("old", 3.0, -8.6) + Vector3.UP * 1.3, 0.8, 44.0)
	if not await _go_out(t, ["nana_asare"], 2.0):
		return false
	if not await talk(t, l.slice(1, 2), {"no_camera": true}):
		return false
	if not await _go_out(t, ["d_kwadwo", "d_akosua", "d_ntim", "d_kwaku", "d_kwesi", "d_rafi", "ato"], 0.4):
		return false
	cam.done(0.8)
	return await talk(t, l.slice(2))


func _the_shell(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var w := said(state)
	var table := on_plan("yard", KinYard.TABLE.x, KinYard.TABLE.y)
	var y_at := on_plan("yard", 2.4, 1.0)
	stage("kw_yaa", y_at, yaw_to(y_at, on_plan("yard", 1.6, -1.8)), "Stand_Clasp")
	stage("scholar", on_plan("yard", 0.2, -4.4), yaw_to(on_plan("yard", 0.2, -4.4), table), "Staff_Idle")
	_gather({"osei": on_plan("yard", 3.2, -2.3), "asare": on_plan("yard", 0.4, -2.0), "elara": on_plan("yard", 0.6, -0.6), "kaizen": on_plan("yard", 4.7, -2.6)}, table)
	if not await talk(t, lines("shell_" + (w if w != "" else "now"))):
		return
	if w == "theirs":
		state.add_item("groundnut_soup", 3)
		state.add_item("elixir", 1)
		state.add_coins(120)
	player.in_conversation = true
	var s := KinYard.thing("Shell")
	add_child(s)
	s.global_position = on_plan("yard", KinYard.TABLE.x - 0.30, KinYard.TABLE.y - 0.40) + Vector3.UP * 0.70
	s.rotation = Vector3(0.1, facing("yard", 118.0), 0.0)
	s.scale = Vector3.ONE * 1.35
	var l := lines("shell")
	var from := on_plan("yard", KinYard.TABLE.x - 0.7, KinYard.TABLE.y - 1.25)
	cam.shot(from + Vector3.UP * 1.2, s.global_position + Vector3.UP * -0.02, 0.9, 27.0, Vector3(0, -0.02, 0))
	if not await talk(t, l.slice(0, 2), {"no_camera": true}):
		s.queue_free()
		return
	cam.done(0.7)
	if not await talk(t, l.slice(2, 3)):
		s.queue_free()
		return
	player.in_conversation = true
	sound("shell_bell", player.global_position + Vector3.UP * 1.5, 6.0, 20.0)
	if not await talk(t, l.slice(3, 4), {"no_camera": true}):
		s.queue_free()
		return
	if not await talk(t, l.slice(4)):
		s.queue_free()
		return
	state.set_flag("act4_shell")
	if w == "now":
		var a := Companion.of("asare")
		if a and a.on:
			a.settle(true)
	get_tree().create_timer(20.0, false).timeout.connect(func() -> void:
		if is_instance_valid(s):
			s.queue_free())
	await get_tree().create_timer(1.6, false).timeout
	hud.show_banner("The end of Act Four", "The Drowned Coast. Somebody is ringing.")
	await get_tree().create_timer(6.0, false).timeout
	hud.toast("The story goes on in a later version. Until then the forest is yours to wander, by day.", "quest")
