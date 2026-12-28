class_name SceneCamera
extends Camera3D
## The view while the story shows you something: it glides from wherever the view is to a shot and
## holds it, then goes back to your own camera. Conversations (TalkCamera) may take over from it
## and hand back.

var player: Player
var _from: Transform3D
var _to: Transform3D
var _from_fov := 60.0
var _to_fov := 50.0
var _t := 1.0
var _len := 1.0
var _drift := Vector3.ZERO
var _on := false
var _home := false


static func make(under: Node, hero: Player) -> SceneCamera:
	var c := SceneCamera.new()
	c.player = hero
	c.top_level = true
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process
	c.near = 0.05
	c.far = 5000.0
	c.set_cull_mask_value(Villager.MARKER_LAYER, false)      # no "!" over people's heads
	under.add_child(c)
	c.set_process(false)
	return c


var _lamp: OmniLight3D

## A soft light on a face in the dark, for as long as this shot lasts (0: none).
## reach: how far it carries, for something bigger than a face.
func light_on(at: Vector3, energy := 0.9, color := Color(1.0, 0.80, 0.56), reach := 4.5) -> void:
	if _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.top_level = true
		_lamp.shadow_enabled = false
		add_child(_lamp)
	_lamp.visible = energy > 0.0
	_lamp.light_energy = energy
	_lamp.omni_range = reach
	_lamp.light_color = color
	_lamp.global_position = at


## To this shot: from eye, looking at a point. secs: how long the way there takes (0: a cut).
## drift: metres a second it goes on moving once it is there.
func shot(eye: Vector3, at: Vector3, secs := 1.4, angle := 48.0, drift := Vector3.ZERO) -> void:
	if _lamp:
		_lamp.visible = false
	var now := get_viewport().get_camera_3d()
	if now == null:
		now = player.camera
	_from = now.global_transform
	_from_fov = now.fov
	_to = Transform3D(Basis.IDENTITY, eye).looking_at(at)
	_to_fov = angle
	_len = secs
	_t = 0.0
	_drift = drift
	_home = false
	_on = true
	global_transform = _from if secs > 0.0 else _to
	fov = _from_fov if secs > 0.0 else _to_fov
	current = true
	set_process(true)


## Is this what is on the screen, and not on its way home?
func showing() -> bool:
	return _on and current and not _home


## Back to your own view.
func done(secs := 0.8) -> void:
	if _lamp:
		_lamp.visible = false
	if not _on:
		return
	if not current:          # somebody else has the view already, and will bring it home
		_on = false
		set_process(false)
		return
	_from = global_transform
	_from_fov = fov
	_len = secs
	_t = 0.0
	_home = true


## At once, whatever is going on (a death, a load).
func drop() -> void:
	if _lamp:
		_lamp.visible = false
	if _on and current:
		player.camera.current = true
	_on = false
	set_process(false)


func _process(delta: float) -> void:
	_t += delta
	var e := smoothstep(0.0, 1.0, clampf(_t / maxf(_len, 0.001), 0.0, 1.0))
	if _home:
		_to = player.camera.global_transform
		_to_fov = player.camera.fov
	else:
		_to.origin += _drift * delta
	if current:
		global_transform = _from.interpolate_with(_to, e)
		fov = lerpf(_from_fov, _to_fov, e)
	if _home and _t >= _len:
		drop()
