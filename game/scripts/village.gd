class_name Village
extends Node3D
## Brickton: timber-framed houses with plaster walls, stone bases and tiled
## roofs, placed from data/village.json. Windows light up at night.
##
## Every house is a real building you can walk into: hollow walls with a door
## opening on the street side, a hinged wooden door, a ramp up to the stone
## threshold, a boarded floor and a ceiling. Interiors (furniture, lights and
## the people inside) are added by Interiors when you come close, and so are the
## modelled tiles, stones, beams, windows and doors that dress it (HouseKit).

const TEX := "res://assets/vendor/polyhaven/textures/"
const PLASTER_TINTS := [Color(0.95, 0.92, 0.85), Color(0.97, 0.84, 0.60), Color(0.93, 0.74, 0.63), Color(0.87, 0.87, 0.79)]
const LIMEWASH := 2.55       ## the plaster photo is a dark grey; this many coats of colour over it
## Painted shutters, one colour per house style.
const SHUTTER_TINTS := [Color(0.25, 0.42, 0.3), Color(0.24, 0.33, 0.52), Color(0.55, 0.2, 0.16), Color(0.62, 0.48, 0.2)]
## Daylight through the windows as seen from inside (cool sky light).
const DAYLIGHT := Color(0.78, 0.88, 1.0)

var window_mat: StandardMaterial3D
## The inside face of each window: bright with daylight by day, dark at night.
var inner_window_mat: StandardMaterial3D
var _smoke_mesh: QuadMesh
var data: WorldData
var mats := {}
## One entry per house: {"root", "h" (village.json entry), "w", "d", "floors",
## "door": Node3D hinge, "door_local": Vector3 (centre of the doorway, floor level),
## "kit": what HouseKit needs to dress it, "dress": its parts while you are near}.
var buildings: Array[Dictionary] = []
const WALL := 0.25          ## wall thickness (m)
const DOOR_W := 1.25        ## doorway width (m)
const DOOR_H := 2.25        ## doorway height (m)
const FLOOR_Y := 0.5        ## floor level above the house origin (top of the stone base)
const GRASS_CLEAR := 0.45   ## floor height above the highest ground under it (grass is ~0.4 m)
const UPPER_Y := FLOOR_Y + 3.2  ## upper floor of a two-storey house (top of the ground floor's ceiling)
const DRESS := 62.0         ## metres: houses are dressed within this (phones: DRESS_MOBILE)
const DRESS_MOBILE := 34.0
const SHUTTER_W := 0.46
const UP_DOOR := Vector2(1.1, 2.1)  ## the upper floor's doorway in the back wall (width, height)


func setup(world_data: WorldData) -> void:
	data = world_data
	window_mat = StandardMaterial3D.new()
	window_mat.albedo_color = Color(0.12, 0.13, 0.15)
	window_mat.roughness = 0.1
	window_mat.emission_enabled = true
	window_mat.emission = Color(1.0, 0.6, 0.27)   # warm candlelight, not white
	window_mat.emission_energy_multiplier = 0.0
	window_mat.metallic_specular = 0.9
	inner_window_mat = StandardMaterial3D.new()
	inner_window_mat.albedo_color = Color(0.05, 0.06, 0.09)
	inner_window_mat.emission_enabled = true
	inner_window_mat.emission = DAYLIGHT
	inner_window_mat.emission_energy_multiplier = 1.4
	for h in data.houses:
		if not h.get("reserved", false):
			_house(h)


## Builds one more house from the same parts (used for lodges and halls outside the village).
func build_house(h: Dictionary) -> Node3D:
	return _house(h)


func set_night(amount: float) -> void:
	window_mat.emission_energy_multiplier = amount * 1.5
	inner_window_mat.emission_energy_multiplier = (1.0 - amount) * 1.4
	for l in night_lights:
		l.visible = amount > 0.3
		l.light_energy = 1.4 * amount


var night_lights: Array[Light3D] = []
var _look := 0.0


## Dresses the houses near the camera in their modelled parts and undresses the
## ones left behind, one or two at a time.
func _process(delta: float) -> void:
	_look -= delta
	var cam := get_viewport().get_camera_3d()
	if _look > 0.0 or cam == null:
		return
	_look = 0.12
	var reach := DRESS_MOBILE if OS.has_feature("mobile") or "--mobile" in OS.get_cmdline_user_args() else DRESS
	var work := 2
	for b in buildings:
		var far := cam.global_position.distance_to((b.root as Node3D).global_position)
		if b.get("dress") == null and far < reach:
			b.dress = HouseKit.dress(b)
			work -= 1
		elif b.get("dress") != null and far > reach + 14.0:
			b.dress.queue_free()
			b.dress = null
			work -= 1
		if work == 0:
			break


