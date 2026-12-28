class_name Trees
extends RefCounted
## The trees of NAMAROTH, modelled in Blender: oaks and spruces (tools/blender/trees.py), the
## red pines, bamboo and bare winter trees of the Eastern Isles (tools/blender/east_trees.py), and the
## thorn acacias, thorn bushes and date palms of Kesargarh (tools/blender/desert_trees.py), and the
## baobabs, silk-cotton trees and broad-leaved bushes of Kwaeso (tools/blender/south_trees.py). Three
## shapes of each, each in full, light for phones ("lite"), and painted from eight sides for when
## it stands far away. Vegetation plants the woods with them; stand() puts up one by itself, in any
## colour, and willow() one of the willows of Tsukimi.

## The kits they come in: the first of its trees in NAMES, how many, and their paintings.
const KITS := [
	{"glb": "res://assets/vegetation/trees.glb", "first": 0, "many": 6, "far": "res://assets/vegetation/trees_far"},
	{"glb": "res://assets/vegetation/trees_east.glb", "first": 6, "many": 9, "far": "res://assets/vegetation/trees_east_far"},
	{"glb": "res://assets/vegetation/trees_desert.glb", "first": 15, "many": 9, "far": "res://assets/vegetation/trees_desert_far"},
	{"glb": "res://assets/vegetation/trees_south.glb", "first": 24, "many": 9, "far": "res://assets/vegetation/trees_south_far"}]
const NAMES := ["OakA", "OakB", "OakC", "SpruceA", "SpruceB", "SpruceC",
	"PineA", "PineB", "PineC", "BambooA", "BambooB", "BambooC", "BareA", "BareB", "BareC",
	"AcaciaA", "AcaciaB", "AcaciaC", "ThornA", "ThornB", "ThornC", "PalmA", "PalmB", "PalmC",
	"BaobabA", "BaobabB", "BaobabC", "KapokA", "KapokB", "KapokC", "BroadA", "BroadB", "BroadC"]
## The first of each kind in NAMES, and how many of each there are.
const OAK := 0
const SPRUCE := 3
const RED_PINE := 6
const BAMBOO := 9
const BARE := 12
const ACACIA := 15
const THORN := 18
const PALM := 21
const BAOBAB := 24
const KAPOK := 27
const BROAD := 30
const KINDS := 3
## Height of each in metres, and how thick its bole is at the height of your chest (radius).
const HEIGHT := [12.4, 13.6, 10.4, 15.0, 17.5, 9.5, 15.1, 17.1, 10.4, 11.5, 13.6, 8.8, 11.8, 10.6, 13.0,
	7.3, 5.3, 8.5, 2.2, 1.6, 2.9, 11.4, 8.7, 13.8,
	15.3, 12.6, 17.5, 19.8, 14.7, 24.4, 2.3, 1.6, 3.6]
const BOLE := [0.46, 0.40, 0.60, 0.23, 0.26, 0.16, 0.24, 0.22, 0.26, 0.0, 0.0, 0.0, 0.17, 0.15, 0.19,
	0.36, 0.28, 0.27, 0.0, 0.0, 0.0, 0.22, 0.23, 0.21,
	1.60, 1.20, 2.00, 0.75, 0.55, 1.00, 0.0, 0.0, 0.0]
const PH := "res://assets/vendor/polyhaven/"
const HERE := "res://assets/vegetation/"
const BROWN := [PH + "textures/bark_brown_02/albedo.jpg", PH + "textures/bark_brown_02/normal.jpg"]
const SMOOTH := [PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_diff_1k.jpg", PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_nor_gl_1k.jpg"]
## By kind: oak, spruce, red pine, bamboo, bare, acacia, thorn, palm, baobab, silk-cotton, broad leaves, willow.
const BARK := [BROWN, SMOOTH, BROWN, [HERE + "bamboo_culm.png", HERE + "bamboo_culm_normal.png"], SMOOTH,
	BROWN, SMOOTH, [HERE + "palm_bark.png", HERE + "palm_bark_normal.png"],
	[HERE + "baobab_bark.jpg", HERE + "baobab_bark_normal.jpg"], [HERE + "kapok_bark.jpg", HERE + "kapok_bark_normal.jpg"], SMOOTH, BROWN]
