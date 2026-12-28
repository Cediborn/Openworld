class_name ActStage
extends Node3D
## What an act of the story is played on: the people in it, where the quests have them at each step,
## and the scenes between the steps. ActOne and ActTwo are what is played (their people, posts and lines are in
## data/act_one.json and data/act_two.json).
##
## A scene is a coroutine that is given the number of its take. A death, a load or walking off cuts
## it: every wait then answers false and it returns. What has happened is kept in the story flags
## only, so a scene that was cut begins again when you come back to its place.

var world: Node
var data: WorldData
var player: Player
var story: Story
var state: GameState
var hud: Hud
var quests: Quests
var cfg: Dictionary = {}
var cast := {}                # id -> Person: whoever is in the world just now
## The scene that is being played ("" = none).
var scene := ""
var cam: SceneCamera
var _take := 0
var _check := 0.0
var _epoch := -1
var _looks := {}              # Cast's constants, by name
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
	## Coming up out of the ground, or going down into it: how far down (metres).
	var sunk := 0.0
	## Held up on the way there (a door that opens towards them, a bench): for how long.
	var stuck := 0.0
	var nearest := INF
	var goal := Vector3.INF


## The act's own script reads its data and builds its places after this.
func begin(w: Node, file: String) -> void:
	world = w
	data = w.data
	player = w.player
	story = w.story
	state = w.state
	hud = w.hud
	quests = w.quests
	rng.randomize()
	cfg = JSON.parse_string(FileAccess.get_file_as_string(file))
	_looks = (load("res://scripts/cast.gd") as Script).get_script_constant_map()
	cam = SceneCamera.make(self, player)
	quests.quest_event.connect(_on_event)
	player.died.connect(cut)
	_epoch = RegionStore.epoch


# ---------- What each act fills in ----------

## A place that has a name in the act's data: {"at", "yaw", "anim"}.
func _spot_named(_name: String) -> Dictionary:
	return {}


## What a quest's event sets off here.
func _on_event(_what: String) -> void:
	pass


## Twice a second or so, when nothing has cut in: who comes, and which scene your being here begins.
func _beat() -> void:
	pass


## Every frame.
func _run(_delta: float) -> void:
	pass


## A scene has been cut: what it had standing about goes.
func _clear_set() -> void:
	pass


## Another adventure has been loaded.
func _forget() -> void:
	pass


## What somebody says when no quest has the word ({} = their own lines).
func _small_talk(_id: String) -> Dictionary:
	return {}


## Something in the hand of somebody that changes with the story.
func _dress(_id: String, _b: ExplorerBody) -> void:
	pass


## How somebody holds their arms while they walk ("" = as anybody does).
func _carries(p: Person) -> String:
	return "Staff_Idle" if p.staff else ""


## What stands over the scene that is being played: [title, how much is left 0..1], or [].
func bar() -> Array:
	return []


# ---------- Every frame ----------

func _process(delta: float) -> void:
	if world == null or not world.booted:
		return
	if _epoch != RegionStore.epoch:
		_epoch = RegionStore.epoch
		cut()
		_forget()
		for id in cast.keys():
			_let_go(id)
		return
	_run(delta)
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.4
	_place_people()
	_beat()


## Somebody who travels with you belongs in this: they turn up where something is about to happen, even if you have sent
## them home. list: [quest, steps, place] from the act's data; r: metres round the place.
func _turns_up(c: Companion, list: Array, r: float) -> bool:
	if c == null or c.on or player.dead or scene != "" or story.in_dialogue():
		return false
	for e: Array in list:
		if at_step(e[0], e[1]) and near(_named_place(e[2]), r):
			c.join(true)
			return true
	return false


## The middle of a place that has a name in the act's data.
func _named_place(_what: String) -> Vector3:
	return Vector3.INF


## Is anything being played, in any act?
static func playing() -> bool:
	return ActOne.instance != null and ActOne.instance.scene != "" or ActTwo.instance != null and ActTwo.instance.scene != "" or ActThree.instance != null and ActThree.instance.scene != "" or ActFour.instance != null and ActFour.instance.scene != ""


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
	return not playing() and not player.dead and player.horse == null and not player.in_conversation and not story.in_dialogue() and player.controller == null and player.brawl.is_empty()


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
		quests.nudge()      # (what it has changed counts at once, or whatever called for the scene would call for it again)
		_strike_set()


## Everybody who has a part in it minds what they are doing.
func _busy(on_: bool) -> void:
	for id in cast:
		if is_instance_valid(cast[id].v):
			cast[id].v.deaf = on_
	for id: String in Companion.all:
		var c := Companion.of(id)
		if c and is_instance_valid(c.v):
			c.hush = on_
			c.v.deaf = on_


## Cuts whatever is being played, and what is being said in it.
func cut() -> void:
	_take += 1
	if scene != "":
		story.drop()
		player.in_conversation = false
	_strike_set()
	cam.drop()
	_clear_set()


func _strike_set() -> void:
	scene = ""
	for id in cast:
		cast[id].stage = {}
	_busy(false)
	for id: String in Companion.all:
		var c := Companion.of(id)
		if c and (c.on or c.at_camp):
			c.let_go()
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
		var v: Villager = story.by_id[id]
		who = Quests.short_name(v.display_name)
		if v.body:
			v.body.speak(line)
	hud.say(who, line.substr(id.length() + 2), secs)


func bark(kind: String) -> void:
	if hud.saying():
		return
	var pool: Array = cfg.barks[kind]
	call_out(pool[rng.randi() % pool.size()])


func sound(name: String, at: Vector3, db := 0.0, reach := 80.0, pitch := 1.0) -> void:
	if world.audio:
		world.audio.play_at(name, at, db, pitch, reach)


