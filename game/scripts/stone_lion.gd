class_name StoneLion
extends Boss
## One of the two temple lions above Tsukimi: First, with his mouth open to say the first word, and Last,
## with his shut to keep the last one. Old stone, as big as a cart. This is the animal; who fights whom,
## and by what rules, is LionGate's. Numbers: data/stone_lions.json.
##
## Posing is the Stone Hart's way: a handful of numbers (`p`) eased from pose to pose, and legs that
## follow by two-bone IK, so the paws stay where they stand.

signal noise(kind: String, at: Vector3)
signal paw(at: Vector3, hard: float)
## Struck by the player while in this mode (LionGate keeps the rules).
signal struck(amount: float, was: String)
## As low as it may go for now.
signal low

const STAND := {"drop": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0, "shift": 0.0, "bend": 0.0, "neck": 0.0, "neck_yaw": 0.0, "head": 0.0, "head_yaw": 0.0,
	"up_l": 0.0, "up_r": 0.0, "out_l": 0.0, "out_r": 0.0, "side_l": 0.0, "side_r": 0.0, "sit": 0.0}
const POSES := {
	"sit": {"sit": 1.0, "pitch": 0.42, "drop": 0.34, "shift": 0.10, "neck": -0.34, "head": -0.06},
	"yield": {"sit": 1.0, "pitch": 0.36, "drop": 0.42, "shift": 0.10, "neck": -0.86, "head": -0.32},
	"bow": {"drop": 0.34, "pitch": -0.30, "shift": 0.22, "neck": -0.55, "head": 0.30, "out_l": 0.34, "out_r": 0.34},
	"crouch": {"drop": 0.46, "pitch": -0.08, "shift": 0.30, "neck": -0.42, "head": 0.24},
	"fly": {"drop": -0.05, "pitch": 0.16, "neck": -0.10, "up_l": 0.55, "up_r": 0.55, "out_l": 0.85, "out_r": 0.85},
	"paw_l": {"drop": 0.08, "pitch": 0.12, "roll": -0.09, "bend": 0.16, "yaw": -0.10, "up_l": 1.15, "out_l": 0.10, "side_l": 0.42, "neck": -0.16, "neck_yaw": 0.22},
	"paw_l2": {"drop": 0.16, "pitch": -0.10, "roll": 0.08, "bend": -0.18, "yaw": 0.14, "up_l": 0.20, "out_l": 0.95, "side_l": -0.65, "neck": -0.34, "neck_yaw": -0.18},
	"paw_r": {"drop": 0.08, "pitch": 0.12, "roll": 0.09, "bend": -0.16, "yaw": 0.10, "up_r": 1.15, "out_r": 0.10, "side_r": 0.42, "neck": -0.16, "neck_yaw": -0.22},
	"paw_r2": {"drop": 0.16, "pitch": -0.10, "roll": -0.08, "bend": 0.18, "yaw": -0.14, "up_r": 0.20, "out_r": 0.95, "side_r": -0.65, "neck": -0.34, "neck_yaw": 0.18},
	"rear": {"drop": 0.10, "pitch": 0.52, "shift": 0.24, "up_l": 1.45, "up_r": 1.35, "out_l": 0.15, "out_r": 0.15, "neck": -0.20, "head": -0.20},
	"slam": {"drop": 0.26, "pitch": -0.20, "shift": -0.12, "out_l": 0.25, "out_r": 0.25, "neck": -0.40, "head": 0.12},
	"back": {"drop": 0.16, "shift": 0.26, "neck": 0.18, "head": -0.26},
	"bite": {"drop": 0.12, "pitch": -0.10, "shift": -0.34, "neck": -0.46, "head": 0.10},
	"word": {"drop": 0.06, "pitch": 0.10, "shift": 0.06, "neck": 0.26, "head": -0.34},
	"down": {"drop": 1.02, "pitch": -0.10, "roll": 0.10, "neck": -0.72, "head": 0.30, "out_l": 0.45, "out_r": 0.30, "sit": 0.35},
	"held": {"drop": 0.72, "pitch": -0.26, "roll": 0.14, "neck": -0.60, "neck_yaw": 0.35, "head": 0.20, "out_l": 0.35},
	"brow": {"drop": 0.10, "pitch": -0.08, "neck": -0.62, "head": 0.36},
}

