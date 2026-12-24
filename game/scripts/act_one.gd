class_name ActOne
extends Node3D
## The second half of Act 1, "The Law": the people in it, where they are at each step of its six
## quests (tools/content/act1_law.py), and the scenes between the steps. Lines, places and
## numbers: data/act_one.json. Design: design/narrative/act-1-the-law.md.
##
## The long scenes have scripts of their own: RollCall (the night the forty are let go),
## ValcourtWays (the book, the pay, the captain) and IronCrown (Lord Odran, and who wears it).
##
## A scene here is a coroutine that is given the number of its take. A death, a load or walking
## off cuts it: every wait then answers false and it returns. What has happened is kept in the
## story flags only, so a scene that was cut begins again when you come back to its place.

static var instance: ActOne

const GOLD := Color(1.0, 0.72, 0.3)

var world: Node
var data: WorldData
var player: Player
var story: Story
var state: GameState
var hud: Hud
var quests: Quests
var cfg: Dictionary = {}
var cast := {}                # id -> Person: whoever is in the world just now
var bird: Falcon
var mews: OldMews
var roll: RollCall
var ways: ValcourtWays
var crown: IronCrown
## The scene that is being played ("" = none).
var scene := ""
var cam: SceneCamera
var _take := 0
var _check := 0.0
var _epoch := -1
var _looks := {}              # Cast's constants, by name
var _riders: Array[Soldier] = []
var _wave: Array = []         # waves of light on their way: [node, direction, how far it has run]
var rng := RandomNumberGenerator.new()


## Somebody in the story, and where it has them.
class Person:
	var id := ""
	var v: Villager
	## Where the quest wants them: {"at": Vector3, "yaw": radians, "anim": clip}.
	var post := {}
	## Where a scene wants them for now, instead ({} = nowhere).
	var stage := {}
	## Going away for good: this way, until nobody sees them.
	var off := Vector3.INF
	var speed := 0.0
	var pace := 1.4
	var staff := false
	var gone := 0.0
	## Lives here anyway; a scene has only borrowed them.
	var borrowed := false
	var hidden := false
	## Held up on the way there (a door that opens towards them, a bench): for how long.
	var stuck := 0.0
	var nearest := INF
	var goal := Vector3.INF


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node) -> void:
	world = w
	data = w.data
	player = w.player
	story = w.story
	state = w.state
	hud = w.hud
	quests = w.quests
	rng.randomize()
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/act_one.json"))
	_looks = (load("res://scripts/cast.gd") as Script).get_script_constant_map()
	cam = SceneCamera.make(self, player)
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
	quests.quest_event.connect(_on_event)
	player.died.connect(cut)
	_epoch = RegionStore.epoch


# ---------- Small things the scenes use ----------

func at_step(quest: String, steps: Array) -> bool:
	return quests.at_step(quest, steps)


func lines(name: String) -> Array:
	return cfg.scenes[name]


## Has this quest been finished?
func done(quest: String) -> bool:
	return quests.q.has(quest) and quests.q[quest].state == "completed"


func near(at: Vector3, r: float) -> bool:
	return ((player.global_position - at) * Vector3(1, 0, 1)).length() < r and absf(player.global_position.y - at.y) < 6.0


## Free to be spoken to: on your feet, not talking, nobody after you.
func ready_for_scene() -> bool:
	return scene == "" and not player.dead and player.horse == null and not player.in_conversation and not story.in_dialogue() and player.controller == null and player.brawl.is_empty()


## How the hidden score of the oath stands: every choice that counts is kept with its weight.
func weigh(what: String, by: int) -> void:
	var o: Dictionary = state.flags.get("oath", {"score": 0, "choices": {}})
	if not o.has("choices"):
		o = {"score": 0, "choices": {}}
	var was := int(o.choices.get(what, 0))
	o.choices[what] = by
	o.score = int(o.score) + by - was
	state.flags["oath"] = o


