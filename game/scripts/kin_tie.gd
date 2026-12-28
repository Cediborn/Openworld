class_name KinTie
extends MeshInstance3D
## A thread between two people (act 4): grey, and what one of them has left runs along it to the other. Once the Weaver has
## shown you, you see them all over Kwaeso. One strand a metre long, stretched from wherever to wherever (between()).

const GREY := Color(0.74, 0.78, 0.74)

static var _strand: ArrayMesh

var beat := 0.0
var _mat: ShaderMaterial
var _seen := 0.0
var _want := 1.0


func _init(colour := GREY, thick := 0.010, glow := 0.42) -> void:
	if _strand == null:
		var st := GoldenThread.begin()
		var pts := PackedVector3Array()
		for i in 15:
			var t := i / 14.0
			pts.append(Vector3(0.05 * sin(t * 9.0) * sin(PI * t), -0.42 * t * (1.0 - t), t))
		GoldenThread.line(st, pts, 0.0, 1.0)
		_strand = st.commit()
	mesh = _strand
	_mat = GoldenThread.material(thick, glow)
	_mat.set_shader_parameter("gold", colour)
	_mat.set_shader_parameter("day", 0.4)
	_mat.set_shader_parameter("shown", 0.0)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	custom_aabb = AABB(Vector3(-1, -1, 0), Vector3(2, 2, 1))


## From somebody to somebody.
func between(a: Vector3, b: Vector3) -> void:
	var way := b - a
	if way.length() < 0.05:
		return
	var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	var x := up.cross(way).normalized()
	global_transform = Transform3D(Basis(x, way.normalized().cross(x) * clampf(way.length() * 0.45, 0.6, 3.0), way), a)


## It slackens and goes out.
func let_go() -> void:
	_want = 0.0


func _process(delta: float) -> void:
	_seen = move_toward(_seen, _want, delta * (3.0 if _want > 0.5 else 1.6))
	_mat.set_shader_parameter("shown", _seen if _want > 0.5 else 1.0)
	if _want < 0.5:
		_mat.set_shader_parameter("glow", 0.42 * _seen)
		if _seen <= 0.0:
			queue_free()
