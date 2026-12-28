class_name Brawler
extends CharacterBody3D
## A fighter in the Pit (FightClub). Fights with fists and feet using the
## same moves as the hero (data/fight_club.json), in a style set by their
## entry: how often they press, how they block, slip and counter, the
## distance they like to fight at, whether they punish a missed strike,
## which strikes they favour, how long their combinations run and how much
## stamina they have. Their foe is the hero or, in an exhibition bout,
## another Brawler (both offer floored / strike / strike_t / brawl_hit()).
## Stays inside the ring (centre + half size given by the club, world space).
##
## States: "enter" (plays to the crowd), "fight", "stagger", "down"
## (knocked down, gets up), "out" (knocked out), "won".

signal knocked_down
signal knocked_out
## A strike landed on the foe: (move id, damage dealt).
signal landed(move: String, damage: float)

var cfg: Dictionary = {}
var rules: Dictionary = {}
var body: ExplorerBody
## Who this fighter is fighting: the hero (Player) or another Brawler.
var player
var max_hp := 100.0
var hp := 100.0
var max_stamina := 100.0
var stamina := 100.0
var state := "enter"
var ring_centre := Vector3.ZERO
var ring_half := 3.2
var ring_yaw := 0.0
var _t := 0.0
var _think := 0.0
var _strafe := 1.0
var strike := ""
var strike_t := 0.0
var _strike_len := 0.0
var _landed := false
var _combo_left := 0
var guard_t := 0.0
var slip_t := -1.0
var _downs := 0
var _down_left := 0.0
var _rising := false
var _foe_whiffed := 9.0      # seconds since the foe's strike missed (punish window)
var _foe_strike := ""
var _foe_landed := false
var counter_t := 0.0
var rng := RandomNumberGenerator.new()
## True on the canvas (the foe waits).
var floored: bool:
	get:
		return state in ["down", "out"]


## cfg: one entry of fight_club.json "fighters"; rules: the whole file.
func setup(fighter: Dictionary, fight_rules: Dictionary, foe, seed_value := 1) -> void:
	cfg = fighter
	rules = fight_rules
	player = foe
	# The ring's room is turned inside the keep: every yaw and direction here is
	# in world space, so the fighter lives in world space too (not the room's).
	top_level = true
	rng.seed = seed_value
	max_hp = float(cfg.hp)
	hp = max_hp
	max_stamina = float(cfg.get("stamina", 100.0))
	stamina = max_stamina
	var outfit := {}
	for k in cfg.outfit:
		var v = cfg.outfit[k]
		outfit[k] = Color(v[0], v[1], v[2]) if v is Array and v.size() == 3 and (v[0] is float or v[0] is int) else v
	outfit["seed"] = hash(cfg.id)
	body = ExplorerBody.new()
	body.outfit = outfit
	add_child(body)
	body.watching = player      # (nobody looks away in a fight)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	add_to_group("brawlers")


func alive() -> bool:
	return state != "out"


func hit_radius() -> float:
	return 0.3


## Feet-to-head segment for hit tests (world).
func body_axis() -> Array:
	var down := state in ["down", "out"]
	var top := 0.35 if down else 1.7
	return [global_position + Vector3(0, 0.25 if not down else 0.1, 0), global_position + Vector3(0, top, 0)]


## Walk out of the corner and play to the crowd; fighting starts on begin().
func enter() -> float:
	state = "enter"
	return body.play_once("Taunt", 0.2)


func begin() -> void:
	if state == "enter":
		state = "fight"
		_think = 0.4


## The fight is over for this fighter without a result (the hero left, a load).
func stop() -> void:
	state = "won"
	strike = ""


