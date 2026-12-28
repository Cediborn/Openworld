class_name Companion
extends Node3D
## Elara on the road with you. She walks at your side where there is room and in your footsteps
## where there isn't, rides behind you, keeps out of a fight and looks after you in it, finds
## herbs, and says what she thinks. Numbers and words: data/companion.json.
##
## She is the same Villager who lives by Brickton Wood: while she travels, this node moves her
## (Villager.driver) and her own day at the cottage waits (BricktonFarm). Whether she is with you
## is kept in the story flag "companion". A scene can borrow her: stand(), then let_go().

static var instance: Companion
## Everybody who can travel with you, by id: Elara, Kaizen (Ronin), Osei, Asare. Two at a time (Camp).
static var all := {}

const WHO := "elara"
const MOST := 2
const GREEN := Color(0.62, 0.95, 0.42)

var world: Node
var data: WorldData
var player: Player
var story: Story
var state: GameState
var hud: Hud
var quests: Quests
var cfg: Dictionary = {}
var v: Villager
var on := false
## Seconds until each of her gifts can be used again.
var cds := {"mercy": 0.0, "purify": 0.0, "breath": 0.0}
## Is there a fight round you?
var fighting := false
## Riding behind you?
var behind := false
## A scene is being played: she says nothing of her own accord (ActOne).
var hush := false
## Up behind you on the horse (or on foot after it)?
var rides := true
## Where a scene wants her, and which way she looks there (INF: nowhere).
var post := Vector3.INF
var post_yaw := 0.0
var post_anim := "Idle"
var _foe: Node3D
var _calm := 99.0
var _look := 0.0
var _crumbs: Array[Vector3] = []
var _speed := 0.0
var _beside := Vector3.INF
var _hand := 1.0
var _still := 0.0
var _stuck := 0.0
var _nearest := INF
var _last := Vector3.ZERO
var _far_t := 0.0
var _busy := 0.0              # a gesture is playing: she stands
var _then: Callable
var _then_t := 0.0
var _ring: MeshInstance3D
var _ring_t := 0.0
var _ring_at := Vector3.ZERO
var _burn_t := 0.0
var _herb_t := 200.0
var _bark_t := 8.0
var _last_line := {}
var _epoch := -1
var _hop := 1.0
var _hop_from := Vector3.ZERO
var _saw := {}                # what the weather, the hour and the water were
var rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	instance = self
	all[WHO] = self


func _exit_tree() -> void:
	if instance == self:
		instance = null
	if all.get(WHO) == self:
		all.erase(WHO)


## Is she travelling with you?
static func with_you() -> bool:
	return instance != null and instance.on


static func of(id: String) -> Companion:
	var c = all.get(id)
	return c if is_instance_valid(c) else null


## Whoever is on the road with you now.
static func party() -> Array[Companion]:
	var out: Array[Companion] = []
	for id: String in all:
		var c := of(id)
		if c and c.on and is_instance_valid(c.v):
			out.append(c)
	return out


## Who this is, and the story flag that says where: "with"/their name (you), "camp" (by the fire), or something else.
func who_id() -> String:
	return WHO


func flag_name() -> String:
	return "companion"


func _with_word() -> String:
	return WHO


func setup(w: Node, who: Villager) -> void:
	world = w
	data = w.data
	player = w.player
	story = w.story
	state = w.state
	hud = w.hud
	quests = w.quests
	v = who
	rng.randomize()
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/companion.json"))
	_herb_t = rng.randf_range(float(cfg.herbs.every[0]), float(cfg.herbs.every[1]))
	v.talk_hook = _talk
	player.saver = last_breath
	player.sickened.connect(func() -> void: hud.toast("The blight is in the wound: it won't close by itself for a while.", "warn"))
	player.died.connect(func() -> void:
		if on:
			_later(3.2, func() -> void: bark("died", true)))
	_sync()


## Reads from the save whether she is with you (after a load, too).
func _sync() -> void:
	_epoch = RegionStore.epoch
	var where := str(state.flags.get("companion", ""))
	if where == "camp":
		if not at_camp:
			settle(true)
	elif where == WHO and not on:
		join(true)
	elif where != WHO and (on or at_camp):
		leave(true)