## Adds to a count that is kept in the score (soldiers sent home, soldiers killed).
func tally(what: String, by: int) -> void:
	var o: Dictionary = state.flags.get("oath", {})
	weigh(what, int(o.get("choices", {}).get(what, 0)) + by)


## What stands over the scene that is being played: [title, how much is left 0..1], or [].
func bar() -> Array:
	return roll.bar() if roll.reading else crown.bar()


# ---------- Playing a scene ----------

## Plays a scene: f gets the number of the take.
func play(name: String, f: Callable) -> void:
	if scene != "":
		return
	scene = name
	_take += 1
	var t := _take
	_busy(true)
	await f.call(t)
	if t == _take:
		_strike_set()


## Everybody who has a part in it minds what they are doing.
func _busy(on_: bool) -> void:
	for id in cast:
		if is_instance_valid(cast[id].v):
			cast[id].v.deaf = on_
	if Companion.instance:
		Companion.instance.hush = on_
		Companion.instance.v.deaf = on_


## Cuts whatever is being played, and what is being said in it.
func cut() -> void:
	_take += 1
	if scene != "":
		story.drop()
		player.in_conversation = false
	_strike_set()
	cam.drop()
	for s in _riders:
		if is_instance_valid(s):
			s.queue_free()
	_riders.clear()
	_clear_waves()
	crown.clear()


func _strike_set() -> void:
	scene = ""
	for id in cast:
		cast[id].stage = {}
	_busy(false)
	if Companion.with_you():
		Companion.instance.let_go()
	player.oath.brief = 0.0
	player.oath.wanted = false


## Is this take still being played?
func on(t: int) -> bool:
	return t == _take and is_inside_tree()


func wait(t: int, secs: float) -> bool:
	await get_tree().create_timer(secs, false).timeout
	return on(t)


## Waits until something is so (or gives up after `most` seconds): false if the scene was cut.
func until(t: int, so: Callable, most := 30.0) -> bool:
	var left := most
	while on(t) and not so.call() and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	return on(t)


## A conversation from beginning to end. more: keys for Story.open ("no_camera", "choices"...).
func talk(t: int, what: Array, more := {}) -> bool:
	while on(t) and story.in_dialogue():
		await get_tree().process_frame
	if not on(t):
		return false
	var over := [false]
	var c := {"speaker": "", "lines": what, "on_end": func() -> void: over[0] = true}
	c.merge(more, true)
	story.open(c)
	while on(t) and not over[0]:
		await get_tree().process_frame
	return on(t)


## The same with a choice at the end: answers with its number (-1: the scene was cut).
func ask(t: int, what: Array, options: Array) -> int:
	var got := [-1]
	var ok := await talk(t, what, {"choices": options, "on_choice": func(i: int) -> Dictionary:
		got[0] = i
		return {}})
	return got[0] if ok else -1


## Somebody calls something out while you play on. line: "@id words".
func call_out(line: String, secs := 0.0) -> void:
	var id := line.get_slice(" ", 0).trim_prefix("@")
	var who := ""
	if story.by_id.has(id):
		who = Quests.short_name((story.by_id[id] as Villager).display_name)
	hud.say(who, line.substr(id.length() + 2), secs)


func bark(kind: String) -> void:
	if hud.saying():
		return
	var pool: Array = cfg.barks[kind]
	call_out(pool[rng.randi() % pool.size()])


func sound(name: String, at: Vector3, db := 0.0, reach := 80.0, pitch := 1.0) -> void:
	if world.audio:
		world.audio.play_at(name, at, db, pitch, reach)


## Puts somebody where a scene wants them. Elara too.
func stage(id: String, at: Vector3, yaw: float, anim := "Idle", pace := 0.0) -> void:
	if id == "elara":
		if Companion.with_you():
			Companion.instance.stand(at, yaw, anim)
		return
	if cast.has(id):
		cast[id].stage = {"at": at, "yaw": yaw, "anim": anim, "pace": pace}


