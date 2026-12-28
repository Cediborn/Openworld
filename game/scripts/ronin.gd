class_name Ronin
extends Companion
## Kaizen on the road with you. He walks on the other side from Elara, or behind her where there isn't room, goes on foot
## where you ride and turns up again, and when somebody is after you he is in among them: quick cuts, an edge of wind that
## goes through whoever stands in its way (Wind Blade), and now and then he is simply on the far side of somebody
## (Lightning Draw). Nobody turns on him. Numbers and words: data/ronin.json.
##
## Where he is, is kept in the story flag "ronin": "with" (you), "waits" (at the tea house: ActTwo's posts), or nothing.

static var ronin: Ronin

const ID := "kaizen"
const WIND := Color(0.55, 0.82, 1.0)

var _cut_t := 1.0
var _wind_t := 2.0
var _draw_t := 5.0
var _round := 1.0
var _dash := {}
var _drawn := false


func _enter_tree() -> void:
	ronin = self
	all[ID] = self


func _exit_tree() -> void:
	if ronin == self:
		ronin = null
	if all.get(ID) == self:
		all.erase(ID)


func who_id() -> String:
	return ID


func flag_name() -> String:
	return "ronin"


func _with_word() -> String:
	return "with"


## Where his numbers and words are.
func _file() -> String:
	return "res://data/ronin.json"


## How he looks, his name, and the sword at his side.
func _looks() -> Dictionary:
	return {"name": "Kaizen", "cast": Cast.KAIZEN, "sword": "katana", "lines": ["Hm."], "seed": 7300, "walk": 1.5}


## Is he travelling with you?
static func with_us() -> bool:
	return ronin != null and ronin.on and is_instance_valid(ronin.v)


func begin(w: Node) -> void:
	world = w
	data = w.data
	player = w.player
	story = w.story
	state = w.state
	hud = w.hud
	quests = w.quests
	rides = false
	_hand = -1.0
	rng.randomize()
	cfg = JSON.parse_string(FileAccess.get_file_as_string(_file()))
	player.died.connect(func() -> void:
		if on:
			_later(4.4, func() -> void: bark("died", true)))
	_sync()


## Reads from the save whether he is with you (after a load, too).
func _sync() -> void:
	_epoch = RegionStore.epoch
	var where := str(state.flags.get(flag_name(), ""))
	if (on or at_camp) and not is_instance_valid(v):
		on = false
		at_camp = false
	if where == "camp":
		if not at_camp:
			_make()
			settle(true)
	elif where == "with" and not on:
		_make()
		join(true)
	elif where != "with" and (on or at_camp):
		leave(true)


## Takes over somebody who is standing there already, or brings him.
func take(who: Villager) -> void:
	v = who


func _make() -> void:
	var id := who_id()
	if story.by_id.has(id):
		v = story.by_id[id]
		return
	var l := _looks()
	var look: Dictionary = (l.cast as Dictionary).duplicate(true)
	if l.sword != "":
		look["accessories"] = ["sword"]
	var p := player.global_position
	v = story.spawn_villager({"id": id, "name": l.name, "home": [p.x, p.z], "role": "story", "mode": "story", "keep": true, "outfit": look, "lines": {"default": l.lines}, "walk_speed": l.walk, "talk_anim": "Idle_Talking"}, int(l.seed))
	if l.sword != "":
		v.body.set_sword_model(l.sword)
	v.global_position = p


func join(quiet := false) -> void:
	if on or not is_instance_valid(v):
		return
	on = true
	at_camp = false
	state.flags[flag_name()] = "with"
	state.changed.emit()
	if v.hiding:
		v.set_hiding(false)
	v.path = []
	v.walking = false
	v.local = true
	v.driver = drive
	v.talk_hook = _talk
	v.quiet = true
	if v._col:
		v._col.set_deferred("disabled", true)
	_crumbs.clear()
	_stuck = 0.0
	if not quiet:
		bark("join", true)