# ---------- Coming along, going home ----------

func join(quiet := false) -> void:
	if on or not is_instance_valid(v):
		return
	on = true
	at_camp = false
	state.flags["companion"] = WHO
	state.changed.emit()
	if v.hiding:
		v.set_hiding(false)
	v.path = []
	v.walking = false
	v.driver = drive
	v.quiet = true
	if v._col:
		v._col.set_deferred("disabled", true)
	_crumbs.clear()
	_stuck = 0.0
	if not quiet:
		bark("join", true)


func leave(quiet := false) -> void:
	if not on and not at_camp:
		return
	if not quiet and Camp.known(state):      # there is a fire where the others wait
		settle()
		return
	on = false
	at_camp = false
	state.flags["companion"] = ""
	state.changed.emit()
	if behind:
		_get_down()
	v.driver = Callable()
	v.quiet = false
	if v._col:
		v._col.set_deferred("disabled", false)
	if not quiet:
		bark("leave", true)
	if BricktonFarm.instance:
		BricktonFarm.instance.reclaim(WHO)


## By the fire of the camp while you are out with others: Camp says where, and gives them back to you.
var at_camp := false

func settle(quiet := false) -> void:
	if not is_instance_valid(v):
		return
	if behind:
		_get_down()
	var came := on
	on = false
	at_camp = true
	state.flags[flag_name()] = "camp"
	state.changed.emit()
	if v.hiding:
		v.set_hiding(false)
	v.path = []
	v.walking = false
	v.driver = _by_the_fire
	v.talk_hook = _talk
	v.quiet = false
	v.local = true
	post = Vector3.INF
	_speed = 0.0
	var spot := Camp.place_of(who_id())
	if not spot.is_empty() and v.global_position.distance_to(spot.at) > 60.0 and not _seen():      # (from the other end of the world: there already)
		v.global_position = spot.at
		v.rotation.y = spot.yaw
	if came and not quiet:
		bark("camp", true)


func _by_the_fire(delta: float) -> void:
	v.timer = 9.0
	var spot := Camp.place_of(who_id())
	if spot.is_empty() or v.body == null:
		return
	var d: float = ((spot.at - v.global_position) * Vector3(1, 0, 1)).length()
	if d > 14.0 and (not _seen() or d > 70.0) or v.body.is_asleep() and d > 1.0:
		v.global_position = spot.at
		d = 0.0
	if v.body.is_asleep():
		return
	v.body.visible = true
	if post != Vector3.INF:      # (a scene has them on their feet)
		_at_post(delta)
		return
	if d > (0.25 if _speed > 0.1 else 0.7):
		_stuck = 0.0 if d < _nearest - 0.05 else _stuck + delta      # (a log, a rope: over it, if there is no way round)
		_nearest = minf(_nearest, d) if _stuck > 0.0 else d
		if _stuck > 9.0:
			v.global_position = spot.at
		_step(spot.at, clampf(d, 0.9, 1.7), delta, _stuck < 2.5)
		_ground(delta)
		return
	_speed = 0.0
	_stuck = 0.0
	_nearest = INF
	v.rotation.y = lerp_angle(v.rotation.y, spot.yaw, 1.0 - exp(-5.0 * delta))
	v.body.position.y = 0.0
	v.body.foot_plant = false
	v.body.play(spot.anim, 0.4)
	v.global_position = v.global_position.lerp(spot.at, 1.0 - exp(-6.0 * delta))
	v.cfg["talk_anim"] = {"Sit_Rest": "Sit_Rest", "Sit_Steps": "Sit_Steps_Up"}.get(spot.anim, "Idle_Talking")


## A scene needs her in one place; let_go() gives her back to the road.
func stand(at: Vector3, yaw: float, anim := "Idle") -> void:
	post = at
	post_yaw = yaw
	post_anim = anim


func let_go() -> void:
	post = Vector3.INF
	_crumbs.clear()