## Puts somebody where a scene wants them. Those who travel with you too.
func stage(id: String, at: Vector3, yaw: float, anim := "Idle", pace := 0.0) -> void:
	var c := Companion.of(id)
	if c and (c.on or c.at_camp):
		c.stand(at, yaw, anim)
		return
	if id == "elara":
		return
	if cast.has(id):
		cast[id].stage = {"at": at, "yaw": yaw, "anim": anim, "pace": pace}
		cast[id].off = Vector3.INF


func who(id: String) -> Villager:
	return cast[id].v if cast.has(id) and is_instance_valid(cast[id].v) else story.by_id.get(id)


static func yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, data.height(x, z), z)


## The floor somebody at this height would stand on there (not the roof over them).
func level(at: Vector3) -> Vector3:
	return Vector3(at.x, data.height_under(at.x, at.z, at.y + 1.6), at.z)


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
		if p.has("hours") and not in_hours(p.hours):
			continue
		return _place_of(p.at[id])
	return {}


## Is it between these two hours (past midnight, if the second is the smaller)?
func in_hours(h: Array) -> bool:
	var now: float = world.sky.time_of_day if world.sky else 12.0
	return now >= float(h[0]) and now < float(h[1]) if float(h[0]) < float(h[1]) else now >= float(h[0]) or now < float(h[1])


## [x, z, degrees, clip] or the name of a spot.
func _place_of(e: Variant) -> Dictionary:
	if e is Array:
		return {"at": ground(e[0], e[1]), "yaw": deg_to_rad(float(e[2])), "anim": str(e[3])}
	return _spot_named(str(e))


## Brings people in, moves them on and lets them go, as the quests move.
func _place_people() -> void:
	for id: String in cfg.people:
		var want := _post_for(id)
		var p: Person = cast.get(id)
		if p and not is_instance_valid(p.v):
			cast.erase(id)
			p = null
		if want.is_empty():
			if p and p.off == Vector3.INF and p.stage.is_empty():      # (whoever is wanted in a scene stays for it)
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
	if d.has("wan"):
		look["wan"] = float(d.wan)
	if look.get("age") is Array:
		look["age"] = Vector3(look.age[0], look.age[1], look.age[2])
	if d.get("staff", false) or d.get("sword", "") != "":
		look["accessories"] = ["sword"]
	var c := {"id": id, "name": d.name, "home": [at.at.x, at.at.z], "role": "story", "mode": "story", "keep": true, "outfit": look, "lines": {"default": d.lines}, "walk_speed": d.walk_speed, "talk_anim": at.anim}
	if d.has("scale"):
		c["scale"] = d.scale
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


## (from outside: a scene has done with somebody, and the quests may want them somewhere else)
func let_go_of(id: String) -> void:
	if cast.has(id):
		_let_go(id)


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
		v.set_meta("away", on)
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
			var s := level(Vector3(at.x + cos(a) * r, at.y, at.z + sin(a) * r))
			if absf(s.y - at.y) < (0.7 if at.y > data.terrain_height(at.x, at.z) + 0.3 else 4.0) and not _seen(s) and not data.is_water(s.x, s.z):      # (from the same floor, if it is one)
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
	_dress(id, b)
	b.position.y = -p.sunk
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
	if want.has("floor") and absf(want.at.y - v.global_position.y) > 1.5 and not _seen(v.global_position):
		v.global_position = want.at
		v.rotation.y = want.yaw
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
	if want.anim == "Sit_Steps" or want.has("floor"):      # (a floor the map knows nothing of)
		v.global_position = want.at
	else:
		v._stick_to_ground()


## How somebody stands while they talk, by how they stood before.
const TALKING := {"Staff_Idle": "Staff_Idle", "Falcon_Fist": "Falcon_Fist", "Yield": "Yield_Up", "Hands_Behind": "Hands_Behind", "Arms_Folded": "Arms_Folded", "Read_Roll": "Read_Roll", "Sit_Steps": "Sit_Steps_Up", "Sit_Rest": "Sit_Rest", "Sit_Give": "Sit_Give", "Sit_Steps_Up": "Sit_Steps_Up", "Kneel_Pray": "Kneel_Pray", "Interact": "Interact"}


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
	v.body.upper_pose = _carries(p)
	v._stick_to_ground()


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


const VOICES := {"wake": ["sword_draw", -8.0], "step": ["oathless_step", -16.0], "swing": ["sword_swing_1", -4.0], "guard": ["block", -4.0], "open": ["block", 0.0], "fall": ["body_fall", 0.0], "drop": ["sword_drop", 0.0], "yield": ["sword_drop", -12.0], "tell": ["sword_draw", 0.0], "slam": ["quake", 0.0]}

func soldier_noise(kind: String, s: Node3D) -> void:
	if VOICES.has(kind) and is_instance_valid(s):
		sound(VOICES[kind][0], s.global_position + Vector3.UP * 1.3, VOICES[kind][1], 45.0, rng.randf_range(0.92, 1.08))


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
	var y := data.height_under(from.origin.x, from.origin.z, from.origin.y + 0.5) + 0.05
	var flat := Transform3D(Basis(Vector3.UP, from.basis.get_euler().y + 0.6) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(from.origin.x, y, from.origin.z))
	var tw := s.create_tween()
	tw.tween_method(func(k: float) -> void: s.global_transform = Transform3D(from.orthonormalized().basis.slerp(flat.basis, k), from.origin.lerp(flat.origin, k * k)), 0.0, 1.0, 0.34)
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		if is_instance_valid(s):
			s.queue_free())
