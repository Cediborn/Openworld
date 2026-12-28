class_name Asare
extends Ronin
## Asare on the road with you: the twin who asks first. When somebody is after you, or when you ride, he is a dark wolf
## with amber eyes; when it is over he is himself again, and looks at his hands. The wolf runs beside your horse, bites,
## leaps, and sometimes howls, and those who hear it forget what they were about to do. From act 4 on (flag "asare_leopard")
## he has a second skin for a fight on foot: a leopard, who isn't there, and then is behind you. Numbers and words:
## data/asare.json.

const HIM := "asare"
const AMBER := Color(1.0, 0.62, 0.20)

var wolf: WolfSkin
## Is he the wolf just now?
var shifted := false
var _shift_t := 0.0
var _bite_t := 1.0
var _leap_t := 3.0
var _howl_t := 9.0
var _still_t := 0.0
var _leap := {}
## His skins, and which one he has on: "wolf" or "leopard".
var skins := {}
var skin := "wolf"
var _stalk_t := 2.5
var _gone_t := -1.0


## The wolf he turns into: an animal's body (Creature) that thinks nothing of its own; Asare moves it.
class WolfSkin:
	extends Creature

	func _process(delta: float) -> void:
		if skeleton == null or not visible:
			return
		t += delta
		var fast := speed > float(cfg.walk_speed) * 2.0
		run_mix = move_toward(run_mix, 1.0 if fast else 0.0, delta * 3.5)
		phase = fposmod(phase + speed * delta / (lerpf(float(cfg.walk_stride), float(cfg.run_stride), run_mix) * size_scale), 1.0)
		if state == State.ATTACK:
			atk_t += delta
			if atk_t > _atk_total():
				state = State.IDLE
				atk = {}
		_tail_spring()
		_pose()

	## One of the wolf's own moves (creatures.json, "wolf": bite, pounce).
	func strike(what: String) -> float:
		for m: Dictionary in cfg.attacks:
			if m.name == what:
				atk = m
				atk_t = 0.0
				state = State.ATTACK
				return float(m.windup)
		return 0.0


func _enter_tree() -> void:
	all[HIM] = self


func _exit_tree() -> void:
	if all.get(HIM) == self:
		all.erase(HIM)


func who_id() -> String:
	return HIM


func flag_name() -> String:
	return "asare"


func _file() -> String:
	return "res://data/asare.json"


func _looks() -> Dictionary:
	return {"name": "Asare", "cast": Cast.ASARE, "sword": "", "lines": ["Hm. Listen."], "seed": 7320, "walk": 1.5}


func _sheathe() -> void:
	pass


## Wolf, or man. Smoke between the two.
func shift(to_wolf: bool, quiet := false) -> void:
	if shifted == to_wolf or v == null or v.body == null:
		return
	shifted = to_wolf
	_shift_t = 0.9
	_gone_t = -1.0
	if to_wolf:
		skin = "leopard" if state.has_flag("asare_leopard") and player.horse == null else "wolf"
		if wolf:
			wolf.visible = false
		wolf = skins.get(skin)
	if to_wolf and (wolf == null or not is_instance_valid(wolf) or wolf.get_parent() != v):
		wolf = WolfSkin.new()
		var c: Dictionary = (world.features.species[skin] as Dictionary).duplicate(true)
		c["scale"] = [1.22, 1.22] if skin == "wolf" else [1.10, 1.10]
		wolf.setup(c, 5)
		wolf.remove_from_group("creatures")
		if skin == "wolf":
			wolf.mat.set_shader_parameter("tint", 0.42)
		v.add_child(wolf)
		wolf.rotation.y = PI          # (animals look along -z, people along +z)
		skins[skin] = wolf
	if wolf:
		wolf.visible = to_wolf
	v.body.visible = not to_wolf
	if quiet:
		return
	if player.fx:
		for h: float in [0.3, 0.9, 1.4]:
			player.fx.hit(v.global_position + Vector3.UP * h, Vector3.UP, "smoke", 0.35)
		player.fx.ring(v.global_position + Vector3.UP * 0.7, 1.3, Color(AMBER, 0.7))
	if world.audio:
		world.audio.play_at("wolf_shift", v.global_position + Vector3.UP, -2.0, 1.0 if to_wolf else 1.2, 45.0)