## What she says when you speak to her and no quest has the word.
func _talk() -> Dictionary:
	if at_camp:
		return _camp_talk()
	if not (on or state.has_flag("companion_ready")):
		return {}
	var lines := [thought()] if on else ["You came. Is it time to go, or is it dinner?"]
	return {"lines": lines[0] if lines[0] is Array else lines,
		"choices": ([("Wait at the camp. I'll come and find you." if Camp.known(state) else "Go home for now. I'll come and find you."), "Let's keep going."] if on else ["Come with me.", "Not yet. I only wanted to see you."]),
		"on_choice": func(i: int) -> Dictionary:
			if i == 0 and on:
				_later(0.1, leave)
			elif i == 0:
				_later(0.1, join)
			return {}}


## Spoken to by the fire: whoever is asked along comes, if there is room; if not, you choose who stays (CampPanel).
func _camp_talk() -> Dictionary:
	if ActFour.stays_home(state, who_id()):
		return {"lines": ["Not today. Go on without me.", "I had something to tell him. I'd just like to sit here until I know what it was."]}
	return {"lines": thought(), "choices": ["Come with me.", "Stay by the fire."],
		"on_choice": func(i: int) -> Dictionary:
			if i == 0:
				_later(0.15, func() -> void:
					if party().size() < MOST:
						join()
					elif Camp.instance:
						Camp.instance.choose(who_id()))
			return {}}


## What she makes of where things stand.
func thought() -> Array:
	if silent():
		return ["..."]
	for t: Dictionary in cfg.thoughts:
		if t.has("quest"):
			if quests == null or not quests.is_active(t.quest) or (str(t.step) != "" and not quests.at_step(t.quest, [t.step])):
				continue
		if t.has("flag") and not state.has_flag(t.flag):
			continue
		return t.lines
	return []


# ---------- What she says on her own ----------

## Not a word today (act 3: she thinks you had no right to say it).
func silent() -> bool:
	return who_id() == WHO and world.sky != null and int(state.flags.get("elara_silent", -1)) == int(world.sky.day)


func say(text: String, secs := 0.0) -> void:
	if silent():
		return
	hud.say(v.display_name, text, secs)
	v.body.speak(text)
	_bark_t = float(cfg.bark_gap)


## One of her lines for something that happened. now: even if she has only just spoken.
func bark(event: String, now := false) -> void:
	if not now and (hush or _bark_t > 0.0 or hud.saying() or story.in_dialogue()):
		return
	var pool: Array = cfg.barks.events.get(event, [])
	if pool.is_empty():
		return
	var i := rng.randi() % pool.size()
	if pool.size() > 1 and _last_line.get(event, -1) == i:
		i = (i + 1) % pool.size()
	_last_line[event] = i
	say(pool[i])


func _heard(id: String) -> bool:
	return id in (state.flags.get("companion_said", []) as Array)


func _notice() -> void:
	if hush or _bark_t > 0.0 or fighting or hud.saying() or story.in_dialogue() or player.dead:
		return
	var here := Vector2(player.global_position.x, player.global_position.z)
	for p: Dictionary in cfg.barks.places:
		if _heard(p.id) or here.distance_to(Vector2(p.at[0], p.at[1])) > float(p.r):
			continue
		if p.has("flag") and not state.has_flag(p.flag) or p.has("unless") and state.has_flag(p.unless):
			continue
		var said: Array = state.flags.get("companion_said", [])
		said.append(p.id)
		state.flags["companion_said"] = said
		say(p.say)
		return
	# The weather, the dark, the water: when they change.
	var now := {"rain": Villager.bad_weather, "night": Villager.hour > 20.0 or Villager.hour < 4.0, "swim": player.swim_state != "dry"}
	for k in now:
		if now[k] and not _saw.get(k, false):
			var kind: String = k
			if k == "rain" and world.weather:
				kind = {"storm": "storm", "thunder": "storm", "snow": "snow", "blizzard": "snow"}.get(world.weather.kind, "rain")
			bark(kind)
	_saw = now


# ---------- Every frame ----------