static var _data: Dictionary = {}

## "first" or "last".
var who := "first"
## statue, leap, wait, bow, stalk, attack, reel, yield, down, hold, held, peace.
var mode := "statue"
var mt := 0.0
var player: Player
## Whom it is after: you, or its brother.
var prey: Node3D
## What it won't fall below for now (`low` is sent when it gets there).
var floor_health := 0.0
## On nobody's list: he is with you, or it is over.
var friendly := false
## A duel by the rules: what comes at him from behind isn't counted.
var fair := false
var centre := Vector3.ZERO
var half := Vector2(18, 9)        ## how far from the middle it goes, across and along
var yaw0 := 0.0                   ## which way the court lies
var plinth := Vector3.ZERO
var plinth_yaw := 0.0
var gold := 0.0
var gold_to := 0.0
var violet := 0.0
var violet_to := 0.0
var p := {}
var p_to := {}
var p_rate := 4.0
var _a: Dictionary = {}
var _an := ""
var _hit_done := false
var _rest := 1.2
var _last_an := ""
var _low_sent := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _to_yaw := 0.0
var _fly := 1.0
var _then := ""
var _air := 0.0
var _rp := {}                     ## where each leg's joints are at rest
var _step_was := {}
var _still := 0.0
var _open := 0.0


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/stone_lions.json"))
	return _data


func setup_lion(which: String, hero: Player, at: Vector3, yaw: float) -> void:
	who = which
	player = hero
	threat = hero
	prey = hero
	boss_id = "lion_" + which
	title = data()[which].name
	var name_ := "StoneLionFirst" if which == "first" else "StoneLionLast"
	setup({"model": "res://assets/creatures/%s.glb" % name_, "glow_map": "res://assets/creatures/%s_glow.png" % name_, "temper": "threaten", "health": float(data()[which].health), "radius": 1.0, "mass": 1000.0,
		"walk_speed": data().walk, "run_speed": data().run, "walk_stride": data().stride, "run_stride": data().gallop, "swing": 0.42, "lift": 0.4, "bob": 0.04, "scale": [1.0, 1.0],
		"flee_radius": 0.0, "calm_radius": 0.0, "wander_radius": 0.0, "respawn_time": 1.0e9, "roughness": 0.92, "tactics": false, "blighted": which == "last",
		"shine": {"gold": 0.0, "gold_energy": 2.6, "violet_energy": 0.0, "detail_scale": 7.0, "pulse_speed": 1.0}}, 5)
	unique = true
	max_health = health
	set_meta("big", true)
	plinth = at
	plinth_yaw = yaw
	home = at
	position = at
	rotation.y = yaw
	p = STAND.duplicate()
	p_to = p.duplicate()
	for g in ["F", "H"]:
		for i in [1, 2, 4]:
			var id: int = bone["%s%d_L" % [g, i]]
			_rp["%s%d" % [g, i]] = skeleton.get_bone_global_rest(id).origin


# ---------- What Player asks ----------

func alive() -> bool:
	return mode != "statue" and mode != "peace" and mode != "down"


func hunting() -> bool:
	return mode in ["stalk", "attack", "leap", "bow"] and prey == player


## While he only waits his turn he can be struck, but nobody is meant to.
func is_hostile_to_player() -> bool:
	return not friendly and alive() and (prey == player or mode in ["held", "reel"]) and mode not in ["yield", "hold"]


func is_staggered() -> bool:
	return mode in ["reel", "held"]


func stagger() -> void:
	if mode in ["stalk", "attack"] and who == "last" and prey == player and _still <= 0.0:
		_still = 9.0
		reel(float(data().reel))


func hit_radius() -> float:
	return 0.95


