class_name ImpactFx
extends Node3D
## What a blow looks like where it lands: sparks off steel, dust and tufts off
## hide, chips off stone, violet slivers off the corrupted; a ring and dirt for
## heavy blows, a glint for a parry. A few pooled emitters, so nothing is made
## in the middle of a fight.

const POOL := {"spark": 4, "dust": 4, "chip": 3, "wisp": 3, "feather": 2, "smoke": 4}
const RINGS := 4

var _pools := {}
var _next := {}
var _rings: Array[MeshInstance3D] = []
var _ring_t: Array[float] = []
var _ring_life: Array[float] = []
var _ring_i := 0
var _light: OmniLight3D
var _light_t := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	for kind in POOL:
		_pools[kind] = []
		_next[kind] = 0
		for i in POOL[kind]:
			var p := _emitter(kind)
			add_child(p)
			_pools[kind].append(p)
	for i in RINGS:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/spatial_fx_impact.gdshader")
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_rings.append(mi)
		_ring_t.append(1.0)
		_ring_life.append(0.3)
	_light = OmniLight3D.new()
	_light.omni_range = 5.0
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	set_process(false)


func _emitter(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	match kind:
		"spark":
			p.amount = 16
			p.lifetime = 0.34
			p.spread = 55.0
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 7.5
			p.gravity = Vector3(0, -10, 0)
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.0
			q.size = Vector2(0.018, 0.12)
			p.particle_flag_align_y = true
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		"dust":
			p.amount = 12
			p.lifetime = 0.7
			p.spread = 70.0
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 2.4
			p.damping_min = 2.0
			p.damping_max = 4.0
			p.gravity = Vector3(0, 0.3, 0)
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.4
			var c := Curve.new()
			c.add_point(Vector2(0, 0.35))
			c.add_point(Vector2(1, 1.0))
			p.scale_amount_curve = c
			q.size = Vector2(0.34, 0.34)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_texture = _puff()
		"chip":
			p.amount = 10
			p.lifetime = 0.6
			p.spread = 65.0
			p.initial_velocity_min = 1.8
			p.initial_velocity_max = 4.6
			p.gravity = Vector3(0, -11, 0)
			p.angular_velocity_min = -400
			p.angular_velocity_max = 400
			p.scale_amount_min = 0.4
			p.scale_amount_max = 1.2
			q.size = Vector2(0.05, 0.035)
		"wisp":
			p.amount = 14
			p.lifetime = 0.55
			p.spread = 80.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 3.5
			p.gravity = Vector3(0, 1.6, 0)
			p.scale_amount_min = 0.4
			p.scale_amount_max = 1.0
			q.size = Vector2(0.09, 0.09)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_texture = _puff()
		"feather":      # black ones, that take their time coming down
			p.amount = 9
			p.lifetime = 1.5
			p.spread = 75.0
			p.initial_velocity_min = 1.4
			p.initial_velocity_max = 3.6
			p.damping_min = 2.6
			p.damping_max = 4.2
			p.gravity = Vector3(0, -1.5, 0)
			p.angular_velocity_min = -160
			p.angular_velocity_max = 160
			p.angle_min = -180
			p.angle_max = 180
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.3
			q.size = Vector2(0.045, 0.19)
			mat.roughness = 0.5
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_texture = _quill()
		"smoke":        # what a shadow is made of, for a moment
			p.amount = 14
			p.lifetime = 0.9
			p.spread = 60.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 2.0
			p.damping_min = 1.0
			p.damping_max = 2.4
			p.gravity = Vector3(0, 0.5, 0)
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.5
			q.size = Vector2(0.42, 0.42)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_texture = _puff()
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1.0 if kind != "dust" else 0.55))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	q.material = mat
	p.mesh = q
	return p


static var _quill_tex: ImageTexture

