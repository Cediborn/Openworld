class_name Chateau
extends Fortress
## Swanmere Castle: a moated French chateau on the meadow north of the
## Sanctuary (data/landmarks.json, its moat added to the lakes by
## WorldData.carve_water). Rough fieldstone ranges round a cobbled courtyard
## with a fountain, a half-timbered upper storey under steep slate roofs, four
## round corner towers with cone roofs and a tall gatehouse with turrets, over
## an arched bridge. Every room on the ground floor is walk-in and furnished,
## after the floor plan: great hall, kitchen, chapel, armory, stores,
## guardroom and guest chambers; each corner tower opens off its room as a
## round bay with a spiral stair. A stone stair in the courtyard climbs to the
## upper storey: a long gallery and chambers all the way round, under the roofs.
##
## What you see of it from outside, and its window walls from inside, is modelled
## in Blender (tools/blender/swanmere.py, which repeats the measurements below:
## change both together). Colliders, floors, partitions, rooms and lights are here.
##
## Local space: +z faces the bridge (the gate). Built with Fortress's batching
## (one mesh per material) and its room lights (on only while you are close).

const W := 40.0       ## outer width of the ranges (x)
const D := 32.0       ## outer depth (z)
const R := 7.0        ## depth of a range
const T := 0.7        ## wall thickness
const H1 := 4.6       ## ground storey (the rooms)
const H2 := 3.6       ## half-timbered upper storey
const TOWER_R := 4.2
const TOWER_H := 14.6 ## the towers' wall-walk, behind the battlements
const ISLE_W := 50.0  ## the island the chateau stands on
const ISLE_D := 42.0
const DOOR := Vector2(1.7, 2.7)  ## room doorways (width, height)
const GATE := Vector2(3.6, 3.9)  ## the gate passage
const MODEL := "res://assets/sites/swanmere.glb"
const NEAR := 85.0        ## metres: the modelled stones draw within this (phones: NEAR_MOBILE)
const NEAR_MOBILE := 48.0
## Render layers, so that a room's lamps light that storey's rooms and not the
## walls outside.
const OUTSIDE := 1 << 10
const GROUND := 1 << 11
const UPPER := 1 << 12

var isle := 0.0       ## world height of the island top (floors, courtyard)
var moat: Dictionary = {}
var window_mat: StandardMaterial3D
## While true, _box makes only the collider: the Blender model is what you see there.
var _shell := false
var ashlar_tint := Color(0.93, 0.95, 0.97)   ## the dressed limestone
var _bridge_rise := 0.0
## The model's objects by chunk (Gate, Bridge, TowerNE, Kerb0...).
var _parts := {}
var _near_path := ""
var _near: Node3D              ## the cut stones, while they are loaded
var _loading := false
var _far: Array[MeshInstance3D] = []
const STREAM_AHEAD := 75.0     ## metres before the stones draw that they start loading
var village: Village
## Rooms are furnished the first time you come near (keeps memory down on phones).
var furnished := false
## The upper storey's rooms ({root, light, name}), furnished with the rest.
var upper_rooms: Array = []
## Light only the storey you are on (its floors are closed; Valcourt's foyer is open to both).
var lamps_by_storey := false
## Top of the courtyard stair, outside the upper storey's door (local, at upper floor height).
const UP_DOOR_Z := 0.8
const FURNISH_AT := 120.0


func setup_chateau(world_data: WorldData, entry: Dictionary, v: Village) -> void:
	data = world_data
	info = entry
	village = v
	moat = entry.moat
	isle = float(moat.level) + 1.9
	position = Vector3(entry.x, 0.0, entry.z)
	rotation.y = float(entry.rot)
	lamps_by_storey = true
	_chateau_materials()
	var c := Vector2(entry.x, entry.z)
	data.add_floor(c, rotation.y, Vector2(ISLE_W, ISLE_D), isle)
	_model(MODEL)
	_island()
	_ranges()
	_upper_storey()
	_towers_c()
	_gatehouse_c()
	_courtyard()
	_bridge()
	_moat_dressing()
	_commit()


func _process(delta: float) -> void:
	if not furnished and player and player.global_position.distance_to(global_position) < FURNISH_AT:
		furnish()
	super._process(delta)
	if _check == 0.5:   # (Fortress just looked: the same check for the stones and the upper floor)
		_stream()
		var up := player.global_position.y > isle + H1 * 0.6
		for e in upper_rooms:
			e.light.visible = (e.root as Node3D).global_position.distance_to(player.global_position) < 30.0 and (up or not lamps_by_storey)
		if up and lamps_by_storey:
			for e in rooms:
				e.light.visible = false


func set_night(amount: float) -> void:
	super.set_night(amount)
	window_mat.emission_energy_multiplier = lerpf(0.0, 2.2, amount)
	if m.has("model_day"):
		m.model_day.emission_energy_multiplier = lerpf(0.75, 0.02, amount)


## Real slates when installed; until then the clay tiles tinted `clay_tint`.
static func slate_mat(clay_tint: Color) -> StandardMaterial3D:
	if ResourceLoader.exists(Structures.TEX + "roof_slates_02/albedo.jpg"):
		return Structures.tex_mat("roof_slates_02", Color(0.85, 0.9, 1.0), 0.7, 0.55)
	return Structures.tex_mat("clay_roof_tiles_02", clay_tint, 0.7, 0.55)


