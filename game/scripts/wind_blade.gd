class_name WindBlade
extends Node3D
## An edge of wind, cut loose from a sword: it flies flat along the ground until it meets somebody, a wall, or its own end.
## fly() sends it; `meets` is asked every tick whether it has met anybody (Callable(at, half its width) -> bool: true ends it).

const SHADER := preload("res://shaders/spatial_wind_blade.gdshader")

var meets: Callable
var way := Vector3.FORWARD
var speed := 14.0
var reach := 12.0
var width := 2.4
var _run := 0.0
var _gone := 0.0
var _mat: ShaderMaterial
var _from := Vector3.ZERO

static var _mesh: ArrayMesh


## how: {"speed", "reach", "width", "color" (optional)}.
func fly(from: Vector3, to: Vector3, how: Dictionary) -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	way = (to * Vector3(1, 0, 1)).normalized()
	speed = float(how.get("speed", speed))
	reach = float(how.get("reach", reach))
	width = float(how.get("width", width))
	_from = from
	var mi := MeshInstance3D.new()
	mi.mesh = _crescent()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var c: Array = how.get("color", [0.55, 0.82, 1.0])
	_mat.set_shader_parameter("color", Vector3(c[0], c[1], c[2]))
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.FORWARD, 0.16).scaled(Vector3(width * 0.5, 1.0, width * 0.5)), from)


## Half a moon lying flat, its round side forward (z).
static func _crescent() -> ArrayMesh:
	if _mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 20
		for i in n + 1:
			var u := float(i) / n
			var a := lerpf(-1.25, 1.25, u)
			var thick := 0.62 * pow(cos(a * 1.2), 0.8) if absf(a) < 1.25 else 0.0
			for e in 2:
				st.set_uv(Vector2(u, e))
				st.add_vertex(Vector3(sin(a) * (1.0 - (0.0 if e == 1 else thick * 0.55)), 0.0, cos(a) * (1.0 if e == 1 else 1.0 - thick) - 0.4))
		for i in n:
			for k in [i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 2, i * 2 + 1, i * 2 + 3]:
				st.add_index(k)
		_mesh = st.commit()
	return _mesh


func _physics_process(delta: float) -> void:
	if _gone > 0.0:
		_gone -= delta
		_mat.set_shader_parameter("fade", clampf(_gone / 0.22, 0.0, 1.0))
		if _gone <= 0.0:
			queue_free()
		return
	var step := speed * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + way * (step + 0.4))
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_run += step
	global_position += way * step
	_mat.set_shader_parameter("fade", clampf(_run / 1.2, 0.0, 1.0) * clampf((reach - _run) / 2.0, 0.0, 1.0))
	if meets.is_valid() and meets.call(global_position, width * 0.5 + 0.35) or _run >= reach or not hit.is_empty() and not hit.collider is CharacterBody3D:
		_gone = 0.22