func _physics_process(delta: float) -> void:
	if not on or player == null:
		return
	_from_far(delta)
	# Your footsteps, for her to walk in.
	if player.horse == null and player.is_on_floor() and player.swim_state == "dry":
		if _crumbs.is_empty() or _crumbs[-1].distance_to(player.global_position) > 0.8:
			_crumbs.append(player.global_position)
			if _crumbs.size() > 90:
				_crumbs.pop_front()


func _process(delta: float) -> void:
	if state == null:
		return
	if _epoch != RegionStore.epoch:
		_sync()
	hud.set_sick(player.sick_t > 0.0)
	for k in cds:
		cds[k] = maxf(0.0, cds[k] - delta)
	_follow_through(delta)
	if _ring_t > 0.0:
		_keep_ring(delta)
	if not on:
		return
	_bark_t -= delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.35
		_watch_foes()
		if not fighting:
			_notice()
	_look_after(delta)


## Called from the far side of the world (a quest that wants them along): somebody that far off has no body, and nobody
## calls their driver. So they turn up near you before they have one.
func _from_far(delta: float) -> void:
	_far_t -= delta
	if _far_t > 0.0 or not is_instance_valid(v) or v.body == null:
		return
	_far_t = 0.5
	if (v.body.is_asleep() or v.process_mode == Node.PROCESS_MODE_DISABLED) and v.global_position.distance_to(player.global_position) > 42.0 \
			and player.swim_state == "dry" and not player.climbing and player.controller == null:
		_appear()


## The third and the fourth of you walk further back: how many are before this one.
func _rank() -> int:
	return maxi(0, party().find(self) - 1)


## What a gesture comes to, at its moment (_gesture).
func _follow_through(delta: float) -> void:
	if _then_t <= 0.0:
		return
	_then_t -= delta
	if _then_t <= 0.0 and _then.is_valid():
		var f := _then
		_then = Callable()
		f.call()


func _later(secs: float, f: Callable) -> void:
	get_tree().create_timer(secs).timeout.connect(func() -> void:
		if is_instance_valid(self):
			f.call())


## Who is after you, and how near.
func _watch_foes() -> void:
	var near := INF
	_foe = null
	for f in get_tree().get_nodes_in_group("foes") + get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(f) or not f.visible or not f.alive() or not f.is_hostile_to_player():
			continue
		if f.has_method("hunting") and not f.hunting():
			continue
		var d: float = f.global_position.distance_to(player.global_position)
		if d < near and d < float(cfg.sight):
			near = d
			_foe = f
	var was := fighting
	fighting = _foe != null and not player.dead
	if fighting:
		_calm = 0.0
		if not was:
			bark("fight")
	elif was:
		_later(1.4, func() -> void:
			if not fighting and not player.dead:
				bark("won"))


## Her gifts, when you need them.
func _look_after(delta: float) -> void:
	if not fighting:
		_calm += delta
	if player.dead or player.in_conversation or _busy > 0.0:
		return
	var d := v.global_position.distance_to(player.global_position)
	var hurt := player.health < player.max_health * float(cfg.mercy.below)
	if hurt and fighting and cds.mercy <= 0.0 and d < 12.0 and player.brawl.is_empty():
		mercy()
	elif hurt and fighting:
		bark("hurt")
	elif player.sick_t > 0.0 and cds.purify <= 0.0 and d < float(cfg.purify.reach):
		purify()
	# Herbs by the way.
	if not fighting and _calm > 12.0 and not behind and post == Vector3.INF and _speed > 1.0:
		_herb_t -= delta
		if _herb_t <= 0.0:
			_find_herbs()


func _gesture(anim: String, at: float, f: Callable) -> void:
	_busy = v.body.play_once(anim, 0.12, 1.0)
	_then = f
	_then_t = at


