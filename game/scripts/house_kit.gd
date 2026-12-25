class_name HouseKit
extends RefCounted
## Dresses a plain house of Village's in modelled parts while you are near it:
## roof tiles, slates or thatch course by course, footing stones, hewn beams,
## leaded windows with planked shutters and flower boxes, a strapped door under a
## little hood, and a stone chimney (assets/sites/house_kit.glb, modelled by
## tools/blender/house_kit.py, which describes each part and its origin).
##
## The plain house stays as it is underneath: it is what you see from far off, what
## casts the shadows and what you bump into. Parts are drawn with one MultiMesh per
## kind and material for each house.

## The second is the Vermilion Keep's and Hanakawa's (tools/blender/east_kit.py).
## The third is the farmyard: barn, wagon, well, hay, barrels, crates (tools/blender/farm_kit.py).
## The fourth is the falconer's hide above Whitecrest (tools/blender/mews.py).
const MODELS := ["res://assets/sites/house_kit.glb", "res://assets/sites/east_kit.glb", "res://assets/sites/farm_kit.glb", "res://assets/sites/mews_kit.glb"]
## What the farm kit is made of, by hand-laid uvs: [photograph, how much it is brightened].
const LAID := {"oak": ["dark_wooden_planks", Color(2.05, 1.95, 1.85)], "board": ["weathered_brown_planks", Color(1.55, 1.66, 1.78)], "grey": ["wood_planks_grey", Color(2.3, 2.15, 1.95)],
	"hay": ["thatch_roof_angled", Color(3.1, 3.05, 3.0)], "thatch": ["thatch_roof_angled", Color(2.5, 2.5, 2.55)], "bark": ["bark_brown_02", Color(1.5, 1.45, 1.4)]}
## Metres up the slope per course (house_kit.py, COURSE).
const COURSE := {"Tile": 0.34, "Slate": 0.30, "Thatch": 0.9}

static var _pieces := {}     # piece -> {material slot: Mesh}
static var _mats := {}


