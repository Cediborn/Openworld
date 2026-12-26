class_name Oathless
extends CharacterBody3D
## One of the old king's guard: a suit of armour with nobody in it. It stands over its sword
## until someone comes close, then the light behind the visor wakes and it does the only
## thing it still knows. Numbers and moves: data/oathless.json.
##
## How to fight it: its shield stops what comes from the front until it has taken enough
## (or something heavy) and drops; then it is open. It is open for a moment after every
## attack of its own, too, and from behind always. The visor flares before the blows that a
## raised guard will not save you from being thrown by. Player looks for it in group "foes".

signal died(o: Oathless)
signal landed(move: String, damage: float)
## Something to hear: "wake", "step", "swing", "guard", "open", "fall".
signal noise(kind: String)

static var _cfg: Dictionary = {}

var kind := "guard"
var cfg: Dictionary = {}
var player: Player
var body: ExplorerBody
var health := 230.0
var max_health := 230.0
## Touched by the Breach: some blades bite deeper (Player.blow_mult).
var blighted := true
## "still", "waking", "fight", "strike", "rest", "reel", "home", "dead", "released".
var state := "still"
## Somebody else it has been sent for (RollCall: whoever is reading the names), until you give it
## something nearer to think about.
var quarry: Node3D
## It stands where it is whatever happens round it.
var steadfast := false
## Seconds it has stood over its quarry with the sword up.
var looming := 0.0
var post := Vector3.INF
var post_yaw := 0.0
var strike := ""
var strike_t := 0.0
var guard_left := 95.0
## > 0 while the shield is up (Player reads it).
var guard_t := 0.0
## Seconds left on one knee.
var stagger_t := 0.0
## Held still by a blow (Player.hit_stop).
var hold_t := 0.0
## 1, or less while something slows it (OathPowers: the Edict of the First King).
var slow := 1.0
var rng := RandomNumberGenerator.new()
var _len := 1.0
var _live_done := false
var _t := 0.0
var _think := 0.0
var _strafe := 1.0
var _light: Array = []
var _glow := 0.0
var _flare := 0.0
var _lamp: OmniLight3D
var _step_t := 0.0
## Who may press in at once: the rest wait their turn round you.
static var _pressing := {}


static func data() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/oathless.json"))
	return _cfg


## which: a kind of data/oathless.json. at: where it stands watch, facing yaw.
func setup(which: String, hero: Player, at: Vector3, yaw: float, seed_value: int) -> void:
	kind = which
	cfg = data().kinds[which]
	player = hero
	rng.seed = seed_value
	top_level = true
	health = float(cfg.health)
	max_health = health
	guard_left = float(cfg.guard)
	post = at
	post_yaw = yaw
	body = ExplorerBody.new()
	_dress(seed_value)
	add_child(body)
	body.scale = Vector3.ONE * float(cfg.get("scale", 1.0))
	body.watching = player      # (nobody looks away in a fight)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.9
	col.shape = cap
	col.position.y = 0.95
	add_child(col)
	collision_layer = 2
	add_to_group("foes")


## What stands there: crown steel with nobody in it, and a violet light behind the visor.
func _dress(seed_value: int) -> void:
	var captain: bool = cfg.get("captain", false)
	body.outfit = {"model": "male", "kit": "ranger", "hair_style": "none", "accessories": ["sword"], "seed": seed_value, "jacket": Color(0.1, 0.09, 0.09), "pants": Color(0.08, 0.08, 0.08), "boots": Color(0.06, 0.05, 0.05)}
	body.empty = true
	var pieces := []
	for s in Armour.SLOTS:
		pieces.append({"set": "crown", "slot": s, "level": 3 if captain else 0, "wear": (0.30 if captain else snappedf(rng.randf_range(0.42, 0.56), 0.05))})
	body.armour = pieces
	body.armour_extra = ["visor", "light"]
	body.sword_model = "crown_sword"
	body.shield_look = {"face": Color(0.23, 0.13, 0.08) if not captain else Color(0.34, 0.06, 0.05), "trim": Color(0.27, 0.25, 0.23) if not captain else Color(0.62, 0.45, 0.2)}
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.55, 0.22, 1.0)
	_lamp.omni_range = 3.2
	_lamp.light_energy = 0.0
	_lamp.position = Vector3(0, 1.72, 0.25)
	_lamp.shadow_enabled = false
	_lamp.visible = false
	body.add_child(_lamp)
	add_to_group("oathless")