## Nature's Mercy: a circle of green where wounds close and blighted things burn.
func mercy() -> void:
	cds.mercy = float(cfg.mercy.cooldown)
	bark("mercy", true)
	_face(player.global_position)
	_gesture(cfg.mercy.anim, float(cfg.mercy.at), func() -> void:
		_ring_at = player.oath._under(player.global_position)
		if is_instance_valid(_ring):
			_ring.queue_free()
		_ring = OathPowers.circle(self, _ring_at, float(cfg.mercy.radius), "mercy_seal", GREEN, data)
		_ring_t = float(cfg.mercy.time)
		_burn_t = 0.0
		for f in player._foes():
			if f.get("blighted") == true and _in_ring(f.global_position):
				f.stagger()
		if world.audio:
			world.audio.sfx("mercy", -2.0))


func _in_ring(p: Vector3) -> bool:
	return ((p - _ring_at) * Vector3(1, 0, 1)).length() < float(cfg.mercy.radius) + 0.3 and absf(p.y - _ring_at.y) < 3.0


func _keep_ring(delta: float) -> void:
	_ring_t -= delta
	var full := float(cfg.mercy.time)
	var m := _ring.material_override as ShaderMaterial
	m.set_shader_parameter("grow", clampf((full - _ring_t) / 0.7, 0.0, 1.0))
	m.set_shader_parameter("turn", (full - _ring_t) * 0.1)
	m.set_shader_parameter("field", 0.13)
	m.set_shader_parameter("fade", clampf(_ring_t / 0.9, 0.0, 1.0))
	if _in_ring(player.global_position) and not player.dead:
		player.sick_t = 0.0
		if player.health < player.max_health:
			player._mend(player.max_health * float(cfg.mercy.heal) * delta)
	_burn_t -= delta
	if _burn_t <= 0.0:
		_burn_t = 1.0
		for f in player._foes():
			if f.get("blighted") == true and _in_ring(f.global_position):
				f.take_hit(float(cfg.mercy.burn), _ring_at)
	if _ring_t <= 0.0:
		_ring.queue_free()
		_ring = null


## Purification: the blight out of a wound.
func purify() -> void:
	cds.purify = float(cfg.purify.cooldown)
	_face(player.global_position)
	_gesture(cfg.purify.anim, float(cfg.purify.at), func() -> void:
		player.sick_t = 0.0
		player.fx.ring(player.global_position + Vector3.UP * 1.1, 1.2, Color(GREEN, 0.8))
		if world.audio:
			world.audio.sfx("purify", -3.0)
		bark("purify"))


## Last Breath: a blow that would have been the last isn't (Player.saver). Once a fight at most.
func last_breath() -> bool:
	if not on or cds.breath > 0.0 or v == null or v.global_position.distance_to(player.global_position) > float(cfg.breath.reach):
		return false
	cds.breath = float(cfg.breath.cooldown)
	_face(player.global_position)
	_busy = v.body.play_once(cfg.breath.anim, 0.05, 1.0)
	player.fx.ring(player.global_position + Vector3.UP * 1.1, 2.2, Color(GREEN, 0.9))
	player.fx.wave(player.global_position + Vector3.UP * 0.1, 3.4, 0.7, Color(GREEN, 0.7))
	player.sick_t = 0.0
	for f in player._foes():
		if f.global_position.distance_to(player.global_position) < 4.0 and f.has_method("stagger"):
			f.stagger()
	if world.audio:
		world.audio.sfx("last_breath", 0.0)
	bark("breath", true)
	return true


## A bunch of something useful by the path.
func _find_herbs() -> void:
	_herb_t = rng.randf_range(float(cfg.herbs.every[0]), float(cfg.herbs.every[1]))
	if data.on_path(v.global_position.x, v.global_position.z) > 0.9 or absf(data.terrain_height(v.global_position.x, v.global_position.z) - v.global_position.y) > 0.3 or data.dominant_zone(v.global_position.x, v.global_position.z) in [1, 2]:
		_herb_t = 20.0   # nothing grows here: a little further on
		return
	bark("herb")
	_gesture("PickUp_Table", 0.5, func() -> void: state.add_item(str(cfg.herbs.item), 1))


## You have slept or rested: what she made of the herbs meanwhile.
func on_rest() -> void:
	if not on:
		return
	var id := str(cfg.herbs.item)
	var n := int(cfg.herbs.needs)
	if state.count(id) >= n:
		state.remove_item(id, n)
		state.add_item(str(cfg.herbs.makes), 1)
		_later(3.0, func() -> void: bark("brew", true))


