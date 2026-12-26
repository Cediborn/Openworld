class_name FaceLife
extends Node
## A living face: eyes that blink, look about and look at you, a head that turns to whoever has their attention, a
## mouth that moves while its owner speaks, and a mood. It drives the blend shapes of the head's meshes (made by tools/creatures/refmodel/heads/life.py: blink,
## open, wide, round, smile, brow, frown) and the eyes' own shader. Child of the ExplorerBody it belongs to.
##
## Nobody can see any of it from afar: past NEAR it stands still and costs nothing.

const NEAR := 15.0
## The mouth's shapes while somebody speaks: [open, wide, round], and how often each comes.
const SAID := [[[0.42, 0.10, 0.0], 3], [[0.62, 0.0, 0.0], 2], [[0.22, 0.75, 0.0], 3], [[0.30, 0.0, 0.85], 2], [[0.14, 0.25, 0.25], 3], [[0.02, 0.0, 0.10], 3]]
## How far the eyes turn in the head (degrees to a side, up and down).
const REACH := Vector2(24.0, 13.0)
## How far the head turns on the body, the same way.
const HEAD_REACH := Vector2(42.0, 16.0)
## What the eyes do alone: the head only follows them past this.
const EYES_ALONE := Vector2(7.0, 5.0)
## Past this to a side somebody is behind them, and they let it be (degrees).
const BEHIND := 88.0
## From how near you catch their eye (metres).
const HEED := 4.6
## Seconds the head takes to come round, and its greatest speed (degrees a second).
const HEAD_TIME := 0.20
const HEAD_SPEED := 170.0
## Degrees of the eyeball in one whole sheet of its picture. (Measured with tools/dev/eye_sheet.py: 372. The balls are a
## third bigger than real ones behind lids of the right size, so an eye that turned the whole way would look past you.)
const SHEET_TURN := 430.0
## How far down the eyes are when they look straight ahead: the lower lid touches the iris (degrees).
const REST := -6.0

## You: the one the others look at. (The player says so himself; without one it is whoever looks through the camera.)
static var you: Node3D

var body: ExplorerBody
## A lasting look: how much of each shape, 0 to 1.
var mood := {}
## Eyes shut: asleep, or dead.
var shut := false
## How far this person's lids hang when nothing is the matter (outfit "lids", 0 to 1).
var lids := 0.0
var _parts: Array = []           # [MeshInstance3D, {shape: index}]
var _eyes: ShaderMaterial
var _v := {"blink": 0.0, "open": 0.0, "wide": 0.0, "round": 0.0, "smile": 0.0, "brow": 0.0, "frown": 0.0}
var _set := {}                   # what was last handed to the meshes
var _blink_in := 2.0
var _blink_t := -1.0
var _again := false
var _talk := 0.0                 # seconds of speech left
var _syl := 0.0
var _mouth := [0.0, 0.0, 0.0]
var _raise := 0.0
var _look := Vector2.ZERO        # where the eyes are, degrees
var _look_to := Vector2.ZERO
var _look_in := 0.0
var _off := Vector2.ZERO         # an eye is never quite still
var _astray := false             # the eyes have wandered off for a moment
var _heed := false               # you have their attention
var _heed_in := 0.0
var _turn_v := Vector2.ZERO      # how fast the head is turning
var _wince := 0.0
var _far := 0.0
var _awake := true
var rng := RandomNumberGenerator.new()


## meshes: the head's MeshInstance3Ds that have blend shapes; eyes: the material of this person's own eyes.
func setup(b: ExplorerBody, meshes: Array, eyes: ShaderMaterial, seed_value: int) -> void:
	body = b
	_eyes = eyes
	rng.seed = seed_value
	_blink_in = rng.randf_range(0.5, 4.0)
	lids = float(b.outfit.get("lids", 0.0))
	_v.blink = lids
	for mi: MeshInstance3D in meshes:
		var at := {}
		for i in mi.get_blend_shape_count():
			at[String((mi.mesh as ArrayMesh).get_blend_shape_name(i))] = i
		if not at.is_empty():
			_parts.append([mi, at])


## The mouth moves for as long as it takes to say this.
func speak(text: String) -> void:
	_talk = clampf(text.length() * 0.058, 0.6, 9.0)


func hush() -> void:
	_talk = 0.0


## Something hurt.
func wince(secs := 0.5) -> void:
	_wince = maxf(_wince, secs)


## What the body has just begun to do (a clip's name) shows in the face too.
func doing(clip: String) -> void:
	shut = clip in ["Death01", "Lie_Rest"]
	if clip in ["Hit_Chest", "Hit_Head", "Knockdown", "Death01"]:
		wince(0.6)
		hush()


## Holds one shape where it is told (pictures): no life of its own any more.
func pose(shape: String, amount: float) -> void:
	_awake = false
	_v[shape] = amount
	_hand_over()


