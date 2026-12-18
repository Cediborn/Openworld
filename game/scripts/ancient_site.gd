class_name AncientSite
extends Node3D
## A shrine, ruin or cave modelled in Blender (tools/blender/ancient_sites.py,
## assets/sites/ancient/<name>.glb), streamed in while you are near and
## dropped when you are far (so it costs no memory across the island). Each
## material slot of the model gets the project's textured, triplanar
## material (stone, moss, granite, snow, basalt, ash, rock...); the model
## carries its own collision (import hints). Caves also get a floor for
## people and creatures (WorldData), a dark interior (a reflection probe that
## sets the light inside) and a glow from their ice or crystals.

const DIR := "res://assets/sites/ancient/"
const NEAR := 230.0
const NEAR_MOBILE := 150.0

var site := ""
var mobile := false
var tint := Color.WHITE
var data: WorldData
var _model: Node3D
var _t := 0.0
var _floors_added := false
## Emitted when the model has come in (tests, and anything that hangs off it).
signal loaded


func setup(name: String, is_mobile: bool, world_data: WorldData = null, site_tint := Color.WHITE) -> void:
	site = name
	mobile = is_mobile
	data = world_data
	tint = site_tint
	_t = 0.0


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var cam := get_viewport().get_camera_3d()
	var from: Vector3 = cam.global_position if cam else global_position
	var d := from.distance_to(global_position)
	var near := NEAR_MOBILE if mobile else NEAR
	if d < near and _model == null:
		load_now()
	elif d > near + 40.0 and _model != null:
		_model.queue_free()
		_model = null


## Brings the model in now (also used by tests and screenshots).
func load_now() -> void:
	if _model:
		return
	var path := DIR + site + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("missing site model " + path)
		return
	_model = (load(path) as PackedScene).instantiate()
	add_child(_model)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var slot := str(mi.name).split("-")[0].rstrip("0123456789.")
		mi.material_override = slot_material(slot, tint, mobile)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if slot in ["moss", "snow", "ash", "ember", "glowmoss", "pool", "floor"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if site.begins_with("cave"):
		_dress_cave()
	loaded.emit()


func is_loaded() -> bool:
	return _model != null


## The textured material for a slot of the models (shared: Structures caches them).
static func slot_material(slot: String, site_tint := Color.WHITE, is_mobile := false) -> Material:
	match slot:
		"stone":
			return Structures.tex_mat("medieval_blocks_03", Color(0.86, 0.83, 0.76) * site_tint, 0.45)
		"granite":
			return Structures.tex_mat("medieval_wall_01", Color(0.74, 0.77, 0.84) * site_tint, 0.4)
		"basalt":
			return Structures.tex_mat("dark_rock_02", Color(0.62, 0.56, 0.55) * site_tint, 0.35)
		"moss":
			return Structures.tex_mat("mossy_rock", Color(0.78, 0.9, 0.7), 0.4)
		"snow":
			return Structures.tex_mat("snow_02", Color(1, 1, 1), 0.3, 0.75)
		"ash":
			return Structures.tex_mat("burned_ground_01", Color(0.8, 0.76, 0.74), 0.4)
		"earth":
			return Structures.tex_mat("forest_floor", Color(0.8, 0.8, 0.75), 0.35)
		"rock":
			return Structures.tex_mat("rock_face_03", Color(0.8, 0.79, 0.78) * site_tint, 0.18)
		"floor":
			return Structures.tex_mat("rocky_trail", Color(0.62, 0.6, 0.58) * site_tint, 0.35)
		"ember":
			return Structures.glow_mat(Color(1.0, 0.38, 0.08), 2.6)
		"flame":
			return Structures.glow_mat(Color(1.0, 0.72, 0.38), 1.5)
		"crystal":
			return Structures.glow_mat(Color(0.45, 0.95, 1.0), 2.2)
		"glowmoss":
			return Structures.glow_mat(Color(0.12, 0.42, 0.33), 0.22)   # faint: moss, not a lamp
		"gilt":
			return Structures.plain(Color(0.62, 0.43, 0.15), 0.35, 0.9)
		"ice":
			return Structures.plain(Color(0.72, 0.86, 1.0), 0.12, 0.1)
		"pool":
			return Structures.plain(Color(0.03, 0.12, 0.16), 0.04)
		"bone":
			return Structures.plain(Color(0.8, 0.76, 0.66), 0.85)
	return Structures.tex_mat("medieval_blocks_03", site_tint, 0.45)


## Inside a cave: its floor for the people and animals who walk it, the light
## that falls off past the mouth, and the glow of what grows in there.
func _dress_cave() -> void:
	var floor_mi: MeshInstance3D = null
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name).begins_with("floor"):
			floor_mi = mi
	if floor_mi == null:
		return
	var box := floor_mi.get_aabb()
	var probe := ReflectionProbe.new()
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.08, 0.085, 0.1) if site != "cave_grotto" else Color(0.06, 0.12, 0.14)
	probe.ambient_color_energy = 1.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	# Only the inner part: the mouth keeps the daylight, the dark deepens as you go in.
	var inner := box.grow(-1.0)
	inner.position.z = box.position.z
	inner.size.z = box.size.z * 0.7
	probe.size = Vector3(inner.size.x, 7.0, inner.size.z)
	probe.position = inner.get_center() + Vector3(0, 3.0, 0)
	probe.blend_distance = 3.0
	add_child(probe)
	probe.reparent(_model)
	var glow: Color = {"cave_glacier": Color(0.55, 0.75, 1.0), "cave_grotto": Color(0.4, 0.9, 1.0)}.get(site, Color(1.0, 0.75, 0.5))
	var l := OmniLight3D.new()
	l.light_color = glow
	l.light_energy = 1.4 if site != "cave_frost" else 0.6
	l.omni_range = 11.0
	l.position = probe.position + Vector3(0, -1.0, -inner.size.z * 0.25)
	_model.add_child(l)
	if data and not _floors_added:
		# People and creatures stand on the cave floor, not the ground under the rock.
		_floors_added = true
		var c := global_transform * box.get_center()
		data.add_floor(Vector2(c.x, c.z), global_rotation.y, Vector2(box.size.x, box.size.z), global_position.y + box.position.y + box.size.y * 0.5)


## The highest ground under a cave's floor (for placing it so no hillside pokes through the floor).
static func floor_height(world_data: WorldData, at: Vector3, yaw: float, half: Vector2) -> float:
	var top := -INF
	for j in 7:
		for i in 7:
			var l := Vector3(lerpf(-half.x, half.x, i / 6.0), 0, lerpf(-half.y, half.y, j / 6.0)).rotated(Vector3.UP, yaw)
			top = maxf(top, world_data.terrain_height(at.x + l.x, at.z + l.z))
	return top