# ---------- Walking ----------

## The ground there, or the floor you are on (not the roof over it).
func _floor(at: Vector3) -> float:
	return data.height_under(at.x, at.z, maxf(player.global_position.y, v.global_position.y) + 1.6)


func _face(at: Vector3) -> void:
	var to := (at - v.global_position) * Vector3(1, 0, 1)
	if to.length() > 0.1:
		v.rotation.y = atan2(to.x, to.z)


## Moves her, instead of her own day (Villager.driver).
func drive(delta: float) -> void:
	v.timer = 9.0
	if _busy > 0.0:
		_busy -= delta
		_speed = 0.0
		_ground(delta)
		return
	if post != Vector3.INF:
		if behind:
			_get_down()
		_at_post(delta)
		return
	if rides and player.horse != null and player.mount_anim.is_empty():
		_ride(delta)
		return
	if behind:
		_get_down()
	var d := v.global_position.distance_to(player.global_position)
	var off_ground := player.swim_state != "dry" or player.climbing or player.controller != null and not player.is_on_floor()
	if d > 42.0 and not off_ground or _stuck > 2.5 and not _seen():
		if _appear():
			if d > 60.0:
				bark("back")
			return
	if fighting and is_instance_valid(_foe):
		_in_a_fight(delta)
	else:
		_follow(delta)
	_out_of_the_way(delta)
	_ground(delta)
	# Not getting anywhere?
	if _speed > 1.0 and (v.global_position - _last).length() < _speed * delta * 0.25:
		_stuck += delta
	elif d < 8.0 or _speed <= 1.0 and d < 12.0:
		_stuck = maxf(0.0, _stuck - delta)
	_last = v.global_position


## On your trail, or beside you where the ground is open and you are not in a hurry.
func _follow(delta: float) -> void:
	var p := player.global_position
	var to := (p - v.global_position) * Vector3(1, 0, 1)
	var d := to.length()
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	var gap := float(cfg.gap) + 1.3 * _rank()
	if pace < 0.4 and d < gap + 0.7 and absf(p.y - v.global_position.y) < 1.4:
		_rest(delta)
		_crumbs.clear()
		return
	_still = 0.0
	if pace > 0.6 and pace < 5.4 and d < 7.0 and absf(p.y - v.global_position.y) < 1.0:
		var s := _side_spot()
		if s != Vector3.INF:
			_crumbs.clear()
			var away := ((s - v.global_position) * Vector3(1, 0, 1)).length()
			_step(s, clampf(pace + (away - 0.3) * 1.2, 0.8, 7.0), delta)
			return
	while not _crumbs.is_empty() and ((_crumbs[0] - v.global_position) * Vector3(1, 0, 1)).length() < 0.75:
		_crumbs.pop_front()
	var left := 0.0
	var from := v.global_position
	for c in _crumbs:
		left += from.distance_to(c)
		from = c
	left += from.distance_to(p)
	if left < gap and pace < 1.0:
		_rest(delta)
		return
	var goal: Vector3 = _crumbs[0] if not _crumbs.is_empty() else p
	_step(goal, clampf(pace + (left - gap) * 0.9, 1.0, 9.6), delta)


## Not between you and your own view: a step to the side, on whichever hand she is already.
func _out_of_the_way(delta: float) -> void:
	var cam := player.camera.global_position
	v.body.visible = Vector2(cam.x - v.global_position.x, cam.z - v.global_position.z).length() > 0.75 or absf(cam.y - v.global_position.y - 1.2) > 1.4
	var a := cam * Vector3(1, 0, 1)
	var line := player.global_position * Vector3(1, 0, 1) - a
	var to := v.global_position * Vector3(1, 0, 1) - a
	var along := to.dot(line) / maxf(line.length_squared(), 0.01)
	if along < -0.15 or along > 0.92 or line.length() < 0.8:
		return
	var off := to - line * along
	if off.length() > 0.95:
		return
	var way := off.normalized() if off.length() > 0.05 else Vector3(-line.z, 0, line.x).normalized() * _hand
	var s := v.global_position + way * minf(delta * 2.6, 0.95 - off.length())
	if absf(_floor(s) - v.global_position.y) < 0.6 and not v._deep_at(s) and v._in_sight(s + way * 0.3):
		v.global_position = Vector3(s.x, v.global_position.y, s.z)