func _chateau_materials() -> void:
	# Coursed ashlar walls, slate-hung dressings (older brick until the new sets arrive).
	m.stone = Structures.tex_mat_any(["medieval_blocks_03", "castle_brick_07"], Color(0.86, 0.86, 0.84), 0.35)
	m.dressed = Structures.tex_mat_any(["castle_wall_slates", "castle_brick_07"], Color(0.98, 0.98, 0.97), 0.6)
	m.pave = Structures.tex_mat("cobblestone_floor_05", Color(0.9, 0.87, 0.8), 0.4)
	m.plaster = Structures.tex_mat_any(["white_plaster_rough_01", "plastered_stone_wall"], Color(1.05, 0.98, 0.86), 0.35)
	m.slate = slate_mat(Color(0.22, 0.3, 0.42))
	m.planks = Structures.tex_mat_any(["herringbone_parquet", "wood_planks", "weathered_brown_planks"], Color(0.78, 0.6, 0.44), 0.6)
	m.timber = Structures.tex_mat_any(["dark_wooden_planks", "weathered_brown_planks"], Color(0.42, 0.3, 0.2), 0.9)
	m.copper = Structures.plain(Color(0.55, 0.38, 0.22), 0.4, 0.6)
	m.water = Structures.plain(Color(0.18, 0.3, 0.32), 0.05)
	m.leaf = Structures.plain(Color(0.2, 0.38, 0.16), 0.9)
	m.lily = Structures.plain(Color(0.24, 0.44, 0.18), 0.8)
	m.bloom = Structures.plain(Color(0.98, 0.86, 0.9), 0.7)
	m.wood = m.timber
	m.gold = Structures.plain(Color(0.3, 0.28, 0.26), 0.4, 0.8)
	window_mat = StandardMaterial3D.new()
	window_mat.albedo_color = Color(0.5, 0.58, 0.62)
	window_mat.roughness = 0.15
	window_mat.emission_enabled = true
	window_mat.emission = Color(1.0, 0.72, 0.4)
	window_mat.emission_energy_multiplier = 0.0
	m.glass = window_mat
	lantern_mat = StandardMaterial3D.new()
	lantern_mat.albedo_color = Color(0.95, 0.85, 0.6)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.75, 0.4)
	m.lantern = lantern_mat


## Local point at island height + y.
func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, isle + y, z)


# ---------- The Blender model ----------

## Places a building's model: its plain distant version now (<path>_far.glb), and
## the cut stones (path) whenever the player is near enough to see them (_stream).
func _model(path: String) -> void:
	window_mat.albedo_color = Color(0.2, 0.26, 0.31)   # dark old glass behind the leads
	_near_path = path
	_dress((load(path.replace(".glb", "_far.glb")) as PackedScene).instantiate())
	_show_far(false)


## Each object is named <chunk>_<near|far>_<material slot>. The cut stones draw while
## you are near that chunk and the plain set beyond; that plain set also throws the
## shadows at every distance (far cheaper than 200,000 triangles in each shadow map).
func _dress(model: Node3D) -> void:
	model.position.y = isle
	add_child(model)
	var near := _near_range()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := str(mi.name).split("_")
		_parts.get_or_add(part[0], []).append(mi)
		mi.material_override = _slot_material(part[2], part[1] == "far")
		mi.set_meta("model", true)   # (so that Quality.merge_static leaves it whole)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part[0].begins_with("Kerb"):
			mi.visible = false   # pieces for _moat_dressing
		elif part[0].begins_with("In"):
			mi.layers = UPPER if part[0].begins_with("InUpper") else GROUND
			mi.visibility_range_end = near * 0.7
		elif part[1] == "near":
			mi.layers = OUTSIDE
			mi.visibility_range_end = near + 6.0
			mi.visibility_range_end_margin = 3.0
		else:
			if part[2] != "glass":
				var shade: MeshInstance3D = mi.duplicate()
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				model.add_child(shade)
				_parts[part[0]].append(shade)
			mi.layers = OUTSIDE
			_far.append(mi)


func _near_range() -> float:
	return NEAR_MOBILE if OS.has_feature("mobile") or "--mobile" in OS.get_cmdline_user_args() else NEAR


## The plain set: everywhere while it stands alone, only past the near range when
## the cut stones are there (they overlap a little: it lies just inside the stones).
func _show_far(with_near: bool) -> void:
	for mi in _far:
		mi.visibility_range_begin = _near_range() - 3.0 if with_near else 0.0
		mi.visibility_range_begin_margin = 3.0 if with_near else 0.0


## Brings the cut stones in (loading in the background) as the player comes near,
## and lets them go again behind him: two palaces' worth is too much for a phone.
func _stream() -> void:
	if _near_path == "" or player == null:
		return
	var d := player.global_position.distance_to(global_position)
	var reach := _near_range() + STREAM_AHEAD
	if _near == null and d < reach:
		if not _loading:
			_loading = ResourceLoader.load_threaded_request(_near_path) == OK
		# At the door already (fast travel, a saved game): wait for it.
		if _loading and (d < STREAM_AHEAD or ResourceLoader.load_threaded_get_status(_near_path) == ResourceLoader.THREAD_LOAD_LOADED):
			_loading = false
			_near = (ResourceLoader.load_threaded_get(_near_path) as PackedScene).instantiate()
			_dress(_near)
			_lean()
			_show_far(true)
	elif _near and d > reach + 60.0:
		for chunk in _parts:
			_parts[chunk] = _parts[chunk].filter(func(mi: Node) -> bool: return not _near.is_ancestor_of(mi))
		_near.queue_free()
		_near = null
		_show_far(false)