func _physics_process(delta: float) -> void:
	if body == null or player == null or not is_instance_valid(player):
		return
	_t += delta
	var to: Vector3 = player.global_position - global_position
	to.y = 0
	var dist := to.length()
	var dir := to / maxf(dist, 0.001)
	if state in ["fight", "stagger", "won"] and dist > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-10.0 * delta))
	if slip_t >= 0.0:
		slip_t += delta
		if slip_t > 0.45:
			slip_t = -1.0
	guard_t -= delta
	counter_t -= delta
	_watch_foe(delta)
	# Breath comes back, slower behind a raised guard.
	if strike == "" and state in ["fight", "stagger"]:
		stamina = minf(max_stamina, stamina + float(rules.get("stamina_regen", 16.0)) * (0.45 if guard_t > 0.0 else 1.0) * delta)
	var want := Vector3.ZERO
	match state:
		"enter", "out", "won":
			pass
		"down":
			# Lie there a moment, get up (1.3 s), then fight on.
			_down_left -= delta
			if _down_left <= 1.3 and not _rising:
				_rising = true
				body.play_once("Get_Up", 0.1)
			if _down_left <= 0.0:
				state = "fight"
				stamina = maxf(stamina, max_stamina * 0.5)
				_think = 0.6
		"stagger":
			if not body.busy():
				state = "fight"
		"fight":
			want = _fight(delta, dist, dir)
	velocity.x = move_toward(velocity.x, want.x, 18.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 18.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	_keep_in_ring()
	_animate()


## Notices when the foe's strike misses: a window to punish.
func _watch_foe(delta: float) -> void:
	_foe_whiffed += delta
	var fs: String = player.strike
	if fs != "":
		if fs != _foe_strike:
			_foe_landed = false
		if player.get("strike_landed") == true or player.get("_landed") == true:
			_foe_landed = true
	elif _foe_strike != "" and not _foe_landed:
		_foe_whiffed = 0.0
	_foe_strike = fs


func _fight(delta: float, dist: float, dir: Vector3) -> Vector3:
	if player.floored:
		return -dir * 0.6 if dist < 1.6 else Vector3.ZERO   # step back while they're down
	var spd: float = float(cfg.speed) * lerpf(0.7, 1.0, stamina / max_stamina)
	# A strike in progress: wait for its live window, then maybe chain the next.
	if strike != "":
		strike_t += delta
		var m: Dictionary = rules.moves[strike]
		var f := strike_t / _strike_len
		if not _landed and f >= m.live[0] and f <= m.live[1]:
			_check_land(m)
		if strike_t >= _strike_len:
			strike = ""
			if _combo_left > 0 and dist < 2.0 and stamina > 15.0:
				_combo_left -= 1
				_throw(_pick_move(dist))
		if strike == "":
			return Vector3.ZERO
		var step := float(m.get("step", 0.0)) * clampf((dist - 1.05) / maxf(float(m.get("step", 0.0)), 0.01), 0.0, 1.0)
		return dir * step / (_strike_len * 0.35) if f < 0.35 else Vector3.ZERO
	# Defence: react to the foe's strike as it starts.
	if player.strike != "" and float(player.strike_t) < 0.12 and dist < 2.2 and guard_t <= 0.0 and slip_t < 0.0:
		var r := rng.randf()
		if r < float(cfg.slip) and stamina > 10.0:
			slip_t = 0.0
			stamina -= 8.0
			body.play_once("Fight_Slip", 0.05, 1.2)
			velocity += Basis(Vector3.UP, rotation.y) * Vector3(-1.0 if rng.randf() < 0.5 else 1.0, 0, -0.5) * 3.0
			return Vector3.ZERO
		elif r < float(cfg.slip) + float(cfg.block):
			guard_t = 0.55
	if guard_t > 0.0:
		if guard_t < 0.12 and rng.randf() < float(cfg.counter) * delta * 8.0 and dist < 1.6:
			guard_t = 0.0
			counter_t = float(rules.get("counter_window", 0.6))
			_throw(_pick_move(dist))   # counter off the block
		return -dir * spd * 0.1
	# Punish a missed strike while the foe is still recovering.
	if _foe_whiffed < 0.35 and dist < 1.9 and rng.randf() < float(cfg.get("punish", 0.0)) * delta * 10.0:
		_foe_whiffed = 9.0
		_combo_left = rng.randi_range(1, int(cfg.combo))
		_throw(_pick_move(dist))
		return Vector3.ZERO
	# Footwork: hold their preferred distance, circle, and step out when crowded.
	_think -= delta
	var range_in := float(cfg.get("range", 1.25))
	var tired := stamina < max_stamina * 0.3
	if tired:
		range_in += 0.5   # gassed: stay out of reach and get some air back
	if _think <= 0.0:
		_think = float(cfg.reaction) * rng.randf_range(0.8, 1.6)
		if rng.randf() < 0.3:
			_strafe = -_strafe
		if dist < range_in + 0.6 and rng.randf() < float(cfg.aggression) * (0.35 if tired else 1.0):
			_combo_left = rng.randi_range(0, int(cfg.combo) - 1)
			_throw(_pick_move(dist))
			return Vector3.ZERO
	var side := Vector3(dir.z, 0, -dir.x) * _strafe
	if dist > range_in + 0.35:
		return (dir * 0.85 + side * 0.25).normalized() * spd
	if dist < 0.85:
		return (-dir + side * 0.3).normalized() * spd * 0.7
	if dist < range_in - 0.25:
		return (-dir * 0.6 + side * 0.4).normalized() * spd * 0.6
	return side * spd * 0.45


## Weighted pick from the fighter's favourite moves that can reach.
func _pick_move(dist: float) -> String:
	var pool := []
	var total := 0.0
	for id in cfg.moves:
		var m: Dictionary = rules.moves[id]
		if float(m.reach) + 0.45 < dist:
			continue
		pool.append([id, float(cfg.moves[id])])
		total += float(cfg.moves[id])
	if pool.is_empty():
		return "jab"
	var r := rng.randf() * total
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return pool[-1][0]


func _throw(move: String) -> void:
	var m: Dictionary = rules.moves[move]
	strike = move
	strike_t = 0.0
	_landed = false
	stamina = maxf(0.0, stamina - float(m.get("stamina", 8.0)))
	body.cancel_action()
	_strike_len = maxf(body.play_once(m.anim, 0.05, lerpf(0.85, 1.0, stamina / max_stamina)), 0.1)


## Damage of a move from this fighter now (power, fatigue, counter).
func strike_damage(move: String) -> float:
	var m: Dictionary = rules.moves[move]
	var fatigue := lerpf(float(rules.get("tired_damage", 0.55)), 1.0, clampf(stamina / max_stamina * 2.0, 0.0, 1.0))
	return float(m.damage) * float(cfg.power) * fatigue * (float(rules.get("counter_mult", 1.5)) if counter_t > 0.0 else 1.0)


func _check_land(m: Dictionary) -> void:
	var sk := body.skeleton
	var i := sk.find_bone(m.limb)
	var at := sk.global_transform * sk.get_bone_global_pose(i).origin
	var axis: Array = player.body_axis() if player.has_method("body_axis") else [player.global_position + Vector3(0, 0.25, 0), player.global_position + Vector3(0, 1.7, 0)]
	var a: Vector3 = axis[0]
	var b: Vector3 = axis[1]
	var near := Geometry3D.get_closest_point_to_segment(at, a, b)
	if at.distance_to(near) <= 0.44:
		_landed = true
		var head := at.y > b.y - 0.3
		var dmg := strike_damage(strike) * (1.2 if head else 1.0)
		counter_t = 0.0
		var done: float = player.brawl_hit(dmg, global_position, strike, head)
		landed.emit(strike, done)
		if m.has("push") and done > 0.0:
			var away: Vector3 = player.global_position - global_position
			away.y = 0
			player.velocity += away.normalized() * float(m.push)


## Reeling from a blow: open to a finishing move.
func is_staggered() -> bool:
	return state == "stagger"


## Hit by another Brawler (exhibition bouts): the same as take_strike.
func brawl_hit(amount: float, from_pos: Vector3, move: String, head := false) -> float:
	return take_strike(amount, from_pos, rules.moves.get(move, {}), head)


## Hit by the foe. Returns the damage taken (0 when slipped; less when blocked).
func take_strike(dmg: float, from_pos: Vector3, move: Dictionary, head: bool) -> float:
	if state in ["out", "down", "enter"] or slip_t >= 0.04 and slip_t <= 0.32:
		if slip_t >= 0.04:
			counter_t = float(rules.get("counter_window", 0.6))
		return 0.0
	var to := from_pos - global_position
	to.y = 0
	var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var blocked := guard_t > 0.0 and fwd.dot(to.normalized()) > 0.2
	if blocked:
		dmg *= float(rules.get("block_factor", 0.2))
		stamina = maxf(0.0, stamina - float(rules.get("block_stamina", 6.0)))
		counter_t = float(rules.get("counter_window", 0.6))
	hp -= dmg
	var away := -to.normalized()
	velocity += away * (0.8 if blocked else 2.6)
	if not blocked:
		strike = ""
		_combo_left = 0
		state = "stagger"
		body.cancel_action()
		body.play_once("Hit_Head" if head else "Hit_Chest", 0.05)
		if move.has("push"):
			velocity += away * float(move.push)
	if hp <= 0.0:
		hp = 0.0
		state = "out"
		body.cancel_action()
		body.play_once("Knockdown", 0.08)
		knocked_out.emit()
	elif not blocked and _downs < int(rules.get("max_knockdowns", 2)) and (
			(move.get("knock", false) and hp < max_hp * 0.35) or (dmg >= 12.0 and stamina < max_stamina * 0.2)):
		# Legs gone: down on the canvas, then back up (a couple of times a fight).
		_downs += 1
		state = "down"
		body.cancel_action()
		_down_left = body.play_once("Knockdown", 0.08) + 0.6 + 1.3
		_rising = false
		knocked_down.emit()
	return dmg


## Raises the arms (the winner).
func celebrate() -> void:
	state = "won"
	body.cancel_action()
	body.play_once("Cheer", 0.15)


func _keep_in_ring() -> void:
	var l := (global_position - ring_centre).rotated(Vector3.UP, -ring_yaw)
	var lim := ring_half - 0.45
	if absf(l.x) > lim or absf(l.z) > lim:
		l.x = clampf(l.x, -lim, lim)
		l.z = clampf(l.z, -lim, lim)
		global_position = ring_centre + l.rotated(Vector3.UP, ring_yaw) + Vector3(0, global_position.y - ring_centre.y, 0)


func _animate() -> void:
	if body.busy() or state in ["out", "down"]:
		return
	var flat := Vector2(velocity.x, velocity.z).length()
	if guard_t > 0.0:
		body.play("Fight_Block", 0.1)
	elif state == "won":
		body.play("Idle", 0.3)
	elif flat > 0.35:
		body.play("Walk", 0.2, flat / 1.45)
	else:
		body.play("Fight_Idle", 0.2)
