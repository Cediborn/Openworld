class_name MeshBatch
extends RefCounted
## Many small pieces (fence posts, rails, stones) drawn as one MultiMesh per
## mesh and material, instead of a node each.

var _groups := {}    # key -> [mesh, material, [transforms]]


func add(mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	var key := "%d:%d" % [mesh.get_instance_id(), mat.get_instance_id()]
	if not _groups.has(key):
		_groups[key] = [mesh, mat, []]
	_groups[key][2].append(xf)


static var _boxes := {}

## A box of this size, from one shared unit cube.
func box(size: Vector3, pos: Vector3, mat: Material, basis := Basis()) -> void:
	if not _boxes.has("unit"):
		_boxes["unit"] = BoxMesh.new()
	add(_boxes["unit"], mat, Transform3D(basis * Basis.from_scale(size), pos))


## An upright round post.
func post(r: float, h: float, base: Vector3, mat: Material, basis := Basis()) -> void:
	if not _boxes.has("post"):
		var c := CylinderMesh.new()
		c.top_radius = 0.92
		c.bottom_radius = 1.0
		c.height = 1.0
		c.radial_segments = 8
		c.rings = 1
		_boxes["post"] = c
	add(_boxes["post"], mat, Transform3D(basis * Basis.from_scale(Vector3(r, h, r)), base + basis * Vector3(0, h * 0.5, 0)))


## Puts everything under `parent`. reach: metres it shows from (0 = always).
func lay(parent: Node3D, reach := 0.0, shadows := true) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for key in _groups:
		var g: Array = _groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g[0]
		mm.instance_count = g[2].size()
		for i in g[2].size():
			mm.set_instance_transform(i, g[2][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = g[1]
		mi.visibility_range_end = reach
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		out.append(mi)
	_groups.clear()
	return out