## The game's material for one of the model's slots. The model's vertex colours
## carry each stone's tone, the weathering and the shade in the joints.
func _slot_material(slot: String, far: bool) -> Material:
	var key := "far_" + slot if far and slot == "stone" else "model_" + slot
	if m.has(key):
		return m[key]
	var mat: StandardMaterial3D
	match slot:
		"ashlar":
			mat = Structures.tex_mat_any(["medieval_wall_01", "plastered_stone_wall"], ashlar_tint, 0.45, 0.92).duplicate()
		"slate":   # laid by the model's UVs, in metres, so the courses follow each slope
			mat = (m.slate as StandardMaterial3D).duplicate()
			mat.uv1_triplanar = false
			mat.uv1_world_triplanar = false
			mat.uv1_scale = Vector3.ONE / 3.42
			mat.albedo_color = Color(0.72, 0.8, 0.9)
		"timber":
			mat = (m.timber as StandardMaterial3D).duplicate()
			mat.albedo_color = Color(0.8, 0.66, 0.52)
		"metal":
			mat = Structures.plain(Color.WHITE, 0.45, 0.55).duplicate()
		"leaf":
			mat = Structures.tex_mat("leafy_grass", Color(0.95, 1.0, 0.85), 1.1, 0.95).duplicate()
		"day":   # a window seen from the room: the sky behind it (set_night dims it)
			mat = StandardMaterial3D.new()
			mat.albedo_color = Color(0.1, 0.12, 0.15)
			mat.emission_enabled = true
			mat.emission = Color(0.66, 0.78, 0.9)
			mat.emission_energy_multiplier = 0.75
		"paint":
			mat = Structures.plain(Color.WHITE, 0.9).duplicate()
		"glass", "lantern", "water":
			return m[slot]
		_:
			mat = (m[slot] as StandardMaterial3D).duplicate()
	if key == "far_stone":
		mat.albedo_color = Color(1.16, 1.12, 1.06)
	mat.vertex_color_use_as_albedo = true
	m[key] = mat
	return mat


