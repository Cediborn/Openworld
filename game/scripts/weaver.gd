class_name Weaver
extends Node3D
## The Weaver: a spider as big as a hut, who taught Kwaeso to weave and owns every story there is but one. It sets its own
## feet down: each stays where it stands until the body has moved too far from it, then it steps, four at a time. Whoever
## drives it only says where to go (walk) or puts it somewhere (stand). Model: tools/creatures/weaver/weaver.py.

const FILE := "res://assets/creatures/Weaver.glb"
const TALL := 4.3
## Which legs step together.
const PAIRS := [["1_L", "3_L", "2_R", "4_R"], ["2_L", "4_L", "1_R", "3_R"]]
const GOLD := Color(1.0, 0.72, 0.26)

## Ground height at (x, z), so it works without the world.
var height_at: Callable = func(_x: float, _z: float) -> float: return 0.0
## How fast it is going (metres a second), for sounds and steps.
var speed := 0.0
## It looks at this, if it isn't walking.
var look: Node3D
## Its feet leave the ground: it hangs from a thread.
var hanging := false
## One foot came down (where): for the sound.
signal stepped(at: Vector3)

var skel: Skeleton3D
var mesh: MeshInstance3D
var _legs := {}
var _turn := 0
var _t := 0.0
var _last := Vector3.INF
var _last_yaw := 0.0
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _low := 0.0
## 0..1: it crouches (listening), or rears up (delighted).
var crouch := 0.0
var rear := 0.0


## golden: the other one, made of nothing but thread.
func _init(golden := false) -> void:
	name = "Weaver"
	var scene := (load(FILE) as PackedScene).instantiate() as Node3D
	add_child(scene)
	skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.lod_bias = 1.5
	mesh.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 7, 8))
	var was := mesh.get_active_material(0) as BaseMaterial3D
	var m := StandardMaterial3D.new()
	if golden:
		m.albedo_color = Color(1.0, 0.62, 0.16, 0.42)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.normal_enabled = true
		m.normal_texture = was.normal_texture
		m.normal_scale = 1.6
		m.emission_enabled = true
		m.emission = Color(0.9, 0.52, 0.12)
		m.emission_energy_multiplier = 0.22
		m.rim_enabled = true
		m.rim = 1.0
		m.roughness = 0.35
	else:
		m.albedo_texture = was.albedo_texture
		m.normal_enabled = true
		m.normal_texture = was.normal_texture
		m.roughness = 0.58
		m.metallic_specular = 0.45
	mesh.material_override = m
	for i in range(1, 5):
		for s in ["L", "R"]:
			var up := skel.find_bone("Leg%d_%s_Upper" % [i, s])
			var low := skel.find_bone("Leg%d_%s_Lower" % [i, s])
			var hip := skel.get_bone_global_rest(up).origin
			var knee := skel.get_bone_global_rest(low).origin
			var foot := _foot_of(i, s)
			_legs["%d_%s" % [i, s]] = {"up": up, "low": low, "hip": hip, "knee0": knee, "foot0": foot, "a": hip.distance_to(knee), "b": knee.distance_to(foot),
				"n0": (knee - hip).cross(foot - hip).normalized(), "at": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 1.0}


## Where a foot stands under it when it is at rest (weaver.py, LEGS).
static func _foot_of(i: int, s: String) -> Vector3:
	var p: Vector3 = [Vector3(75, 0, -106), Vector3(122, 0, -48), Vector3(121, 0, 44), Vector3(85, 0, 133)][i - 1] * 0.0157
	return Vector3(-p.x if s == "L" else p.x, p.y, p.z)


## Puts it somewhere, all feet down at once.
func stand(at: Vector3, yaw: float) -> void:
	position = at
	rotation.y = yaw
	speed = 0.0
	_last = at
	_last_yaw = yaw
	for k: String in _legs:
		_legs[k].at = _home(k, Vector3.ZERO)
		_legs[k].t = 1.0


## One step of the way. True once it is there.
func walk(to: Vector3, fast: float, delta: float, near := 0.6) -> bool:
	var d := (to - global_position) * Vector3(1, 0, 1)
	if d.length() < near:
		speed = move_toward(speed, 0.0, delta * 14.0)
		return true
	var want := atan2(-d.x, -d.z)
	rotation.y += clampf(wrapf(want - rotation.y, -PI, PI), -3.2 * delta, 3.2 * delta)
	var ahead := cos(wrapf(want - rotation.y, -PI, PI))
	speed = move_toward(speed, fast * clampf(ahead, 0.15, 1.0), delta * 16.0)
	var go := d.normalized() * minf(speed * delta, d.length())
	global_position += go
	global_position.y = lerpf(global_position.y, height_at.call(global_position.x, global_position.z), minf(1.0, delta * 6.0))
	return false


## Where that foot would like to be, in the world, seeing where the body is going.
func _home(k: String, ahead: Vector3) -> Vector3:
	var p := global_transform * ((_legs[k].foot0 as Vector3) * Vector3(1, 0, 1)) + ahead
	p.y = height_at.call(p.x, p.z)
	return p


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var at := global_position
	if _last == Vector3.INF:
		stand(position, rotation.y)
	var v := (at - _last) / maxf(delta, 0.001) * Vector3(1, 0, 1)
	var spin := wrapf(rotation.y - _last_yaw, -PI, PI) / maxf(delta, 0.001)
	_last = at
	_last_yaw = rotation.y
	if speed < 0.2 and look != null and is_instance_valid(look):
		var d := look.global_position - at
		if Vector2(d.x, d.z).length() > 1.0:
			var off := wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI)
			if absf(off) > 0.12:
				rotation.y += clampf(off, -1.5, 1.5) * minf(1.0, delta * 2.2)
	_steps(v, spin, delta)
	_pose(v, delta)