## Signs, awnings, the town hall's bell tower and workshop sheds.
func _extras(root: Node3D, h: Dictionary, w: float, d: float, top: float, rise: float) -> void:
	var kind: String = h.get("kind", "")
	if kind == "":
		return
	var timber := _tex_mat("weathered_brown_planks", Color(0.55, 0.45, 0.38), 0.8)
	if h.has("name"):
		var board := Structures.box(root, Vector3(2.6, 0.7, 0.08), Vector3(w * 0.25, 3.1, d * 0.5 + 0.45), timber)
		board.name = "Sign"
		var l := Structures.label(root, h.name, Vector3(w * 0.25, 3.1, d * 0.5 + 0.5), 54, Color(1.0, 0.92, 0.75))
		l.double_sided = false
		Structures.box(root, Vector3(0.08, 0.08, 0.5), Vector3(w * 0.25, 3.5, d * 0.5 + 0.25), timber)
	match kind:
		"inn":
			var lan := Structures.box(root, Vector3(0.3, 0.4, 0.3), Vector3(-w * 0.32, 2.6, d * 0.5 + 0.35), window_mat)
			lan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var light := Structures.flame_light(root, Vector3(-w * 0.32, 2.4, d * 0.5 + 1.0), Color(1.0, 0.7, 0.4), 1.4, 12.0)
			night_lights.append(light)
		"shop":
			Structures.box(root, Vector3(w * 0.8, 0.06, 1.8), Vector3(0, 2.75, d * 0.5 + 0.8), Structures.plain(Color(0.7, 0.25, 0.2), 0.9), Vector3(0.25, 0, 0))
			for sx in [-1.0, 1.0]:
				Structures.cyl(root, 0.05, 0.05, 2.6, Vector3(sx * w * 0.38, 1.8, d * 0.5 + 1.6), timber)
		"hall":
			# Bell tower over the roof ridge.
			var tz := -d * 0.1
			Structures.box(root, Vector3(2.4, 3.2, 2.4), Vector3(0, top + rise + 1.4, tz), _tex_mat("plastered_stone_wall", Color(0.9, 0.88, 0.82) * LIMEWASH, 0.35))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					Structures.box(root, Vector3(0.3, 2.0, 0.3), Vector3(sx * 1.05, top + rise + 4.0, tz + sz * 1.05), timber)
			Structures.cyl(root, 0.55, 0.3, 0.7, Vector3(0, top + rise + 3.9, tz), Structures.plain(Color(0.65, 0.5, 0.25), 0.35, 0.8))
			Structures.prism(root, Vector3(3.0, 2.0, 3.0), Vector3(0, top + rise + 6.0, tz), _tex_mat("clay_roof_tiles_02", Color(0.55, 0.58, 0.62), 0.5))
		"workshop":
			# Open lean-to on the street side with a workbench.
			for sx in [-1.0, 1.0]:
				Structures.cyl(root, 0.08, 0.08, 2.6, Vector3(sx * w * 0.42, 1.8, d * 0.5 + 2.6), timber)
			Structures.box(root, Vector3(w * 0.95, 0.1, 3.0), Vector3(0, 3.15, d * 0.5 + 1.4), _tex_mat("clay_roof_tiles_02", Color(0.8, 0.7, 0.65), 0.5), Vector3(-0.2, 0, 0))
			Structures.box(root, Vector3(2.2, 0.9, 0.8), Vector3(w * 0.2, 0.95, d * 0.5 + 1.2), timber, Vector3.ZERO, true)
			for i in 3:
				Structures.cyl(root, 0.15, 0.15, 2.0, Vector3(-w * 0.3, 0.65 + i * 0.28, d * 0.5 + 1.0), _tex_mat("bark_brown_02", Color(0.7, 0.6, 0.5), 1.0), Vector3(0, 0, PI * 0.5))


## The first of these texture sets that is installed (see Structures.tex_mat_any).
func _tex_any(names: Array, tint := Color.WHITE, scale := 0.5) -> StandardMaterial3D:
	for n in names:
		if ResourceLoader.exists(TEX + str(n) + "/albedo.jpg"):
			return _tex_mat(str(n), tint, scale)
	return _tex_mat(str(names[-1]), tint, scale)