## Draws many copies of one piece of the model: [[transform, colour], ...].
func _stack(piece: String, copies: Array) -> void:
	var src: MeshInstance3D = _parts[piece][0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = src.mesh
	mm.instance_count = copies.size()
	for k in copies.size():
		mm.set_instance_transform(k, copies[k][0])
		mm.set_instance_color(k, copies[k][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = src.material_override
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Commits what was just built as rooms' insides: not drawn from where the plain set stands in.
func _indoors(layer: int) -> void:
	var from := get_child_count()
	_commit()
	for k in range(from, get_child_count()):
		var g := get_child(k) as GeometryInstance3D
		g.layers = layer
		g.visibility_range_end = _near_range() + 6.0


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, solid := false) -> void:
	if not _shell:
		super._box(size, pos, mat, rot, solid)
	elif solid:
		Structures.collider(self, size, pos, rot)


# ---------- The island and the ranges ----------

func _island() -> void:
	var bottom := float(moat.carve.floor) - 0.5
	var h := isle - bottom
	_shell = true
	_box(Vector3(ISLE_W, h, ISLE_D), Vector3(0, bottom + h * 0.5, 0), m.dressed, Vector3.ZERO, true)
	_shell = false
	_box(Vector3(ISLE_W - 0.2, 0.2, ISLE_D - 0.2), _p(0, -0.09, 0), m.pave)
	# The water stair at the back, for swimmers: a ramp over its steps.
	var level := float(moat.level)
	var ramp := Structures.collider(self, Vector3(3.0, 0.1, 4.0), Vector3(0, (level + isle) * 0.5 - 0.15, -ISLE_D * 0.5 - 1.6), Vector3(-atan2(isle - level, 3.6), 0, 0))
	ramp.set_meta("walkable", true)


## A ground-storey wall from a to b (local xz) with openings: [[t along, width, height]].
func _cwall(a: Vector2, b: Vector2, holes := [], h := H1, y0 := 0.0, mat: Material = null) -> void:
	var wm: Material = mat if mat else m.stone
	var len := a.distance_to(b)
	var dir := (b - a) / len
	var yaw := atan2(dir.x, dir.y) - PI * 0.5
	var cuts := [0.0]
	for hole in holes:
		cuts.append_array([hole[0] - hole[1] * 0.5, hole[0] + hole[1] * 0.5])
	cuts.append(len)
	for k in range(0, cuts.size(), 2):
		var s: float = cuts[k + 1] - cuts[k]
		if s > 0.01:
			var mid: Vector2 = a + dir * (cuts[k] + s * 0.5)
			_box(Vector3(s, h, T), _p(mid.x, y0 + h * 0.5, mid.y), wm, Vector3(0, yaw, 0), true)
	for hole in holes:
		var mid: Vector2 = a + dir * float(hole[0])
		var top := h - float(hole[2])
		_box(Vector3(hole[1], top, T), _p(mid.x, y0 + hole[2] + top * 0.5, mid.y), wm, Vector3(0, yaw, 0), true)
		_box(Vector3(hole[1] + 0.5, 0.35, T + 0.12), _p(mid.x, y0 + hole[2] + 0.17, mid.y), m.dressed, Vector3(0, yaw, 0))


func _ranges() -> void:
	var hw := W * 0.5
	var hd := D * 0.5
	var ix := hw - R      # courtyard half width (13)
	var iz := hd - R      # courtyard half depth (9)
	var tr := TOWER_R
	_shell = true
	# Outer walls (they stop at the towers).
	for z in [-hd, hd]:
		_cwall(Vector2(-hw + tr, z), Vector2(hw - tr, z), [[hw - tr, GATE.x, GATE.y]] if z > 0 else [])
	for x in [-hw, hw]:
		_cwall(Vector2(x, -hd + tr), Vector2(x, hd - tr))
	# Courtyard walls with the room doorways (see ROOMS) and the gate passage.
	_cwall(Vector2(-ix, -iz), Vector2(ix, -iz), [[ix - 9.0, DOOR.x, DOOR.y], [ix - 0.5, DOOR.x, DOOR.y], [ix + 8.5, DOOR.x, DOOR.y]])
	_cwall(Vector2(-ix, iz), Vector2(ix, iz), [[ix - 7.0, DOOR.x, DOOR.y], [ix, GATE.x, GATE.y], [ix + 7.0, DOOR.x, DOOR.y]])
	_cwall(Vector2(-ix, -iz), Vector2(-ix, iz), [[iz, DOOR.x, DOOR.y]])
	_cwall(Vector2(ix, -iz), Vector2(ix, iz), [[iz, DOOR.x, DOOR.y]])
	_shell = false
	# Partitions between rooms. Each is its own mesh: only so many lamps reach one mesh on phones.
	_commit()
	for s in [-1.0, 1.0]:
		for ab in [[Vector2(s * hw, -iz), Vector2(s * ix, -iz)], [Vector2(s * hw, iz), Vector2(s * ix, iz)], [Vector2(s * 2.3, iz), Vector2(s * 2.3, hd)]]:
			_cwall(ab[0], ab[1])
			_indoors(GROUND)
	for x in [-5.0, 4.0]:
		_cwall(Vector2(x, -hd), Vector2(x, -iz))
		_indoors(GROUND)


## The upper storey: one ring of floor over all four ranges, plaster walls set
## in under the timber framing (outside and to the courtyard), plaster ceilings
## under the roofs, and the courtyard stair: a stone flight along the west
## range up to a landing at the upper door (the ground-floor door is under it).
func _upper_storey() -> void:
	var hw := W * 0.5
	var hd := D * 0.5
	var ix := hw - R
	var iz := hd - R
	for r in [Rect2(-hw, -hd, hw - 5.0, R), Rect2(-5.0, -hd, 9.0, R), Rect2(4.0, -hd, hw - 4.0, R), Rect2(-hw, iz, hw, R), Rect2(0, iz, hw, R), Rect2(-hw, -iz, R, iz * 2.0), Rect2(ix, -iz, R, iz * 2.0)]:
		var c: Vector2 = r.get_center()
		_box(Vector3(r.size.x, 0.3, r.size.y), _p(c.x, H1 - 0.1, c.y), m.planks, Vector3.ZERO, true)
		_box(Vector3(r.size.x, 0.06, r.size.y), _p(c.x, H1 + H2 - 0.03, c.y), m.plaster)
		_indoors(UPPER)
		_box(Vector3(r.size.x, 0.04, r.size.y), _p(c.x, H1 - 0.27, c.y), m.planks)   # its underside, lit by the rooms below
		_indoors(GROUND)
	_shell = true
	var o := T * 0.5
	_cwall(Vector2(-hw + o, -hd), Vector2(-hw + o, hd), [], H2, H1, m.plaster)
	_cwall(Vector2(hw - o, -hd), Vector2(hw - o, hd), [], H2, H1, m.plaster)
	_cwall(Vector2(-hw, -hd + o), Vector2(hw, -hd + o), [], H2, H1, m.plaster)
	_cwall(Vector2(-hw, hd - o), Vector2(hw, hd - o), [], H2, H1, m.plaster)
	_cwall(Vector2(-ix - o, -iz - T), Vector2(-ix - o, iz + T), [[UP_DOOR_Z + iz + T, 1.4, 2.5]], H2, H1, m.plaster)
	_cwall(Vector2(ix + o, -iz - T), Vector2(ix + o, iz + T), [], H2, H1, m.plaster)
	_cwall(Vector2(-ix, -iz - o), Vector2(ix, -iz - o), [], H2, H1, m.plaster)
	_cwall(Vector2(-ix, iz + o), Vector2(ix, iz + o), [], H2, H1, m.plaster)
	# The courtyard stair: from the foot (south) up to the landing by the door.
	var sw := 1.3
	var x := -ix + sw * 0.5 + 0.05
	var z_top := UP_DOOR_Z + 0.8
	var z_foot := z_top + 5.8   # (leaves room to step on at the foot, before the south range)
	var run := z_foot - z_top
	var ang := atan2(H1, run)
	var slope := sqrt(run * run + H1 * H1)
	var ramp := Structures.collider(self, Vector3(sw, 0.1, slope + 1.0), _p(x, H1 * 0.5 - 0.06 - sin(ang) * 0.5, (z_top + z_foot) * 0.5 + cos(ang) * 0.5), Vector3(ang, 0, 0))
	ramp.set_meta("walkable", true)
	var lz := (UP_DOOR_Z - 0.9 + z_top) * 0.5
	var ld := z_top - (UP_DOOR_Z - 0.9)
	_box(Vector3(sw + 0.05, 0.3, ld), _p(x, H1 - 0.15, lz), m.dressed, Vector3.ZERO, true)
	# A stone parapet on the open side; the landing's end is open to the door only.
	var px := x + sw * 0.5 + 0.12
	_box(Vector3(0.25, 0.9, slope), _p(px, H1 * 0.5 + 0.45, (z_top + z_foot) * 0.5), m.dressed, Vector3(ang, 0, 0), true)
	_box(Vector3(0.25, 0.9, ld + 0.25), _p(px, H1 + 0.45, lz - 0.12), m.dressed, Vector3.ZERO, true)
	_box(Vector3(sw + 0.3, 0.9, 0.25), _p(x + 0.12, H1 + 0.45, UP_DOOR_Z - 1.0), m.dressed, Vector3.ZERO, true)
	_shell = false


# ---------- Towers and gatehouse ----------

func _towers_c() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector2(sx * W * 0.5, sz * D * 0.5)
			# Ground storey: an arc of wall outside the ranges, open to the corner room.
			_shell = true
			var n := 16
			for k in n:
				var a0 := TAU * k / n
				var a1 := TAU * (k + 1) / n
				var mid := c + Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * TOWER_R
				if absf(mid.x) < W * 0.5 - 0.2 and absf(mid.y) < D * 0.5 - 0.2:
					continue
				_cwall(c + Vector2(cos(a0), sin(a0)) * TOWER_R, c + Vector2(cos(a1), sin(a1)) * TOWER_R)
			_shell = false
			_cyl(TOWER_R + 0.15, TOWER_R + 0.15, 0.3, _p(c.x, 0.03, c.y), m.planks, 16)
			var up := TOWER_H - H1
			var body := StaticBody3D.new()
			var col := CollisionShape3D.new()
			col.shape = CylinderShape3D.new()
			(col.shape as CylinderShape3D).radius = TOWER_R + 0.35
			(col.shape as CylinderShape3D).height = up
			body.add_child(col)
			body.position = _p(c.x, H1 + up * 0.5, c.y)
			add_child(body)
			# Spiral stair round a newel in the bay (scenery: the upper floors are closed).
			var inward := Vector2(-sx, -sz).normalized()
			var nc := c + inward * 1.2
			_cyl(0.25, 0.25, H1, _p(nc.x, H1 * 0.5, nc.y), m.dressed, 8)
			for k in 12:
				var a := atan2(sz, sx) + PI * 0.5 + k * TAU / 12.0
				var sp := nc + Vector2(cos(a), sin(a)) * 0.9
				_box(Vector3(1.4, 0.16, 0.55), _p(sp.x, 0.3 + k * 0.36, sp.y), m.dressed, Vector3(0, -a, 0))


func _gatehouse_c() -> void:
	var z0 := D * 0.5
	var z1 := ISLE_D * 0.5
	var dz := z1 - z0
	var tall := 9.5
	var top := tall - GATE.y
	_shell = true
	for s in [-1.0, 1.0]:
		_box(Vector3(2.7, tall, dz), _p(s * (GATE.x * 0.5 + 1.35), tall * 0.5, z0 + dz * 0.5), m.stone, Vector3.ZERO, true)
	_box(Vector3(GATE.x, top, dz), _p(0, GATE.y + top * 0.5, z0 + dz * 0.5), m.stone, Vector3.ZERO, true)
	# The half-timbered storey over it.
	_box(Vector3(GATE.x + 5.4, 3.6, dz + 4.0), _p(0, tall + 1.8, z0 + dz * 0.5 - 1.5), m.plaster, Vector3.ZERO, true)
	_shell = false
	_light(_p(0, 3.2, z1 + 1.5), 12.0)


# ---------- Courtyard, bridge and moat ----------

func _courtyard() -> void:
	Structures.collider(self, Vector3(4.6, 0.7, 4.6), _p(0, 0.35, 0))   # the fountain
	for sx in [-1.0, 1.0]:   # the hedges
		for sz in [-1.0, 1.0]:
			Structures.collider(self, Vector3(3.6, 0.7, 2.2), _p(sx * 9.0, 0.35, sz * 5.5))
	_light(_p(0, 3.0, 2.0), 14.0)


func _bridge() -> void:
	var z0 := ISLE_D * 0.5
	var z1 := float(moat.radius) + 2.5
	var bank := to_global(Vector3(0, 0, z1 + 1.0))
	var y1 := data.terrain_height(bank.x, bank.z)
	var len := z1 - z0
	var mid := (z0 + z1) * 0.5
	var ym := (isle + y1) * 0.5
	var tilt := atan2(y1 - isle, len)
	var deck := Structures.collider(self, Vector3(GATE.x + 0.4, 0.3, len + 1.0), Vector3(0, ym - 0.15, mid), Vector3(-tilt, 0, 0))
	deck.set_meta("walkable", true)
	_shell = true
	for s in [-1.0, 1.0]:
		_box(Vector3(0.45, 0.9, len + 0.6), Vector3(s * (GATE.x * 0.5 + 0.4), ym + 0.45, mid), m.dressed, Vector3(-tilt, 0, 0), true)
	# Two piers standing in the water.
	var level := float(moat.level)
	for k in 2:
		_box(Vector3(GATE.x + 1.2, 5.0, 1.5), Vector3(0, level - 2.1, z0 + len * (0.33 + 0.34 * k)), m.dressed, Vector3.ZERO, true)
	_shell = false
	_bridge_rise = (y1 - isle) / len
	_lean()


## The model's bridge is level: leans it up to the bank.
func _lean() -> void:
	var k := _bridge_rise
	for mi: Node3D in _parts.get("Bridge", []):
		mi.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.UP, Vector3(0, k, 1)), Vector3(0, -k * ISLE_D * 0.5, 0))