func body_axis() -> Array:
	var x := skeleton.global_transform
	return [x * skeleton.get_bone_global_pose(bone["Head"]).origin + Vector3.DOWN * 0.45, x * skeleton.get_bone_global_pose(bone["Hips"]).origin]


## Stone: a blade skids off it, unless he is open.
func take_hit(amount: float, from_pos: Vector3) -> void:
	if friendly or not alive() or mode in ["yield", "hold"]:
		return
	engaged = true
	var was := mode
	if fair and _fwd().dot(_flat(from_pos - global_position).normalized()) < -0.35:
		noise.emit("clang", from_pos)
		struck.emit(0.0, "behind")
		return
	var part := float(data().open if _open > 0.0 or mode in ["reel", "held"] else data().hard)
	amount *= part
	noise.emit("clang" if part < 1.0 else "crack", from_pos)
	flinch = maxf(flinch, 0.25 if part < 1.0 else 0.5)
	health = maxf(floor_health, health - amount)
	struck.emit(amount, was)
	if health <= floor_health + 0.01 and not _low_sent:
		_low_sent = true
		low.emit()


## What his brother does to him.
func take_blow(amount: float, from: Vector3) -> void:
	health = maxf(floor_health, health - amount)
	flinch = 1.0
	noise.emit("crash", from)
	if health <= floor_health + 0.01 and not _low_sent:
		_low_sent = true
		low.emit()


func set_floor(h: float) -> void:
	floor_health = h
	_low_sent = false


# ---------- What LionGate tells him ----------

func _go(m: String, pose := "", rate := 3.0) -> void:
	mode = m
	mt = 0.0
	_a = {}
	_an = ""
	speed = 0.0
	_show_telegraph(false)
	_pose_to(pose, rate)


func _pose_to(name: String, rate := 4.0) -> void:
	p_to = STAND.duplicate()
	if name != "":
		p_to.merge(POSES[name], true)
	p_rate = rate


## Down from the plinth (or back up): a leap to a place, and what he does there.
func spring(to: Vector3, yaw: float, then: String, secs := 0.85) -> void:
	_go("leap", "crouch", 7.0)
	_from = global_position
	_to = to
	_to_yaw = yaw
	_then = then
	_fly = secs
	noise.emit("grind", global_position)


func wait_there() -> void:
	_go("wait", "sit", 2.6)


func bow() -> void:
	_go("bow", "bow", 2.6)
	noise.emit("grind", global_position)


func fight(what: Node3D) -> void:
	prey = what
	if mode in ["statue", "peace"]:
		return
	_go("stalk")
	_rest = 0.8


func reel(secs: float) -> void:
	_go("reel", "down" if secs > 2.0 else "back", 6.0)
	_open = secs
	_rest = secs


func give_in() -> void:
	_go("yield", "yield", 2.4)


func lie_down() -> void:
	_go("down", "down", 3.0)


func be_held(secs: float) -> void:
	_go("held", "held", 6.0)
	_open = secs
	_rest = secs


## He has his brother by the neck.
func hold(secs: float) -> void:
	_go("hold", "slam", 6.0)
	_rest = secs


func to_stone() -> void:
	_go("statue", "", 1.6)
	global_position = plinth
	rotation.y = plinth_yaw


func pose(name: String, rate := 3.0) -> void:
	_pose_to(name, rate)


# ---------- Every frame ----------

func _process(delta: float) -> void:
	if skeleton == null:
		return
	if hold_t > 0.0:
		hold_t -= delta
		delta *= 0.05
	delta *= slow
	t += delta
	mt += delta
	_open = maxf(0.0, _open - delta)
	_still = maxf(0.0, _still - delta)
	var before := global_position
	match mode:
		"leap":
			_leap(delta)
		"stalk":
			_stalk(delta)
		"attack":
			_attack(delta)
		"reel", "held", "hold":
			if mt > _rest:
				_go("stalk")
				_rest = 0.5
		"wait":
			if prey and is_instance_valid(prey) and mt > 0.8:
				_turn_to(_flat(prey.global_position - global_position), delta, 0.5)
	if mode not in ["leap", "statue"] and _air <= 0.0:
		global_position.y = move_toward(global_position.y, _floor(global_position), delta * 9.0)
	speed = _flat(global_position - before).length() / maxf(delta, 0.0001) if mode == "stalk" or mode == "attack" and _an == "bite" else 0.0
	_shine(delta)
	_pose_body(delta)
	if mode != "statue":
		_shove_player()