func _tex_mat(name: String, tint := Color.WHITE, scale := 0.5) -> StandardMaterial3D:
	var key := name + str(tint)
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.9
	if ResourceLoader.exists(TEX + name + "/albedo.jpg"):
		m.albedo_texture = load(TEX + name + "/albedo.jpg")
		Structures.surface_maps(m, TEX + name)
	mats[key] = m
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _house(h: Dictionary) -> Node3D:
	# The floor must clear the highest ground under the house (and the grass on it).
	if data:
		h["y"] = maxf(float(h.get("y", 0.0)), _footprint_top(h) - FLOOR_Y + GRASS_CLEAR)
	var root := Node3D.new()
	root.position = Vector3(h.x, h.get("y", 0.0), h.z)
	root.rotation.y = h.rot
	add_child(root)
	var w: float = h.w
	var d: float = h.d
	var floors: int = h.floors
	var wall_h := 3.0 * floors
	if data:
		data.add_floor(Vector2(h.x, h.z), h.rot, Vector2(w + 0.4, d + 0.4), h.get("y", 0.0) + FLOOR_Y)
	# Not every house alike: ashlar or brick footings, plaster, limewash or
	# Brickton's own red brick, and clay, slate or thatch roofs, by the house's
	# style and a hash of where it stands (so it never changes between visits).
	var vary := absi(hash(Vector2i(int(h.x), int(h.z)))) % 6
	var stone := _tex_any(["medieval_blocks_03", "castle_brick_07"] if vary % 2 == 0 else ["castle_brick_07"], Color(0.85, 0.85, 0.85), 0.6)
	var plaster := _tex_mat("plastered_stone_wall", PLASTER_TINTS[int(h.style) % 4] * LIMEWASH, 0.35)
	if vary == 1 or vary == 4:
		plaster = _tex_any(["medieval_red_brick", "plastered_stone_wall"], Color(0.95, 0.9, 0.88) if vary == 1 else PLASTER_TINTS[int(h.style) % 4], 0.45)
	elif vary == 3:
		plaster = _tex_any(["medieval_wall_01", "plastered_stone_wall"], PLASTER_TINTS[int(h.style) % 4], 0.4)
	if h.get("white", false):
		# Your house: whitewashed stone walls on a pale grey stone base.
		plaster = _tex_mat("plastered_stone_wall", Color(2.95, 2.98, 3.2), 0.3)
		stone = _tex_mat("rock_face_03", Color(1.15, 1.13, 1.1), 0.5)
	var timber := _tex_mat("weathered_brown_planks", Color(0.55, 0.45, 0.38), 0.8)
	var roof := _tex_mat("clay_roof_tiles_02", Color(0.85, 0.75, 0.7) if int(h.style) % 2 == 0 else Color(0.55, 0.58, 0.62), 0.5)
	if int(h.style) % 2 == 1 and vary != 5:
		roof = _tex_any(["roof_slates_02", "clay_roof_tiles_02"], Color(0.9, 0.9, 0.92) if ResourceLoader.exists(TEX + "roof_slates_02/albedo.jpg") else Color(0.55, 0.58, 0.62), 0.45)
	elif vary == 5 and not h.get("white", false):
		roof = _tex_any(["thatch_roof_angled", "clay_roof_tiles_02"], Color(0.95, 0.9, 0.82) if ResourceLoader.exists(TEX + "thatch_roof_angled/albedo.jpg") else Color(0.85, 0.75, 0.7), 0.6)

	var frame := []     # every outside timber, [size, middle, turn], for HouseKit
	var add_beam := func(size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
		_box(root, size, pos, timber, rot)
		frame.append([size, pos, rot])
	_box(root, Vector3(w + 0.4, 2.0, d + 0.4), Vector3(0, -0.5, 0), stone)
	var door_x := -w * 0.15
	_hollow_walls(root, w, d, wall_h, floors, plaster, door_x)
	# Timber frame: corner posts, floor beams and a few braces.
	var t := 0.22
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add_beam.call(Vector3(t, wall_h, t), Vector3(sx * w * 0.5, 0.5 + wall_h * 0.5, sz * d * 0.5))
	for f in floors + 1:
		var y := 0.5 + f * 3.0
		add_beam.call(Vector3(w + 0.05, t, t), Vector3(0, y, d * 0.5))
		add_beam.call(Vector3(w + 0.05, t, t), Vector3(0, y, -d * 0.5))
		add_beam.call(Vector3(t, t, d + 0.05), Vector3(w * 0.5, y, 0))
		add_beam.call(Vector3(t, t, d + 0.05), Vector3(-w * 0.5, y, 0))
	for f in floors:
		var y := 0.5 + f * 3.0
		# Openings to keep clear, [middle, half width] along each wall.
		var front := [[w * 0.29, w * 0.09 + 1.1], [door_x, 0.95] if f == 0 else [-w * 0.35, 1.1]]
		var back := [[-w * 0.15, 1.1]] + ([[-upper_door_x(w), UP_DOOR.x * 0.5 + 0.15]] if f > 0 else [])
		_studs(add_beam, 0.0, w * 0.5, d * 0.5, y, front)
		_studs(add_beam, PI, w * 0.5, d * 0.5, y, back)
		for sx in [-1, 1]:
			_studs(add_beam, sx * PI * 0.5, d * 0.5, w * 0.5, y, [])
	# Gable roof.
	var pitch := 0.65
	var half_span := w * 0.5 + 0.6
	var rise := tan(pitch) * half_span
	var slope_len := half_span / cos(pitch)
	var top := 0.5 + wall_h
	for sx in [-1, 1]:
		_box(root, Vector3(slope_len, 0.25, d + 1.2), Vector3(sx * half_span * 0.5, top + rise * 0.5, 0), roof, Vector3(0, 0, -sx * pitch))
	# Gable ends.
	var gable := SurfaceTool.new()
	gable.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sz in [-1, 1]:
		var z: float = sz * d * 0.5
		var tri := [Vector3(-w * 0.5, top, z), Vector3(w * 0.5, top, z), Vector3(0, top + tan(pitch) * w * 0.5, z)]
		if sz < 0:
			tri = [tri[1], tri[0], tri[2]]
		for v in tri:
			gable.set_uv(Vector2(v.x, -v.y) * 0.5)
			gable.add_vertex(v)
	# UVs and tangents for the normal-mapped plaster, and seen from both sides
	# (from the upper floor of a two-storey house too).
	gable.generate_normals()
	gable.generate_tangents()
	var two_sided: StandardMaterial3D = plaster.duplicate()
	two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gm := MeshInstance3D.new()
	gm.mesh = gable.commit()
	gm.material_override = two_sided
	root.add_child(gm)
	# A king post, a collar and two struts in each gable.
	var peak := tan(pitch) * w * 0.5
	for turn in [0.0, PI]:
		var face := Basis(Vector3.UP, turn)
		var gz := d * 0.5 + 0.02
		add_beam.call(Vector3(0.18, peak - 0.2, 0.1), face * Vector3(0, top + peak * 0.5, gz), Vector3(0, turn, 0))
		add_beam.call(Vector3(w * 0.5, 0.16, 0.09), face * Vector3(0, top + peak * 0.5, gz), Vector3(0, turn, 0))
		for sx in [-1.0, 1.0]:
			_strut(add_beam, turn, gz, Vector2(0, top + 0.1), Vector2(sx * w * 0.25, top + peak * 0.5))
	# Ridge beam and bargeboards along the gable edges.
	_box(root, Vector3(0.3, 0.3, d + 1.25), Vector3(0, top + rise + 0.12, 0), timber)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add_beam.call(Vector3(slope_len, 0.32, 0.07), Vector3(sx * half_span * 0.5, top + rise * 0.5 + 0.06, sz * (d * 0.5 + 0.63)), Vector3(0, 0, -sx * pitch))
	# Chimney with a cap and a wisp of smoke.
	var chimney := Vector3(w * 0.25, top + rise * 0.6 + 0.6, -d * 0.2)
	_box(root, Vector3(0.7, 2.2, 0.7), chimney, stone)
	_box(root, Vector3(0.95, 0.14, 0.95), chimney + Vector3(0, 1.15, 0), stone)
	_smoke(root, chimney + Vector3(0, 1.4, 0))
	# Door and windows on the street side (+z).
	var door := _tex_mat("weathered_brown_planks", Color(0.4, 0.28, 0.2), 1.2)
	var hinge := _door(root, door_x, d, door, timber)
	var steps := _steps(root, h, door_x, d, stone)
	if floors > 1:
		_back_stair(root, h, w, d, timber)
	var windows := []   # [middle, yaw, flowers, left shutter's width, right shutter's width]
	for f in floors:
		for wx in [-0.35, 0.2, 0.38]:
			if f == 0 and wx < -0.2:
				continue
			# Shutters as wide as the wall has room for: two windows stand close together.
			var pair := _shutter(w * 0.09)
			var edge := _shutter(w * (0.5 - absf(wx)))
			windows.append([Vector3(w * wx, 0.5 + f * 3.0 + 1.7, d * 0.5), 0.0, f == 0, edge if wx < 0.0 else (pair if wx > 0.3 else SHUTTER_W), pair if wx == 0.2 else (edge if wx > 0.0 else SHUTTER_W)])
		# One at the back too, so rooms get light from both sides.
		windows.append([Vector3(w * 0.15, 0.5 + f * 3.0 + 1.7, -d * 0.5), PI, false, SHUTTER_W, SHUTTER_W])
	for win: Array in windows:
		_window(root, win, timber, SHUTTER_TINTS[int(h.style) % 4])
	# A small lantern beside the door (glows at night with the windows).
	_box(root, Vector3(0.06, 0.06, 0.35), Vector3(door_x + 0.95, 2.45, d * 0.5 + 0.18), Structures.plain(Color(0.12, 0.11, 0.1), 0.5, 0.8))
	var lamp := _box(root, Vector3(0.18, 0.26, 0.18), Vector3(door_x + 0.95, 2.28, d * 0.5 + 0.34), window_mat)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_extras(root, h, w, d, top, rise)
	# Roof: one solid block above the walls so nothing walks or sees through it.
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w + 0.4, rise + 0.4, d + 0.4)
	col.shape = shape
	col.position = Vector3(0, top + rise * 0.5, 0)
	body.add_child(col)
	root.add_child(body)
	buildings.append({"root": root, "h": h, "w": w, "d": d, "floors": floors, "door": hinge,
		"door_local": Vector3(door_x, FLOOR_Y, d * 0.5), "kit": {"frame": frame, "windows": windows, "steps": steps,
			"shutters": SHUTTER_TINTS[int(h.style) % 4], "chimney": chimney, "door_x": door_x, "pitch": pitch, "top": top, "rise": rise, "slope": slope_len,
			"stone": Color(1.35, 1.35, 1.35) if h.get("white", false) else [Color(1, 1, 1), Color(0.86, 0.84, 0.82), Color(1.08, 1.0, 0.88)][vary % 3],
			"roof": "Slate" if int(h.style) % 2 == 1 and vary != 5 else ("Thatch" if vary == 5 and not h.get("white", false) else "Tile"),
			"tint": Color(1, 1, 1) if vary % 2 == 0 else Color(0.82, 0.88, 0.92)}})
	SolidParts.join(root)
	return root