func who(id: String) -> Villager:
	return cast[id].v if cast.has(id) and is_instance_valid(cast[id].v) else story.by_id.get(id)


static func yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, data.height(x, z), z)


# ---------- Who is where ----------

## Where the quests want somebody now ({} = nowhere).
func _post_for(id: String) -> Dictionary:
	for p: Dictionary in cfg.posts:
		if not p.at.has(id):
			continue
		if p.has("quest") and not at_step(p.quest, p.steps):
			continue
		if p.has("after") and not done(p.after):
			continue
		if p.has("unless") and state.has_flag(p.unless):
			continue
		if p.has("if") and not state.has_flag(p["if"]):
			continue
		if p.has("is") and str(state.flags.get(p.is[0], "")) != str(p.is[1]):
			continue
		return _place_of(p.at[id])
	return {}


## [x, z, degrees, clip] or the name of a spot.
func _place_of(e: Variant) -> Dictionary:
	if e is Array:
		return {"at": ground(e[0], e[1]), "yaw": deg_to_rad(float(e[2])), "anim": str(e[3])}
	match str(e):
		"mews":
			var at := mews.spot(1.5, 4.7)
			return {"at": at, "yaw": yaw_to(at, mews.spot(16.0, 20.0)), "anim": "Falcon_Fist"}
		"perrin":
			var at := mews.spot(8.6, 11.4)
			var free := state.has_flag("perrin_free")
			return {"at": at, "yaw": yaw_to(at, mews.spot(1.5, 4.7)), "anim": "Idle" if free else ("Sword_Idle" if at_step("the_falconer", ["falcon", "riders"]) else "Yield")}
		"muster", "camp":
			return roll.maelis_post(str(e))
		"road_post":
			var at := ways.post_spot(1.0, -1.9)
			return {"at": at, "yaw": yaw_to(at, ways.post_spot(4.0, 3.0)), "anim": "Arms_Folded"}
	return crown.post(str(e))


## Brings people in, moves them on and lets them go, as the quests move.
func _place_people() -> void:
	for id: String in cfg.people:
		var want := _post_for(id)
		var p: Person = cast.get(id)
		if p and not is_instance_valid(p.v):
			cast.erase(id)
			p = null
		if want.is_empty():
			if p and p.off == Vector3.INF:
				send_off(id)
			elif p and _asleep(p.v):
				_let_go(id)
			continue
		if p == null:
			if not _seen(want.at):
				_bring(id, want)
			elif near(want.at, 60.0):
				var from := _out_of_sight(want.at)
				if from != Vector3.INF:
					_bring(id, {"at": from, "yaw": want.yaw, "anim": want.anim})
					cast[id].post = want
			continue
		p.off = Vector3.INF
		p.post = want
	for id: String in cast:
		_catch_up(cast[id])


## Left behind by somebody who rode off, or jumped over the map, before they could set out
## themselves: far from you people have no body and don't walk. They are there before you.
func _catch_up(p: Person) -> void:
	if p.off != Vector3.INF or p.post.is_empty() or not is_instance_valid(p.v) or not _asleep(p.v):
		return
	if p.v.global_position.distance_to(p.post.at) < 12.0:
		return
	var to: Vector3 = _out_of_sight(p.post.at) if _seen(p.post.at) else p.post.at
	if to != Vector3.INF:
		p.v.global_position = to
		p.v.rotation.y = p.post.yaw
		p.speed = 0.0


## Too far from you to have a body (Story's simulation LOD): their driver isn't called.
func _asleep(v: Villager) -> bool:
	return v.body == null or v.body.is_asleep() or v.process_mode == Node.PROCESS_MODE_DISABLED


## Somebody has no more business here: they walk off, and are gone once nobody sees them.
func send_off(id: String, way := Vector3.INF) -> void:
	var p: Person = cast.get(id)
	if p == null:
		return
	if way == Vector3.INF:
		way = (p.v.global_position - player.global_position) * Vector3(1, 0, 1)
	p.off = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
	p.gone = 0.0