func _process(delta: float) -> void:
	super(delta)
	if v == null or not is_instance_valid(v) or v.body == null:
		return
	_shift_t -= delta
	if at_camp or not on:
		if shifted:
			shift(false, true)
		return
	var riding: bool = player.horse != null and player.mount_anim.is_empty()
	var want: bool = post == Vector3.INF and not hush and (fighting or riding)
	if want:
		_still_t = 0.0
	else:
		_still_t += delta
	if want and not shifted and _shift_t <= 0.0:
		shift(true)
	elif shifted and not want and _shift_t <= 0.0 and (_still_t > 2.2 or post != Vector3.INF or hush):
		shift(false)
	if shifted:
		v.body.visible = false
		wolf.speed = _speed
		if skin == "leopard" and riding and _shift_t <= 0.0:      # (nobody rides with a leopard beside the horse)
			shift(false, true)


func _out_of_the_way(delta: float) -> void:
	super(delta)
	if shifted:
		wolf.visible = v.body.visible
		v.body.visible = false


## The wolf keeps up with a horse.
func _follow(delta: float) -> void:
	if shifted and player.horse != null:
		var h := player.horse
		var fwd := Vector3(-sin(h.rotation.y), 0, -cos(h.rotation.y))
		var side := Vector3(-fwd.z, 0, fwd.x) * 3.2 * signf(_hand)
		var spot := h.global_position + side - fwd * 1.0
		var gap := ((spot - v.global_position) * Vector3(1, 0, 1)).length()
		if gap < 0.6 and h.speed < 0.4:
			_rest(delta)
			return
		_step(spot, clampf(absf(h.speed) + (gap - 0.4) * 1.4, 1.0, 17.0), delta)
		_crumbs.clear()
		return
	super(delta)


func _in_a_fight(delta: float) -> void:
	if not shifted:
		_follow(delta)
		return
	if skin == "leopard" and _stalking(delta):
		return
	_bite_t -= delta
	_leap_t -= delta
	_howl_t -= delta
	if _calm > 0.5:
		_howl_t = maxf(_howl_t, float(cfg.howl.wait))
	_calm = 0.0
	if not _leap.is_empty():
		_leaping(delta)
		return
	var at := _foe.global_position
	var to := (at - v.global_position) * Vector3(1, 0, 1)
	var d: float = to.length() - _foe.hit_radius()
	if _howl_t <= 0.0 and d < 7.0 and skin == "wolf":
		_howl()
		return
	if _leap_t <= 0.0 and d > float(cfg.leap.from) and d < float(cfg.leap.to) and _clear_to(at):
		_leap_t = float(cfg.leap.every)
		_face(at)
		wolf.strike("pounce")
		_leap = {"t": 0.0, "from": v.global_position, "foe": _foe, "hit": false}
		return
	if _bite_t <= 0.0 and d < float(cfg.bite.reach):
		_bite_t = rng.randf_range(float(cfg.bite.every[0]), float(cfg.bite.every[1]))
		_face(at)
		var foe := _foe
		var k := wolf.strike("bite")
		_busy = 0.55
		_then_t = k + 0.05
		_then = func() -> void:
			if is_instance_valid(foe) and foe.alive() and foe.global_position.distance_to(v.global_position) - foe.hit_radius() < float(cfg.bite.reach) + 0.6:
				_strike(foe, float(cfg.bite.k), 0.35)
				_swish("wolf_bite", -2.0)
		return
	# Round them, low, on the side you aren't on.
	var away := (v.global_position - at) * Vector3(1, 0, 1)
	var yours := (player.global_position - at) * Vector3(1, 0, 1)
	if away.length() < 0.1:
		away = Vector3.RIGHT
	if absf(away.normalized().signed_angle_to(yours.normalized(), Vector3.UP)) < 1.1:
		_round = -signf(away.normalized().signed_angle_to(yours.normalized(), Vector3.UP) + 0.001)
	var close: float = float(cfg.bite.reach) * 0.75 if _bite_t < 0.5 else float(cfg.fight_distance)
	var spot: Vector3 = at + away.normalized().rotated(Vector3.UP, 0.55 * _round) * (close + _foe.hit_radius())
	spot.y = _floor(spot)
	if absf(spot.y - at.y) > 2.0 or v._deep_at(spot):
		_round = -_round
		_follow(delta)
		return
	var gap := ((spot - v.global_position) * Vector3(1, 0, 1)).length()
	_step(spot, clampf(gap * 2.6, 1.6, 8.5), delta)
	if gap < 1.4:
		_face(at)
	_crumbs.clear()


