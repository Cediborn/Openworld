class_name Lightning
extends Node3D
## One stroke of lightning, from high up down to a place: a jagged ribbon that faces you, a flash, and the ground struck.

const SHADER := preload("res://shaders/spatial_lightning.gdshader")
const HIGH := 26.0

var _t := 0.0
var _mat: ShaderMaterial
var _light: OmniLight3D


static func strike(under: Node, at: Vector3, c: Color) -> Lightning:
	var n := Lightning.new()
	n.top_level = true
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	under.add_child(n)
	n.global_position = at
	var cam := n.get_viewport().get_camera_3d()
	var side := Vector3.RIGHT
	if cam:
		side = ((cam.global_position - at) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
	n._mat = ShaderMaterial.new()
	n._mat.shader = SHADER
	n._mat.set_shader_parameter("color", Vector3(c.r, c.g, c.b))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	n._branch(st, Vector3.ZERO, Vector3(randf_range(-3.0, 3.0), HIGH, randf_range(-3.0, 3.0)), 0.34, side, 15)
	for k in 3:
		var y := randf_range(5.0, 17.0)
		var a := Vector3(randf_range(-0.6, 0.6), y, randf_range(-0.6, 0.6))
		n._branch(st, a + side * randf_range(1.6, 4.2) * (1.0 if k % 2 == 0 else -1.0) - Vector3.UP * randf_range(2.0, 4.0), a, 0.13, side, 6)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = n._mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	n._light = OmniLight3D.new()
	n._light.light_color = c
	n._light.omni_range = 14.0
	n._light.light_energy = 7.0
	n._light.shadow_enabled = false
	n.add_child(n._light)
	n._light.position.y = 1.6
	return n


func _branch(st: SurfaceTool, a: Vector3, b: Vector3, wide: float, side: Vector3, n: int) -> void:
	var pts: Array[Vector3] = []
	for i in n + 1:
		var u := float(i) / n
		var off := (side * randf_range(-1.0, 1.0) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))) * 0.85 * sin(u * PI) * (0.5 + u)
		pts.append(a.lerp(b, u) + off)
	for i in n:
		var p := pts[i]
		var q := pts[i + 1]
		for t: Array in [[p, -1.0, 0.0], [p, 1.0, 1.0], [q, 1.0, 1.0], [p, -1.0, 0.0], [q, 1.0, 1.0], [q, -1.0, 0.0]]:
			st.set_uv(Vector2(t[2], float(i) / n))
			st.add_vertex(t[0] + side * wide * float(t[1]))


func _process(delta: float) -> void:
	_t += delta
	var f := clampf(1.0 - _t / 0.42, 0.0, 1.0)
	f *= 0.55 + 0.45 * absf(sin(_t * 58.0))      # (it stutters)
	_mat.set_shader_parameter("fade", f)
	_light.light_energy = 7.0 * f
	if _t > 0.45:
		queue_free()
