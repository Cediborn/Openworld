class_name TalkCamera
extends Camera3D
## A closer look at whoever is speaking: over your shoulder, at the height of their eyes, with the
## words under their face. It glides there from your own camera and back again, and stays out of
## walls. Story moves it from speaker to speaker.

const DIST := 1.32
const SIDE := deg_to_rad(27.0)
const FOV := 37.0

var player: Player
var who: Villager
var _from: Transform3D
var _from_fov := 62.0
var _k := 1.0
var _off := true
var _side := 1.0
var _light: OmniLight3D
var _hid := false              # you are out of the picture


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process
	near = 0.05
	far = 5000.0
	fov = FOV
	set_cull_mask_value(Villager.MARKER_LAYER, false)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.93, 0.84)
	_light.omni_range = 3.4
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(-0.5, 0.55, 0.0)
	add_child(_light)
	set_process(false)


## Turns to this person (from wherever the view is now).
func look(v: Villager) -> void:
	if player == null or player.camera == null or not player.brawl.is_empty() or player.horse != null or v.body == null or v.body.is_asleep():
		return
	if v == who and not _off:
		return
	if (v.global_position - player.global_position).length() > 14.0 or absf(v.global_position.y - player.global_position.y) > 2.6:
		return      # (too far off, or a floor above or below)
	var now := get_viewport().get_camera_3d()      # (yours, or a scene's)
	if now == null:
		now = player.camera
	_from = now.global_transform
	_from_fov = now.fov
	var fresh := _off
	who = v
	_off = false
	_k = 0.0
	if fresh:
		# The side the view is already on: no swinging round the back of heads.
		var to := (_head(v) - player.global_position) * Vector3(1, 0, 1)
		var cam := (player.camera.global_position - player.global_position) * Vector3(1, 0, 1)
		_side = 1.0 if to.cross(cam).y > 0.0 else -1.0
	if v.has_meta("talk_side"):      # something in the other hand that would be in the way
		_side = float(v.get_meta("talk_side"))
	var want := _want()
	if want == Transform3D.IDENTITY:
		_off = true
		return
	global_transform = _from
	fov = _from_fov
	current = true
	set_process(true)


## Back to your own view.
func rest() -> void:
	if _off:
		return
	_off = true
	_k = 0.0
	_from = global_transform
	_from_fov = fov


## Your own view at once: you are somewhere else now, and there is no gliding there.
func drop() -> void:
	if current and player and player.camera:
		player.camera.current = true
	_off = true
	_k = 1.0
	who = null
	_step_aside()
	_light.light_energy = 0.0
	set_process(false)


static func _head(v: Villager) -> Vector3:
	var sk := v.body.skeleton
	if sk:
		var i := sk.find_bone("Head")
		if i >= 0:
			return (sk.global_transform * sk.get_bone_global_pose(i)).origin + Vector3.UP * 0.07
	return v.global_position + Vector3.UP * 1.62


func _want() -> Transform3D:
	var h := _head(who)
	var to := (player.global_position - h) * Vector3(1, 0, 1)
	var way := to.normalized() if to.length() > 0.05 else Vector3(sin(who.rotation.y), 0, cos(who.rotation.y))
	for side in [_side, -_side]:
		var at := h + way.rotated(Vector3.UP, SIDE * side) * DIST + Vector3.UP * 0.02
		var q := PhysicsRayQueryParameters3D.create(h + way * 0.3, at + (at - h).normalized() * 0.2)
		q.exclude = [player.get_rid()] + who._self_rid()
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and not hit.collider is CharacterBody3D and not (hit.collider as Node).get_parent() is Villager:
			var d := h.distance_to(hit.position) - 0.22
			if d < 0.75:
				continue
			at = h + (at - h).normalized() * d
		return Transform3D(Basis.IDENTITY, at).looking_at(h + Vector3.DOWN * 0.13)
	return Transform3D.IDENTITY


## You are not in your own way: a gun on your back or the rim of a shield would fill half the picture.
func _step_aside() -> void:
	if player.body == null:
		return
	var to := (global_position - player.global_position) * Vector3(1, 0, 1)
	var hide_you := not _off and _k > 0.35 and to.length() < 1.25
	if hide_you != _hid:
		_hid = hide_you
		player.body.visible = not hide_you


func _process(delta: float) -> void:
	if player == null or player.camera == null:
		return
	if not _off and (not is_instance_valid(who) or not player.in_conversation):
		rest()
	_k = minf(1.0, _k + delta / (0.55 if not _off else 0.4))
	var e := smoothstep(0.0, 1.0, _k)
	var goal := player.camera.global_transform
	var goal_fov := player.camera.fov
	if not _off:
		var w := _want()
		if w != Transform3D.IDENTITY:
			goal = w
			goal_fov = FOV
	global_transform = _from.interpolate_with(goal, e)
	_step_aside()
	fov = lerpf(_from_fov, goal_fov, e)
	_light.light_energy = move_toward(_light.light_energy, lerpf(0.32, 0.85, _dark()) if not _off else 0.0, delta * 1.2)
	if _off and _k >= 1.0:
		_step_aside()
		if current:      # (a scene may be looking at something of its own by now)
			player.camera.current = true
		who = null
		set_process(false)


## 0 by day, 1 at night: a face needs more light then.
static func _dark() -> float:
	return clampf((absf(Villager.hour - 12.0) - 5.6) / 1.2, 0.0, 1.0)