func _moat_dressing() -> void:
	var r := float(moat.radius)
	var level := float(moat.level)
	var g := _rng("moat")
	# The moat's outer wall, scenery: courses of the modelled pieces stacked up to the bank.
	const N := 56
	const COURSE := 0.5
	var rows := [[], [], []]   # [transform, colour] for each of the three pieces
	var back := []
	var coping := []
	for k in N:
		var a := TAU * (k + 0.5) / N
		var p := Vector2(sin(a), cos(a)) * (r + 0.4)
		if absf(p.x) < GATE.x and p.y > 0.0:
			continue
		var gp := to_global(Vector3(p.x, 0, p.y))
		var count := ceili((maxf(data.terrain_height(gp.x, gp.z) + 0.2, level + 0.6) - level) / COURSE)
		var turn := Basis(Vector3.UP, a)
		for j in range(-2, count):
			var wet := Color(0.3, 0.38, 0.22) if j < 0 else (Color(0.62, 0.66, 0.5) if j == 0 else Color.WHITE * g.randf_range(0.72, 0.9))
			rows[g.randi() % 3].append([Transform3D(turn, Vector3(p.x, level + j * COURSE, p.y)), wet])
		for j in range(count - 2, count):
			back.append([Transform3D(turn, Vector3(p.x, level + j * COURSE, p.y)), Color(0.78, 0.78, 0.76)])
		coping.append([Transform3D(turn, Vector3(p.x, level + count * COURSE + 0.08, p.y)), Color(0.82, 0.82, 0.8)])
	for k in 3:
		_stack("Kerb%d" % k, rows[k])
	_stack("KerbBack", back)
	_stack("KerbTop", coping)
	# Lily pads and their flowers on the still water round the island.
	for k in 70:
		var a := g.randf() * TAU
		var d := g.randf_range(ISLE_W * 0.5 + 1.5, r - 2.0)
		var p := Vector2(sin(a), cos(a)) * d
		if absf(p.x) < 4.0 and p.y > 0.0:
			continue
		if absf(p.x) < ISLE_W * 0.5 + 0.8 and absf(p.y) < ISLE_D * 0.5 + 0.8:
			continue
		_cyl(g.randf_range(0.35, 0.7), g.randf_range(0.35, 0.7), 0.02, Vector3(p.x, level + 0.03, p.y), m.lily, 8)
		if k % 5 == 0:
			_ball(0.12, Vector3(p.x, level + 0.1, p.y), m.bloom, Vector3(1, 0.6, 1))