func _process(delta: float) -> void:
	if not _awake or body == null or body.skeleton == null:
		return
	_far -= delta
	if _far <= 0.0:
		_far = 0.4
		var cam := get_viewport().get_camera_3d()
		if cam == null or not body.is_visible_in_tree() or cam.global_position.distance_to(body.global_position) > NEAR:
			_far = 0.8 + rng.randf() * 0.3
			if _v.open > 0.0 or _v.blink != lids:
				for k in _v:
					_v[k] = 0.0
				_v.blink = 1.0 if shut else lids
				_hand_over()
			set_process_mode_far(true)
			body.head_turn = Vector2.ZERO
			_turn_v = Vector2.ZERO
			_heed = false
			return
		set_process_mode_far(false)
	elif _asleep:
		return
	_lids(delta)
	_speech(delta)
	_gaze(delta)
	_wince = maxf(0.0, _wince - delta)
	var w := clampf(_wince * 4.0, 0.0, 1.0)
	var ease_ := 1.0 - exp(-7.0 * delta)
	_v.smile = lerpf(_v.smile, float(mood.get("smile", 0.0)) * (1.0 - w), ease_)
	_v.brow = lerpf(_v.brow, maxf(float(mood.get("brow", 0.0)), _raise) * (1.0 - w), ease_)
	_v.frown = lerpf(_v.frown, maxf(float(mood.get("frown", 0.0)), w), ease_)
	_hand_over()


var _asleep := false

func set_process_mode_far(far: bool) -> void:
	_asleep = far


func _lids(delta: float) -> void:
	if shut:
		_v.blink = move_toward(_v.blink, 1.0, delta * 2.5)
		return
	var low := lids + clampf(-_look.y / 60.0, 0.0, 0.22) * (1.0 - lids)      # the lid follows the eye down
	if _blink_t < 0.0:
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink_t = 0.0
			_again = not _again and rng.randf() < 0.14
			_blink_in = 0.16 if _again else rng.randf_range(1.8, 6.2)
	var b := 0.0
	if _blink_t >= 0.0:
		_blink_t += delta
		b = smoothstep(0.0, 0.07, _blink_t) * (1.0 - smoothstep(0.10, 0.25, _blink_t))
		if _blink_t > 0.25:
			_blink_t = -1.0
	_v.blink = clampf(maxf(maxf(b, low), 0.85 * clampf(_wince * 3.0, 0.0, 1.0)), 0.0, 1.0)


func _speech(delta: float) -> void:
	if _talk > 0.0:
		_talk -= delta
		_syl -= delta
		if _syl <= 0.0:
			_syl = rng.randf_range(0.075, 0.17)
			if rng.randf() < 0.07:
				_mouth = [0.02, 0.05, 0.0]      # a breath
				_syl = rng.randf_range(0.16, 0.34)
			else:
				var r := rng.randi() % 16
				for e in SAID:
					r -= int(e[1])
					if r < 0:
						var k := rng.randf_range(0.65, 1.1)
						_mouth = [e[0][0] * k, e[0][1] * k, e[0][2] * k]
						break
			if rng.randf() < 0.10:
				_raise = rng.randf_range(0.15, 0.6)
		_raise = move_toward(_raise, 0.0, delta * 0.9)
	else:
		_mouth = [0.0, 0.0, 0.0]
		_raise = move_toward(_raise, 0.0, delta)
	var k := 1.0 - exp(-19.0 * delta)
	_v.open = lerpf(_v.open, _mouth[0], k)
	_v.wide = lerpf(_v.wide, _mouth[1], k)
	_v.round = lerpf(_v.round, _mouth[2], k)


## Where the eyes and the head go. The eyes make small quick turns; when somebody has their attention (whoever they
## watch or talk with, or you, near by) they rest on him and the head comes round after them.
func _gaze(delta: float) -> void:
	var it := _whom(delta)
	var seen := _towards(it) if it != Vector3.INF else Vector2.INF
	if seen != Vector2.INF and absf(seen.x) > BEHIND:
		seen = Vector2.INF
	_turn_head(seen, delta)
	if _eyes == null:
		return
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = rng.randf_range(0.5, 2.4)
		_off = Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.0, 1.0))
		_astray = not (body.heeding or body.watching) and rng.randf() < 0.2
		if _astray or seen == Vector2.INF:
			_look_to = Vector2(rng.randf_range(-13, 13), rng.randf_range(-9, 0) + REST * 0.5)
			if _astray:
				_look_in = rng.randf_range(0.3, 0.9)
	if seen != Vector2.INF and not _astray:
		var left := seen - body.head_turn
		# (the lids go along with an eye that looks up or down: the eye itself turns less than it seems to)
		_look_to = Vector2(left.x, left.y * 0.55 + REST) + _off
	_look = _look.lerp(_look_to.clamp(-REACH, REACH), 1.0 - exp(-26.0 * delta))
	_eyes.set_shader_parameter("gaze", Vector2(_look.x, -_look.y) / SHEET_TURN)
	var held := _held().basis.orthonormalized()
	var turned := Basis(Vector3(-1, 0, 0).rotated(Vector3.UP, deg_to_rad(body.head_turn.x)), deg_to_rad(body.head_turn.y)) * Basis(Vector3.UP, deg_to_rad(body.head_turn.x)) * held
	_eyes.set_shader_parameter("head_right", turned.x)
	_eyes.set_shader_parameter("head_up", turned.y)


