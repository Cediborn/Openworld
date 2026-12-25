class_name Soldier
extends Oathless
## One of Lord Odran's men: alive, and sworn. He fights like the king's old guard, whose drill
## he learned, but he is afraid of dying. When he has had enough he goes down on his knees with
## the sword still in his hand, because the hand won't open. Leave him be, and he gets up and
## goes. Strike him then, and he is dead, and everyone has seen it.
##
## If somebody with the right to it says his name, the hand opens: release().
## Numbers: data/oathless.json, kinds "soldier" and "sergeant".

signal yielded(s: Soldier)
## Struck down after he had given up.
signal murdered(s: Soldier)
signal left(s: Soldier)

const FACES := 6
## What he calls out: as he comes at you, and as he goes down.
const CRIES := ["Stand where you are!", "In his lordship's name!", "Put it down! Put it down and you can go!", "Nobody passes!"]
const GIVING_UP := ["Enough! I yield!", "I can't let go of it. I yield! I yield!", "Don't. Please. I've a daughter.", "It won't open. My hand won't open. I'm done."]

var called := ""                 # his own name, if the story knows it (before setup)
var woman := false
## Seconds he stays on his knees before he gets up and goes (INF: until he is told).
var stays := 5.0
## Where he goes when he has given up (INF: away from you).
var way_home := Vector3.INF
## Nobody gives way to fear while he is told to stand (Lord Odran's Royal Decree): seconds left.
var decreed := 0.0
## You can't hit somebody by accident in the breath after he has given up (Player's blade).
var ally := false
## Walking beside something (ValcourtWays' wagon moves him).
var marching := false
var _yield_t := 0.0
var _gone := 0.0
var _say: Label3D
var _say_t := 0.0
var _sword: Node3D


func _dress(seed_value: int) -> void:
	blighted = false
	var o: Dictionary = Cast.GUARD.duplicate(true)
	o["seed"] = seed_value * 131 + 7
	o["skin"] = [0, 1, 1, 2, 3, 0][seed_value % 6]
	o["face"] = seed_value % FACES
	o["accessories"] = ["sword"]
	o["beard"] = seed_value % 3 == 0
	if woman:
		o["model"] = "female"
		o["beard"] = false
		o["hair_style"] = ["buzzed_f", "buns"][seed_value % 2]
	body.outfit = o
	body.armour = [{"set": "watch", "slot": "head", "level": 3 if kind == "sergeant" else 1, "wear": 0.2}]
	body.sword_model = "iron_sword"
	body.shield_look = {"face": Color(0.30, 0.05, 0.05), "trim": Color(0.30, 0.29, 0.28)}
	add_to_group("soldiers")


func _ready() -> void:
	super()
	_shield_on_back(false)


## No light behind his eyes but his own.
func _shine(delta: float) -> void:
	_flare = move_toward(_flare, 0.0, delta * 5.0)
	if _say_t > 0.0:
		_say_t -= delta
		if _say_t <= 0.0 and _say:
			_say.visible = false


func say(text: String, secs := 2.6) -> void:
	if player and player.global_position.distance_to(global_position) > 26.0:
		return
	if _say == null:
		_say = Label3D.new()
		_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_say.font_size = 40
		_say.fixed_size = true        # as large from close by as from the other side of the road
		_say.pixel_size = 0.0009
		_say.outline_size = 10
		_say.outline_modulate = Color(0, 0, 0, 0.8)
		_say.width = 900.0
		_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_say.position.y = 2.25
		add_child(_say)
	_say.text = text
	_say.visible = true
	_say_t = secs
	body.speak(text)


func is_hostile_to_player() -> bool:
	return state in ["still", "waking", "fight", "strike", "rest", "reel", "home"]


func alive() -> bool:
	return not state in ["dead", "gone"]


func given_up() -> bool:
	return state in ["yield", "free"]


## His fellows come with him, whoever they are watching.
func _rouse_all() -> void:
	for o in get_tree().get_nodes_in_group("soldiers"):
		if o.state == "still" and not o.steadfast and not o.marching and o.global_position.distance_to(global_position) < 22.0:
			o._wake()


func _wake() -> void:
	if state != "still":
		return
	super()
	if rng.randf() < 0.5:
		say(CRIES[rng.randi() % CRIES.size()])