## A feather: a leaf shape with a pale spine, notched on one side.
static func _quill() -> ImageTexture:
	if _quill_tex == null:
		var im := Image.create(16, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 16:
				var v := (y + 0.5) / 64.0
				var u := absf((x + 0.5) / 8.0 - 1.0)
				var wide := 0.92 * sqrt(clampf(1.0 - absf(v * 1.16 - 0.52) * 1.75, 0.0, 1.0)) - (0.3 if x > 8 and absf(v - 0.55) < 0.03 else 0.0)
				var spine := u < 0.14
				im.set_pixel(x, y, Color(2.0 if spine else 1.0, 2.0 if spine else 1.0, 2.0 if spine else 1.0, 1.0 if u < wide or spine and v > 0.1 else 0.0))
		im.generate_mipmaps()
		_quill_tex = ImageTexture.create_from_image(im)
	return _quill_tex


static var _puff_tex: GradientTexture2D

static func _puff() -> GradientTexture2D:
	if _puff_tex == null:
		_puff_tex = GradientTexture2D.new()
		_puff_tex.width = 48
		_puff_tex.height = 48
		_puff_tex.fill = GradientTexture2D.FILL_RADIAL
		_puff_tex.fill_from = Vector2(0.5, 0.5)
		_puff_tex.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.9))
		g.set_color(1, Color(1, 1, 1, 0))
		_puff_tex.gradient = g
	return _puff_tex


func _burst(kind: String, at: Vector3, dir: Vector3, c: Color) -> void:
	var pool: Array = _pools[kind]
	var p: CPUParticles3D = pool[_next[kind] % pool.size()]
	_next[kind] += 1
	p.global_position = at
	p.direction = dir if dir.length() > 0.01 else Vector3.UP
	p.color = c
	p.restart()


## What a target is made of, for the effect: "flesh", "stone", "gold", "spirit", "corrupt", "feather" or "shadow".
static func made_of(target: Node3D) -> String:
	if target.has_meta("made_of"):
		return target.get_meta("made_of")
	if target is Creature:
		var c: Dictionary = target.cfg
		if target.has_meta("corrupted"):
			return "corrupt"
		if c.get("shader", "") == "spirit":
			return "spirit"
		if "golem" in str(c.get("model", "")).to_lower():
			return "stone"
	return "flesh"


## A blow that landed. dir: the way the blade was going; power 0..1 (1 = a finisher).
func hit(at: Vector3, dir: Vector3, stuff: String, power: float, guarded := false) -> void:
	if not is_inside_tree():
		return
	var out := (dir.normalized() + Vector3.UP * 0.5).normalized()
	if guarded:
		_burst("spark", at, -dir.normalized() + Vector3.UP * 0.4, Color(0.8, 0.9, 1.0))
		_glow(at, Color(0.8, 0.9, 1.0), 1.4)
		return
	match stuff:
		"stone":
			_burst("spark", at, out, Color(1.0, 0.75, 0.4))
			_burst("chip", at, out, Color(0.35, 0.33, 0.31))
			_burst("dust", at, out, Color(0.55, 0.52, 0.48))
		"gold":
			_burst("spark", at, out, Color(1.0, 0.78, 0.30))
			_burst("chip", at, out, Color(0.85, 0.52, 0.12))
		"spirit":
			_burst("wisp", at, out, Color(0.6, 0.85, 1.0))
		"corrupt":
			_burst("wisp", at, out, Color(0.62, 0.25, 1.0))
			_burst("chip", at, out, Color(0.12, 0.06, 0.18))
		"feather":
			_burst("feather", at, out, Color(0.05, 0.05, 0.07))
			_burst("dust", at, out, Color(0.20, 0.19, 0.20))
		"shadow":
			_burst("smoke", at, out, Color(0.03, 0.03, 0.05))
			_burst("smoke", at, Vector3.UP, Color(0.05, 0.05, 0.08))
		_:
			_burst("dust", at, out, Color(0.62, 0.55, 0.45))
			if power > 0.25:
				_burst("chip", at, out, Color(0.36, 0.3, 0.24))
	if power >= 0.45:
		_ring(at, false, lerpf(0.5, 1.3, power), 0.26, Color(1.0, 0.92, 0.78, 0.2 + 0.25 * power))
	if power >= 0.8:
		_glow(at, Color(1.0, 0.85, 0.6), 2.4)