## He goes and waits at the tea house (ActTwo brings him there). quiet: another adventure, where he isn't with you.
func leave(quiet := false) -> void:
	if not on and not at_camp:
		return
	if not quiet and Camp.known(state):
		settle()
		return
	on = false
	at_camp = false
	if not quiet:
		state.flags[flag_name()] = "waits"
		state.changed.emit()
		bark("leave", true)
	if is_instance_valid(v):
		v.driver = Callable()
		v.talk_hook = Callable()
		v.quiet = false
		if quiet:
			story.remove_villager(who_id())
		elif ActTwo.instance and who_id() == ID:
			ActTwo.instance.has_left(v)
	v = null


func _talk() -> Dictionary:
	if at_camp:
		return _camp_talk()
	return {"lines": thought(), "choices": ["Let's go on.", "Wait at the camp. I'll come and find you." if Camp.known(state) else "Wait at the tea house. I'll come and find you."],
		"on_choice": func(i: int) -> Dictionary:
			if i == 1:
				_later(0.1, leave)
			return {}}


func _process(delta: float) -> void:
	if state == null:
		return
	if _epoch != RegionStore.epoch:
		_sync()
	if not on or not is_instance_valid(v):
		return
	_bark_t -= delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.35
		_watch_foes()
		if not fighting:
			_notice()
	_sheathe()
	_follow_through(delta)
	if not _dash.is_empty():
		_run_through(delta)


## His hand is on it only while there is something to use it on.
func _sheathe() -> void:
	if v.body == null or v.body.is_asleep():
		return
	var want := fighting and post == Vector3.INF
	if want != _drawn:
		_drawn = want
		v.body.set_sword_drawn(want)
		if world.audio and want:
			world.audio.play_at("sword_draw", v.global_position + Vector3.UP, -8.0, 1.05, 30.0)


## On the side where Elara isn't.
func _side_spot() -> Vector3:
	if _rank() > 0:                  # (both sides are taken)
		return Vector3.INF
	var other: Companion = null      # (whoever else is with you: she has her side, or the first of two men has his)
	for c in party():
		if c != self and (c is not Ronin or c.get_index() < get_index()):
			other = c
	if other and other.post == Vector3.INF:
		_hand = -other._hand
	var h := _hand
	var s := super()
	if _hand != h and other:      # that side is taken
		_hand = h
		return Vector3.INF
	return s


# ---------- In a fight ----------

func _in_a_fight(delta: float) -> void:
	_cut_t -= delta
	_wind_t -= delta
	_draw_t -= delta
	var at := _foe.global_position
	var to := (at - v.global_position) * Vector3(1, 0, 1)
	var d: float = to.length() - _foe.hit_radius()
	if _calm > 0.5:      # it has only just begun
		_wind_t = maxf(_wind_t, float(cfg.wind.wait))
		_draw_t = maxf(_draw_t, float(cfg.draw.wait))
	_calm = 0.0
	if _draw_t <= 0.0 and d > float(cfg.draw.from) and d < float(cfg.draw.to) and _clear_to(at):
		_lightning_draw()
		return
	if _wind_t <= 0.0 and d < float(cfg.wind.reach) and d > 1.2 and _clear_to(at):
		_wind_blade()
		return
	if _cut_t <= 0.0 and d < float(cfg.cut.reach):
		_cut()
		return
	# Round them, on the side you aren't on.
	var away := (v.global_position - at) * Vector3(1, 0, 1)
	var yours := (player.global_position - at) * Vector3(1, 0, 1)
	if away.length() < 0.1:
		away = Vector3.RIGHT
	if absf(away.normalized().signed_angle_to(yours.normalized(), Vector3.UP)) < 1.0:
		_round = -signf(away.normalized().signed_angle_to(yours.normalized(), Vector3.UP) + 0.001)
	var close: float = float(cfg.cut.reach) * 0.8 if _cut_t < 0.6 else float(cfg.fight_distance)
	var spot: Vector3 = at + away.normalized().rotated(Vector3.UP, 0.35 * _round) * (close + _foe.hit_radius())
	spot.y = _floor(spot)
	if absf(spot.y - at.y) > 2.0 or v._deep_at(spot):
		_round = -_round
		_follow(delta)
		return
	var gap := ((spot - v.global_position) * Vector3(1, 0, 1)).length()
	if gap > 0.5:
		_step(spot, clampf(gap * 2.0, 1.4, 6.6), delta)
		if gap < 3.0:
			_face(at)
	else:
		_speed = move_toward(_speed, 0.0, delta * 14.0)
		_face(at)
		v.body.play("Sword_Idle", 0.25)
	_crumbs.clear()