## A glazed window in the wall at `at` (centre of the wall's outer face):
## glass with a timber frame and cross mullions, open shutters, a sill, and a
## daylight pane on the inside face.
## win: an entry of `windows` in _house.
func _window(root: Node3D, win: Array, timber: Material, shutter_c: Color) -> void:
	var n := Node3D.new()
	n.position = win[0]
	n.rotation.y = win[1]
	root.add_child(n)
	_box(n, Vector3(0.9, 1.1, 0.06), Vector3(0, 0, 0.03), window_mat)
	_box(n, Vector3(0.9, 1.1, 0.02), Vector3(0, 0, -WALL - 0.005), inner_window_mat)
	for sy in [-1, 1]:
		_box(n, Vector3(1.04, 0.09, 0.12), Vector3(0, sy * 0.57, 0.06), timber)
	for sx in [-1, 1]:
		_box(n, Vector3(0.09, 1.2, 0.12), Vector3(sx * 0.48, 0, 0.06), timber)
	_box(n, Vector3(0.05, 1.1, 0.08), Vector3(0, 0, 0.07), timber)
	_box(n, Vector3(0.9, 0.05, 0.08), Vector3(0, 0.12, 0.07), timber)
	_box(n, Vector3(1.15, 0.1, 0.24), Vector3(0, -0.62, 0.1), timber)
	var paint := Structures.plain(shutter_c, 0.75)
	for sx in [-1, 1]:
		var sw: float = win[3 if sx < 0 else 4]
		if sw > 0.0:
			_box(n, Vector3(sw, 1.12, 0.05), Vector3(sx * (0.59 + sw * 0.5), 0, 0.12), paint, Vector3(0, sx * 0.35, 0))


