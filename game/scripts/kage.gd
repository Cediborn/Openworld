class_name Kage
extends Oathless
## Kage, the villain of Act 2: once the best sword in the isles, now what is left when somebody's name has been cut out.
## The people round him, the lanterns and the moon are Nightfall's; this is the man.
##
##   Shadow Step      he sinks into his own shadow, it runs along the ground, and he stands up out of it somewhere dark:
##                    behind you, or by a lantern that doesn't burn. Watch the pool: that is where he will be.
##   Hollow           a blow passes through him as long as there is nothing to throw a shadow by. Every lantern that burns
##                    makes more of it count (solid), and with all four lit he has nowhere left to step out of.
##   (Snuff           he goes to a lantern that burns and shuts his hand over it. A blow stops him.)
##   (One Thousand Shadows: Nightfall.)
##
## copy: one of his shadows. It stands up, strikes, and is smoke when it is hit. Numbers: data/oathless.json, "kage" and
## "kage_copy"; data/act_two.json, "fight".

signal spent                         ## he has nothing left (or has come down to `low`)
signal went_under
signal came_up(at: Vector3)
signal snuffed(i: int)

const SHADOW := preload("res://shaders/spatial_shadow_body.gdshader")

var arena: Nightfall
var low := 0.0
## How much of a blow counts (0 to 1).
var solid := 0.1
## He has his name, and a shadow like anybody else's: no more steps.
var whole := false
var copy := false
var data_: WorldData
var _under_t := 5.0                  # seconds until he steps again
var _snuff_t := 16.0
var _pool: ShadowPool
var _from := Vector3.ZERO
var _goal := Vector3.ZERO
var _run := 0.5
var _lamp_i := -1
var _then := ""
var _place := Vector3.INF
var _place_yaw := 0.0
var _place_anim := "Idle"

static var _mat: ShaderMaterial


func _dress(_seed: int) -> void:
	blighted = true
	var o: Dictionary = Cast.KAGE.duplicate(true)
	o["accessories"] = ["sword"]
	body.outfit = o
	body.sword_model = "katana"
	set_meta("made_of", "smoke")
	if kind == "kage":
		set_meta("big", true)
		add_to_group("bosses")
	else:
		copy = true
		solid = 1.0


func _ready() -> void:
	super()
	if copy:
		_blacken()


## Nothing but the shape of him.
func _blacken() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADOW
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _shield_on_back(_on: bool) -> void:
	pass


func _rouse_all() -> void:
	pass


func hidden() -> bool:
	return state in ["sink", "under", "rise"]


func is_hostile_to_player() -> bool:
	return alive() and not hidden() and not state in ["aside", "spent"]


func hunting() -> bool:
	return alive() and not state in ["aside", "spent"]