func _ready() -> void:
	global_position = post
	rotation.y = post_yaw
	body.set_sword_drawn(true)
	_shield_on_back(true)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override == Armour.light():
			_light.append(mi)
			mi.visible = false


func _exit_tree() -> void:
	_pressing.erase(get_instance_id())


## Both hands on the pommel while it keeps watch; the shield comes round when it wakes.
func _shield_on_back(on: bool) -> void:
	if body.off_hand and body.off_away:
		body.off_hand.visible = not on
		body.off_away.visible = on


# ---------- What Player asks ----------

func alive() -> bool:
	return not state in ["dead", "released"]


func is_hostile_to_player() -> bool:
	return alive()


## On its feet and after you (the battle music listens).
func hunting() -> bool:
	return state in ["waking", "fight", "strike", "rest", "reel"]


func hit_radius() -> float:
	return 0.34


func body_axis() -> Array:
	return [global_position + Vector3(0, 0.25, 0), global_position + Vector3(0, 1.0 if state == "reel" else 1.75, 0)]


func is_staggered() -> bool:
	return state == "reel"


## Is the shield between it and there?
func _covers(from: Vector3) -> bool:
	var to := (from - global_position) * Vector3(1, 0, 1)
	return guard_t > 0.0 and to.length() > 0.01 and Vector3(sin(rotation.y), 0, cos(rotation.y)).dot(to.normalized()) > 0.2