## How wide a shutter fits when `room` metres lie between the window's middle and
## the next thing along the wall (0: none).
static func _shutter(room: float) -> float:
	var sw := minf(SHUTTER_W, room - 0.62)
	return sw if sw > 0.2 else 0.0


## A slanting timber on the wall that faces `turn`, from a to b (along the wall, height).
func _strut(add_beam: Callable, turn: float, out: float, a: Vector2, b: Vector2) -> void:
	var mid := (a + b) * 0.5
	var dir := b - a
	add_beam.call(Vector3(0.14, dir.length() + 0.1, 0.08), Basis(Vector3.UP, turn) * Vector3(mid.x, mid.y, out), Vector3(0, turn, atan2(-dir.x, dir.y)))


## The oak frame of one storey of the wall that faces `turn`: studs, a rail half way
## up and a brace in each end bay, all clear of the openings ([middle, half width]).
func _studs(add_beam: Callable, turn: float, half: float, out: float, y: float, openings: Array) -> void:
	var face := Basis(Vector3.UP, turn)
	out += 0.02
	var bays := maxi(3, roundi(half * 2.0 / 1.25))
	var bay := half * 2.0 / bays
	var clear := func(x0: float, x1: float) -> bool:
		return openings.all(func(o: Array) -> bool: return x1 < o[0] - o[1] or x0 > o[0] + o[1])
	for i in bays:
		var x := -half + i * bay
		if i > 0 and clear.call(x - 0.05, x + 0.05):
			add_beam.call(Vector3(0.16, 2.8, 0.1), face * Vector3(x, y + 1.5, out), Vector3(0, turn, 0))
		if clear.call(x, x + bay):
			add_beam.call(Vector3(bay, 0.14, 0.09), face * Vector3(x + bay * 0.5, y + 1.5, out), Vector3(0, turn, 0))
			if i == 0:
				_strut(add_beam, turn, out, Vector2(x + bay, y + 0.1), Vector2(x, y + 1.5))
			elif i == bays - 1:
				_strut(add_beam, turn, out, Vector2(x, y + 0.1), Vector2(x + bay, y + 1.5))


