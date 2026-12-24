class_name Trees
extends RefCounted
## The trees of NAMAROTH: three oaks and three spruces modelled in Blender
## (tools/blender/trees.py), each in full, light for phones ("lite"), and painted from eight
## sides for when it stands far away. Vegetation plants the woods with them; stand() puts up
## one by itself, in any colour.

const KIT := "res://assets/vegetation/trees.glb"
const NAMES := ["OakA", "OakB", "OakC", "SpruceA", "SpruceB", "SpruceC"]
## The first oak and the first spruce in NAMES, and how many of each there are.
const OAK := 0
const SPRUCE := 3
const KINDS := 3
## Height of each in metres, and how thick its bole is at the height of your chest (radius).
const HEIGHT := [12.4, 13.6, 10.4, 15.0, 17.5, 9.5]
const BOLE := [0.46, 0.40, 0.60, 0.23, 0.26, 0.16]
const PH := "res://assets/vendor/polyhaven/"
const BARK := [[PH + "textures/bark_brown_02/albedo.jpg", PH + "textures/bark_brown_02/normal.jpg"],
	[PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_diff_1k.jpg", PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_nor_gl_1k.jpg"]]
const LEAVES := ["res://assets/vegetation/oak_leaves.png", "res://assets/vegetation/spruce_sprays.png"]
const BARK_TINT := [Color(0.80, 0.78, 0.75), Color(0.92, 0.84, 0.78)]
const LEAF_TINT := [Color(0.93, 0.89, 0.86), Color(1.10, 1.10, 1.06)]

static var _shapes := {}      # "OakA_near" -> Mesh
static var _wood := {}        # the same with the materials of the woods on them
static var _mats := {}
static var _far: Mesh


static func _shape(name: String) -> Mesh:
	if _shapes.is_empty():
		var all: Node = (Preloader.fetch(KIT) as PackedScene).instantiate()
		for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
			_shapes[str(mi.name)] = mi.mesh
		all.free()
	return _shapes[name]


## woods: one of the many, painted when it is far away (look_from). kind: 0 oak, 1 spruce.
static func bark_material(kind := 0, woods := false) -> ShaderMaterial:
	var key := "bark%d%s" % [kind, woods]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_veg_bark.gdshader")
		if ResourceLoader.exists(BARK[kind][0]):
			m.set_shader_parameter("bark", load(BARK[kind][0]))
			m.set_shader_parameter("bark_normal", LightPictures.half(BARK[kind][1]))
		else:
			m.set_shader_parameter("tint", Color(0.24, 0.19, 0.15))
		if ResourceLoader.exists(BARK[kind][0]):
			m.set_shader_parameter("tint", BARK_TINT[kind])
		_mats[key] = m
	return _mats[key]


static func leaf_material(kind := 0, tint := Color.WHITE, woods := false) -> ShaderMaterial:
	var key := "leaf%d%s%s" % [kind, tint, woods]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_veg_tree.gdshader")
		m.set_shader_parameter("leaf_tex", load(LEAVES[kind]))
		m.set_shader_parameter("tint", LEAF_TINT[kind] * tint)
		_mats[key] = m
	return _mats[key]


## One of the six for a MultiMesh of the woods: beyond the swap distance it draws nothing.
static func wood_mesh(which: int, lite: bool) -> Mesh:
	var name: String = NAMES[which] + ("_lite" if lite else "_near")
	if not _wood.has(name):
		var m: Mesh = _shape(name).duplicate()
		var kind := 0 if which < SPRUCE else 1
		m.surface_set_material(0, bark_material(kind, true))
		m.surface_set_material(1, leaf_material(kind, Color.WHITE, true))
		_wood[name] = m
	return _wood[name]


## The painted ones: a unit square; INSTANCE_CUSTOM.b says which tree is on it.
static func far_mesh() -> Mesh:
	if _far == null:
		var frames := PackedVector2Array()
		for n: String in NAMES:
			var box := _shape(n + "_far").get_aabb()
			frames.append(Vector2(box.size.y, box.position.y))
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_veg_tree_far.gdshader")
		m.set_shader_parameter("look", LightPictures.half("res://assets/vegetation/trees_far.png"))
		m.set_shader_parameter("face", LightPictures.half("res://assets/vegetation/trees_far_normal.png"))
		m.set_shader_parameter("tint", PackedColorArray(LEAF_TINT))
		m.set_shader_parameter("frames", frames)
		_mats["far"] = m
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in [Vector2(-0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, 0), Vector2(0.5, 1), Vector2(0.5, 0)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(c.x + 0.5, 1.0 - c.y))
			st.add_vertex(Vector3(c.x, c.y, 0))
		st.set_material(m)
		_far = st.commit()
	return _far


## Where you look from, and how far off a real tree gives way to its painting.
static func look_from(eye: Vector3, swap: float) -> void:
	for key: String in _mats:
		if key.ends_with("true") or key == "far":
			_mats[key].set_shader_parameter("eye", eye)
			_mats[key].set_shader_parameter("swap", swap)


## One tree by itself: which of NAMES, how tall, and a colour over the green of its leaves.
## From 100 m off its light version stands in, and beyond `reach` it is not drawn.
static func stand(parent: Node3D, which: int, at: Vector3, yaw: float, height: float, tint := Color.WHITE, lite := false, reach := 420.0) -> MeshInstance3D:
	var kind := 0 if which < SPRUCE else 1
	var first: MeshInstance3D = null
	for light: bool in [true] if lite else [false, true]:
		var mi := MeshInstance3D.new()
		mi.mesh = _shape(NAMES[which] + ("_lite" if light else "_near"))
		mi.set_surface_override_material(0, bark_material(kind))
		mi.set_surface_override_material(1, leaf_material(kind, tint))
		mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * height / HEIGHT[which]), at)
		mi.visibility_range_begin = 0.0 if lite or not light else 100.0
		mi.visibility_range_end = reach if light else 100.0
		parent.add_child(mi)
		if first == null:
			first = mi
	return first
