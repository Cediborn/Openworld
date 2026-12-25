class_name StoneModel
extends Node3D
## A building cut stone by stone in Blender (tools/blender/stonework.py): its plain
## distant version, always there, and the cut stones, loaded only while you are near.
## The building's own script keeps the colliders, the rooms and the lamps.

## The cut stones have just come in (they are new nodes each time).
signal stones_in

const NEAR := 85.0        ## metres: the cut stones draw within this (phones: NEAR_MOBILE)
const NEAR_MOBILE := 48.0
const STREAM_AHEAD := 75.0     ## metres before the stones draw that they start loading
## Render layers, so that a room's lamps light that storey's rooms and not the
## walls outside.
const OUTSIDE := 1 << 10
const GROUND := 1 << 11
const UPPER := 1 << 12
## Closed rooms that the sun never reaches, although its shadows end 25 to 200 m from you.
const SUNLESS := 1 << 13

## Rooms inside (the In... chunks) draw this much of the near range.
## False while the world is loading (world.gd): the cut stones come in only once
## the boot is done, after the interiors and people they carry are set up.
static var may_stream := true

var indoor_range := 0.7
var ground_layer := GROUND     ## the layer of the rooms that are not InUpper...
## The model's objects by chunk (Gate, Bridge, TowerNE, Kerb0...).
var parts := {}
var _mats: Dictionary          ## the building's materials by name; the model's slots join them
var _tint: Color               ## of the dressed stone
var _near_path := ""
var _near: Node3D              ## the cut stones, while they are loaded
var _loading := false
var _far: Array[MeshInstance3D] = []


## Shows the plain distant version now (<path>_far.glb); call stream() now and then
## for the cut stones. mats: "stone", "slate", "timber", "glass", "lantern"... (slot_material).
func setup(path: String, mats: Dictionary, tint: Color) -> void:
	_near_path = path
	_mats = mats
	_tint = tint
	_mats["model_baked"] = _painted(path.trim_suffix(".glb"))
	_dress((Preloader.fetch(path.replace(".glb", "_far.glb")) as PackedScene).instantiate())
	_show_far(false)


## Each object is named <chunk>_<near|far>_<material slot>. The cut stones draw while
## you are near that chunk and the plain set beyond; that plain set also throws the
## shadows at every distance (far cheaper than 200,000 triangles in each shadow map).
func _dress(model: Node3D) -> void:
	add_child(model)
	var near := near_range()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := str(mi.name).split("_")
		parts.get_or_add(part[0], []).append(mi)
		mi.material_override = slot_material(_mats, part[2], part[1] == "far", _tint)
		mi.set_meta("model", true)   # (so that Quality.merge_static leaves it whole)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part[0].begins_with("Kerb"):
			mi.visible = false   # loose pieces for the building to stack (Chateau._moat_dressing)
		elif part[0].begins_with("In"):
			mi.layers = UPPER if part[0].begins_with("InUpper") else ground_layer
			mi.visibility_range_end = near * indoor_range
		elif part[1] == "near":
			mi.layers = OUTSIDE
			mi.visibility_range_end = near + 6.0
			mi.visibility_range_end_margin = 3.0
		else:
			if not part[2] in ["glass", "stain"]:
				var shade: MeshInstance3D = mi.duplicate()
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				model.add_child(shade)
				parts[part[0]].append(shade)
			mi.layers = OUTSIDE
			_far.append(mi)


## The plain version's one material: the stonework painted on (tools/blender/bake_far.py).
static func _painted(base: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.9
	if ResourceLoader.exists(base + "_far_albedo.png"):
		mat.albedo_texture = load(base + "_far_albedo.png")
		mat.albedo_color = Color(0.93, 0.925, 0.92)   # (the painting has no small shadows of its own)
		mat.emission_enabled = true
		mat.emission_texture = load(base + "_far_glow.png")
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color(1.0, 0.72, 0.4)
		mat.emission_energy_multiplier = 0.0
	return mat


## Lights the windows of the plain version (0 day, 1 night).
func set_night(amount: float) -> void:
	(_mats.model_baked as StandardMaterial3D).emission_energy_multiplier = 1.7 * amount


static func near_range() -> float:
	return NEAR_MOBILE if OS.has_feature("mobile") or "--mobile" in OS.get_cmdline_user_args() else NEAR


## The plain set: everywhere while it stands alone, only past the near range when
## the cut stones are there (they overlap a little: it lies just inside the stones).
func _show_far(with_near: bool) -> void:
	for mi in _far:
		mi.visibility_range_begin = near_range() - 3.0 if with_near else 0.0
		mi.visibility_range_begin_margin = 3.0 if with_near else 0.0


## Brings the cut stones in (loading in the background) as the player comes near,
## and lets them go again behind him: two palaces' worth is too much for a phone.
func stream(viewer: Vector3) -> void:
	if not may_stream:
		return
	var d := Vector2(viewer.x - global_position.x, viewer.z - global_position.z).length()
	var reach := near_range() + STREAM_AHEAD
	if _near == null and d < reach:
		# Through the Preloader: in the background on phones and PCs, directly in
		# headless runs (whose dummy renderer must not make meshes on two threads).
		if not _loading:
			Preloader.request(_near_path)
			_loading = true
		# At the door already (fast travel, a saved game): wait for it.
		if _loading and (d < STREAM_AHEAD or not Preloader.loading(_near_path)):
			_loading = false
			_near = (Preloader.fetch(_near_path) as PackedScene).instantiate()
			_dress(_near)
			stones_in.emit()
			_show_far(true)
	elif _near and d > reach + 60.0:
		for chunk in parts:
			parts[chunk] = parts[chunk].filter(func(mi: Node) -> bool: return not _near.is_ancestor_of(mi))
		_near.queue_free()
		_near = null
		_show_far(false)


## The game's material for one of the model's slots. The model's vertex colours
## carry each stone's tone, the weathering and the shade in the joints.
static func slot_material(m: Dictionary, slot: String, far: bool, ashlar_tint: Color) -> Material:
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
		"glass", "lantern", "water", "stain", "stainin":
			return m[slot]
		_:
			mat = (m[slot] as StandardMaterial3D).duplicate()
	if key == "far_stone":
		mat.albedo_color = Color(1.16, 1.12, 1.06)
	mat.vertex_color_use_as_albedo = true
	m[key] = mat
	return mat