const LEAVES := [HERE + "oak_leaves.png", HERE + "spruce_sprays.png", HERE + "pine_tufts.png", HERE + "bamboo_sprays.png", HERE + "winter_twigs.png",
	HERE + "acacia_sprigs.png", HERE + "thorn_twigs.png", HERE + "palm_fronds.png",
	HERE + "baobab_twigs.png", HERE + "kapok_leaves.png", HERE + "broad_leaves.png", HERE + "willow_strands.png"]
const BARK_TINT := [Color(0.80, 0.78, 0.75), Color(0.92, 0.84, 0.78), Color(0.88, 0.84, 0.80), Color.WHITE, Color(0.86, 0.80, 0.76),
	Color(0.92, 0.84, 0.76), Color(0.92, 0.82, 0.70), Color(1.0, 0.97, 0.92),
	Color(1.0, 0.98, 0.95), Color(0.92, 0.92, 0.88), Color(0.62, 0.66, 0.50), Color(0.74, 0.70, 0.66)]
const LEAF_TINT := [Color(0.93, 0.89, 0.86), Color(1.10, 1.10, 1.06), Color(1.05, 1.02, 0.98), Color(0.72, 0.78, 0.75), Color(0.80, 0.78, 0.76),
	Color(0.80, 0.73, 0.62), Color(0.86, 0.74, 0.62), Color(0.86, 0.82, 0.74),
	Color(0.66, 0.64, 0.62), Color(0.64, 0.72, 0.58), Color(0.62, 0.70, 0.54), Color(0.78, 0.68, 0.56)]
## What the brown bark of a red pine is multiplied by higher up, where it has turned.
const PINE_RED := Vector3(2.1, 1.05, 0.62)
const WILLOW := 11
## How well each kind holds snow.
const HOLDS := [1.0, 1.0, 0.9, 0.72, 0.35, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.4]

static var _shapes := {}      # "OakA_near" -> Mesh
static var _wood := {}        # the same with the materials of the woods on them
static var _mats := {}
static var _far := {}         # kit -> the square its painted ones are on


## Which kit a tree of NAMES is in.
static func kit_of(which: int) -> int:
	var kit := KITS.size() - 1
	while kit > 0 and which < int(KITS[kit].first):
		kit -= 1
	return kit


static func _shape(name: String) -> Mesh:
	if not _shapes.has(name):
		_unpack(HERE + "willows.glb" if name.begins_with("Willow") else str(KITS[kit_of(NAMES.find(name.get_slice("_", 0)))].glb))
	return _shapes[name]


static func _unpack(glb: String) -> void:
	var all: Node = (Preloader.fetch(glb) as PackedScene).instantiate()
	for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		_shapes[str(mi.name)] = mi.mesh
	all.free()


## woods: one of the many, painted when it is far away (look_from). kind: 0 oak, 1 spruce, 2 red
## pine, 3 bamboo, 4 bare, 5 acacia, 6 thorn, 7 palm, 8 baobab, 9 silk-cotton, 10 broad leaves, 11 willow.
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
		if kind * KINDS == RED_PINE:
			m.set_shader_parameter("higher", PINE_RED)
		elif kind * KINDS == BAMBOO:
			m.set_shader_parameter("shine", 0.45)
		_mats[key] = m
	return _mats[key]


static func leaf_material(kind := 0, tint := Color.WHITE, woods := false) -> ShaderMaterial:
	var key := "leaf%d%s%s" % [kind, tint, woods]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_veg_tree.gdshader")
		m.set_shader_parameter("leaf_tex", load(LEAVES[kind]))
		m.set_shader_parameter("tint", LEAF_TINT[kind] * tint)
		m.set_shader_parameter("holds", HOLDS[kind])
		if kind == WILLOW:
			m.set_shader_parameter("wind", 0.24)
		_mats[key] = m
	return _mats[key]