## The paving lies over the ground here.
func _floor(at: Vector3) -> float:
	return maxf(height_at.call(at.x, at.z), centre.y) if Vector2(at.x - centre.x, at.z - centre.z).length() < half.length() + 2.0 else height_at.call(at.x, at.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _fwd() -> Vector3:
	return -global_transform.basis.z


func _turn_to(dir: Vector3, delta: float, rate: float) -> float:
	if dir.length() < 0.05:
		return 0.0
	var off := angle_difference(rotation.y, atan2(-dir.x, -dir.z))
	rotation.y += clampf(off, -rate * delta, rate * delta)
	return absf(off)


## Keeps a place inside the court.
func inside(at: Vector3) -> Vector3:
	var l := (at - centre).rotated(Vector3.UP, -yaw0)
	l.x = clampf(l.x, -half.x, half.x)
	l.z = clampf(l.z, -half.y, half.y)
	var w := centre + l.rotated(Vector3.UP, yaw0)
	return Vector3(w.x, at.y, w.z)


func _leap(delta: float) -> void:
	var w := 0.42
	if mt < w:
		_turn_to(_flat(_to - global_position), delta, 5.0)
		return
	var k := clampf((mt - w) / _fly, 0.0, 1.0)
	if mt - delta < w:
		_pose_to("fly", 10.0)
		noise.emit("swing", global_position)
	var top := maxf(1.4, _from.distance_to(_to) * 0.22) + maxf(0.0, _to.y - _from.y) * 0.4
	global_position = _from.lerp(_to, k) + Vector3.UP * top * 4.0 * k * (1.0 - k)
	rotation.y = lerp_angle(rotation.y, _to_yaw, k * 0.25)
	if k >= 1.0:
		global_position = _to
		rotation.y = _to_yaw
		paw.emit(global_position, 1.0)
		player.shake = maxf(player.shake, 0.4 * clampf(1.0 - player.global_position.distance_to(_to) / 26.0, 0.0, 1.0))
		_pose_to("slam", 14.0)
		match _then:
			"wait":
				wait_there()
			"statue":
				to_stone()
			"peace":
				_go("peace")
			"bow":
				bow()
			_:
				_go("stalk")
				_rest = 0.6


func _stalk(delta: float) -> void:
	if prey == null or not is_instance_valid(prey):
		return
	if prey == player and player.dead:
		return
	var to := _flat(prey.global_position - global_position)
	var d := to.length()
	var off := _turn_to(to.normalized(), delta, float(data().turn))
	var want := 0.0
	if d > 3.0 and off < 1.0:
		want = float(data().walk) * (1.7 if d > 8.0 else 1.0)
	if want > 0.0:
		global_position = inside(global_position + _fwd() * want * delta)
		phase = fposmod(phase + want * delta / float(data().stride), 1.0)
	elif off > 0.12:
		phase = fposmod(phase + 0.45 * delta, 1.0)
	_rest -= delta
	if _rest <= 0.0:
		_choose(d, _fwd().dot(to.normalized()))


func _choose(d: float, ahead: float) -> void:
	var pool := []
	var total := 0.0
	for id: String in data()[who].moves:
		var a: Dictionary = data().attacks[id]
		if d < float(a.when[0]) or d > float(a.when[1]) or ahead < float(a.get("ahead_of", 0.4)):
			continue
		var w := float(a.weight) * (0.35 if id == _last_an else 1.0)
		pool.append([id, w])
		total += w
	if pool.is_empty():
		_rest = 0.2
		return
	var r := rng.randf() * total
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			_begin(e[0])
			return


func _begin(id: String) -> void:
	_an = id
	_a = data().attacks[id]
	_last_an = id
	mode = "attack"
	mt = 0.0
	_hit_done = false
	atk = {"reach": _a.get("reach", 3.0), "aoe": _a.get("aoe", 0.0), "windup": _a.windup, "lunge": 0.0}
	atk_dir = _fwd()
	_from = global_position
	match id:
		"paw":
			_side = "l" if rng.randf() < 0.5 else "r"
			_pose_to("paw_" + _side, 6.0)
		"bite":
			_pose_to("back", 5.0)
		"slam":
			_pose_to("rear", 4.0)
			_show_telegraph(prey == player)
		"pounce":
			_pose_to("crouch", 5.0)
			_to = inside(prey.global_position + (prey.velocity * Vector3(0.45, 0, 0.45) if prey == player else Vector3.ZERO))
			_to.y = _floor(_to)
			_show_telegraph(prey == player)
		"word", "hush":
			_pose_to("word", 3.4)
			_show_telegraph(prey == player)
	noise.emit("tell_" + id, global_position)


var _side := "l"

func _strike_point() -> Vector3:
	match _an:
		"pounce":
			return _to
		"slam":
			return global_position + _fwd() * float(_a.ahead)
	return global_position


func _attack(delta: float) -> void:
	var w := float(_a.windup)
	var s := float(_a.strike)
	var to := _flat(prey.global_position - global_position) if is_instance_valid(prey) else _fwd()
	if mt < w * 0.72 and _an != "word" and _an != "hush":
		_turn_to(to.normalized(), delta, 2.0)
	if telegraph and telegraph.visible:
		var at := _strike_point()
		telegraph.global_position = Vector3(at.x, _floor(at) + 0.07, at.z)
		telegraph.scale = Vector3(float(_a.aoe), 1, float(_a.aoe))
		(telegraph.material_override as ShaderMaterial).set_shader_parameter("fill", clampf(mt / (w + s * 0.6), 0.0, 1.0))
	if mt >= w and mt - delta < w:
		match _an:
			"paw":
				_pose_to("paw_%s2" % _side, 15.0)
				noise.emit("swing", global_position)
			"bite":
				_pose_to("bite", 13.0)
				noise.emit("swing", global_position)
			"slam":
				_pose_to("slam", 16.0)
			"pounce":
				_pose_to("fly", 10.0)
				_from = global_position
				_air = s
				noise.emit("swing", global_position)
			"word":
				noise.emit("word", global_position)
			"hush":
				noise.emit("hush", global_position)
	if mt >= w and mt < w + s:
		var k := clampf((mt - w) / s, 0.0, 1.0)
		if _an == "bite":
			global_position = inside(global_position + _fwd() * float(_a.step) / s * delta * (1.0 if to.length() > 1.7 else 0.1))
		elif _an == "pounce":
			global_position = _from.lerp(_to, k) + Vector3.UP * (1.2 + _from.distance_to(_to) * 0.14) * 4.0 * k * (1.0 - k)
			_turn_to(_flat(_to - _from), delta, 6.0)
	if not _hit_done and mt >= w + s * (0.98 if _an == "pounce" else (0.75 if _an == "slam" else 0.5)):
		_hit_done = true
		_air = 0.0
		if _an == "pounce":
			global_position = _to
			_pose_to("slam", 16.0)
		_land()
		_open = float(_a.get("open", 0.0))
	if mt > w + s + 0.3 and p_rate > 5.0:
		_pose_to("", 3.0)
	if mt >= w + s + float(_a.recover):
		_go("stalk")
		var r: Array = data()[who].rest
		_rest = rng.randf_range(r[0], r[1])


func _land() -> void:
	_show_telegraph(false)
	var at := _strike_point()
	at.y = _floor(at)
	if _an in ["slam", "pounce"]:
		paw.emit(at, 1.0)
		if player.fx:
			player.fx.slam(at, float(_a.aoe))
		player.shake = maxf(player.shake, 0.45 * clampf(1.0 - _flat(player.global_position - at).length() / 16.0, 0.0, 1.0))
	var aim: Array = [player] if prey == player else [prey, player] if _an in ["slam", "pounce"] else [prey]
	for who_ in aim:
		if not is_instance_valid(who_) or who_ == player and player.dead:
			continue
		var to := _flat(who_.global_position - (at if _a.has("aoe") else global_position))
		var d := to.length()
		var hit := false
		if _a.has("aoe"):
			hit = d < float(_a.aoe) + (0.8 if who_ is StoneLion else 0.0) and who_.global_position.y - at.y < 1.3
		else:
			hit = d < float(_a.reach) and (d < 0.9 or _fwd().dot(to.normalized()) > cos(deg_to_rad(float(_a.arc) * 0.5)))
		if not hit:
			continue
		if who_ is StoneLion:
			(who_ as StoneLion).take_blow(float(data().brother) * float(_a.damage), global_position)
			attack_landed.emit(true, _an)
			continue
		if _a.has("shove"):
			player.velocity += to.normalized() * float(_a.shove) + Vector3.UP * 2.0
		if _a.get("breaks", false) and player.blocking and not player.invulnerable():
			player.break_guard(global_position)
		player.take_damage(float(_a.damage) * (0.5 if who_ == player and prey != player else 1.0), global_position if not _a.has("aoe") else at)
		attack_landed.emit(true, _an)


## Nobody stands inside a lion.
func _shove_player() -> void:
	if player == null or mode == "leap" or _air > 0.0:
		return
	var ax := body_axis()
	var a := _flat(ax[0])
	var b := _flat(ax[1])
	var q := _flat(player.global_position)
	var k := clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 0.01), 0.0, 1.0)
	var off := q - a.lerp(b, k)
	var r := 0.92
	if off.length() < r and off.length() > 0.01 and player.global_position.y - global_position.y < 2.2:
		player.global_position += off.normalized() * (r - off.length()) * 0.4


