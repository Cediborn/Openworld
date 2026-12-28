class_name Quality
extends Node
## Keeps the frame rate smooth by changing the 3D render resolution on the fly.
## Phones start at a lower resolution, upscaled with FSR, and adjust from there.

var mobile := false
## Laptop / weak-PC profile (see setup_lite).
var lite := false
var target_fps := 45.0
var min_scale := 0.5
var max_scale := 1.0
var scale := 1.0
var _acc := 0.0
var _frames := 0


func setup(is_mobile: bool, config: Dictionary) -> void:
	mobile = is_mobile
	ExplorerBody.kept = 20 if mobile else 48
	target_fps = config.get("target_fps_mobile", 40.0) if mobile else config.get("target_fps_pc", 58.0)
	min_scale = 0.45 if mobile else 0.6
	max_scale = 0.8 if mobile else 1.0
	scale = 0.62 if mobile else 1.0
	var vp := get_viewport()
	# FSR upscaling needs the Forward+ renderer; phones use plain bilinear.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if mobile else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = scale
	vp.fsr_sharpness = 0.4
	if mobile:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		Engine.max_fps = 60


## Laptops and PCs with built-in graphics: render the 3D view at a lower
## resolution (FSR sharpens it back up), smaller and cheaper shadow maps, and
## let the resolution drop further when the frame rate dips.
func setup_lite() -> void:
	lite = true
	ExplorerBody.kept = 26
	target_fps = 45.0
	min_scale = 0.5
	max_scale = 0.85
	scale = 0.72
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = scale
	vp.fsr_sharpness = 0.3
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	vp.positional_shadow_atlas_size = 1024
	# Distant objects switch to their simpler versions sooner.
	vp.mesh_lod_threshold = 4.0


func _process(delta: float) -> void:
	_acc += delta
	_frames += 1
	if _acc < 1.5:
		return
	var fps := _frames / _acc
	_acc = 0.0
	_frames = 0
	if fps < target_fps - 4.0 and scale > min_scale:
		scale = maxf(min_scale, scale - 0.07)
	elif fps > target_fps + 10.0 and scale < max_scale:
		scale = minf(max_scale, scale + 0.04)
	get_viewport().scaling_3d_scale = scale


## Player-chosen graphics preset: battery (30 fps, lower resolution),
## balanced (default) or sharp (higher resolution, may run warmer).
func set_preset(preset: String) -> void:
	if lite and not mobile:
		_set_lite_preset(preset)
		return
	var base := 0.62 if mobile else 1.0
	match preset:
		"battery":
			max_scale = 0.6 if mobile else 0.8
			min_scale = 0.4 if mobile else 0.5
			Engine.max_fps = 30
			target_fps = 28.0
		"sharp":
			max_scale = 1.0
			min_scale = 0.6 if mobile else 0.75
			Engine.max_fps = 60
			target_fps = 40.0 if mobile else 55.0
		_:
			max_scale = 0.8 if mobile else 1.0
			min_scale = 0.45 if mobile else 0.6
			Engine.max_fps = 60 if mobile else 0
			target_fps = 40.0 if mobile else 58.0
	scale = clampf(base, min_scale, max_scale)
	get_viewport().scaling_3d_scale = scale


func _set_lite_preset(preset: String) -> void:
	match preset:
		"battery":
			max_scale = 0.7
			min_scale = 0.45
			Engine.max_fps = 30
			target_fps = 28.0
		"sharp":
			max_scale = 1.0
			min_scale = 0.6
			Engine.max_fps = 0
			target_fps = 45.0
		_:
			max_scale = 0.85
			min_scale = 0.5
			Engine.max_fps = 0
			target_fps = 45.0
	scale = clampf(0.72, min_scale, max_scale)
	get_viewport().scaling_3d_scale = scale


## Graphics presets: what each sets (Settings > Graphics > Preset). "custom"
## keeps the player's own choices; "auto" picks by the device (auto_preset).
## fx_level: screen-space shade and bounce light and volumetric fog (PC Forward+ only).
const PRESETS := {
	"low": {"quality": "balanced", "shadows": "low", "foliage": 0.4, "view_distance": "near", "fx_level": "low"},
	"medium": {"quality": "balanced", "shadows": "low", "foliage": 0.7, "view_distance": "normal", "fx_level": "medium"},
	"high": {"quality": "sharp", "shadows": "high", "foliage": 1.0, "view_distance": "far", "fx_level": "high"},
}


## The preset a device starts on: phones with little memory Low, other phones
## and laptop graphics Medium, a PC with its own graphics card High.
static func auto_preset(is_mobile: bool, is_lite: bool) -> String:
	if is_mobile:
		var ram: float = float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
		return "low" if ram > 0.0 and ram < 4.5 else "medium"
	return "medium" if is_lite else "high"