func take_hit(amount: float, from_pos: Vector3) -> void:
	if state in ["gone", "free"]:
		return
	if state == "yield":
		if ally or _yield_t < 1.4:
			return
		murdered.emit(self)
		_fall(from_pos)
		return
	if decreed > 0.0:
		amount *= 0.6
	var enough := max_health * float(cfg.get("yields", 0.25))
	if health - amount * (float(data().block) if _covers(from_pos) else 1.0) <= enough and decreed <= 0.0:
		health = enough
		_rouse_all()
		give_up()
		return
	super(amount, from_pos)
	health = maxf(health, 1.0) if state != "dead" else 0.0


func stagger() -> void:
	if given_up() or state == "gone":
		return
	super()


## Down on his knees.
func give_up() -> void:
	if state in ["dead", "yield", "free", "gone"]:
		return
	strike = ""
	state = "yield"
	_yield_t = 0.0
	guard_t = 0.0
	stagger_t = 0.0
	ally = true
	_pressing.erase(get_instance_id())
	body.upper_pose = ""
	body.cancel_action()
	body.play("Yield", 0.25)
	say(GIVING_UP[rng.randi() % GIVING_UP.size()], 3.4)
	noise.emit("yield")
	yielded.emit(self)


## Somebody with the right to it has said his name: the hand opens, and the sword falls out of it.
func release() -> void:
	if state in ["dead", "free", "gone"]:
		return
	if state != "yield":
		give_up()
	state = "free"
	_yield_t = 0.0
	ally = true
	_drop_sword()


func _drop_sword() -> void:
	body.set_sword_drawn(false)
	if body.sword_hand:
		body.sword_hand.visible = false
	_sword = WeaponModels.build(body.sword_model)
	if _sword == null:
		return
	get_parent().add_child(_sword)
	_sword.top_level = true
	var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var at := global_position + fwd * 0.62 + Vector3(fwd.z, 0, -fwd.x) * -0.2 + Vector3.UP * 0.7
	_sword.global_transform = Transform3D(Basis(Vector3.UP, rotation.y + 0.4) * Basis(Vector3.RIGHT, PI * 0.5), at)
	var tw := _sword.create_tween()
	tw.tween_property(_sword, "global_position:y", global_position.y + 0.04, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	noise.emit("drop")


func _physics_process(delta: float) -> void:
	decreed = maxf(0.0, decreed - delta)
	if marching:
		if state == "still":
			_shine(delta)
			body.play("Walk", 0.3, 0.92)
			return
		marching = false
	if not state in ["yield", "free", "gone"]:
		super(delta)
		return
	if body == null or player == null:
		return
	_shine(delta)
	if body.anim:
		body.anim.speed_scale = 1.0
	_yield_t += delta
	if state == "yield":
		ally = _yield_t < 1.4
		body.play("Yield", 0.25)
		if _yield_t > stays:
			_go()
	elif state == "free":
		body.play("Yield" if _yield_t < 1.5 else "Idle", 0.5)
		if _yield_t > 3.2 and stays < 1000.0:
			_go()
	else:
		_walk_off(delta)
		return
	velocity = Vector3(0, 0.0 if is_on_floor() else velocity.y - 18.0 * delta, 0)
	move_and_slide()


## Up, and away.
func _go() -> void:
	state = "gone"
	ally = true
	_gone = 0.0
	remove_from_group("foes")
	collision_layer = 0
	if way_home == Vector3.INF:
		way_home = global_position + ((global_position - player.global_position) * Vector3(1, 0, 1)).normalized() * 60.0
	left.emit(self)


func _walk_off(delta: float) -> void:
	_gone += delta
	var to := (way_home - global_position) * Vector3(1, 0, 1)
	var dir := to.normalized()
	_turn(dir, delta, 5.0)
	velocity.x = dir.x * 2.9
	velocity.z = dir.z * 2.9
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	body.play("Jog_Fwd", 0.3, 0.8)
	var cam := get_viewport().get_camera_3d()
	var unseen := cam == null or not cam.is_position_in_frustum(global_position + Vector3.UP) or cam.global_position.distance_to(global_position) > 45.0
	if to.length() < 1.5 or _gone > 6.0 and unseen or _gone > 25.0:
		if is_instance_valid(_sword):
			_sword.queue_free()
		queue_free()


func _exit_tree() -> void:
	super()
	if is_instance_valid(_sword):
		_sword.queue_free()