func _bring(id: String, at: Dictionary) -> void:
	var d: Dictionary = cfg.people[id]
	var look: Dictionary = (_looks[d.cast] as Dictionary).duplicate(true) if d.has("cast") else (d.outfit as Dictionary).duplicate(true)
	if d.has("skin"):
		look["skin"] = int(d.skin)
	if d.get("staff", false) or d.get("sword", "") != "":
		look["accessories"] = ["sword"]
	var c := {"id": id, "name": d.name, "home": [at.at.x, at.at.z], "role": "story", "mode": "story", "keep": true, "outfit": look, "lines": {"default": d.lines}, "walk_speed": d.walk_speed, "talk_anim": at.anim}
	var v := story.spawn_villager(c, int(d.get("seed", 900 + cfg.people.keys().find(id))))
	v.local = true
	v.driver = _drive.bind(id)
	v.talk_hook = _small_talk.bind(id)
	v.global_position = at.at
	v.rotation.y = at.yaw
	if d.get("staff", false):
		v.body.set_sword_model("scholar_staff")
	elif d.get("sword", "") != "":
		v.body.set_sword_model(d.sword)
	if d.has("talk_side"):
		v.set_meta("talk_side", float(d.talk_side))
	if d.has("armour"):
		var pieces := []
		for e: Array in d.armour:
			pieces.append({"set": e[0], "slot": e[1], "level": int(e[2]), "wear": 0.12})
		v.body.set_armour(pieces)
	var p := Person.new()
	p.id = id
	p.v = v
	p.post = at
	p.pace = float(d.walk_speed)
	p.staff = d.get("staff", false)
	cast[id] = p


func _let_go(id: String) -> void:
	if cast[id].borrowed:
		give_back(id)
		return
	cast.erase(id)
	story.remove_villager(id)


## Out of sight while somebody else stands in for them (Odran, sword in hand).
func hide_person(id: String, on: bool) -> void:
	if cast.has(id):
		cast[id].hidden = on
		var v: Villager = cast[id].v
		if v._col:
			v._col.set_deferred("disabled", on)
		if v.body:
			v.body.visible = not on


## At once, behind a dark screen.
func move_person(id: String, to: Dictionary) -> void:
	if cast.has(id) and not to.is_empty():
		var p: Person = cast[id]
		p.post = to
		p.stage = {}
		p.speed = 0.0
		p.v.global_position = to.at
		p.v.rotation.y = to.yaw
		p.v.body.play(to.anim, 0.0)


## Takes somebody who lives here into the story for a while. says: their words when no quest has any.
func borrow(id: String, post: Dictionary, says := Callable()) -> void:
	var v: Villager = story.by_id.get(id)
	if v == null or cast.has(id):
		return
	var p := Person.new()
	p.id = id
	p.v = v
	p.post = post
	p.borrowed = true
	v.set_hiding(false)
	v.set_meta("was", [v.driver, v.talk_hook, v.cfg.get("talk_anim", "Idle_Talking")])
	v.driver = _drive.bind(id)
	v.local = true
	v.talk_hook = says
	if not _seen(v.global_position) and not _seen(post.at):
		v.global_position = post.at
		v.rotation.y = post.yaw
	cast[id] = p


## Back to their own day.
func give_back(id: String) -> void:
	var p: Person = cast.get(id)
	if p == null or not p.borrowed:
		return
	cast.erase(id)
	var v := p.v
	if not is_instance_valid(v):
		return
	var was: Array = v.get_meta("was")
	v.driver = was[0]
	v.talk_hook = was[1]
	v.cfg["talk_anim"] = was[2]
	v.local = false
	v.body.upper_pose = ""
	if not _seen(v.global_position):
		v.global_position = Vector3(v.home.x, data.height(v.home.x, v.home.z), v.home.z)


