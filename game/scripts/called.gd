class_name Called
extends Oathless
## Somebody's kin, called by name (act 4, the fight before the stool house). They come and stand between you and the old
## man, and push, and say how sorry they are. Nothing you do to them does anything to them: it costs him, and he takes it
## back from everybody. Give them what they left behind and they stop to look at it; lay their stool down then, and they
## are nobody's but their own again. StoolFight says who, and when. Numbers: data/oathless.json, kind "called".

signal looked(who: String)

var who := ""
var outfit_ := {}
## Seconds they are still looking at what you gave them.
var looking := 0.0
## They have been let go: they nod, and walk to the edge of the light.
var free := false
var edge := Vector3.INF
var edge_yaw := 0.0
var size := 1.0


func _dress(_seed: int) -> void:
	blighted = false
	set_meta("made_of", "smoke")
	body.outfit = outfit_
	add_to_group("called")


func _ready() -> void:
	super()
	body.set_sword_drawn(false)
	if body.sword_hip:
		body.sword_hip.visible = false
	body.scale = Vector3.ONE * size


func _shield_on_back(_on: bool) -> void:
	pass


func _rouse_all() -> void:
	pass


func alive() -> bool:
	return not free and state != "released"


## (nobody who is with you strikes at them of their own accord)
func is_hostile_to_player() -> bool:
	return false


func hunting() -> bool:
	return alive() and looking <= 0.0


func take_hit(_amount: float, from_pos: Vector3) -> void:
	velocity += (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 1.0
	noise.emit("guard")


func stagger() -> void:
	pass


## They have it in their hands.
func give(thing: String, secs: float) -> void:
	looking = secs
	strike = ""
	state = "rest"
	_t = 0.0
	_len = secs
	_pressing.erase(get_instance_id())
	body.cancel_action()
	body.hold(thing)
	looked.emit(who)


## Their stool lies on its side.
func let_go() -> void:
	free = true
	looking = 0.0
	strike = ""
	state = "released"
	collision_layer = 0
	remove_from_group("foes")
	_pressing.erase(get_instance_id())
	body.cancel_action()
	body.play_once("Bow", 0.25, 0.9)


func _physics_process(delta: float) -> void:
	if body == null:
		return
	if free:
		_walk_off(delta)
		return
	if looking > 0.0:
		looking -= delta
		body.play("Read_Roll", 0.35)
		velocity = Vector3(0, 0.0 if is_on_floor() else velocity.y - 18.0 * delta, 0)
		move_and_slide()
		if looking <= 0.0:      # he has called again
			body.hold("")
			state = "fight"
			_think = 0.6
		return
	super(delta)


func _walk_off(delta: float) -> void:
	if body.busy() or edge == Vector3.INF:
		return
	var to := (edge - global_position) * Vector3(1, 0, 1)
	if to.length() < 0.3:
		rotation.y = lerp_angle(rotation.y, edge_yaw, 1.0 - exp(-4.0 * delta))
		body.play("Idle", 0.4)
		velocity = Vector3.ZERO
		return
	_turn(to.normalized(), delta, 5.0)
	body.play("Walk", 0.3, 0.95)
	velocity = to.normalized() * 1.25 + Vector3.UP * (0.0 if is_on_floor() else velocity.y - 18.0 * delta)
	move_and_slide()


func _shine(_delta: float) -> void:
	pass


func _go_home(_delta: float) -> Vector3:
	if not player.dead:
		state = "fight"
	body.play("Idle", 0.3)
	return Vector3.ZERO