## A place at your shoulder: free ground, in sight of you, on whichever hand is clear.
func _side_spot() -> Vector3:
	var yaw := player.body.rotation.y
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(-fwd.z, 0, fwd.x)
	for h in [_hand, -_hand]:
		var s: Vector3 = player.global_position + right * h * 1.35 - fwd * 0.75
		var y: float = _floor(s)
		if absf(y - player.global_position.y) > 1.0 or v._deep_at(s):
			continue
		var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.9, s + Vector3.UP * 0.9 + right * h * 0.35)
		q.exclude = [player.get_rid()] + v._self_rid()
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			_hand = h
			return s
	return Vector3.INF


## A step towards somewhere, round what is in the way.
func _step(goal: Vector3, speed: float, delta: float, round_things := true) -> void:
	var to := (goal - v.global_position) * Vector3(1, 0, 1)
	var d := to.length()
	_speed = move_toward(_speed, speed, delta * 11.0)
	if d < 0.06:
		return
	var dir := to / d
	if d > 0.5 and _speed < 7.0 and round_things:
		dir = v._steer(dir, delta)
	if v._deep_at(v.global_position + dir * 0.9):
		_speed = 0.0
		_rest(delta)   # she won't swim: she goes round when you have crossed
		_stuck += delta
		return
	v.global_position += dir * minf(_speed * delta, d)
	v.rotation.y = lerp_angle(v.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-9.0 * delta))
	var anim := "Walk" if _speed < 2.4 else ("Jog_Fwd" if _speed < 5.6 else "Sprint")
	v.body.play(anim, 0.22, _speed / Villager._anim_speed(anim))


## Standing with you: she watches you, then the country, then whatever is growing at her feet.
func _rest(delta: float) -> void:
	_speed = move_toward(_speed, 0.0, delta * 14.0)
	_still += delta
	var at := player.global_position
	var look := atan2(at.x - v.global_position.x, at.z - v.global_position.z)
	if _still > 9.0:
		look = player.yaw + PI + 0.5 * _hand
	v.rotation.y = lerp_angle(v.rotation.y, look, 1.0 - exp(-3.0 * delta))
	v.body.play("Arms_Folded" if fmod(_still, 40.0) > 26.0 else "Idle", 0.45)
	# In your way: a step aside.
	var to := (v.global_position - at) * Vector3(1, 0, 1)
	if to.length() < 0.75 and player.move_intent.length() > 0.2:
		v.global_position += Vector3(-to.z, 0, to.x).normalized() * delta * 2.0


## Behind you, as far from it as she can be and still reach you.
func _in_a_fight(delta: float) -> void:
	var p := player.global_position
	var away := (p - _foe.global_position) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.2 else (v.global_position - p).normalized()
	var spot := Vector3.INF
	for a in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var s: Vector3 = p + away.rotated(Vector3.UP, a) * float(cfg.fight_distance)
		s.y = _floor(s)
		if absf(s.y - p.y) < 2.0 and not v._deep_at(s):
			spot = s
			break
	if spot == Vector3.INF:
		spot = p + away * 2.0
	var d := ((spot - v.global_position) * Vector3(1, 0, 1)).length()
	if d > (1.8 if _speed < 0.5 else 0.5):
		_step(spot, clampf(d * 1.6, 2.6, 7.5), delta)
	else:
		_speed = move_toward(_speed, 0.0, delta * 14.0)
		_face(_foe.global_position)
		v.body.play("Idle", 0.3)
	_crumbs.clear()