func take_hit(amount: float, from_pos: Vector3) -> void:
	if not alive() or hidden() or state in ["aside", "spent"]:
		return
	if state == "snuff" and (solid >= 0.25 or copy):
		_snuff_t = 9.0
		state = "fight"
		if arena:
			arena.kept(_lamp_i)
	health = maxf(low, health - amount * solid)
	if solid < 0.4 and not copy:
		noise.emit("smoke")
	else:
		if strike == "" and state in ["fight", "rest"]:
			body.play_once("Hit_Chest", 0.05, 1.3)
		velocity += (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 0.7
	if copy:
		if health <= 0.0:
			_fall(from_pos)
		return
	if health <= low + 0.01:
		_be_spent()


func _be_spent() -> void:
	strike = ""
	state = "spent"
	_t = 0.0
	body.cancel_action()
	body.upper_pose = ""
	spent.emit()


func stagger() -> void:
	if hidden() or state in ["aside", "spent"] or (solid < 0.6 and not copy):
		return
	super()


## A copy is smoke; he himself doesn't fall here.
func _fall(from_pos: Vector3) -> void:
	if not copy:
		return
	health = 0.0
	state = "dead"
	strike = ""
	collision_layer = 0
	remove_from_group("foes")
	_pressing.erase(get_instance_id())
	if player and player.fx:
		for h in [0.3, 0.9, 1.5]:
			player.fx.hit(global_position + Vector3.UP * h, (global_position - from_pos).normalized(), "smoke", 0.4)
	noise.emit("fall")
	died.emit(self)
	var tw := create_tween()
	tw.tween_property(body, "scale", Vector3(1.25, 0.02, 1.25), 0.22)
	tw.tween_callback(queue_free)


## To a place, and there he does this, until fight_on().
func step_aside(at: Vector3, yaw: float, anim: String) -> void:
	_place = at
	_place_yaw = yaw
	_place_anim = anim
	state = "aside"
	strike = ""
	body.cancel_action()


func fight_on(until: float) -> void:
	low = until
	state = "fight"
	_think = 0.5
	_under_t = 4.0
	_snuff_t = 14.0


# ---------- Shadow Step ----------

## Down into his shadow here, and up out of it there. then: the move he comes up with.
func go_under(to_there: Vector3, then := "") -> void:
	state = "sink"
	strike = ""
	_t = 0.0
	_from = global_position
	_goal = to_there
	_then = then
	_run = clampf(_from.distance_to(_goal) / 13.0, 0.35, 1.1)
	guard_t = 0.0
	collision_layer = 0
	body.cancel_action()
	body.upper_pose = ""
	body.play("Hands_Behind" if not copy else "Sword_Idle", 0.15)
	if _pool == null or not is_instance_valid(_pool):
		_pool = ShadowPool.make(get_parent(), global_position, 1.15, data_)
	_pool.lie_at(global_position)
	_pool.to(1.0, 0.25)
	noise.emit("sink")
	went_under.emit()


## Out of the ground for the first time (a copy; or he himself, when a scene brings him).
func rise_from(at: Vector3, then := "") -> void:
	global_position = at
	_from = at
	_goal = at
	_then = then
	state = "rise"
	_t = 0.0
	collision_layer = 0
	body.position.y = -2.0
	if _pool == null or not is_instance_valid(_pool):
		_pool = ShadowPool.make(get_parent(), at, 1.15, data_)
	_pool.lie_at(at)
	_pool.to(1.0, 0.22)


func _under(delta: float) -> void:
	match state:
		"sink":
			body.position.y = -2.0 * pow(clampf(_t / 0.42, 0.0, 1.0), 1.6)
			if _t >= 0.42:
				state = "under"
				_t = 0.0
				body.visible = false
		"under":
			var k := smoothstep(0.0, 1.0, clampf(_t / _run, 0.0, 1.0))
			var at := _from.lerp(_goal, k)
			at.y = data_.height(at.x, at.z) if data_ else _goal.y
			global_position = at
			if is_instance_valid(_pool):
				_pool.lie_at(at)
				_pool.spread = 0.72
			if _t >= _run:
				state = "rise"
				_t = 0.0
				body.visible = true
				var to := (player.global_position - global_position) * Vector3(1, 0, 1)
				if to.length() > 0.05:
					rotation.y = atan2(to.x, to.z)
				body.play("Sword_Idle", 0.0)
				noise.emit("rise")
				came_up.emit(global_position)
		"rise":
			body.visible = true
			body.position.y = -2.0 * (1.0 - smoothstep(0.0, 0.30, _t))
			if _t >= 0.34:
				body.position.y = 0.0
				collision_layer = 2
				if is_instance_valid(_pool):
					_pool.to(0.0, 0.5)
				state = "fight"
				_think = 0.35
				if _then != "":
					_begin(_then)
					_then = ""


## Where he can stand up out of the dark: behind you (your own shadow) while a lantern is out, or by one that doesn't burn.
func _dark_place() -> Vector3:
	var p := player.global_position
	var back := p - Vector3(sin(player.body.global_rotation.y), 0, cos(player.body.global_rotation.y)) * 1.7
	var pool: Array = arena.dark_places() if arena else []
	if pool.is_empty():
		return Vector3.INF
	if rng.randf() < 0.55 and (arena == null or arena.inside(back)):
		return Vector3(back.x, data_.height(back.x, back.z) if data_ else p.y, back.z)
	pool = pool.filter(func(a: Vector3) -> bool: return a.distance_to(global_position) > 4.0)
	return pool[rng.randi() % pool.size()] if not pool.is_empty() else Vector3.INF


# ---------- Every frame ----------

func _physics_process(delta: float) -> void:
	if body == null or player == null:
		return
	if hidden():
		_t += delta
		_shine(delta)
		_under(delta)
		return
	if state in ["aside", "spent", "snuff"]:
		if hold_t > 0.0:
			hold_t -= delta
			delta *= 0.05
		_t += delta
		_shine(delta)
		var want := Vector3.ZERO
		match state:
			"aside":
				want = _to_place(delta)
			"snuff":
				want = _snuff(delta)
			"spent":
				if not body.busy():
					body.play("Reeling", 0.3)
		velocity.x = move_toward(velocity.x, want.x, 14.0 * delta)
		velocity.z = move_toward(velocity.z, want.z, 14.0 * delta)
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		return
	super(delta)
	if copy or whole or player.dead or arena == null:
		return
	_under_t -= delta
	_snuff_t -= delta
	if state != "fight":
		return
	if _snuff_t <= 0.0:
		_snuff_t = rng.randf_range(float(arena.cfg.snuff[0]), float(arena.cfg.snuff[1]))
		_lamp_i = arena.nearest_lit(global_position)
		if _lamp_i >= 0:
			state = "snuff"
			_t = 0.0
			return
	if _under_t <= 0.0:
		_under_t = rng.randf_range(float(arena.cfg.step[0]), float(arena.cfg.step[1]))
		var at := _dark_place()
		if at != Vector3.INF:
			go_under(at, "cleave" if at.distance_to(player.global_position) < 2.6 else "")


func _to_place(delta: float) -> Vector3:
	if _place == Vector3.INF:
		return Vector3.ZERO
	var to := (_place - global_position) * Vector3(1, 0, 1)
	if to.length() < 0.35:
		rotation.y = lerp_angle(rotation.y, _place_yaw, 1.0 - exp(-5.0 * delta))
		if not body.busy():
			body.play(_place_anim, 0.35)
		return Vector3.ZERO
	_turn(to.normalized(), delta, 6.0)
	body.play("Walk", 0.3, 0.9)
	return to.normalized() * minf(1.3, to.length() / maxf(delta, 0.001))


## To the lantern, and his hand over it. Whoever hits him in time keeps it alight.
func _snuff(delta: float) -> Vector3:
	if _lamp_i < 0 or not arena.lanterns[_lamp_i].lit or _t > 9.0:
		state = "fight"
		return Vector3.ZERO
	var at: Vector3 = arena.lanterns[_lamp_i].at
	var to := (at - global_position) * Vector3(1, 0, 1)
	_turn(to.normalized(), delta, 7.0)
	if to.length() > 1.25:
		body.play("Jog_Fwd", 0.25, 1.05)
		_t = minf(_t, 7.0)
		set_meta("hand", 0.0)
		return to.normalized() * 3.7
	var h := float(get_meta("hand", 0.0))
	if h == 0.0:
		body.cancel_action()
		body.play_once("Reach_Out", 0.15, 0.8)
		noise.emit("tell")
	h += delta
	set_meta("hand", h)
	if h > 1.0:
		state = "fight"
		_think = 0.6
		snuffed.emit(_lamp_i)
	return Vector3.ZERO


func _go_home(_delta: float) -> Vector3:
	if not player.dead:
		state = "fight"
	body.play("Sword_Idle", 0.3)
	return Vector3.ZERO


func _shine(_delta: float) -> void:
	pass


func _exit_tree() -> void:
	super()
	if is_instance_valid(_pool):
		_pool.queue_free()