static func _load() -> void:
	if not _pieces.is_empty():
		return
	for path in MODELS:
		var scene: Node3D = (Preloader.fetch(path) as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var part := str(mi.name).split("_")
			_pieces.get_or_add(part[0], {})[part[2]] = mi.mesh
		scene.free()
	# A beam no thicker than your wrist, seen from the street: nobody misses its worn edges (12 triangles for 72).
	var stick := BoxMesh.new()
	stick.size = Vector3.ONE * 1.01
	_pieces["Stick"] = {"timber": stick}


static func _material(slot: String) -> Material:
	if _mats.has(slot):
		return _mats[slot]
	var mat: StandardMaterial3D
	if LAID.has(slot):
		mat = Structures.tex_mat_any([LAID[slot][0]], LAID[slot][1], 1.0, 0.92).duplicate()
		mat.uv1_triplanar = false
		mat.uv1_world_triplanar = false
		mat.uv1_scale = Vector3.ONE
		mat.vertex_color_use_as_albedo = true
		if slot == "hay":
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED     # single straws
		_mats[slot] = mat
		return mat
	match slot:
		"cloth", "leaves", "wool":
			mat = Structures.plain(Color.WHITE, 0.95).duplicate()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"ashlar":
			mat = Structures.tex_mat_any(["medieval_wall_01", "plastered_stone_wall"], Color(0.74, 0.77, 0.82), 0.6, 0.92).duplicate()
		"timber":
			mat = Structures.tex_mat_any(["weathered_brown_planks"], Color(0.66, 0.60, 0.56), 0.9, 0.95).duplicate()
		"slate":
			mat = Structures.tex_mat_any(["roof_slates_02", "clay_roof_tiles_02"], Color(0.66, 0.74, 0.84), 0.7, 0.85).duplicate()
			mat.normal_enabled = false     # (its slates and ours would fight)
			mat.uv1_triplanar = false
			mat.uv1_world_triplanar = false
			mat.uv1_scale = Vector3.ONE / 3.42
		"straw":    # the photo is a dark grey: brightened, it is grain over the straw's own colour
			mat = Structures.tex_mat_any(["thatch_roof_angled", "weathered_brown_planks"], Color(2.9, 2.95, 3.1), 0.6, 0.95).duplicate()
		"glaze":
			mat = Structures.plain(Color.WHITE, 0.45).duplicate()
		"metal":
			mat = Structures.plain(Color.WHITE, 0.45, 0.55).duplicate()
		_:
			mat = Structures.plain(Color.WHITE, 0.88).duplicate()
	mat.vertex_color_use_as_albedo = true
	_mats[slot] = mat
	return mat


## Builds the parts for one of Village.buildings; free the node to undress it.
static func dress(b: Dictionary) -> Node3D:
	_load()
	var k: Dictionary = b.kit
	var w: float = b.w
	var d: float = b.d
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(b.h.x, b.h.z))
	var parts := {}     # piece -> [[transform, colour], ...]
	var put := func(piece: String, xf: Transform3D, c := Color.WHITE) -> void:
		(parts.get_or_add(piece, []) as Array).append([xf, c])
	_roof(put, k, d, rng)
	_footing(put, k, w, d, rng)
	for t: Array in k.frame:    # (size, middle, turn): each a little proud of the plain beam
		put.call("Beam", Transform3D(Basis.from_euler(t[2]) * Basis.from_scale((t[0] as Vector3) + Vector3.ONE * 0.035), t[1]), Color.WHITE * rng.randf_range(0.86, 1.06))
	var paint := (k.shutters as Color).srgb_to_linear()
	for win: Array in k.windows:   # (middle, yaw, flowers, shutter widths)
		var at := Transform3D(Basis(Vector3.UP, win[1]), win[0])
		put.call("Window", at)
		for sx in [-1.0, 1.0]:
			var sw: float = win[3 if sx < 0.0 else 4]
			if sw > 0.0:
				put.call("Shutter", at * Transform3D(Basis(Vector3.UP, sx * 0.35) * Basis.from_scale(Vector3(sw / Village.SHUTTER_W, 1, 1)), Vector3(sx * (0.59 + sw * 0.5), 0, 0.12)), paint * 1.35)
		if win[2]:
			put.call("FlowerBox", at)
	put.call("Chimney", Transform3D(Basis(), k.chimney), k.stone)
	var sill := Transform3D(Basis(), Vector3(k.door_x, Village.FLOOR_Y, d * 0.5))
	put.call("DoorFrame", sill)
	if not str(b.h.get("kind", "")) in ["shop", "workshop"]:    # (they have an awning there)
		put.call("Hood", sill)
	for s: Array in k.steps:
		put.call("Slab", Transform3D(Basis.from_scale((s[0] as Vector3) + Vector3(0.05, 0.02, 0.05)), s[1]), k.stone)
	var out := lay(parts)
	out.name = "Dressing"
	b.root.add_child(out)
	# The door leaf swings with its hinge.
	var leaf := Node3D.new()
	leaf.name = "DoorDressing"
	for slot: String in _pieces["Door"]:
		var mi := MeshInstance3D.new()
		mi.mesh = _pieces["Door"][slot]
		mi.material_override = _material(slot)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.add_child(mi)
	(b.door as Node3D).add_child(leaf)
	out.tree_exiting.connect(leaf.queue_free)
	return out


## The same material in another colour (a blanket's wool).
static func _dyed(slot: String, tint: Color) -> Material:
	var key := slot + tint.to_html()
	if not _mats.has(key):
		var m: StandardMaterial3D = _material(slot).duplicate()
		m.albedo_color *= tint
		_mats[key] = m
	return _mats[key]


## One piece of a kit by itself (a wagon, a barrel, the barn), as an ordinary node.
## reach: metres it shows from (0: any distance); wool: the colour of its cloth or leaves, if it has any.
static func piece(what: String, parent: Node3D, at := Transform3D(), reach := 0.0, wool := Color.WHITE) -> Node3D:
	_load()
	var n := Node3D.new()
	n.name = what
	for slot: String in _pieces[what]:
		var mi := MeshInstance3D.new()
		mi.mesh = _pieces[what][slot]
		mi.material_override = _dyed(slot, wool) if slot in ["wool", "leaves"] and wool != Color.WHITE else _material(slot)
		mi.visibility_range_end = reach
		n.add_child(mi)
	parent.add_child(n)
	n.transform = at
	return n