## In your view, or near enough to be missed?
func _seen(at: Vector3) -> bool:
	var c := get_viewport().get_camera_3d()
	if c == null:
		return false
	var d := c.global_position.distance_to(at)
	return d < 9.0 or d < 95.0 and c.is_position_in_frustum(at + Vector3.UP)


## Somewhere near a place that you can't see just now.
func _out_of_sight(at: Vector3) -> Vector3:
	for r: float in [16.0, 24.0, 34.0]:
		for k in 12:
			var a := TAU * k / 12.0
			var s := ground(at.x + cos(a) * r, at.z + sin(a) * r)
			if absf(s.y - at.y) < 4.0 and not _seen(s) and not data.is_water(s.x, s.z):
				return s
	return Vector3.INF


## Moves somebody (Villager.driver): to their place, or away.
func _drive(delta: float, id: String) -> void:
	var p: Person = cast.get(id)
	if p == null:
		return
	var v := p.v
	v.timer = 9.0
	var b := v.body
	if b == null or b.is_asleep():
		return
	if p.hidden:
		b.visible = false
		return
	if p.staff and b.sword_hand and not b.sword_hand.visible:
		b.set_sword_drawn(true)
	if id == "perrin" and b.sword_hand and b.sword_hand.visible == state.has_flag("perrin_free"):
		b.set_sword_drawn(not state.has_flag("perrin_free"))
		if state.has_flag("perrin_free"):
			b.sword_hip.visible = false
	if p.off != Vector3.INF:
		p.gone += delta
		_step(p, v.global_position + p.off * 6.0, p.pace * (1.0 if p.gone < 5.0 else 1.7), delta)
		if p.gone > 3.0 and not _seen(v.global_position) or p.gone > 60.0 or p.gone > 14.0 and v.global_position.distance_to(player.global_position) > 55.0:
			_let_go(id)
		return
	var want: Dictionary = p.stage if not p.stage.is_empty() else p.post
	if want.is_empty():
		return
	var to: Vector3 = (want.at - v.global_position) * Vector3(1, 0, 1)
	var d := to.length()
	if d > 12.0 and not _seen(v.global_position) and not _seen(want.at) and v.global_position.distance_to(player.global_position) > 7.0:
		v.global_position = want.at
		v.rotation.y = want.yaw
		p.speed = 0.0
		return
	if d > 45.0 and not _seen(v.global_position):      # you are there already: they come in from somewhere near
		var from := _out_of_sight(want.at)
		if from != Vector3.INF:
			v.global_position = from
			p.speed = p.pace
			return
	if d > (0.3 if p.speed > 0.1 else 0.55):
		var pace := float(want.get("pace", 0.0))
		_step(p, want.at, pace if pace > 0.0 else p.pace, delta)
		return
	p.speed = 0.0
	b.upper_pose = ""
	v.rotation.y = lerp_angle(v.rotation.y, want.yaw, 1.0 - exp(-5.0 * delta))
	b.play(want.anim, 0.4)
	v.cfg["talk_anim"] = TALKING.get(want.anim, "Idle_Talking")
	if want.anim == "Sit_Steps":
		v.global_position = want.at
	else:
		v._stick_to_ground()


## How somebody stands while they talk, by how they stood before.
const TALKING := {"Staff_Idle": "Staff_Idle", "Falcon_Fist": "Falcon_Fist", "Yield": "Yield_Up", "Hands_Behind": "Hands_Behind", "Arms_Folded": "Arms_Folded", "Read_Roll": "Read_Roll", "Sit_Steps": "Sit_Steps_Up"}