func _steps(v: Vector3, spin: float, delta: float) -> void:
	var going := v.length()
	var time := clampf(0.30 - going * 0.016, 0.10, 0.28)          # (how long one step takes)
	var moving := false
	for k: String in _legs:
		var l: Dictionary = _legs[k]
		if l.t < 1.0:
			l.t = minf(l.t + delta / time, 1.0)
			if l.t >= 1.0:
				l.at = l.to
				stepped.emit(l.to)
			else:
				moving = true
	if hanging or moving:
		return
	var worst := 0.0
	for k: String in PAIRS[_turn]:
		worst = maxf(worst, (_legs[k].at as Vector3).distance_to(_home(k, Vector3.ZERO)))
	var other := 0.0
	for k: String in PAIRS[1 - _turn]:
		other = maxf(other, (_legs[k].at as Vector3).distance_to(_home(k, Vector3.ZERO)))
	if maxf(worst, other) < (0.55 if going > 0.5 or absf(spin) > 0.3 else 0.22):
		return
	if other > worst + 0.25:
		_turn = 1 - _turn
	for k: String in PAIRS[_turn]:
		var l: Dictionary = _legs[k]
		l.from = l.at
		l.to = _home(k, v * time * 1.35)
		l.t = 0.0
	_turn = 1 - _turn


func _pose(v: Vector3, delta: float) -> void:
	# The body hangs between its feet; the long part behind swings after it.
	var mid := 0.0
	for k: String in _legs:
		mid += (_legs[k].at as Vector3).y
	mid = mid / _legs.size() - global_position.y if not hanging else 0.0
	_low = lerpf(_low, clampf(mid, -0.6, 0.6), minf(1.0, delta * 7.0))
	var breath := sin(_t * 1.6) * 0.03
	var root := skel.find_bone("Root")
	var rest := skel.get_bone_rest(root)
	var lift := _low + breath - crouch * 0.75 + rear * 0.35 + minf(v.length() * 0.012, 0.12) * sin(_t * 19.0)
	var tilt := Basis(Vector3.RIGHT, rear * 0.38 - crouch * 0.10)
	skel.set_bone_pose_position(root, rest.origin + Vector3(0, lift, 0))
	skel.set_bone_pose_rotation(root, tilt.get_rotation_quaternion())
	var local := global_transform.basis.inverse() * v
	_sway_v += (Vector2(local.x, local.z) * -0.055 - _sway) * 60.0 * delta - _sway_v * 7.0 * delta
	_sway += _sway_v * delta
	skel.set_bone_pose_rotation(skel.find_bone("Abdomen"), Quaternion.from_euler(Vector3(clampf(_sway.y, -0.3, 0.3) + sin(_t * 1.1) * 0.025 + crouch * 0.12, clampf(-_sway.x, -0.3, 0.3), 0)))
	for s: String in ["L", "R"]:
		var sg := -1.0 if s == "L" else 1.0
		skel.set_bone_pose_rotation(skel.find_bone("Palp_" + s), Quaternion.from_euler(Vector3(0.16 * sin(_t * 2.3 + sg) + 0.3 * rear, 0.10 * sin(_t * 1.7 + sg * 2.0), 0)))
		skel.set_bone_pose_rotation(skel.find_bone("Jaw_" + s), Quaternion.from_euler(Vector3(0, 0, sg * (0.05 + 0.05 * sin(_t * 0.9)))))
	var inv := skel.global_transform.affine_inverse()
	var body := skel.get_bone_global_pose(root) * skel.get_bone_global_rest(root).affine_inverse()
	for k: String in _legs:
		var l: Dictionary = _legs[k]
		var p: Vector3 = l.at
		if hanging:
			p = global_transform * ((l.foot0 as Vector3) * Vector3(0.62, 1, 0.62) + Vector3(0, 0.5 + 0.18 * sin(_t * 2.0 + float(l.up)), 0))
			l.at = p
		elif l.t < 1.0:
			var e: float = l.t * l.t * (3.0 - 2.0 * l.t)
			p = (l.from as Vector3).lerp(l.to, e) + Vector3.UP * sin(PI * e) * 0.55
		if rear > 0.05 and k.begins_with("1"):
			p = p.lerp(global_transform * Vector3((l.foot0 as Vector3).x * 0.8, 3.3 + 0.25 * sin(_t * 5.0 + float(l.up)), (l.foot0 as Vector3).z * 1.1), rear)
		_bend(l, body * (l.hip as Vector3), inv * p)


## Two bones to a leg: the knee goes up and out, in the plane of hip and foot.
func _bend(l: Dictionary, hip: Vector3, foot: Vector3) -> void:
	var to := foot - hip
	var a: float = l.a
	var b: float = l.b
	var d := clampf(to.length(), absf(a - b) + 0.05, a + b - 0.02)
	var dir := to.normalized()
	var out := Vector3(to.x, 0, to.z).normalized()
	var up := (Vector3.UP + out * 0.25)
	up = (up - dir * up.dot(dir)).normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(a * a - x * x, 0.0))
	var knee := hip + dir * x + up * h
	var n := (knee - hip).cross(foot - hip).normalized()
	skel.set_bone_global_pose(l.up, Transform3D(_turned((l.knee0 as Vector3) - l.hip, l.n0, knee - hip, n), hip))
	skel.set_bone_global_pose(l.low, Transform3D(_turned((l.foot0 as Vector3) - l.knee0, l.n0, foot - knee, n), knee))


static func _turned(d0: Vector3, n0: Vector3, d1: Vector3, n1: Vector3) -> Basis:
	var a0 := d0.normalized()
	var a1 := d1.normalized()
	return Basis(a1, n1, a1.cross(n1)) * Basis(a0, n0, a0.cross(n0)).inverse()