# ---------- Rooms ----------

## The ground floor rooms, as in the floor plan: [name, kind, centre, yaw, width, depth, door x].
## Width runs along the doorway wall; the doorway faces the room's +z.
func _room_defs() -> Array:
	var hw := W * 0.5
	var hd := D * 0.5
	var iz := hd - R
	return [
		["Great Hall", "hall", Vector2(-12.5, -hd + R * 0.5), 0.0, 15.0 - T, R - T, 3.5],
		["Kitchen", "kitchen", Vector2(-0.5, -hd + R * 0.5), 0.0, 9.0 - T, R - T, 0.0],
		["Chapel", "chapel", Vector2(12.0, -hd + R * 0.5), 0.0, 16.0 - T, R - T, -3.5],
		["Armory", "armory", Vector2(-hw + R * 0.5, 0), PI * 0.5, iz * 2.0 - T, R - T, 0.0],
		["Stores", "stores", Vector2(hw - R * 0.5, 0), -PI * 0.5, iz * 2.0 - T, R - T, 0.0],
		["Guardroom", "guard", Vector2(-(hw + 2.3) * 0.5, hd - R * 0.5), PI, hw - 2.3 - T, R - T, 7.0 - (hw + 2.3) * 0.5],
		["Guest Chambers", "guest", Vector2((hw + 2.3) * 0.5, hd - R * 0.5), PI, hw - 2.3 - T, R - T, (hw + 2.3) * 0.5 - 7.0],
	]