## Steel turned aside at the right moment: a bright glint, sparks both ways.
func parry(at: Vector3, dir: Vector3) -> void:
	if not is_inside_tree():
		return
	_ring(at, false, 0.9, 0.24, Color(1.0, 0.95, 0.8, 1.0), 1)
	_ring(at, false, 1.5, 0.34, Color(1.0, 0.85, 0.5, 0.35))
	_burst("spark", at, dir + Vector3.UP * 0.6, Color(1.0, 0.92, 0.7))
	_burst("spark", at, dir.rotated(Vector3.UP, 1.2) + Vector3.UP * 0.4, Color(1.0, 0.85, 0.5))
	_glow(at, Color(1.0, 0.9, 0.65), 4.0)


## Something heavy striking the ground.
func slam(at: Vector3, r: float) -> void:
	if not is_inside_tree():
		return
	_ring(at + Vector3.UP * 0.08, true, r, 0.42, Color(1.0, 0.8, 0.55, 0.6))
	for a in 3:
		var d := Vector3(cos(TAU * a / 3.0), 0.35, sin(TAU * a / 3.0))
		_burst("dust", at + d * r * 0.3 + Vector3.UP * 0.1, d, Color(0.55, 0.48, 0.38))
	_burst("chip", at + Vector3.UP * 0.1, Vector3.UP, Color(0.32, 0.26, 0.2))


## A ring of light that runs out over the ground as fast as it looks (a blighted heart).
func wave(at: Vector3, r: float, life: float, c: Color) -> void:
	if is_inside_tree():
		_ring(at, true, r, life, c)


## A round flash in the air (a shield driven forward).
func ring(at: Vector3, r: float, c: Color) -> void:
	if is_inside_tree():
		_ring(at, false, r, 0.3, c)


## The line a very fast blade leaves behind it: bright, and gone in a third of a second.
func streak(from: Vector3, to: Vector3, c := Color(1.0, 0.95, 0.85)) -> void:
	if not is_inside_tree() or from.distance_to(to) < 0.3:
		return
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var cam := get_viewport().get_camera_3d()
	var way := (to - from).normalized()
	var side := way.cross((cam.global_position - from.lerp(to, 0.5)).normalized() if cam else Vector3.UP).normalized() * 0.07
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 9:
		var f := i / 8.0
		var w := side * sin(f * PI)
		var p := from.lerp(to, f)
		im.surface_add_vertex(p - w)
		im.surface_add_vertex(p + w)
	im.surface_end()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.34).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


func _ring(at: Vector3, flat: bool, r: float, life: float, c: Color, mode := 0) -> void:
	var i := _ring_i % RINGS
	_ring_i += 1
	var mi := _rings[i]
	mi.global_position = at
	mi.scale = Vector3.ONE * r
	if flat:
		mi.rotation = Vector3(-PI * 0.5, 0, 0)
	else:
		var cam := get_viewport().get_camera_3d()
		mi.global_rotation = cam.global_rotation if cam else Vector3.ZERO
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("t", 0.0)
	_ring_t[i] = 0.0
	_ring_life[i] = life
	mi.visible = true
	set_process(true)


func _glow(at: Vector3, c: Color, energy: float) -> void:
	_light.global_position = at + Vector3.UP * 0.2
	_light.light_color = c
	_light.light_energy = energy
	_light.set_meta("e", energy)
	_light.visible = true
	_light_t = 0.16
	set_process(true)


func _process(delta: float) -> void:
	var busy := false
	for i in RINGS:
		if not _rings[i].visible:
			continue
		_ring_t[i] += delta / _ring_life[i]
		if _ring_t[i] >= 1.0:
			_rings[i].visible = false
			continue
		busy = true
		(_rings[i].material_override as ShaderMaterial).set_shader_parameter("t", _ring_t[i])
	if _light.visible:
		_light_t -= delta
		_light.light_energy = float(_light.get_meta("e", 1.0)) * clampf(_light_t / 0.16, 0.0, 1.0)
		if _light_t <= 0.0:
			_light.visible = false
		busy = true
	set_process(busy)