## Thin smoke curling up from a chimney.
func _smoke(root: Node3D, at: Vector3) -> void:
	if _smoke_mesh == null:
		_smoke_mesh = QuadMesh.new()
		_smoke_mesh.size = Vector2(0.9, 0.9)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.55))
		grad.set_color(1, Color(1, 1, 1, 0))
		g.gradient = grad
		m.albedo_texture = g
		_smoke_mesh.material = m
	var p := CPUParticles3D.new()
	p.mesh = _smoke_mesh
	p.amount = 10
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.position = at
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0.25, 0.05, 0.1)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 2.2))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.75, 0.74, 0.72, 0.0))
	ramp.add_point(0.15, Color(0.7, 0.7, 0.7, 0.5))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.8, 0.8, 0.8, 0.0))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)


## Plaster walls with a doorway in the front (+z) wall, a boarded floor on
## the stone base and a ceiling over the ground floor. All solid.
func _hollow_walls(root: Node3D, w: float, d: float, wall_h: float, floors: int, plaster: Material, door_x: float) -> void:
	var y0 := FLOOR_Y
	var hw := w * 0.5 - WALL * 0.5
	var hd := d * 0.5 - WALL * 0.5
	# Back, left and right walls (two storeys: a doorway upstairs to the back stair).
	if floors > 1:
		var lo := UPPER_Y - y0
		var up := wall_h - lo
		var xu := upper_door_x(w)
		var l_w := xu - UP_DOOR.x * 0.5 + w * 0.5
		var r_w := w * 0.5 - xu - UP_DOOR.x * 0.5
		Structures.box(root, Vector3(w, lo, WALL), Vector3(0, y0 + lo * 0.5, -hd), plaster, Vector3.ZERO, true)
		Structures.box(root, Vector3(l_w, up, WALL), Vector3(-w * 0.5 + l_w * 0.5, UPPER_Y + up * 0.5, -hd), plaster, Vector3.ZERO, true)
		Structures.box(root, Vector3(r_w, up, WALL), Vector3(w * 0.5 - r_w * 0.5, UPPER_Y + up * 0.5, -hd), plaster, Vector3.ZERO, true)
		Structures.box(root, Vector3(UP_DOOR.x, up - UP_DOOR.y, WALL), Vector3(xu, UPPER_Y + UP_DOOR.y + (up - UP_DOOR.y) * 0.5, -hd), plaster, Vector3.ZERO, true)
	else:
		Structures.box(root, Vector3(w, wall_h, WALL), Vector3(0, y0 + wall_h * 0.5, -hd), plaster, Vector3.ZERO, true)
	Structures.box(root, Vector3(WALL, wall_h, d - WALL * 2.0), Vector3(-hw, y0 + wall_h * 0.5, 0), plaster, Vector3.ZERO, true)
	Structures.box(root, Vector3(WALL, wall_h, d - WALL * 2.0), Vector3(hw, y0 + wall_h * 0.5, 0), plaster, Vector3.ZERO, true)
	# Front wall in three pieces around the doorway.
	var left_w := (door_x - DOOR_W * 0.5) + w * 0.5
	var right_w := w * 0.5 - (door_x + DOOR_W * 0.5)
	Structures.box(root, Vector3(left_w, wall_h, WALL), Vector3(-w * 0.5 + left_w * 0.5, y0 + wall_h * 0.5, hd), plaster, Vector3.ZERO, true)
	Structures.box(root, Vector3(right_w, wall_h, WALL), Vector3(w * 0.5 - right_w * 0.5, y0 + wall_h * 0.5, hd), plaster, Vector3.ZERO, true)
	Structures.box(root, Vector3(DOOR_W, wall_h - DOOR_H, WALL), Vector3(door_x, y0 + DOOR_H + (wall_h - DOOR_H) * 0.5, hd), plaster, Vector3.ZERO, true)
	# Occluders: houses hide what's behind them (used when occlusion culling is on, PC).
	var back_h := UPPER_Y - y0 if floors > 1 else wall_h   # (not over the upstairs doorway)
	for o in [[Vector3(w, back_h, WALL), Vector3(0, y0 + back_h * 0.5, -hd)], [Vector3(WALL, wall_h, d), Vector3(-hw, y0 + wall_h * 0.5, 0)], [Vector3(WALL, wall_h, d), Vector3(hw, y0 + wall_h * 0.5, 0)]]:
		var oi := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = o[0]
		oi.occluder = bo
		oi.position = o[1]
		root.add_child(oi)
	# Floor boards, and the ceiling of the ground floor (the upper floor's boards).
	var boards := _tex_mat("weathered_brown_planks", Color(0.62, 0.5, 0.4), 0.9)
	Structures.box(root, Vector3(w - WALL * 2.0, 0.04, d - WALL * 2.0), Vector3(0, y0 + 0.02, 0), boards)
	var ceil_y := y0 + 3.0 if floors > 1 else y0 + wall_h
	Structures.box(root, Vector3(w - WALL * 2.0, 0.2, d - WALL * 2.0), Vector3(0, ceil_y + 0.1, 0), boards, Vector3.ZERO, true)
	# Beams across the ceiling.
	var beam := _tex_mat("weathered_brown_planks", Color(0.45, 0.35, 0.28), 0.8)
	for i in int(w / 1.8):
		Structures.box(root, Vector3(0.18, 0.2, d - WALL * 2.0), Vector3(-w * 0.5 + 1.2 + i * 1.8, ceil_y - 0.1, 0), beam)
	# The stone base is the floor: solid.
	var base := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w + 0.4, 2.0, d + 0.4)
	col.shape = shape
	col.position.y = -0.5
	base.add_child(col)
	root.add_child(base)