func _shine(delta: float) -> void:
	gold = move_toward(gold, gold_to, delta * 0.8)
	violet = move_toward(violet, violet_to, delta * 1.6)
	var tell := 1.0 if mode == "attack" and mt < float(_a.windup) else 0.0
	mat.set_shader_parameter("gold", clampf(gold + 0.35 * tell * float(who == "first") * float(gold > 0.05), 0.0, 1.0))
	mat.set_shader_parameter("violet_energy", violet * (1.0 + 0.7 * tell + 0.15 * sin(t * 3.0)))


# ---------- Pose ----------

func _pose_body(delta: float) -> void:
	var k := 1.0 - exp(-p_rate * delta)
	for n in p:
		p[n] = lerpf(p[n], p_to[n], k)
	var walking := clampf(speed / float(data().walk), 0.0, 1.0)
	run_mix = move_toward(run_mix, 1.0 if speed > float(data().walk) * 1.4 else 0.0, delta * 2.0)
	flinch = maxf(0.0, flinch - delta * 2.2)
	var alive_ := 0.0 if mode == "statue" else 1.0
	var breath := sin(t * 1.3) * 0.016 * alive_
	var bob := 0.05 * walking * absf(sin(phase * TAU))
	_bone_rot("Hips", Vector3(p.pitch + breath * 0.5 + 0.05 * run_mix * walking * sin(phase * TAU) + 0.10 * flinch, p.yaw, p.roll + 0.035 * walking * sin(phase * TAU)))
	skeleton.set_bone_pose_position(bone["Hips"], hips_rest + Vector3(0, -p.drop + bob, p.shift))
	_bone_rot("Spine", Vector3(0, p.bend * 0.5, 0))
	_bone_rot("Chest", Vector3(breath, p.bend * 0.5, 0))
	var look := 0.0
	var tilt := 0.0
	if mode in ["stalk", "wait", "bow", "yield", "peace"] and is_instance_valid(prey):
		var to := global_transform.basis.inverse() * _flat(prey.global_position - global_position)
		look = clampf(atan2(-to.x, -to.z), -0.9, 0.9)
		tilt = -0.12
	_bone_rot("Neck", Vector3(p.neck + tilt * alive_ + 0.04 * walking * sin(phase * TAU * 2.0) + 0.25 * flinch, p.neck_yaw + look * 0.5, 0))
	_bone_rot("Head", Vector3(p.head + 0.03 * sin(t * 0.8) * alive_, p.head_yaw + look * 0.4, 0.05 * sin(t * 0.5) * alive_))
	for l in ["F_L", "F_R", "H_L", "H_R"]:
		_leg(l, walking)


