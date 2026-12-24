class_name Odran
extends Oathless
## Lord Odran Valcourt, sword in hand: the villain of Act 1. He was the old king's marshal, and
## the Law is on his arm. The people who stand behind him are IronCrown's; this is the man.
##
##   Iron Will       while the stone on his gauntlet is lit nothing makes him flinch, and little
##                   of what you do to him counts.
##   Binding Order   he lifts his fist and a ring of iron light closes round your feet. Whoever
##                   stands in it is held. Oathguard breaks it, and then the stone goes dark for a
##                   while: that is when he can be hurt. Step out of the ring in time, and it is
##                   dark for a moment.
##   (Royal Decree and the Crown of Tyranny are orders to others: IronCrown gives them.)
##
## Numbers: data/oathless.json, kind "odran"; data/act_one.json, "court".

signal ordered                ## the ring is on its way
signal went_dark(secs: float)
signal spent                  ## he has nothing left

const IRON := Color(1.0, 0.62, 0.24)

var orders: Dictionary = {}
## Seconds until the stone lights up again (0: it is lit).
var dark_t := 0.0
## What he can fall to before something else happens (IronCrown sets it).
var low := 0.0
## Out of the fight, walking to his place or standing there: nothing touches him.
var aside := false
var place := Vector3.INF
var place_yaw := 0.0
var place_anim := "Command"
var data_: WorldData
var _order_t := 7.0
var _ring: MeshInstance3D
var _ring_at := Vector3.ZERO
var _stone: OmniLight3D
var _stone_mat: StandardMaterial3D
var _held := false


func _dress(_seed: int) -> void:
	blighted = false
	set_meta("big", true)
	var o: Dictionary = Cast.ODRAN.duplicate(true)
	o["accessories"] = ["sword"]
	o["without"] = ["hilt"]
	body.outfit = o
	body.sword_model = "longsword"
	add_to_group("bosses")


func _ready() -> void:
	super()
	collision_layer = 2
	_stone = OmniLight3D.new()
	_stone.light_color = IRON
	_stone.omni_range = 3.4
	_stone.light_energy = 0.0
	_stone.shadow_enabled = false
	if body.skeleton:
		body._attach("RightLowerArm").add_child(_stone)
		_stone.position = Vector3(0, 0.14, 0.12)
	var mi := body.costume_part("stone")
	if mi:
		_stone_mat = StandardMaterial3D.new()
		_stone_mat.albedo_color = Color(0.9, 0.72, 0.46)
		_stone_mat.emission_enabled = true
		_stone_mat.emission = IRON
		mi.material_override = _stone_mat


func _shield_on_back(_on: bool) -> void:
	pass


func lit() -> bool:
	return dark_t <= 0.0


func hunting() -> bool:
	return not aside and super()


func is_hostile_to_player() -> bool:
	return alive() and not aside


## The stone goes out.
func go_dark(secs: float) -> void:
	dark_t = maxf(dark_t, secs)
	_clear_ring()
	went_dark.emit(secs)
	if state in ["fight", "rest", "strike", "order"] and secs > 4.0:
		_open()
		stagger_t = 1.6