## The leopard: he is gone, and then he is behind them. True while that is so.
func _stalking(delta: float) -> bool:
	if _calm > 0.5:
		_stalk_t = maxf(_stalk_t, float(cfg.stalk.wait))
	_stalk_t -= delta
	if _gone_t >= 0.0:
		_calm = 0.0
		_gone_t -= delta
		if _gone_t > 0.0:
			return true
		_gone_t = -1.0
		wolf.visible = true
		if not is_instance_valid(_foe) or not _foe.alive():
			return false
		var back := Vector3(-sin(_foe.rotation.y), 0, -cos(_foe.rotation.y)) if not _foe is Creature else Vector3(sin(_foe.rotation.y), 0, cos(_foe.rotation.y))
		var spot: Vector3 = _foe.global_position + back * (float(cfg.stalk.behind) + _foe.hit_radius())
		spot.y = _floor(spot)
		if absf(spot.y - _foe.global_position.y) < 1.6 and not v._deep_at(spot):
			v.global_position = spot
			_last = spot
		_face(_foe.global_position)
		if player.fx:
			player.fx.hit(v.global_position + Vector3.UP * 0.6, Vector3.UP, "smoke", 0.3)
		wolf.strike("pounce")
		_leap = {"t": 0.12, "from": v.global_position, "foe": _foe, "hit": false, "k": float(cfg.stalk.k)}
		return false
	if _stalk_t <= 0.0 and _leap.is_empty() and _busy <= 0.0 and is_instance_valid(_foe) and _foe.global_position.distance_to(v.global_position) < 11.0:
		_stalk_t = float(cfg.stalk.every)
		_gone_t = float(cfg.stalk.gone)
		if player.fx:
			for h: float in [0.3, 0.7]:
				player.fx.hit(v.global_position + Vector3.UP * h, Vector3.UP, "smoke", 0.35)
		wolf.visible = false
		return true
	return false


func _leaping(delta: float) -> void:
	_leap.t += delta
	var foe = _leap.foe
	if not is_instance_valid(foe):
		_leap = {}
		return
	var k := clampf((_leap.t - 0.38) / 0.34, 0.0, 1.0)
	var at: Vector3 = foe.global_position
	var way: Vector3 = ((at - _leap.from) * Vector3(1, 0, 1)).normalized()
	var to: Vector3 = at - way * (0.7 + foe.hit_radius())
	to.y = _floor(to)
	v.global_position = (_leap.from as Vector3).lerp(to, k) + Vector3.UP * 0.8 * sin(PI * k)
	_speed = 0.0
	if k > 0.85 and not _leap.hit:
		_leap.hit = true
		if foe.alive():
			_strike(foe, float(_leap.get("k", cfg.leap.k)), 0.8)
			_swish("wolf_bite", 0.0, 0.85)
			if is_instance_valid(foe) and foe.alive() and foe.has_method("stagger"):
				foe.stagger()
	if k >= 1.0:
		_leap = {}
		_last = v.global_position


## They all look round.
func _howl() -> void:
	_howl_t = float(cfg.howl.every)
	_busy = 1.1
	bark("draw")
	if world.audio:
		world.audio.play_at("wolf_howl", v.global_position + Vector3.UP, 0.0, 1.1, 120.0)
	if player.fx:
		player.fx.wave(v.global_position + Vector3.UP * 0.1, float(cfg.howl.reach), 0.9, Color(AMBER, 0.7))
	for f in player._foes():
		if f.alive() and f.global_position.distance_to(v.global_position) < float(cfg.howl.reach) and f.has_method("stagger"):
			f.stagger()