## Settings with a preset applied: the preset's values over the player's own,
## unless the preset is "custom". Always returns "fx_level" too ("effects" is the sound volume).
static func resolve_preset(s: Dictionary, is_mobile: bool, is_lite: bool) -> Dictionary:
	var out := s.duplicate()
	var name := str(s.get("graphics_preset", "auto"))
	if name == "auto":
		name = auto_preset(is_mobile, is_lite)
	if PRESETS.has(name):
		out.merge(PRESETS[name], true)
	else:
		out["fx_level"] = "medium" if is_lite else "high"
	return out


## Gives the built-in-code scenery (houses, furniture, props, the keep) a draw
## distance by size: thousands of small boxes were drawn, and cast shadows, from
## across the island (9,000+ draw calls in Brickton). Small things fade out close,
## big walls and roofs stay. Only meshes that have no range of their own.
## Returns how many meshes got one (tests).
static func limit_draw_distance(root: Node, lite: bool) -> int:
	var k := 0.65 if lite else 1.0
	var n := 0
	for gi: GeometryInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if gi.visibility_range_end > 0.0 or gi.mesh == null:
			continue
		var size := (gi.global_transform.basis * gi.get_aabb().size).abs()
		var big := maxf(size.x, maxf(size.y, size.z))
		if big < 0.5:
			gi.visibility_range_end = 35.0 * k
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif big < 1.5:
			gi.visibility_range_end = 70.0 * k
			if lite:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif big < 6.0:
			gi.visibility_range_end = 180.0 * k
		else:
			continue
		gi.visibility_range_end_margin = 4.0
		n += 1
	return n


## Lamps and fires fade out with distance instead of being lit from across the map.
static func fade_lights(root: Node, lite: bool) -> void:
	for l: Light3D in root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or l.distance_fade_enabled:
			continue
		l.distance_fade_enabled = true
		l.distance_fade_begin = 40.0 if lite else 70.0
		l.distance_fade_length = 10.0
		l.distance_fade_shadow = 25.0


## Joins the plain, static boxes, cylinders and slabs that the building code
## places side by side (walls, beams, shelves, roof tiles) into one mesh per
## material and 32 m cell: a house drew as ~50 separate objects, now a handful.
## Only parts that are a bare MeshInstance3D straight under their builder node
## with one surface, a material, no script, metadata, groups or children
## (doors, lamps and anything code moves or looks up stay as they are).
## Returns how many meshes were merged away (tests).
static func merge_static(root: Node) -> int:
	var removed := 0
	var parents: Array[Node] = [root]
	# Builder nodes only: the meshes themselves are freed as they are merged.
	parents.append_array(root.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return not n is GeometryInstance3D))
	for parent in parents:
		# Plain builder nodes only: a scripted node (an Interactable, a door) may move or tween its parts.
		if not parent is Node3D or (parent != root and parent.get_script() != null):
			continue
		var groups := {}
		for c in parent.get_children():
			if not _mergeable(c):
				continue
			var mi: MeshInstance3D = c
			var cell := Vector3i((mi.global_position / 32.0).floor())
			var key := [mi.material_override, mi.cast_shadow, cell, mi.layers]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(mi)
		for key in groups:
			var list: Array = groups[key]
			if list.size() < 3:
				continue
			var st := SurfaceTool.new()
			var inv: Transform3D = (parent as Node3D).global_transform.affine_inverse()
			for mi: MeshInstance3D in list:
				st.append_from(mi.mesh, 0, inv * mi.global_transform)
			var merged := MeshInstance3D.new()
			merged.mesh = st.commit()
			merged.material_override = key[0]
			merged.cast_shadow = key[1]
			merged.layers = key[3]
			parent.add_child(merged)
			for mi: MeshInstance3D in list:
				parent.remove_child(mi)
				mi.free()
			removed += list.size() - 1
	return removed


static func _mergeable(n: Node) -> bool:
	# A part given a name of its own ("Sign", "DoorLeaf", "Keg") is looked up by it later.
	if not n is MeshInstance3D or not str(n.name).begins_with("@") or n.get_script() != null or n.get_child_count() > 0 or not n.get_groups().is_empty():
		return false
	var mi: MeshInstance3D = n
	var mat := mi.material_override as BaseMaterial3D   # shader materials may depend on their own node's origin
	var tris: bool = mi.mesh is PrimitiveMesh or (mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES)
	return mi.visible and tris and mi.mesh.get_surface_count() == 1 and mat != null and mat.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED \
		and mi.skin == null and mi.get_meta_list().is_empty() and mi.visibility_range_end <= 0.0