func _at_post(delta: float) -> void:
	var d := ((post - v.global_position) * Vector3(1, 0, 1)).length()
	if d > 30.0 and not _seen():
		v.global_position = post
	if d > 0.35:
		_step(post, clampf(d * 1.2, 1.2, 5.0), delta)
	else:
		_speed = 0.0
		v.rotation.y = lerp_angle(v.rotation.y, post_yaw, 1.0 - exp(-6.0 * delta))
		v.body.play(post_anim, 0.35)
	_ground(delta)
	_crumbs.clear()


## Feet on the ground, without popping down steps and off ledges.
func _ground(delta: float) -> void:
	var y := v.global_position.y
	v.body.position.y = 0.0
	v._stick_to_ground()
	if absf(v.global_position.y - y) < 5.0:
		v.global_position.y = move_toward(y, v.global_position.y, delta * (3.0 + absf(v.global_position.y - y) * 9.0))
	v.body.foot_plant = _speed < 0.2


## In your view (or near enough to be heard)?
func _seen() -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_to(v.global_position) < 60.0 and cam.is_position_in_frustum(v.global_position + Vector3.UP)


## Left far behind (a horse, a boat, a map): she turns up again, from behind you.
func _appear() -> bool:
	var p := player.global_position
	var back := player.cam_pivot.global_basis.z * Vector3(1, 0, 1)
	back = back.normalized() if back.length() > 0.05 else Vector3.BACK
	var space := get_world_3d().direct_space_state
	for r: float in [7.5, 6.0, 9.5, 4.5, 3.0]:
		for a: float in [0.55, -0.55, 0.9, -0.9, 0.3, -0.3, 0.0]:
			var s := p + back.rotated(Vector3.UP, a) * r
			var floor_y := v._surface(Vector3(s.x, p.y + 1.2, s.z), p.y - 2.5)
			s.y = maxf(floor_y, _floor(s)) if absf(_floor(s) - p.y) < 3.0 else floor_y
			if s.y == -INF or absf(s.y - p.y) > 3.0 or v._deep_at(s):
				continue
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, s + Vector3.UP * 1.0)
			q.exclude = [player.get_rid()] + v._self_rid()
			if not space.intersect_ray(q).is_empty():
				continue
			_place(s)
			return true
	return false


func _place(s: Vector3) -> void:
	v.global_position = s
	_last = s
	_speed = 0.0
	_stuck = 0.0
	_crumbs.clear()
	_face(player.global_position)


# ---------- Riding ----------

func _ride(delta: float) -> void:
	var h := player.horse
	if not behind:
		var d := v.global_position.distance_to(h.global_position)
		if d > 5.0 and d < 26.0 and _still < 5.0 and h.speed < 4.0:
			_still += delta
			_step(h.global_position, 6.5, delta)
			_ground(delta)
			return
		behind = true
		_still = 0.0
		_hop = 0.0 if d < 6.0 else 1.0
		_hop_from = v.global_position
		if not _heard("horse"):
			var said: Array = state.flags.get("companion_said", [])
			said.append("horse")
			state.flags["companion_said"] = said
			bark("horse", true)
	_hop = minf(1.0, _hop + delta / 0.7)
	var fwd := Vector3(-sin(h.rotation.y), 0, -cos(h.rotation.y))
	var seat := h.global_position - fwd * 0.46
	var up := player.body.position.y + 0.02
	if _hop < 1.0:
		var k := smoothstep(0.0, 1.0, _hop)
		v.global_position = _hop_from.lerp(seat, k)
		v.body.position.y = up * k + 0.5 * sin(PI * k)
	else:
		v.global_position = seat
		v.body.position.y = up
	v.rotation.y = lerp_angle(v.rotation.y, h.rotation.y + PI, 1.0 if _hop >= 1.0 else 0.25)
	v.body.foot_plant = false
	v.body.play("Ride", 0.25)


func _get_down() -> void:
	behind = false
	v.body.position.y = 0.0
	var side := player.body.global_basis.x * Vector3(1, 0, 1)
	for s in [1.3, -1.3]:
		var at: Vector3 = player.global_position + side.normalized() * s - player.body.global_basis.z * 0.9
		at.y = _floor(at)
		if absf(at.y - player.global_position.y) < 1.5 and not v._deep_at(at):
			_place(at)
			return
	_place(player.global_position)