func _bone_rot(n: String, e: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bone[n], Quaternion.from_euler(e))


## One leg: where its paw should be, then thigh and shank to reach it. A lion's elbow goes back, his knee forward.
func _leg(l: String, walking: float) -> void:
	var g := l.left(1)
	var side := l.right(2)
	var sx := 1.0 if side == "_L" else -1.0
	var m := Vector3(sx, 1, 1)
	var c := phase + lerpf(QUAD_WALK[l], QUAD_RUN[l], run_mix)
	var up := maxf(cos(c * TAU), 0.0)
	var home_: Vector3 = _rp[g + "4"] * m * Vector3(1, 0, 1)
	var foot := home_ + Vector3(0, up * (0.30 + 0.25 * run_mix) * walking, -sin(c * TAU) * (0.55 + 0.45 * run_mix) * walking)
	if g == "F":
		var q := "l" if side == "_L" else "r"
		foot += Vector3(p["side_" + q] * sx, p["up_" + q], -p["out_" + q])
	else:
		foot += Vector3(0.10 * sx, 0.0, -0.62) * p.sit
	_mark_step(l, foot.y, walking)
	var a: Vector3 = _rp[g + "1"] * m
	var b: Vector3 = _rp[g + "2"] * m
	var h: Vector3 = Vector3(_rp[g + "4"].x, 0.0, _rp[g + "4"].z) * m
	var l1 := Vector2(b.z - a.z, b.y - a.y).length()
	var l2 := Vector2(h.z - b.z, h.y - b.y).length()
	var top := skeleton.get_bone_global_pose(bone[g + "1" + side]).origin
	var to := Vector2(foot.z - top.z, foot.y - top.y)
	var d := clampf(to.length(), absf(l1 - l2) + 0.04, l1 + l2 - 0.005)
	var bend := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)) * (1.0 if g == "F" else -1.0)
	var up_ang := to.angle() + bend
	var low_ang := (to.normalized() * d - Vector2.from_angle(up_ang) * l1).angle()
	var t1 := -angle_difference(Vector2(b.z - a.z, b.y - a.y).angle(), up_ang)
	var t2 := -angle_difference(Vector2(h.z - b.z, h.y - b.y).angle(), low_ang)
	var parent := skeleton.get_bone_parent(bone[g + "1" + side])
	var pr := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var lean := atan2(foot.x - top.x, top.y - foot.y) - atan2(home_.x - a.x, a.y) if top.y - foot.y > 0.25 else 0.0
	skeleton.set_bone_pose_rotation(bone[g + "1" + side], pr.inverse() * (Quaternion(Vector3(0, 0, 1), lean * 0.8) * Quaternion(Vector3(1, 0, 0), t1)))
	skeleton.set_bone_pose_rotation(bone[g + "2" + side], Quaternion(Vector3(1, 0, 0), t2 - t1))
	skeleton.set_bone_pose_rotation(bone[g + "3" + side], Quaternion.IDENTITY)
	var flat := clampf(1.0 - foot.y * 1.8, 0.0, 1.0)
	skeleton.set_bone_pose_rotation(bone[g + "4" + side], Quaternion(Vector3(1, 0, 0), lerpf(0.35, -t2, flat)))


func _mark_step(l: String, y: float, walking: float) -> void:
	var was: float = _step_was.get(l, 0.0)
	_step_was[l] = y
	if walking > 0.3 and was > 0.03 and y <= 0.03:
		paw.emit(skeleton.global_transform * (_rp[l.left(1) + "4"] * Vector3(1.0 if l.ends_with("_L") else -1.0, 0, 1)), 0.2 + 0.4 * run_mix)
