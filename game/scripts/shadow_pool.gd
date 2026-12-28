class_name ShadowPool
extends MeshInstance3D
## A pool of dark lying on the ground: somebody's shadow with nobody standing in it (Kage; nobody else has the knack).
## It can spread, shrink, and run along the ground to another place.

const SHADER := preload("res://shaders/spatial_shadow_pool.gdshader")
const LIFT := 0.045

static var _disc: PlaneMesh

var data: WorldData
var spread := 0.0:
	set(v):
		spread = v
		(material_override as ShaderMaterial).set_shader_parameter("grow", v)
		visible = v > 0.01


static func make(under: Node, at: Vector3, r: float, d: WorldData) -> ShadowPool:
	var p := ShadowPool.new()
	if _disc == null:
		_disc = PlaneMesh.new()
		_disc.size = Vector2(2.0, 2.0)
		_disc.subdivide_width = 6
		_disc.subdivide_depth = 6
	p.mesh = _disc
	p.data = d
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("seed", randf())
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.top_level = true
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	under.add_child(p)
	p.lie_at(at, r)
	p.spread = 0.0
	return p


## On the ground there, leaning with it.
func lie_at(at: Vector3, r := 0.0) -> void:
	var up := data.normal(at.x, at.z) if data else Vector3.UP
	if data and absf(data.height(at.x, at.z) - at.y) > 0.4:      # (a floor over the ground is level)
		up = Vector3.UP
	var s := r if r > 0.0 else global_transform.basis.x.length()
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * s), at + up * LIFT)


## Opens or closes over so many seconds; gone: and that is the end of it.
func to(size: float, secs: float, gone := false) -> void:
	var tw := create_tween()
	tw.tween_property(self, "spread", size, secs)
	if gone:
		tw.tween_callback(queue_free)