## How the movement holds the head, against how it was made (in the skeleton).
func _held() -> Transform3D:
	var i := body.skeleton.find_bone("Head")
	return body.skeleton.get_bone_global_pose(i) * body.skeleton.get_bone_global_rest(i).affine_inverse()


## Who has their attention: where his eyes are, or INF.
func _whom(delta: float) -> Vector3:
	if body.watching and is_instance_valid(body.watching):
		return eyes_of(body.watching)
	var cam := get_viewport().get_camera_3d()
	var me := body.global_position
	var there := you if you and is_instance_valid(you) and you.is_inside_tree() and you.get_viewport() == get_viewport() else null
	if there == null:
		return cam.global_position       # (a picture, a mirror: whoever looks at it)
	if body.heeding:
		# In a conversation the camera is your eyes.
		return cam.global_position if cam.global_position.distance_to(me) < 3.2 else eyes_of(there)
	if there.is_ancestor_of(body):
		# Yourself: when you stand still and come round to look at your own face.
		return cam.global_position if body.current == "Idle" and absf(_towards(cam.global_position).x) < 62.0 else Vector3.INF
	# You, passing by: they look, and look away again.
	if there.global_position.distance_to(me) > HEED * (1.3 if _heed else 1.0):
		_heed = false
		_heed_in = minf(_heed_in, 0.3)
		return Vector3.INF
	_heed_in -= delta
	if _heed_in <= 0.0:
		_heed = not _heed
		_heed_in = rng.randf_range(3.5, 8.0) if _heed else rng.randf_range(1.2, 3.5)
	return eyes_of(there) if _heed else Vector3.INF


## Where somebody's eyes are.
static func eyes_of(who: Node3D) -> Vector3:
	var b: ExplorerBody = who if who is ExplorerBody else (who.get("body") as ExplorerBody)
	if b and b.skeleton and b.is_inside_tree():
		var i := b.skeleton.find_bone("Head")
		return b.skeleton.global_transform * (b.skeleton.get_bone_global_pose(i) * Vector3(0, 0.10, 0.08))
	return who.global_position + Vector3.UP * (1.62 if who is CharacterBody3D or b else 0.9)


## The head comes round to what the eyes are on, and back when there is nothing.
func _turn_head(seen: Vector2, delta: float) -> void:
	var to := Vector2.ZERO
	if seen != Vector2.INF and not shut:
		var past := Vector2(maxf(absf(seen.x) - EYES_ALONE.x, 0.0), maxf(absf(seen.y) - EYES_ALONE.y, 0.0))
		to = (past * Vector2(signf(seen.x), signf(seen.y))).clamp(-HEAD_REACH, HEAD_REACH) * _upright()
	var now := body.head_turn
	if now == to and _turn_v == Vector2.ZERO:
		return
	# (a spring that never swings past, whatever the frame takes)
	var w := 2.0 / HEAD_TIME
	var x := w * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var gap := (now - to).limit_length(HEAD_SPEED * HEAD_TIME)
	var goal := now - gap
	var t := (_turn_v + gap * w) * delta
	_turn_v = (_turn_v - t * w) * e
	now = goal + (gap + t) * e
	if now.distance_to(to) < 0.05 and _turn_v.length() < 0.5:
		now = to
		_turn_v = Vector2.ZERO
	body.head_turn = now


## 1 while the head is upright; nothing for somebody who lies, falls or rolls.
func _upright() -> float:
	return smoothstep(0.55, 0.85, (body.skeleton.global_transform.basis * _held().basis).orthonormalized().y.y)


## Which way that is from where the movement holds the head: degrees to its own left, and up.
func _towards(where: Vector3) -> Vector2:
	var l := (body.skeleton.global_transform * _held()).affine_inverse() * where - Vector3(0, 1.66, 0.09)
	var flat := Vector2(l.x, l.z).length()
	if flat < 0.02:
		return Vector2.INF
	return Vector2(rad_to_deg(atan2(l.x, l.z)), rad_to_deg(atan2(l.y, flat)))


func _hand_over() -> void:
	for k: String in _v:
		if absf(float(_set.get(k, 0.0)) - _v[k]) < 0.004:
			continue
		_set[k] = _v[k]
		for p: Array in _parts:
			if p[1].has(k) and is_instance_valid(p[0]):
				(p[0] as MeshInstance3D).set_blend_shape_value(p[1][k], _v[k])
