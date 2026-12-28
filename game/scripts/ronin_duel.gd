class_name RoninDuel
extends Oathless
## Kaizen, before he knows who you are: the duel in Hanakawa's street (ActTwo). He guards with the blade, gives ground and
## sends an edge of wind after you, and he can be on the other side of you between two breaths. Nobody dies of it: when he
## is down to `low`, something else happens. Numbers: data/oathless.json, kind "kaizen".

signal spent

var low := 0.0


func _dress(_seed: int) -> void:
	blighted = false
	var o: Dictionary = Cast.KAIZEN.duplicate(true)
	o["accessories"] = ["sword"]
	body.outfit = o
	body.sword_model = "katana"
	add_to_group("bosses")


func _shield_on_back(_on: bool) -> void:
	pass


func _rouse_all() -> void:
	pass


func take_hit(amount: float, from_pos: Vector3) -> void:
	if not alive() or state == "spent":
		return
	super(minf(amount, maxf(0.0, health - 1.0)) if low > 0.0 else amount, from_pos)
	health = maxf(low, health)
	if health <= low + 0.01:
		strike = ""
		guard_t = 0.0
		state = "spent"
		_t = 0.0
		body.cancel_action()
		body.upper_pose = ""
		spent.emit()


func _fall(_from: Vector3) -> void:
	pass


func _physics_process(delta: float) -> void:
	if state == "spent":
		velocity = velocity.move_toward(Vector3.ZERO, 14.0 * delta)
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		if not body.busy():
			body.play("Reeling" if _t < 1.6 else "Sword_Idle", 0.35)
		_t += delta
		return
	super(delta)


func _begin(id: String) -> void:
	super(id)
	if id == "flash":
		add_collision_exception_with(player)


func _shine(_delta: float) -> void:
	pass


## He doesn't run after you. He waits in the middle of the street.
func _go_home(_delta: float) -> Vector3:
	if not player.dead and player.global_position.distance_to(global_position) < 24.0:
		state = "fight"
	body.play("Sword_Idle", 0.3)
	return Vector3.ZERO
