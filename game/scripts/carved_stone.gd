class_name CarvedStone
extends RefCounted
## The carved places of the Western Crowns (tools/blender/wild_places.py): a model file whose
## stones share one sheet of colour (alpha: what is cut into them) and one of normals.

const DIR := "res://assets/sites/crowns/"

static var _mats := {}
static var _meshes := {}      # "barrow" -> {piece: Mesh}


## Every file a place needs, for the Preloader (a phone reads its half pictures by itself).
static func files(place: String) -> Array:
	return [DIR + place + ".glb"] + ([] if LightPictures.on else [DIR + place + "_albedo.png", DIR + place + "_normal.png"])


## The stone of a place. key: another copy, that can be lit by itself (its carving, "glow" 0..1, in `light`).
static func material(place: String, key := "", light := Color(1.0, 0.68, 0.26)) -> ShaderMaterial:
	var id := place + "|" + key
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/spatial_rune_stone.gdshader")
		m.set_shader_parameter("runes", LightPictures.half(DIR + place + "_albedo.png"))
		m.set_shader_parameter("normal_tex", LightPictures.half(DIR + place + "_normal.png"))
		m.set_shader_parameter("normal_depth", 1.0)
		m.set_shader_parameter("grain", Props.noise())
		m.set_shader_parameter("detail", 22.0)
		m.set_shader_parameter("gold", light)
		m.set_shader_parameter("glow", 0.0)
		_mats[id] = m
	return _mats[id]


static func mesh(place: String, piece: String) -> Mesh:
	if not _meshes.has(place):
		var from: Node3D = (Preloader.fetch(DIR + place + ".glb") as PackedScene).instantiate()
		var all := {}
		for mi: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
			all[String(mi.name)] = mi.mesh
		from.free()
		_meshes[place] = all
	return _meshes[place][piece]


## Lets go of a place's stones (their pictures are the heavy part) once it is out of sight.
static func forget(place: String) -> void:
	_meshes.erase(place)
	for id: String in _mats.keys():
		if id.begins_with(place + "|"):
			_mats.erase(id)


## One stone as an ordinary node.
static func put(place: String, piece: String, parent: Node3D, at: Transform3D, key := "", light := Color(1.0, 0.68, 0.26)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(place, piece)
	mi.material_override = material(place, key, light)
	parent.add_child(mi)
	mi.transform = at
	return mi


## Many of the same: one MultiMesh.
static func lay(place: String, piece: String, parent: Node3D, spots: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(place, piece)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material(place)
	parent.add_child(mmi)
	return mmi