## Draws parts of the kit: {piece: [[transform, colour], ...]}, one MultiMesh for each
## piece and material. reach: metres they show from (0: any distance).
static func lay(parts: Dictionary, reach := 0.0) -> Node3D:
	_load()
	var out := Node3D.new()
	for piece: String in parts:
		for slot: String in _pieces[piece]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _pieces[piece][slot]
			mm.instance_count = parts[piece].size()
			var room := AABB()
			for i in parts[piece].size():
				var one: AABB = (parts[piece][i][0] as Transform3D) * mm.mesh.get_aabb()
				room = one if i == 0 else room.merge(one)
				mm.set_instance_transform(i, parts[piece][i][0])
				mm.set_instance_color(i, parts[piece][i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.custom_aabb = room      # (how far off it is, is measured from the middle of this)
			mmi.material_override = _material(slot)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = reach
			out.add_child(mmi)
	return out


## Courses up both slopes, lapping like the real thing, and the ridge.
static func _roof(put: Callable, k: Dictionary, d: float, rng: RandomNumberGenerator) -> void:
	var kind: String = k.roof
	var course: float = COURSE[kind]
	var span := d + 1.24
	var n := maxi(1, roundi(span))
	var wide := span / n
	var uneven := 0.02 if kind == "Thatch" else 0.1     # (straw is combed over its joints)
	for sx in [-1.0, 1.0]:
		var down := Vector3(sx * cos(k.pitch), -sin(k.pitch), 0)
		var up := Vector3(sx * sin(k.pitch), cos(k.pitch), 0)
		var along := up.cross(down)
		var ridge := Vector3(0, k.top + k.rise, 0) + up * 0.127
		var t: float = k.slope + 0.05
		while t > course * 0.5:
			for i in n:
				var z := -span * 0.5 + (i + 0.5) * wide
				put.call("%s%d" % [kind, rng.randi() % 3], Transform3D(Basis(along * wide, up, down), ridge + down * t + Vector3(0, 0, z)), (k.tint as Color) * rng.randf_range(1.0 - uneven, 1.0 + uneven))
			t -= course
	var m := roundi(span / 0.5)
	for i in m:
		put.call("Ridge" + kind, Transform3D(Basis.from_scale(Vector3(1.3, 1.3, span / m / 0.5)), Vector3(0, k.top + k.rise + 0.13, -span * 0.5 + (i + 0.5) * span / m)), (k.tint as Color) * rng.randf_range(0.9, 1.08))


## Stones round the base, its ledge and its corners.
static func _footing(put: Callable, k: Dictionary, w: float, d: float, rng: RandomNumberGenerator) -> void:
	var hx := w * 0.5 + 0.2
	var hz := d * 0.5 + 0.2
	for side in [[0.0, hx, hz], [PI, hx, hz], [PI * 0.5, hz, hx], [-PI * 0.5, hz, hx]]:
		var turn := Basis(Vector3.UP, side[0])
		var n := maxi(1, roundi(side[1] * 2.0))
		var wide: float = side[1] * 2.0 / n
		for i in n:
			var x: float = -side[1] + (i + 0.5) * wide
			var at := turn * Vector3(x, 0, side[2]) + Vector3(0, Village.FLOOR_Y, 0)
			var xf := Transform3D(turn * Basis.from_scale(Vector3(wide, 1, 1)), at)
			put.call("Foot%d" % (rng.randi() % 3), xf, (k.stone as Color) * rng.randf_range(0.9, 1.08))
			if side[0] != 0.0 or absf(x - k.door_x) > Village.DOOR_W * 0.5 + 0.45:     # (not across the threshold)
				put.call("FootTop", xf, k.stone)
	for c in [[0.0, hx, hz], [PI * 0.5, hx, -hz], [PI, -hx, -hz], [-PI * 0.5, -hx, hz]]:
		put.call("FootCorner", Transform3D(Basis(Vector3.UP, c[0]), Vector3(c[1], Village.FLOOR_Y, c[2])), k.stone)