## One of NAMES for a MultiMesh of the woods: beyond the swap distance it draws nothing.
static func wood_mesh(which: int, lite: bool) -> Mesh:
	var name: String = NAMES[which] + ("_lite" if lite else "_near")
	if not _wood.has(name):
		var m: Mesh = _shape(name).duplicate()
		var kind := which / KINDS
		m.surface_set_material(0, bark_material(kind, true))
		m.surface_set_material(1, leaf_material(kind, Color.WHITE, true))
		_wood[name] = m
	return _wood[name]


## The painted ones of a kit: a unit square; INSTANCE_CUSTOM.b says which of the kit's trees is on it.
static func far_mesh(kit := 0) -> Mesh:
	if not _far.has(kit):
		var frames := PackedVector2Array()
		var tints := PackedColorArray()
		var first: int = KITS[kit].first
		var many: int = KITS[kit].many
		for i in 9:
			var box := _shape(NAMES[first + mini(i, many - 1)] + "_far").get_aabb()
			frames.append(Vector2(box.size.y, box.position.y))
			if i % KINDS == 0:
				tints.append(LEAF_TINT[(first + mini(i, many - 1)) / KINDS])
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_veg_tree_far.gdshader")
		m.set_shader_parameter("look", LightPictures.half(str(KITS[kit].far) + ".png"))
		m.set_shader_parameter("face", LightPictures.half(str(KITS[kit].far) + "_normal.png"))
		m.set_shader_parameter("lumps", Props.noise())
		m.set_shader_parameter("rows", float(many))
		m.set_shader_parameter("holds", Vector3(HOLDS[first / KINDS], HOLDS[first / KINDS + 1], HOLDS[mini(first + 6, first + many - 1) / KINDS]))
		m.set_shader_parameter("tint", tints)
		m.set_shader_parameter("frames", frames)
		_mats["far%d" % kit] = m
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in [Vector2(-0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, 0), Vector2(0.5, 1), Vector2(0.5, 0)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(c.x + 0.5, 1.0 - c.y))
			st.add_vertex(Vector3(c.x, c.y, 0))
		st.set_material(m)
		_far[kit] = st.commit()
	return _far[kit]


## Where you look from, and how far off a real tree gives way to its painting.
static func look_from(eye: Vector3, swap: float) -> void:
	for key: String in _mats:
		if key.ends_with("true") or key.begins_with("far"):
			_mats[key].set_shader_parameter("eye", eye)
			_mats[key].set_shader_parameter("swap", swap)


## One tree by itself: which of NAMES, how tall, and a colour over the green of its leaves.
## From 100 m off its light version stands in, and beyond `reach` it is not drawn.
static func stand(parent: Node3D, which: int, at: Vector3, yaw: float, height: float, tint := Color.WHITE, lite := false, reach := 420.0) -> MeshInstance3D:
	var kind := which / KINDS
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


## A willow of Tsukimi: "WillowA" the great one, "WillowB" the smaller. A light hangs at the end of many
## of its strands: Tsukimi (light_willows) says how many of them are lit, and how brightly.
static func willow(parent: Node3D, which: String, at: Vector3, yaw: float, height: float, lite := false, reach := 420.0) -> Node3D:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * height / (7.5 if which == "WillowA" else 5.5)), at)
	parent.add_child(root)
	for light: bool in [true] if lite else [false, true]:
		var mi := MeshInstance3D.new()
		mi.mesh = _shape(which + ("_lite" if light else "_near"))
		mi.set_surface_override_material(0, snowy(bark_material(WILLOW)))
		mi.set_surface_override_material(1, snowy(leaf_material(WILLOW)))
		mi.set_surface_override_material(2, willow_lights())
		mi.visibility_range_begin = 0.0 if lite or not light else 60.0
		mi.visibility_range_end = reach if light else 60.0
		root.add_child(mi)
	return root


## The same material with snow on whatever wears it (a tree that stands by itself has no colour of
## its own to say so).
static func snowy(m: ShaderMaterial) -> ShaderMaterial:
	var key := "snow%d" % m.get_instance_id()
	if not _mats.has(key):
		var s: ShaderMaterial = m.duplicate()
		s.set_shader_parameter("snowed", 0.8)
		_mats[key] = s
	return _mats[key]


static func willow_lights() -> ShaderMaterial:
	if not _mats.has("lights"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_willow_light.gdshader")
		_mats["lights"] = m
	return _mats["lights"]
