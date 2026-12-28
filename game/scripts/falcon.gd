class_name Falcon
extends Node3D
## Maelis's peregrine (assets/creatures/birds/falcon.glb, tools/blender/act1_props.py). It sits
## on a block, a post or somebody's fist, looks about it as falcons do, in jerks, and flies from
## one place to the next with its bells ringing. It is never in a fight and never in the way.

signal landed

const MODEL := "res://assets/creatures/birds/falcon.glb"
const SKIN := "res://assets/creatures/birds/falcon"
const SIZE := 0.86

## (name, where, loudness): what it lets you hear (GameAudio.play_at).
var play_at := Callable()
var flying := false
var _sitting: Node3D
var _air: Node3D
var _wings: Array[Node3D] = []
var _fist: ExplorerBody
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _via := Vector3.ZERO
var _yaw_to := 0.0
var _t := 0.0
var _len := 1.0
var _beat := 0.0
var _look := 0.0
var _look_to := 0.0
var _look_t := 1.0
var _base_yaw := 0.0
var _bell_t := 4.0
var _puff := 0.0
var _then := Callable()
var _was := Vector3.ZERO
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process
	rng.randomize()
	var m: Node3D = (load(MODEL) as PackedScene).instantiate()
	m.scale = Vector3.ONE * SIZE
	add_child(m)
	var skin := WeaponModels.own(SKIN, 0.82)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = skin
	_sitting = m.find_child("Perched", true, false)
	_air = Node3D.new()
	m.add_child(_air)
	var body: Node3D = m.find_child("FlyBody", true, false)
	body.reparent(_air, false)
	for s in [1.0, -1.0]:
		var joint := Node3D.new()
		_air.add_child(joint)
		joint.position = Vector3(0.034 * s, 0.012, 0.055)
		var w: Node3D = m.find_child("WingL", true, false)
		if s < 0.0:
			w = w.duplicate()
			w.scale = Vector3(-1, 1, 1)
			joint.add_child(w)
		else:
			_wings.append(joint)
			continue
		_wings.append(joint)
	(m.find_child("WingL", true, false) as Node3D).reparent(_wings[0], false)
	_show(false)


func _show(air: bool) -> void:
	flying = air
	_air.visible = air
	_sitting.visible = not air


## Sits here from now on, looking this way.
func sit(at: Vector3, yaw: float) -> void:
	_fist = null
	_then = Callable()
	_show(false)
	global_position = at
	_base_yaw = yaw
	rotation = Vector3(0, yaw, 0)


## On somebody's left fist, and it stays there while they walk.
func sit_on(who: ExplorerBody) -> void:
	_fist = who
	_then = Callable()
	_show(false)
	_ride()


func on_fist() -> bool:
	return _fist != null and is_instance_valid(_fist)


## Where the top of somebody's left fist is.
static func fist_of(who: ExplorerBody) -> Transform3D:
	var i := who.skeleton.find_bone("LeftHand") if who.skeleton else -1
	if i < 0:
		return Transform3D(Basis(), who.global_position + Vector3.UP * 1.2)
	var hand := who.skeleton.global_transform * who.skeleton.get_bone_global_pose(i)
	var fingers := hand.basis.y.normalized()
	return Transform3D(Basis(Vector3.UP, atan2(fingers.x, fingers.z)), hand.origin + fingers * 0.075 + Vector3.UP * 0.055)


## Up, over and down to somewhere else. then: once it has landed.
func fly_to(at: Vector3, yaw: float, then := Callable(), high := 5.0, speed := 11.0) -> void:
	if on_fist():
		global_position = fist_of(_fist).origin
	_fist = null
	_from = global_position
	_to = at
	_yaw_to = yaw
	_via = (_from + _to) * 0.5 + Vector3.UP * high + Vector3(_to.z - _from.z, 0, _from.x - _to.x) * 0.12
	_len = maxf(1.2, (_from.distance_to(_via) + _via.distance_to(_to)) / speed)
	_t = 0.0
	_was = _from
	_then = then
	_show(true)
	_ring(-2.0)
	if play_at.is_valid():
		play_at.call("birds_takeoff", _from, -10.0)


## Away over the trees, and gone.
func leave(way: Vector3) -> void:
	fly_to(global_position + way.normalized() * 90.0 + Vector3.UP * 34.0, 0.0, queue_free, 6.0, 13.0)


func _ring(db: float) -> void:
	if play_at.is_valid():
		play_at.call("falcon_bell", global_position, db)
	_bell_t = rng.randf_range(5.0, 12.0)


func call_out(db := 2.0) -> void:
	if play_at.is_valid():
		play_at.call("falcon_call", global_position, db)


func _process(delta: float) -> void:
	if flying:
		_fly(delta)
		return
	if on_fist():
		_ride()
	# A look round, in jerks; now and then it shakes itself out, bells and all.
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = rng.randf_range(0.5, 2.8)
		_look_to = rng.randf_range(-0.75, 0.75)
	_look = move_toward(_look, _look_to, delta * 9.0)
	_bell_t -= delta
	if _bell_t <= 0.0:
		_puff = 1.0
		_ring(-10.0)
	_puff = maxf(0.0, _puff - delta * 1.4)
	var shake := sin(_puff * 55.0) * 0.16 * _puff
	rotation = Vector3(0.05 * absf(_look), _base_yaw + _look * 0.6 + shake, shake * 0.4)
	_sitting.scale = Vector3(1.0 + 0.16 * sin(_puff * PI), 1.0 - 0.04 * sin(_puff * PI), 1.0 + 0.12 * sin(_puff * PI))


func _ride() -> void:
	if not is_instance_valid(_fist) or _fist.skeleton == null:
		return
	var f := fist_of(_fist)
	global_position = f.origin
	_base_yaw = f.basis.get_euler().y


func _fly(delta: float) -> void:
	_t += delta
	var k := clampf(_t / _len, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k) * 0.45 + k * 0.55
	var p := _from.lerp(_via, e).lerp(_via.lerp(_to, e), e)
	# The last metre: it comes in low, and swings up to the perch.
	p.y -= 0.55 * smoothstep(0.80, 0.93, k) * (1.0 - smoothstep(0.93, 1.0, k))
	var v := (p - _was) / maxf(delta, 0.0001)
	_was = p
	global_position = p
	if v.length() > 0.3:
		var flat := Vector2(v.x, v.z).length()
		var yaw := atan2(v.x, v.z)
		var bank := clampf(angle_difference(rotation.y, yaw) * 1.6, -0.9, 0.9)
		var land := smoothstep(0.86, 1.0, k)
		rotation = Vector3(-atan2(v.y, maxf(flat, 0.5)) * 0.8 - 0.75 * land, lerp_angle(rotation.y, yaw, 1.0 - exp(-7.0 * delta)), -bank)
	# Strong beats going up and coming in, a glide between.
	var work := maxf(1.0 - smoothstep(0.12, 0.40, k), smoothstep(0.82, 0.92, k))
	work = maxf(work, 0.9 if fmod(_t, 2.7) < 0.9 else 0.0)
	_beat += delta * lerpf(3.0, 8.5, work)
	var a := sin(_beat * TAU) * lerpf(0.05, 0.75, work) + 0.10
	_wings[0].rotation = Vector3(0, 0, a)
	_wings[1].rotation = Vector3(0, 0, -a)
	if k >= 1.0:
		var then := _then
		sit(_to, _yaw_to)
		_ring(-4.0)
		landed.emit()
		if then.is_valid():
			then.call()