## Builds, lights and furnishes the rooms (once).
func furnish() -> void:
	if furnished:
		return
	furnished = true
	Furniture.grand = true   # the carved Blender beds, chairs, tables and chandeliers
	var wood := Structures.tex_mat_any(["dark_wooden_planks", "weathered_brown_planks"], Color(0.62, 0.44, 0.3), 0.9)
	for d in _room_defs():
		var root := Node3D.new()
		root.name = "Room_" + str(d[1])
		root.position = _p(d[2].x, 0.06, d[2].y)
		root.rotation.y = d[3]
		add_child(root)
		var bw: float = d[4]
		var bd: float = d[5]
		Structures.box(root, Vector3(bw, 0.06, bd), Vector3(0, -0.03, 0), m.planks)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.55)
		l.omni_range = maxf(bw, bd) * 0.85
		l.omni_attenuation = 0.6
		l.position = Vector3(0, H1 - 1.0, 0)
		l.visible = false
		root.add_child(l)
		rooms.append({"root": root, "light": l, "name": d[0], "door": Vector3(d[6], 0, bd * 0.5)})
		match str(d[1]):
			"hall":
				Furniture.table(root, Vector3(-1.5, 0, 0.2), 0.0, wood, 0, true, 3.2)
				Furniture.chair(root, Vector3(-4.7, 0, 0.2), PI * 0.5, wood, 1.1)
				Furniture.fireplace(root, Vector3(-bw * 0.5 + 1.0, 0, -0.5), PI * 0.5, village)
				Furniture.rug(root, Vector3(-1.5, 0, 0.2), Vector2(7.5, 2.6), Color(0.45, 0.1, 0.12))
				for x in [-4.0, 0.5]:
					Furniture.chandelier(root, Vector3(x, 3.4, 0.2), 0.8)
				for x in [-5.0, -2.0, 1.0]:
					Furniture.banner(root, Vector3(x, 2.9, -bd * 0.5 + 0.05), Color(0.12, 0.2, 0.45) if x != -2.0 else Color(0.8, 0.66, 0.3))
				Furniture.shelf(root, Vector3(bw * 0.5 - 0.4, 0, -1.6), -PI * 0.5, wood, _rng("hall"), "books")
			"kitchen":
				Furniture.fireplace(root, Vector3(0, 0, -bd * 0.5 + 0.4), 0.0, village)
				Furniture.counter(root, Vector3(-bw * 0.5 + 0.5, 0, 0), PI * 0.5, 3.0, wood)
				Furniture.table(root, Vector3(1.6, 0, 0.6), 0.0, wood, 0, true, 1.2)
				Furniture.shelf(root, Vector3(bw * 0.5 - 0.35, 0, -1.2), -PI * 0.5, wood, _rng("kitchen_c"), "jars")
				Furniture.keg(root, Vector3(bw * 0.5 - 0.6, 0, 1.6))
				Structures.barrel(root, Vector3(-bw * 0.5 + 0.6, 0, -bd * 0.5 + 0.6))
				Furniture.usable(root, Vector3(-bw * 0.5 + 0.6, 0, -bd * 0.5 + 0.6), 0.0, "Search the barrel", "barrel", 1.2)
			"chapel":
				var altar := -bw * 0.5 + 1.2
				Structures.box(root, Vector3(1.0, 1.0, 2.2), Vector3(altar, 0.5, 0), Structures.plain(Color(0.92, 0.9, 0.85), 0.5), Vector3.ZERO, true)
				Structures.box(root, Vector3(1.05, 0.06, 2.3), Vector3(altar, 1.03, 0), Structures.plain(Color(0.75, 0.6, 0.25), 0.4, 0.6))
				for z in [-1.4, 1.4]:
					Furniture.candles(root, Vector3(altar + 0.3, 0, z), 3)
				for k in 4:
					for z in [-1.4, 1.2]:
						Furniture.pew(root, Vector3(altar + 3.8 + k * 1.6, 0, z), -PI * 0.5, 1.8, wood)
				Furniture.banner(root, Vector3(altar, 2.9, -bd * 0.5 + 0.05), Color(0.85, 0.82, 0.7))
			"armory":
				for x in [-6.0, -3.0, 3.0, 6.0]:
					Furniture.tool_rack(root, Vector3(x, 1.8, -bd * 0.5 + 0.1))
				Furniture.anvil(root, Vector3(-5.0, 0, 0.5))
				Furniture.workbench(root, Vector3(5.0, 0, 0.2), 0.0, wood)
				for x in [-1.8, 1.8]:
					Furniture.chest(root, Vector3(x, 0, -bd * 0.5 + 0.7), 0.0, wood)
					Furniture.usable(root, Vector3(x, 0, -bd * 0.5 + 0.7), 0.0, "Search the chest", "crate", 1.3)
				Furniture.banner(root, Vector3(0, 3.0, -bd * 0.5 + 0.05), Color(0.12, 0.2, 0.45))
			"stores":
				var g := _rng("stores")
				for k in 5:
					var p := Vector3(-6.5 + k * 2.6, 0, -bd * 0.5 + 0.7)
					if k % 2 == 0:
						Structures.barrel(root, p)
						Furniture.usable(root, p, 0.0, "Search the barrel", "barrel", 1.2)
					else:
						Structures.crate(root, p, 0.3, 0.8)
						Furniture.usable(root, p, 0.0, "Search the crate", "crate", 1.2)
				Furniture.shelf(root, Vector3(-bw * 0.5 + 0.4, 0, 0.6), PI * 0.5, wood, g, "pots")
				Furniture.shelf(root, Vector3(bw * 0.5 - 0.4, 0, 0.6), -PI * 0.5, wood, g, "bottles")
				Furniture.keg(root, Vector3(-4.0, 0, 1.4))
				Furniture.keg(root, Vector3(4.0, 0, 1.4))
			"guard":
				Furniture.table(root, Vector3(-2.0, 0, -0.3), 0.0, wood, 4)
				Furniture.tool_rack(root, Vector3(2.5, 1.8, -bd * 0.5 + 0.1))
				Furniture.chest(root, Vector3(-bw * 0.5 + 1.0, 0, -bd * 0.5 + 0.7), 0.0, wood)
				Furniture.bed(root, Vector3(4.0, 0, -1.9), PI * 0.5, Color(0.35, 0.3, 0.22), wood, 1.0, "private")
				Furniture.candles(root, Vector3(-bw * 0.5 + 0.5, 0, 2.4), 1)
			"guest":
				Furniture.bed(root, Vector3(-4.6, 0, -1.9), 0.0, Color(0.15, 0.25, 0.5), wood, 1.2)
				Furniture.bed(root, Vector3(-2.2, 0, -1.9), 0.0, Color(0.5, 0.16, 0.18), wood, 1.2)
				Furniture.fireplace(root, Vector3(bw * 0.5 - 0.7, 0, -0.4), -PI * 0.5, village)
				Furniture.table(root, Vector3(2.0, 0, 0.4), 0.0, wood, 2)
				Furniture.chest(root, Vector3(-0.4, 0, -bd * 0.5 + 0.6), 0.0, wood)
				Furniture.rug(root, Vector3(2.0, 0, 0.3), Vector2(3.0, 2.0), Color(0.2, 0.3, 0.5))
				Furniture.shelf(root, Vector3(5.0, 0, -bd * 0.5 + 0.35), 0.0, wood, _rng("guest"), "books")
	_furnish_upper(wood)
	Furniture.grand = false
	_aim_lamps()