func take_hit(amount: float, from_pos: Vector3) -> void:
	if not alive() or aside or state == "spent":
		return
	quarry = null
	if lit():
		amount *= float(orders.iron)
		noise.emit("guard")
	else:
		amount *= float(orders.open)
		if strike == "" and state in ["fight", "rest"]:
			body.play_once("Hit_Chest", 0.05, 1.2)
		velocity += (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 0.6
	health = maxf(low, health - amount)
	if health <= low:
		strike = ""
		state = "spent"
		_t = 0.0
		_clear_ring()
		player.oath.wanted = false
		body.cancel_action()
		body.upper_pose = ""
		spent.emit()


## With the stone lit he doesn't notice.
func stagger() -> void:
	if aside or state == "spent" or lit():
		return
	super()


func _fall(_from: Vector3) -> void:
	pass          # nobody dies on these steps


## Up again, for what is left.
func again(until: float) -> void:
	low = until
	aside = false
	place = Vector3.INF
	state = "fight"
	_think = 0.5
	_order_t = 5.0
	dark_t = 0.0


## To a place, and there he does this, until again().
func step_aside(at: Vector3, yaw: float, anim: String) -> void:
	aside = true
	place = at
	place_yaw = yaw
	place_anim = anim
	state = "aside"
	strike = ""
	guard_t = 0.0
	body.cancel_action()


func _physics_process(delta: float) -> void:
	if body == null or player == null:
		return
	dark_t = maxf(0.0, dark_t - delta)
	if _held and player.bound_t <= 0.0:
		_held = false
	if state in ["aside", "order", "spent"]:
		_shine(delta)
		_t += delta
		var want := Vector3.ZERO
		if state == "aside":
			want = _to_place(delta)
		elif state == "order":
			_give_order(delta)
		else:
			body.play("Reeling", 0.3)
		velocity.x = move_toward(velocity.x, want.x, 14.0 * delta)
		velocity.z = move_toward(velocity.z, want.z, 14.0 * delta)
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		return
	super(delta)
	_order_t -= delta
	if _order_t <= 0.0 and lit() and state == "fight" and not player.dead and player.is_on_floor():
		var d := global_position.distance_to(player.global_position)
		if d < float(orders.reach):
			_order_t = rng.randf_range(float(orders.every[0]), float(orders.every[1]))
			_begin_order()


func _to_place(delta: float) -> Vector3:
	var to := (place - global_position) * Vector3(1, 0, 1)
	if to.length() < 0.35:
		rotation.y = lerp_angle(rotation.y, place_yaw, 1.0 - exp(-5.0 * delta))
		if not body.busy():
			body.play(place_anim, 0.35)
		return Vector3.ZERO
	_turn(to.normalized(), delta, 6.0)
	body.play("Jog_Fwd" if to.length() > 4.0 else "Walk", 0.3, 0.85 if to.length() > 4.0 else 1.1)
	return to.normalized() * minf(3.2 if to.length() > 4.0 else 1.6, to.length() / maxf(delta, 0.001))


# ---------- Binding Order ----------

func _begin_order() -> void:
	state = "order"
	strike = ""
	_t = 0.0
	guard_t = 0.0
	body.cancel_action()
	body.upper_pose = ""
	body.play_once("Fist_Raise", 0.12, 1.0)
	_clear_ring()
	_ring_at = player.oath._under(player.global_position)
	_ring = OathPowers.circle(get_parent(), _ring_at, float(orders.ring), "order_seal", IRON, data_, 7)
	noise.emit("order")
	ordered.emit()
	player.oath.wanted = true


func _give_order(delta: float) -> void:
	var follow := float(orders.follow)
	var shut := float(orders.shut)
	_turn((player.global_position - global_position) * Vector3(1, 0, 1), delta, 5.0)
	if _ring and is_instance_valid(_ring):
		if _t < follow:
			_ring_at = _ring_at.lerp(player.oath._under(player.global_position), 1.0 - exp(-9.0 * delta))
			_ring.global_position = _ring_at
		var m := _ring.material_override as ShaderMaterial
		var k := clampf(_t / shut, 0.0, 1.0)
		m.set_shader_parameter("grow", clampf(_t / 0.35, 0.0, 1.0))
		m.set_shader_parameter("turn", _t * _t * 1.6)
		m.set_shader_parameter("fade", 1.0)
		_ring.scale = Vector3.ONE * lerpf(1.0, 0.62, k * k * k)
	if _t < shut:
		if not body.busy():
			body.play("Sword_Idle", 0.2)
		return
	# It closes.
	player.oath.wanted = false
	noise.emit("shut")
	var inside := ((player.global_position - _ring_at) * Vector3(1, 0, 1)).length() < float(orders.ring) * 0.72 and absf(player.global_position.y - _ring_at.y) < 1.6
	state = "fight"
	_think = 0.15
	if not inside:
		go_dark(float(orders.dark_missed))
		return
	if player.oath.guard_t > 0.0:
		player.oath.stops(_ring_at)
		noise.emit("broken")
		go_dark(float(orders.dark))
		return
	player.bound_t = float(orders.hold)
	_held = true


func _clear_ring() -> void:
	if _ring and is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


## You have said your own word with his ring round your feet (OathPowers.broke_free).
func ring_broken() -> void:
	if _held:
		_held = false
		noise.emit("broken")
		go_dark(float(orders.dark))


func _exit_tree() -> void:
	super()
	_clear_ring()


## The stone, and nothing behind his eyes but his own.
func _shine(delta: float) -> void:
	_flare = move_toward(_flare, 0.0, delta * 5.0)
	_glow = move_toward(_glow, 1.0 if lit() else 0.0, delta * 2.4)
	var e := _glow * (1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.006)) + (2.4 if state == "order" else 0.0)
	if _stone:
		_stone.visible = e > 0.02
		_stone.light_energy = 1.1 * e
	if _stone_mat:
		_stone_mat.emission_energy_multiplier = 2.2 * e
	if _ring and is_instance_valid(_ring) and state != "order":
		# Shut round your feet: it goes with the hold.
		var m := _ring.material_override as ShaderMaterial
		m.set_shader_parameter("fade", clampf(player.bound_t / 0.4, 0.0, 1.0))
		if player.bound_t <= 0.0:
			_clear_ring()


## He doesn't run after anybody. He waits.
func _go_home(_delta: float) -> Vector3:
	if not player.dead and player.global_position.distance_to(global_position) < 24.0:
		state = "fight"
	body.play("Sword_Idle", 0.3)
	return Vector3.ZERO