func _step(p: Person, goal: Vector3, pace: float, delta: float) -> void:
	var v := p.v
	var to := (goal - v.global_position) * Vector3(1, 0, 1)
	var d := to.length()
	if d > 18.0 and pace < 2.6:
		pace = 2.9      # they don't keep you waiting
	if goal != p.goal or d < p.nearest - 0.05:
		p.goal = goal
		p.nearest = d
		p.stuck = 0.0
	else:
		p.stuck += delta
		if p.stuck > 4.0 and not _seen(v.global_position) and not _seen(goal):
			v.global_position = goal
			return
	p.speed = move_toward(p.speed, pace, delta * 5.0)
	var dir := v._steer(to.normalized(), delta) if d > 0.6 and p.stuck < 1.2 else to.normalized()
	v.global_position += dir * minf(p.speed * delta, d)
	v.rotation.y = lerp_angle(v.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-7.0 * delta))
	var anim := "Walk" if p.speed < 2.4 else "Jog_Fwd"
	v.body.play(anim, 0.3, p.speed / Villager._anim_speed(anim))
	# The staff, the bird: held as they are held, whatever the legs do.
	v.body.upper_pose = "Staff_Idle" if p.staff else ("Falcon_Fist" if p.id == "maelis" and bird and is_instance_valid(bird) and bird.on_fist() else "")
	v._stick_to_ground()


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


## The clock is moved on together with somebody: the dark comes, and you are still sitting there.
func sit_until(hour: float, words: String) -> void:
	var here := RegionStore.epoch
	await hud.fade(true, 0.9)
	if here != RegionStore.epoch:      # another adventure has been loaded: its clock is its own
		hud.fade(false, 0.3)
		return
	world.sky.skip_to(hour)
	Villager.hour = world.sky.time_of_day
	await get_tree().create_timer(0.4).timeout
	hud.show_banner(words, "")
	await hud.fade(false, 0.9)


# ---------- Every frame ----------

func _process(delta: float) -> void:
	if world == null or not world.booted:
		return
	if _epoch != RegionStore.epoch:
		_epoch = RegionStore.epoch
		cut()
		ways.clear()
		for id in cast.keys():
			_let_go(id)
		_drop_bird()
		return
	_run_waves(delta)
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.4
	# She has packed.
	if quests.is_active("the_mark") and not state.has_flag("companion_ready"):
		state.set_flag("companion_ready")
		if Companion.instance:
			Companion.instance.join()
	_place_people()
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


const VOICES := {"wake": ["sword_draw", -8.0], "step": ["oathless_step", -16.0], "swing": ["sword_swing_1", -4.0], "guard": ["block", -4.0], "open": ["block", 0.0], "fall": ["body_fall", 0.0], "drop": ["sword_drop", 0.0], "yield": ["sword_drop", -12.0], "tell": ["sword_draw", 0.0], "slam": ["quake", 0.0]}

func soldier_noise(kind: String, s: Node3D) -> void:
	if VOICES.has(kind) and is_instance_valid(s):
		sound(VOICES[kind][0], s.global_position + Vector3.UP * 1.3, VOICES[kind][1], 45.0, rng.randf_range(0.92, 1.08))


## "Let the boy go", and the iron does.
func _the_gauntlet() -> void:
	var boy := who("perrin")
	state.set_flag("perrin_free")
	if boy:
		drop_sword(boy.body)
		sound("sword_drop", boy.global_position, 0.0)
	quests.narrate_soon(lines("gauntlet"))


## The sword falls out of somebody's hand and stays lying there for a while.
func drop_sword(b: ExplorerBody) -> void:
	if b.sword_hand == null or not b.sword_hand.visible:
		return
	var from := b.sword_hand.global_transform
	b.set_sword_drawn(false)
	b.sword_hip.visible = false
	var s := WeaponModels.build(b.sword_model)
	add_child(s)
	s.top_level = true
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.global_transform = from.orthonormalized()
	var y := data.height(from.origin.x, from.origin.z) + 0.05
	var flat := Transform3D(Basis(Vector3.UP, from.basis.get_euler().y + 0.6) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(from.origin.x, y, from.origin.z))
	var tw := s.create_tween()
	tw.tween_method(func(k: float) -> void: s.global_transform = Transform3D(from.orthonormalized().basis.slerp(flat.basis, k), from.origin.lerp(flat.origin, k * k)), 0.0, 1.0, 0.34)
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		if is_instance_valid(s):
			s.queue_free())