## The rooms' lamps leave the outside alone (and the other storey, where its floors are closed).
func _aim_lamps() -> void:
	for e in rooms + upper_rooms:
		for l: OmniLight3D in (e.root as Node3D).find_children("*", "OmniLight3D", true, false):
			l.light_cull_mask &= ~OUTSIDE
			if lamps_by_storey:
				l.light_cull_mask &= ~(GROUND if e in upper_rooms else UPPER)


## A room of the upper storey: a node at floor height over a range's centre, and its lamp.
func _upper_room(name: String, c: Vector2, reach: float, y := H1, tall := H2) -> Node3D:
	var root := Node3D.new()
	root.name = "Upper_" + name.replace(" ", "_").replace("'", "")
	root.position = _p(c.x, y + 0.05, c.y)
	add_child(root)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.58)
	l.omni_range = reach
	l.omni_attenuation = 0.6
	l.position = Vector3(0, tall - 1.0, 0)
	l.visible = false
	root.add_child(l)
	upper_rooms.append({"root": root, "light": l, "name": name})
	return root


## The upper storey: the Long Gallery over the hall range, the bedchambers over
## the gate range, a study in the west range (by the stair door) and the
## wardrobe room in the east. Corners stay clear for the towers.
func _furnish_upper(wood: Material) -> void:
	var hd := D * 0.5
	var hw := W * 0.5
	var g := _rng("upper")
	var n := _upper_room("Long Gallery", Vector2(0, -hd + R * 0.5), 22.0)
	Furniture.rug(n, Vector3(0, 0, 0), Vector2(24.0, 1.6), Color(0.45, 0.1, 0.12))
	for x in [-9.0, -3.0, 3.0, 9.0]:
		Furniture.pew(n, Vector3(x, 0, 1.9), PI, 2.2, wood)
		Furniture.banner(n, Vector3(x, 2.0, -2.75), Color(0.12, 0.2, 0.45) if int(x) % 2 != 0 else Color(0.8, 0.66, 0.3))
	for x in [-8.0, 0.0, 8.0]:
		Furniture.chandelier(n, Vector3(x, H2 - 0.7, 0), 0.7)
	var b := _upper_room("Bedchambers", Vector2(0, hd - R * 0.5), 22.0)
	for x in [-8.0, 8.0]:
		Furniture.bed(b, Vector3(x, 0, 1.6), PI, Color(0.15, 0.25, 0.5) if x < 0 else Color(0.5, 0.16, 0.18), wood, 1.2)
		Furniture.chest(b, Vector3(x, 0, -2.1), 0.0, wood)
		Furniture.rug(b, Vector3(x, 0, 0.2), Vector2(2.6, 1.8), Color(0.3, 0.25, 0.45))
	Furniture.fireplace(b, Vector3(0, 0, 2.4), PI, village)
	Furniture.table(b, Vector3(-3.0, 0, -0.6), 0.0, wood, 2)
	var st := _upper_room("Study", Vector2(-hw + R * 0.5, 0), 14.0)
	for z in [-6.5, -4.8]:
		Furniture.shelf(st, Vector3(-2.45, 0, z), PI * 0.5, wood, g, "books")
	Furniture.table(st, Vector3(0, 0, -4.5), 0.0, wood, 2)
	Furniture.chest(st, Vector3(-2.2, 0, 5.0), PI * 0.5, wood)
	Furniture.candles(st, Vector3(-2.3, 0, 3.6), 3)
	var wr := _upper_room("Wardrobe Room", Vector2(hw - R * 0.5, 0), 14.0)
	Furniture.bed(wr, Vector3(1.8, 0, -5.0), -PI * 0.5, Color(0.35, 0.3, 0.22), wood, 0.9)
	for z in [3.0, 5.0]:
		Furniture.chest(wr, Vector3(2.3, 0, z), -PI * 0.5, wood)
		Furniture.usable(wr, Vector3(2.3, 0, z), 0.0, "Search the chest", "crate", 1.3)
	Furniture.shelf(wr, Vector3(2.45, 0, -1.5), -PI * 0.5, wood, g, "cloth")
