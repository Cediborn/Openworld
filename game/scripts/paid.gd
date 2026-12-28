class_name Paid
extends Oathless
## One of Jagat Soneri's men (act 3): somebody from the bazaar who has been paid for, one half of him gold. He walks and
## strikes, slowly, and doesn't want to. A blade does next to nothing to him until Golden Touch has made the gold brittle;
## then it cracks off him, and he has himself back, and goes home. Nobody dies of this fight.
## Numbers: data/oathless.json, kind "paid".

signal freed(p: Paid)

const BLADES := ["falchion", "cutlass", "mace", "falchion"]
const THANKS := ["I can feel my hand. I can *feel my hand*!", "What day is it? ...What *month* is it?", "I had a shop. Is it still there?", "Thank you. Thank you. Don't tell him where I live.", "It was like being asleep in a coin."]

var _gone := 0.0
var _spoke := false
static var _whose_turn := 0          # (ms) until then somebody else is saying something
var _say: Label3D


func _dress(seed_value: int) -> void:
	blighted = false
	set_meta("made_of", "gold")
	body.outfit = {"model": "male", "from": "desert", "seed": seed_value * 7 + 3, "jacket": Color(0.46, 0.07, 0.05), "pants": Color(0.62, 0.55, 0.42), "sash": Color(0.10, 0.09, 0.09),
		"turban_color": Color(0.52, 0.07, 0.07), "accessories": ["sword", "turban"]}
	body.sword_model = BLADES[seed_value % BLADES.size()]
	add_to_group("paid")


func _ready() -> void:
	super()
	Gilded.half(body)


func _shield_on_back(_on: bool) -> void:
	pass


func _rouse_all() -> void:
	pass


func alive() -> bool:
	return not state in ["dead", "free"]


func is_hostile_to_player() -> bool:
	return alive()


func brittle() -> bool:
	return player != null and player.oath.is_brittle(self)


func take_hit(amount: float, from_pos: Vector3) -> void:
	if not alive():
		return
	if not brittle():
		amount *= float(cfg.get("hard", 0.05))
		noise.emit("ring")
		health = maxf(1.0, health - amount)
		return
	noise.emit("crack")
	health -= amount
	if strike == "" and state in ["fight", "rest"]:
		body.play_once("Hit_Chest", 0.05, 1.2)
	velocity += (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 1.2
	if health <= 0.0:
		_free(from_pos)


func stagger() -> void:
	if alive() and brittle():
		super()


## The gold on him has gone brittle: light comes out of the cracks (OathPowers.gild).
func turned_brittle() -> void:
	for mi in Gilded._parts(body):
		if mi.material_overlay:
			mi.material_overlay = Gilded.material(mi.material_override if mi.material_override else mi.get_active_material(0), {"own": true, "side": 1.0, "heat": 0.9})


## It comes off him, and he is somebody from the bazaar with a sword in his hand that he doesn't want.
func _free(from_pos: Vector3) -> void:
	health = 0.0
	state = "free"
	strike = ""
	_gone = 0.0
	collision_layer = 0
	_pressing.erase(get_instance_id())
	remove_from_group("foes")
	Gilded.undo(body)
	if player and player.fx:
		for h: float in [0.4, 0.9, 1.5]:
			player.fx.hit(global_position + Vector3.UP * h, (global_position - from_pos).normalized(), "gold", 0.6)
	noise.emit("fall")
	body.cancel_action()
	body.upper_pose = ""
	body.set_sword_drawn(false)
	if body.sword_hip:
		body.sword_hip.visible = false
	body.play_once("Reeling", 0.15, 1.0)
	freed.emit(self)
	died.emit(self)


var _said_t := 0.0

func _say_thanks() -> void:
	_say = Label3D.new()
	_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say.font_size = 40
	_say.fixed_size = true
	_say.pixel_size = 0.0009
	_say.outline_size = 10
	_say.outline_modulate = Color(0, 0, 0, 0.8)
	_say.position.y = 2.2
	_say.text = THANKS[rng.randi() % THANKS.size()]
	add_child(_say)
	body.speak(_say.text)


func _physics_process(delta: float) -> void:
	if state != "free":
		super(delta)
		return
	if body == null:
		return
	if body.anim:
		body.anim.speed_scale = 1.0
	_gone += delta
	if _gone > 1.3 and not _spoke and _gone < 6.0 and Time.get_ticks_msec() > _whose_turn:
		_spoke = true
		_whose_turn = Time.get_ticks_msec() + 2400
		_say_thanks()
	var want := Vector3.ZERO
	if _gone > 3.6:
		var way := (global_position - player.global_position) * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
		_turn(way, delta, 5.0)
		body.play("Jog_Fwd", 0.25, 1.1)
		want = Vector3(sin(rotation.y), 0, cos(rotation.y)) * 4.0
	elif not body.busy():
		body.play("Idle", 0.3)
	if _say:
		_said_t += delta
		_say.visible = _said_t < 2.3
	velocity.x = move_toward(velocity.x, want.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 14.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	if _gone > 14.0 or _gone > 6.0 and global_position.distance_to(player.global_position) > 45.0:
		queue_free()


func _shine(_delta: float) -> void:
	pass


## From however far off, at the pace of somebody who carries half his weight in gold.
func _fight(delta: float, d: float, dir: Vector3) -> Vector3:
	if d < 9.0 or player.dead:
		return super(delta, d, dir)
	_turn(dir, delta)
	body.play("Jog_Fwd", 0.25, 0.8)
	return dir * 3.0


## They have been sent; they don't turn back.
func _go_home(_delta: float) -> Vector3:
	if not player.dead:
		state = "fight"
	body.play("Sword_Idle", 0.3)
	return Vector3.ZERO
