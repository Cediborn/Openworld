class_name Uninvited
extends Oathless
## One of the dead nobody called (act 4): grey burial cloth, a wooden mask where the face would be, and nothing behind it
## but a little violet light. It doesn't walk, it comes. It has no guard. It wants the fire, and whoever sits at it; by day
## it isn't there. Numbers: data/oathless.json, kind "uninvited".

const LIGHT := Color(0.42, 0.20, 1.0)

var _drift := 0.0
## Goes back into the ground when it is told to (dawn, the end of a fight).
var going := false


static func make(under: Node, hero: Player, at: Vector3, yaw: float, seed_value: int, awake := true) -> Uninvited:
	var u := Uninvited.new()
	u.setup("uninvited", hero, at, yaw, seed_value)
	under.add_child(u)
	if awake:
		u.rise()
	return u


func _dress(seed_value: int) -> void:
	blighted = true
	set_meta("made_of", "smoke")
	var o: Dictionary = Cast.UNINVITED.duplicate(true)
	o["seed"] = seed_value
	body.outfit = o
	_lamp = OmniLight3D.new()
	_lamp.light_color = LIGHT
	_lamp.omni_range = 2.4
	_lamp.light_energy = 0.0
	_lamp.position = Vector3(0, 1.55, 0.32)
	_lamp.shadow_enabled = false
	_lamp.visible = false
	body.add_child(_lamp)
	add_to_group("uninvited")


func _ready() -> void:
	super()
	body.set_sword_drawn(false)
	_drift = rng.randf() * TAU


func _shield_on_back(_on: bool) -> void:
	pass


func _rouse_all() -> void:
	for o in get_tree().get_nodes_in_group("uninvited"):
		if o != self and o.state == "still" and o.global_position.distance_to(global_position) < 14.0:
			o._wake()


## Up out of the ground, and after you.
func rise() -> void:
	state = "waking"
	_t = 0.0
	body.position.y = -1.9
	var tw := create_tween()
	tw.tween_property(body, "position:y", 0.0, 1.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	noise.emit("lost_wake")


## Down again: there is nothing here for it.
func sink() -> void:
	if going or not alive():
		return
	going = true
	state = "released"
	remove_from_group("foes")
	collision_layer = 0
	var tw := create_tween()
	tw.tween_property(body, "position:y", -2.1, 1.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	super(delta)
	if body and state in ["fight", "rest", "home"] and not going:
		_drift += delta
		body.position.y = 0.05 + 0.05 * sin(_drift * 2.1)
		body.rotation.z = 0.045 * sin(_drift * 1.3)


func _begin(id: String) -> void:
	super(id)
	noise.emit("lost_wail" if id == "wail" else "lost_reach")


## The mask breaks, and then it is only cloth.
func _fall(from_pos: Vector3) -> void:
	super(from_pos)
	noise.emit("lost_fall")
	if player and player.fx:
		for h: float in [0.5, 1.1, 1.6]:
			player.fx.hit(global_position + Vector3.UP * h, (global_position - from_pos).normalized() + Vector3.UP * 0.4, "smoke", 0.35)


func _settle(delta: float) -> void:
	super(delta)
	if _t > 2.2:
		body.position.y -= delta * 0.7
	if _t > 5.0:
		queue_free()