func take_hit(amount: float, from_pos: Vector3) -> void:
	if not alive() or steadfast:
		return
	quarry = null        # you, then
	_rouse_all()
	if _covers(from_pos):
		guard_left -= amount
		health -= amount * float(data().block)
		noise.emit("guard")
		body.play_once("Hit_Chest", 0.04, 1.6)
		if guard_left <= 0.0:
			_open()
	else:
		health -= amount * (1.0 if state != "still" else 1.5)
		if strike == "" and state in ["fight", "rest"]:
			body.play_once("Hit_Chest", 0.05, 1.2)
	velocity += (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 0.9
	if health <= 0.0:
		_fall(from_pos)


func take_damage(amount: float, from_pos: Vector3, _burn := false, _element := "") -> void:
	take_hit(amount, from_pos)


## A heavy blow or a parry. The blows that the visor warns of don't stop for a stagger.
func stagger() -> void:
	if state in ["dead", "released", "still", "waking"]:
		return
	if strike != "" and _move().get("steady", false) and strike_t / _len < float(_move().live[1]) and health > 0.0:
		return
	_open()


## Somebody with the right to it has said its name: the helm comes up, and then it goes down on one
## knee over its sword, and the light goes out.
func let_go() -> void:
	if not alive():
		return
	state = "released"
	strike = ""
	guard_t = 0.0
	_t = 0.0
	_flare = 0.0
	velocity = Vector3.ZERO
	_pressing.erase(get_instance_id())
	remove_from_group("foes")
	_shield_on_back(true)
	body.upper_pose = ""
	body.cancel_action()
	body.play_once("Vigil_End", 0.35, 1.0)


## The guard is beaten down: on one knee, wide open.
func _open() -> void:
	if not alive():
		return
	strike = ""
	state = "reel"
	stagger_t = 2.0
	guard_t = 0.0
	guard_left = float(cfg.guard)
	_flare = 0.0
	_pressing.erase(get_instance_id())
	body.cancel_action()
	body.play(_clip("reel", "Reeling"), 0.12)
	noise.emit("open")


## Everyone on watch together stirs together.
func _rouse_all() -> void:
	for o in get_tree().get_nodes_in_group("oathless"):
		if o.state == "still" and not o.steadfast and o.global_position.distance_to(global_position) < 16.0:
			o._wake()


func _wake() -> void:
	if state != "still":
		return
	state = "waking"
	_t = 0.0
	noise.emit("wake")


func _fall(from_pos: Vector3) -> void:
	health = 0.0
	state = "dead"
	strike = ""
	guard_t = 0.0
	_t = 0.0
	_pressing.erase(get_instance_id())
	collision_layer = 0
	body.cancel_action()
	body.play_once("Death01", 0.1, 0.9)
	velocity = (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 1.5
	noise.emit("fall")
	if player and player.fx:
		for h in [0.6, 1.2, 1.7]:
			player.fx.hit(global_position + Vector3.UP * h, Vector3.UP, "corrupt", 0.2)
	died.emit(self)


# ---------- Every frame ----------

func _physics_process(delta: float) -> void:
	if body == null or player == null:
		return
	if hold_t > 0.0:
		hold_t -= delta
		delta *= 0.05
	delta *= slow
	if body.anim:
		body.anim.speed_scale = 0.05 if hold_t > 0.0 else slow
	_t += delta
	_shine(delta)
	if state == "dead":
		_settle(delta)
		return
	if state == "released":
		if not body.busy():
			body.play("Vigil_Rest", 0.3)
		return
	var mark := quarry if quarry and is_instance_valid(quarry) else player as Node3D
	var to := (mark.global_position - global_position) * Vector3(1, 0, 1)
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	var want := Vector3.ZERO
	body.upper_pose = ""
	match state:
		"still":
			body.play(str(cfg.get("watch", "Vigil")), 0.4)
			if not steadfast and d < float(cfg.get("wake", data().wake)) and not player.dead and absf(player.global_position.y - global_position.y) < 4.0:
				_wake()
				_rouse_all()
			return   # an empty suit costs nothing
		"waking":
			if _t > 0.55:
				_shield_on_back(false)
				if not body.busy():
					body.play(_clip("idle", "Sword_Idle"), 0.5)
				_turn(dir, delta, 4.0)
			if _t > float(cfg.get("waking", 1.25)):
				state = "fight"
				_think = 0.3
		"fight":
			want = _fight(delta, d, dir)
		"strike":
			want = _strike(delta, d, dir)
		"rest":
			guard_t = 0.0
			body.play(_clip("idle", "Sword_Idle"), 0.25)
			if _t > _len:
				state = "fight"
				_think = rng.randf_range(0.1, 0.5)
		"reel":
			stagger_t -= delta
			body.play(_clip("reel", "Reeling"), 0.15)
			if stagger_t <= 0.0:
				state = "fight"
				_think = 0.4
		"home":
			want = _go_home(delta)
	velocity.x = move_toward(velocity.x, want.x, 16.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 16.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	velocity *= Vector3(slow, 1, slow)
	move_and_slide()
	velocity /= Vector3(slow, 1, slow)
	if Vector2(velocity.x, velocity.z).length() > 0.5:
		_step_t -= delta * Vector2(velocity.x, velocity.z).length()
		if _step_t <= 0.0:
			_step_t = 1.45
			noise.emit("step")


func _turn(dir: Vector3, delta: float, rate := 7.0) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-rate * delta))


func _move() -> Dictionary:
	return data().moves.get(strike, {})


## The clip it moves with, where it doesn't move like a swordsman (kinds: "clips").
func _clip(what: String, usual: String) -> String:
	return str(cfg.get("clips", {}).get(what, usual))


## May this one press in now? Two at a time; a captain always may.
func _my_turn() -> bool:
	var now := Time.get_ticks_msec()
	for id in _pressing.keys():
		if _pressing[id] < now or not is_instance_id_valid(id):
			_pressing.erase(id)
	if not _pressing.has(get_instance_id()) and _pressing.size() >= 2 and not cfg.get("captain", false):
		return false
	_pressing[get_instance_id()] = now + 3200
	return true


func _fight(delta: float, d: float, dir: Vector3) -> Vector3:
	if body.off_away and body.off_away.visible:
		_shield_on_back(false)
	var far_from_post := (global_position * Vector3(1, 0, 1)).distance_to(post * Vector3(1, 0, 1))
	if player.dead or far_from_post > float(cfg.get("leash", data().leash)) or d > 26.0:
		state = "home"
		return Vector3.ZERO
	_turn(dir, delta)
	var pace := float(cfg.speed)
	if quarry and is_instance_valid(quarry):
		return _loom(delta, d, dir, pace)
	looming = 0.0
	_think -= delta
	if _think <= 0.0:
		_think = rng.randf_range(0.35, 0.9)
		if rng.randf() < 0.35:
			_strafe = -_strafe
		var m := _pick(d)
		if m != "" and _my_turn():
			_begin(m)
			return Vector3.ZERO
	# Shield up and coming on; quicker when you are far away.
	var side := Vector3(dir.z, 0, -dir.x) * _strafe
	var near := d < 5.0
	var shield := float(cfg.guard) > 0.0
	guard_t = 0.3 if near and shield else 0.0
	var v := Vector3.ZERO
	if d > 5.0:
		v = dir * 3.3 * pace
		body.play(_clip("jog", "Jog_Fwd"), 0.25, 0.9 * pace)
		return v
	if d > 2.3:
		v = (dir * 0.8 + side * 0.45).normalized() * 1.5 * pace
	elif d < 1.2:
		v = (-dir + side * 0.3).normalized() * 1.2 * pace
	else:
		v = side * 0.9 * pace
	if shield:
		body.upper_pose = "Sword_Block"
		body.upper_time = 0.0
	body.play(_clip("walk", "Walk"), 0.25, v.length() / 1.35 * (-1.0 if v.dot(dir) < -0.3 else 1.0))
	return v


## After somebody who won't fight back: straight up to them, and there it stands with the sword raised.
func _loom(delta: float, d: float, dir: Vector3, pace: float) -> Vector3:
	guard_t = 0.0
	body.upper_pose = ""
	if d > 1.7:
		looming = maxf(0.0, looming - delta)
		body.play("Jog_Fwd" if d > 4.0 else "Walk", 0.25, 0.9 * pace if d > 4.0 else 1.2)
		return dir * (3.1 if d > 4.0 else 1.6) * pace
	looming += delta
	body.play("Sword_Idle", 0.3)
	body.upper_pose = "Sword_Heavy"
	body.upper_time = 0.30 + 0.03 * sin(_t * 5.0)
	return Vector3.ZERO


## One of its moves that reaches from here, by weight ("" = none).
func _pick(d: float) -> String:
	var pool := []
	var total := 0.0
	for id in cfg.moves:
		var m: Dictionary = data().moves[id]
		if d > float(m.get("max", 2.6)) or d < float(m.get("min", 0.0)):
			continue
		var w := float(m.weight)
		if m.get("breaks", false) and player.blocking:
			w *= 3.0   # you are hiding behind your guard
		pool.append([id, w])
		total += w
	var r := rng.randf() * total
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return ""


func _begin(id: String) -> void:
	strike = id
	state = "strike"
	strike_t = 0.0
	_live_done = false
	guard_t = 0.0
	var m := _move()
	body.cancel_action()
	_len = maxf(0.1, body.play_once(m.anim, 0.1, float(m.pace)))
	if m.get("tell", false):
		_flare = 1.0
		noise.emit("tell")


func _strike(delta: float, d: float, dir: Vector3) -> Vector3:
	var m := _move()
	strike_t += delta
	var f := strike_t / _len
	var a := float(m.live[0])
	var b := float(m.live[1])
	var out := Vector3.ZERO
	if f < a * 0.75:
		_turn(dir, delta, 6.0)   # then it is committed: step aside
	if f < a:
		var gap := clampf(d - 1.35, 0.0, float(m.get("step", 0.0)))
		out = Vector3(sin(rotation.y), 0, cos(rotation.y)) * gap / maxf(0.12, _len * (a - f)) * 0.55
		out = out.limit_length(7.5 if m.has("aoe") else 4.5)
	if m.has("back"):      # out of your reach again
		_live_done = true
		out = Vector3(sin(rotation.y), 0, cos(rotation.y)) * -float(m.back) / maxf(0.05, _len * (b - a)) if f >= a and f <= b else Vector3.ZERO
	elif m.has("dash"):    # through where you stand
		out = Vector3(sin(rotation.y), 0, cos(rotation.y)) * float(m.dash) / maxf(0.05, _len * (b - a)) if f >= a and f <= b else Vector3.ZERO
		if f >= a and f <= b:
			velocity = out
	elif m.has("wave") and f >= a and not _live_done:
		_live_done = true
		_throw(m)
	if not _live_done and f >= a and f <= b:
		if m.has("aoe"):
			_live_done = true
			_slam(m)
		else:
			_blade(m, d, dir)
	if f > b:
		_flare = 0.0
	if strike_t >= _len:
		var nxt: Array = m.get("next", [])
		var rest := float(m.get("rest", 0.5))
		if not nxt.is_empty() and (d < 3.0 or m.has("back")) and rng.randf() < float(m.get("then", 0.5)):
			_begin(nxt[rng.randi() % nxt.size()])
			return Vector3.ZERO
		strike = ""
		state = "rest"
		_t = 0.0
		_len = rest
		_pressing.erase(get_instance_id())
	return out


## The blade's own path (or the face of the shield) against you.
func _blade(m: Dictionary, d: float, dir: Vector3) -> void:
	var seg := body.blade_segment()
	var a: Vector3 = player.global_position + Vector3(0, 0.3, 0)
	var b: Vector3 = player.global_position + Vector3(0, 1.7, 0)
	var pts := Geometry3D.get_closest_points_between_segments(seg[0], seg[1], a, b)
	var facing := Vector3(sin(rotation.y), 0, cos(rotation.y)).dot(dir)
	var hit: bool = pts[0].distance_to(pts[1]) < 0.42 if not m.has("reach") else false
	if d < float(m.get("reach", 1.35)) and facing > cos(deg_to_rad(float(m.arc) * 0.5)):
		hit = true
	if not hit or absf(player.global_position.y - global_position.y) > 1.8:
		return
	_live_done = true
	_strike_player(m)


## An edge of wind off the blade.
func _throw(m: Dictionary) -> void:
	noise.emit("wind")
	var way := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var b := WindBlade.new()
	get_parent().add_child(b)
	b.fly(global_position + Vector3.UP * 1.05 + way * 0.9, way, m.wave)
	b.meets = func(at: Vector3, half: float) -> bool:
		if player.dead or Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length() > half or absf(player.global_position.y + 0.9 - at.y) > 1.3:
			return false
		player.take_damage(float(m.damage) * float(cfg.power), at - way)
		landed.emit("wind", float(m.damage))
		return true


func _slam(m: Dictionary) -> void:
	var at := global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.8
	player.fx.slam(at, float(m.aoe))
	noise.emit("slam")
	if (player.global_position - at).length() < float(m.aoe) + 0.3 and player.is_on_floor():
		_strike_player(m)


func _strike_player(m: Dictionary) -> void:
	var dmg := float(m.damage) * float(cfg.power)
	if m.get("breaks", false) and player.blocking and not player.invulnerable():
		player.break_guard(global_position)
	player.take_damage(dmg, global_position)
	landed.emit(strike, dmg)


func _go_home(delta: float) -> Vector3:
	guard_t = 0.0
	health = minf(max_health, health + max_health * 0.06 * delta)
	var to := (post - global_position) * Vector3(1, 0, 1)
	if to.length() < 0.5:
		rotation.y = lerp_angle(rotation.y, post_yaw, 1.0 - exp(-5.0 * delta))
		if absf(angle_difference(rotation.y, post_yaw)) < 0.1:
			state = "still"
			guard_left = float(cfg.guard)
			_shield_on_back(true)
		body.play(_clip("idle", "Sword_Idle"), 0.3)
		return Vector3.ZERO
	if not player.dead and player.global_position.distance_to(global_position) < float(cfg.get("wake", data().wake)) * 0.8 and (player.global_position - post).length() < float(cfg.get("leash", data().leash)) * 0.8:
		state = "fight"
	_turn(to.normalized(), delta, 5.0)
	body.play(_clip("walk", "Walk"), 0.25, 1.25)
	return to.normalized() * 1.8


## The light behind the visor: out while it stands, up when it wakes, bright before a heavy blow.
func _shine(delta: float) -> void:
	var want := 0.0 if state in ["still", "dead", "released"] else (0.35 if state == "reel" else 1.0)
	_glow = move_toward(_glow, want, delta * (1.4 if state != "dead" else 0.8))
	_flare = move_toward(_flare, 1.0 if strike != "" and _move().get("tell", false) and strike_t / _len < float(_move().live[0]) else 0.0, delta * 5.0)
	var on := _glow > 0.02
	for mi: MeshInstance3D in _light:
		mi.visible = on
		mi.scale = Vector3.ONE
	_lamp.visible = on and player.global_position.distance_squared_to(global_position) < 1600.0
	_lamp.light_energy = _glow * 0.7 + _flare * 3.2


## Down for good: it lies there a while, then the ground takes it.
func _settle(delta: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, delta * 4.0)
	velocity.y = 0.0 if is_on_floor() else -6.0
	if _t < 2.0:
		move_and_slide()
	if _t > 40.0:
		body.position.y -= delta * 0.25
	if _t > 44.0:
		queue_free()