func _clear_to(at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3.UP, at + Vector3.UP)
	q.collision_mask = 1
	q.exclude = v._self_rid()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider is CharacterBody3D


func _blow(k: float) -> float:
	return float(player.combat.get("sword_damage", 34.0)) * player.damage_mult * k


func _swish(name: String, db: float, pitch := 1.0) -> void:
	if world.audio:
		world.audio.play_at(name, v.global_position + Vector3.UP * 1.2, db, pitch * rng.randf_range(0.95, 1.05), 45.0)


func _cut() -> void:
	_cut_t = rng.randf_range(float(cfg.cut.every[0]), float(cfg.cut.every[1]))
	_face(_foe.global_position)
	_swish("sword_swing_1", -5.0)
	var foe := _foe
	_gesture(["Sword_Slash1", "Sword_Slash2"][rng.randi() % 2], 0.30, func() -> void:
		if is_instance_valid(foe) and foe.alive() and foe.global_position.distance_to(v.global_position) - foe.hit_radius() < float(cfg.cut.reach) + 0.6:
			_strike(foe, float(cfg.cut.k), 0.35))


func _strike(foe: Node3D, k: float, power: float) -> void:
	if player.fx:
		player.fx.hit(foe.global_position + Vector3.UP * 1.1, (foe.global_position - v.global_position).normalized(), ImpactFx.made_of(foe), power)
	foe.take_hit(_blow(k), v.global_position)


## Wind Blade.
func _wind_blade() -> void:
	_wind_t = float(cfg.wind.every)
	_face(_foe.global_position)
	_gesture("Sword_Slash3", 0.34, func() -> void:
		var way := Vector3(sin(v.rotation.y), 0, cos(v.rotation.y))
		var b := WindBlade.new()
		add_child(b)
		b.fly(v.global_position + Vector3.UP * 1.05 + way * 0.8, way, cfg.wind.wave)
		_swish("wind_blade", 0.0)
		var met := {}
		b.meets = func(at: Vector3, half: float) -> bool:
			for f in player._foes():
				if met.has(f) or not f.alive():
					continue
				if Vector2(f.global_position.x - at.x, f.global_position.z - at.z).length() < half + f.hit_radius() and absf(f.global_position.y + 0.9 - at.y) < 1.8:
					met[f] = true
					_strike(f, float(cfg.wind.k), 0.6)
			return false)


## Lightning Draw: he is here, and then he is behind them.
func _lightning_draw() -> void:
	_draw_t = float(cfg.draw.every)
	var at := _foe.global_position
	var way := ((at - v.global_position) * Vector3(1, 0, 1)).normalized()
	var to: Vector3 = at + way * (1.5 + _foe.hit_radius())
	to.y = _floor(to)
	if absf(to.y - at.y) > 1.6 or v._deep_at(to):
		to = at - way * (1.2 + _foe.hit_radius())
	_face(at)
	bark("draw")
	_busy = v.body.play_once("Flash_Cut", 0.06, 1.1)
	_dash = {"t": 0.0, "from": v.global_position, "to": to, "foe": _foe, "hit": false}


func _run_through(delta: float) -> void:
	_dash.t += delta
	var k := clampf((_dash.t - 0.32) / 0.10, 0.0, 1.0)
	if k <= 0.0:
		return
	if not _dash.hit:
		_dash.hit = true
		_swish("lightning_draw", 2.0)
		if player.fx:
			player.fx.streak(_dash.from + Vector3.UP * 1.0, _dash.to + Vector3.UP * 1.0, WIND)
		var foe = _dash.foe
		if is_instance_valid(foe) and foe.alive():
			_strike(foe, float(cfg.draw.k), 0.9)
			if is_instance_valid(foe) and foe.alive() and foe.has_method("stagger"):
				foe.stagger()
	v.global_position = (_dash.from as Vector3).lerp(_dash.to, k)
	if k >= 1.0:
		_dash = {}