## A plank door on an iron-strapped frame, hinged at the left of the doorway.
## Returns the hinge (rotate it to open; see Interiors).
func _door(root: Node3D, door_x: float, d: float, planks: Material, timber: Material) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = Vector3(door_x - DOOR_W * 0.5 + 0.04, FLOOR_Y, d * 0.5 - WALL * 0.5)
	root.add_child(hinge)
	var leaf_w := DOOR_W - 0.08
	Structures.box(hinge, Vector3(leaf_w, DOOR_H - 0.04, 0.08), Vector3(leaf_w * 0.5, DOOR_H * 0.5, 0), planks)
	var iron := Structures.plain(Color(0.12, 0.11, 0.1), 0.5, 0.7)
	for y in [0.45, DOOR_H - 0.5]:
		Structures.box(hinge, Vector3(leaf_w * 0.85, 0.07, 0.1), Vector3(leaf_w * 0.45, y, 0), iron)
	Structures.sphere(hinge, 0.05, Vector3(leaf_w - 0.15, 1.05, 0.07), iron)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(leaf_w, DOOR_H - 0.04, 0.1)
	col.shape = shape
	col.position = Vector3(leaf_w * 0.5, DOOR_H * 0.5, 0)
	body.add_child(col)
	hinge.add_child(body)
	# Door frame.
	for sx in [-1.0, 1.0]:
		Structures.box(root, Vector3(0.14, DOOR_H + 0.1, 0.34), Vector3(door_x + sx * (DOOR_W * 0.5 + 0.03), FLOOR_Y + DOOR_H * 0.5, d * 0.5 - WALL * 0.5), timber)
	Structures.box(root, Vector3(DOOR_W + 0.3, 0.16, 0.34), Vector3(door_x, FLOOR_Y + DOOR_H + 0.05, d * 0.5 - WALL * 0.5), timber)
	return hinge


## Stone steps up to the threshold, over a gentle ramp you can walk up.
## Returns them as [size, middle].
func _steps(root: Node3D, h: Dictionary, door_x: float, d: float, stone: Material) -> Array:
	var run := 2.2
	var out := []
	for i in 2:
		out.append([Vector3(DOOR_W + 0.6, 0.25, run * (1.0 - i * 0.5)), Vector3(door_x, 0.125 + i * 0.25 - 0.25, d * 0.5 + 0.2 + run * (1.0 - i * 0.5) * 0.5)])
		Structures.box(root, out[i][0], out[i][1], stone)
	var drop := FLOOR_Y + 0.9   # reaches below the ground in front, however it slopes
	var ang := atan2(drop, run)
	var ramp_len := sqrt(run * run + drop * drop)
	var ramp := Structures.collider(root, Vector3(DOOR_W + 0.4, 0.1, ramp_len), Vector3(door_x, FLOOR_Y - drop * 0.5 - 0.05, d * 0.5 + 0.2 + run * 0.5), Vector3(ang, 0, 0))
	ramp.set_meta("walkable", true)
	return out


## Local x of a two-storey house's upstairs doorway (back wall, left end).
static func upper_door_x(w: float) -> float:
	return -w * 0.5 + 1.15


## Local point at the foot of a two-storey house's back stair (ground level, for tests).
static func stair_foot(w: float, d: float) -> Vector3:
	return Vector3(w * 0.5 + 0.6, 0.0, -d * 0.5 - 0.8)


## Local point on the landing outside the upstairs doorway.
static func stair_landing(w: float, d: float) -> Vector3:
	return Vector3(upper_door_x(w), UPPER_Y, -d * 0.5 - 0.8)


## A timber stair up the back wall of a two-storey house to its upstairs
## doorway: a landing on posts, open treads on stringers, a rail on the open
## side, and a hidden ramp you walk up (it reaches below the ground at the foot).
func _back_stair(root: Node3D, h: Dictionary, w: float, d: float, timber: Material) -> void:
	var xu := upper_door_x(w)
	var sw := 1.1                          # width of the flight
	var z_in := -d * 0.5 - 0.25            # clear of the stone base
	var zc := z_in - sw * 0.5
	var z_out := z_in - sw
	var x_land := xu + UP_DOOR.x * 0.5 + 0.35
	var x_foot := w * 0.5 - 0.1
	var top := UPPER_Y
	var at := func(l: Vector3) -> Vector3: return Vector3(h.x, h.get("y", 0.0), h.z) + Basis(Vector3.UP, float(h.rot)) * l
	var ground := func(l: Vector3) -> float:
		if data == null:
			return 0.0
		var gp: Vector3 = at.call(l)
		return data.terrain_height(gp.x, gp.z) - float(h.get("y", 0.0))
	var g: float = minf(ground.call(Vector3(x_foot, 0, zc)), top - 1.5)
	var run := x_foot - x_land
	var rise := top - g
	var n := maxi(ceili(rise / 0.22), 2)
	var ang := atan2(rise, run)
	var slope := sqrt(run * run + rise * rise)
	var mid := Vector3(x_land + run * 0.5, (top + g) * 0.5, zc)
	var dir := Vector3(run, -rise, 0) / slope
	for k in n:
		var y := top - (k + 0.5) * rise / n + 0.03
		_box(root, Vector3(run / n + 0.03, 0.07, sw), Vector3(x_land + (k + 0.5) * run / n, y - 0.035, zc), timber)
	for z in [z_in + 0.04, z_out - 0.04]:
		_box(root, Vector3(slope, 0.28, 0.07), mid + Vector3(0, -0.14, z - zc), timber, Vector3(0, 0, -ang))
	var ramp := Structures.collider(root, Vector3(slope + 1.6, 0.1, sw), mid + dir * 0.8 + Vector3(0, -0.06, 0), Vector3(0, 0, -ang))
	ramp.set_meta("walkable", true)
	# Landing on posts, the doorway frame, and rails.
	var lx0 := xu - UP_DOOR.x * 0.5 - 0.3
	var land := Vector3(x_land - lx0, 0.12, -d * 0.5 - z_out)
	var lc := Vector3((lx0 + x_land) * 0.5, top - 0.06, (-d * 0.5 + z_out) * 0.5)
	_box(root, land, lc, timber)
	Structures.collider(root, land, lc)
	for x in [lx0 + 0.08, x_land - 0.08]:
		var gy: float = ground.call(Vector3(x, 0, z_out + 0.08))
		var ph := top - gy + 0.3
		_box(root, Vector3(0.14, ph, 0.14), Vector3(x, top - 0.1 - ph * 0.5, z_out + 0.08), timber)
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.12, UP_DOOR.y + 0.05, WALL + 0.12), Vector3(xu + sx * (UP_DOOR.x * 0.5 + 0.06), top + UP_DOOR.y * 0.5, -d * 0.5 + WALL * 0.5), timber)
	_box(root, Vector3(UP_DOOR.x + 0.36, 0.14, WALL + 0.12), Vector3(xu, top + UP_DOOR.y + 0.07, -d * 0.5 + WALL * 0.5), timber)
	var rail_h := 0.95
	_box(root, Vector3(slope, 0.08, 0.08), mid + Vector3(0, rail_h, z_out - zc), timber, Vector3(0, 0, -ang))
	Structures.collider(root, Vector3(slope, 1.0, 0.08), mid + Vector3(0, 0.5, z_out - zc), Vector3(0, 0, -ang))
	for k in 4:
		var p := mid + dir * slope * (k / 3.0 - 0.5)
		_box(root, Vector3(0.07, rail_h, 0.07), Vector3(p.x, p.y + rail_h * 0.5, z_out), timber)
	# Rails round the open sides of the landing.
	var lw := x_land - lx0
	_box(root, Vector3(lw, 0.08, 0.08), Vector3(lc.x, top + rail_h, z_out), timber)
	Structures.collider(root, Vector3(lw, 1.0, 0.08), Vector3(lc.x, top + 0.5, z_out))
	var ld := -d * 0.5 - z_out
	_box(root, Vector3(0.08, 0.08, ld), Vector3(lx0, top + rail_h, lc.z), timber)
	Structures.collider(root, Vector3(0.08, 1.0, ld), Vector3(lx0, top + 0.5, lc.z))
	for p in [Vector3(lx0, 0, z_out), Vector3(x_land, 0, z_out), Vector3(lx0, 0, -d * 0.5 - 0.1)]:
		_box(root, Vector3(0.08, rail_h, 0.08), Vector3(p.x, top + rail_h * 0.5, p.z), timber)


## Highest terrain under a house's footprint.
func _footprint_top(h: Dictionary) -> float:
	var top := -INF
	for i in 5:
		for j in 5:
			var l := Vector3((i / 4.0 - 0.5) * (float(h.w) + 0.4), 0, (j / 4.0 - 0.5) * (float(h.d) + 0.4)).rotated(Vector3.UP, float(h.rot))
			top = maxf(top, data.terrain_height(float(h.x) + l.x, float(h.z) + l.z))
	return top
