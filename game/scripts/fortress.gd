class_name Fortress
extends Node3D
## The Vermilion Keep: a walled temple fortress on the slope east of Brickton,
## climbing in three terraces from Lantern Bay (data/landmarks.json, lake in
## data/water.json). Built after real East Asian temple practice: halls on
## stone platforms, vermilion columns, green-and-gold bracket friezes under
## swept hip-and-gable roofs, a double-eaved main hall at the top, a gatehouse
## on the water with a dog-leg pier, a training yard and a hexagonal pavilion.
##
## Local space: +z faces the bay (the gate), -z climbs to the main hall.
## Everything static is merged into one mesh per material (few draw calls on phones).

const L1 := 1.0     ## middle terrace top (local y = world y; the root sits at y 0)
const L2 := 4.6     ## upper terrace top
const HALL_Y := 6.0 ## main hall floor (its own platform on L2)

var data: WorldData
var info: Dictionary = {}
var lights: Array[Light3D] = []
var lantern_mat: StandardMaterial3D
var _batch := {}    # Material -> SurfaceTool
## The batched meshes _commit() made (their mesh data is what streaming frees).
var _visuals: Array[MeshInstance3D] = []
## The cheap stand-in shown while streamed out (assets/sites/<id>_far.res).
var far: MeshInstance3D
var _streamed_in := true
var _stream_id := ""
## Modelled parts waiting to be laid, by 28 m cell (_piece). They show near you, over
## the plain shapes, which are what you see from far off and what casts the shadows.
var _kit := {}
## The glaze of the roof tiles (linear: the parts are white, see tools/blender/east_kit.py).
var tile_tint := Color(0.40, 0.045, 0.03)
var rafter_tint := Color(1.3, 0.22, 0.16)
var m := {}         # material name -> Material
## Walk-in rooms: [{"root", "light", "doors": [hinge, hinge], "prompt", "open"}].
var rooms: Array[Dictionary] = []
var player: Node3D
## The Pit, in the guard hall on the middle terrace.
var fight_club: FightClub
## Your quarters in the west wing (furnished by KeepRoom; locked until the
## castellan grants them: flag "keep_room").
var hero_room: Node3D
## Shows a short message (Expansion sets it to the HUD's toast).
var notify: Callable = Callable()
var state: GameState
## Plays a sound effect (name, dB); set by Expansion.
var play_sfx: Callable = Callable()
var _night := 0.0
var _lot := RandomNumberGenerator.new()    ## which tile, what tone (the same on every visit)
var _check := 0.0


## With paced = true it waits a frame between its parts (await it), so the
## loading screen keeps drawing; without, it builds in one go (tests).
func setup(world_data: WorldData, entry: Dictionary, paced := false) -> void:
	data = world_data
	info = entry
	position = Vector3(entry.x, 0.0, entry.z)
	rotation.y = float(entry.rot)
	_materials()
	# Terrace tops count as floors, so data.height() (people, cameras, drops) stands on them.
	for t in [[Vector3(0, 0, -28), Vector2(88, 68), L1], [Vector3(0, 0, -42), Vector2(76, 40), L2]]:
		var c := to_global(t[0])
		data.add_floor(Vector2(c.x, c.z), rotation.y, t[1], t[2])
	for part: Callable in [_terraces, _stairs, _walls, _gatehouse, _halls, _training_yard, _garden, _pier]:
		part.call()
		if paced:
			await get_tree().process_frame
	_commit()


func set_night(amount: float) -> void:
	_night = amount
	if fight_club:
		fight_club.set_night(amount)
	lantern_mat.emission_energy_multiplier = lerpf(0.35, 3.2, amount)
	for l in lights:
		l.visible = amount > 0.3
		l.light_energy = 1.4 * amount


## Ground height at a local point (world terrain under it).
func _g(x: float, z: float) -> float:
	var p := to_global(Vector3(x, 0, z)) if is_inside_tree() else position + Vector3(x, 0, z).rotated(Vector3.UP, rotation.y)
	return data.terrain_height(p.x, p.z)


## Top of whatever stands at a local point: a terrace, else the ground.
func _top(x: float, z: float) -> float:
	var y := _g(x, z)
	if absf(x) <= 44.0 and z <= 6.0 and z >= -62.0:
		y = maxf(y, L1)
	if absf(x) <= 38.0 and z <= -22.0 and z >= -62.0:
		y = maxf(y, L2)
	return y


# ---------- Materials and batching ----------

func _materials() -> void:
	_lot.seed = 11
	m.stone = Structures.tex_mat_any(["medieval_blocks_03", "castle_brick_07"], Color(1.02, 1.06, 1.14), 0.45)
	m.pave = Structures.tex_mat("cobblestone_floor_05", Color(0.88, 0.85, 0.8), 0.4)
	m.plaster = Structures.tex_mat("plastered_stone_wall", Color(2.1, 0.98, 0.92), 0.35)    # (the photo is a dark grey)
	m.tiles = Structures.tex_mat("clay_roof_tiles_02", Color(1.05, 0.62, 0.85), 0.7, 0.6)
	m.earth = Structures.tex_mat("dirt_floor", Color(0.95, 0.85, 0.7), 0.3)
	m.planks = Structures.tex_mat("weathered_brown_planks", Color(0.62, 0.46, 0.32), 0.6)
	m.vermilion = Structures.tex_mat("weathered_brown_planks", Color(1.7, 0.56, 0.52), 0.9, 0.65)    # lacquer over the grain
	m.lacquer = Structures.tex_mat("plastered_stone_wall", Color(2.3, 0.72, 0.62), 0.5, 0.55)
	m.ridge = Structures.plain(Color(0.42, 0.07, 0.06), 0.6)
	m.teal = Structures.plain(Color(0.1, 0.36, 0.34), 0.7)
	m.blue = Structures.plain(Color(0.12, 0.2, 0.42), 0.7)
	m.gold = Structures.plain(Color(0.86, 0.64, 0.24), 0.35, 0.7)
	m.marble = Structures.tex_mat("plastered_stone_wall", Color(1.95, 2.02, 2.2), 0.5)
	m.soffit = Structures.plain(Color(0.28, 0.12, 0.08), 0.9)
	m.wood = Structures.plain(Color(0.4, 0.27, 0.17), 0.85)
	m.straw = Structures.plain(Color(0.86, 0.76, 0.5), 0.95)
	m.bark = Structures.tex_mat("bark_brown_02", Color(0.7, 0.6, 0.5), 0.8)
	m.lattice = _lattice_mat()
	lantern_mat = StandardMaterial3D.new()
	lantern_mat.albedo_color = Color(0.9, 0.2, 0.1)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.35, 0.15)
	lantern_mat.emission_energy_multiplier = 0.35
	m.lantern = lantern_mat


## Door and window lattice: gold strips on dark red, drawn once.
func _lattice_mat() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.32, 0.07, 0.05))
	for k in range(0, 64, 8):
		for t in 64:
			img.set_pixel(k, t, Color(0.78, 0.58, 0.25))
			img.set_pixel(t, k, Color(0.78, 0.58, 0.25))
	img.generate_mipmaps()   # no moire on the fine strips at a distance
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.6
	mat.uv1_scale = Vector3(2, 3, 1)
	return mat


func _add(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	if not _batch.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch[mat] = st
	(_batch[mat] as SurfaceTool).append_from(mesh, 0, xf)


func _commit() -> void:
	for mat in _batch:
		var st: SurfaceTool = _batch[mat]
		st.index()   # merge shared vertices (several times fewer on phones)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		add_child(mi)
		_visuals.append(mi)
	_batch.clear()
	for cell in _kit:
		add_child(HouseKit.lay(_kit[cell], StoneModel.near_range() * 0.85))
	_kit.clear()


# --- Streaming (RegionStreamer) ---
# Built whole at boot (its colliders, doors, rooms and people need the build);
# streamed out, the batched meshes are written to a cache for this run and their
# data freed, and the far form stands in. Streamed back in, they are read back.

## Metres: the batched meshes come back within this.
const STREAM_RADIUS := 420.0
const STREAM_CACHE := "user://stream_cache/"

## Turns streaming on if a far form was made for this place (tools/make_far_site.gd).
func enable_streaming(id: String) -> void:
	var far_path := "res://assets/sites/%s_far.res" % id
	if not ResourceLoader.exists(far_path):
		return
	_stream_id = id
	far = MeshInstance3D.new()
	far.name = "Far"
	far.mesh = load(far_path)
	far.visible = false
	add_child(far)
	add_to_group(RegionStreamer.GROUP)


func stream_center() -> Vector3:
	return global_position


func stream_radius() -> float:
	return STREAM_RADIUS


func is_streamed_in() -> bool:
	return _streamed_in


func stream_out() -> void:
	if not _streamed_in or far == null:
		return
	DirAccess.make_dir_recursive_absolute(STREAM_CACHE)
	for i in _visuals.size():
		var mi := _visuals[i]
		if mi.mesh == null:
			continue
		var path := "%s%s_%d.res" % [STREAM_CACHE, _stream_id, i]
		if not mi.has_meta("cache"):
			ResourceSaver.save(mi.mesh, path)
			mi.set_meta("cache", path)
		mi.mesh = null
	far.visible = true
	_streamed_in = false


func stream_in() -> void:
	if _streamed_in:
		return
	for mi in _visuals:
		if mi.has_meta("cache"):
			Preloader.request(mi.get_meta("cache"))
	for mi in _visuals:
		if mi.has_meta("cache"):
			var path: String = mi.get_meta("cache")
			await Preloader.wait_for(get_tree(), path)
			if is_instance_valid(mi):
				mi.mesh = Preloader.fetch(path)
	if far:
		far.visible = false
	_streamed_in = true


## One part of the kit (HouseKit), by name.
func _piece(piece: String, xf: Transform3D, tint := Color.WHITE) -> void:
	var cell := Vector2i(floori(xf.origin.x / 28.0), floori(xf.origin.z / 28.0))
	((_kit.get_or_add(cell, {}) as Dictionary).get_or_add(piece, []) as Array).append([xf, tint])


func _tone(c: Color, spread := 0.12) -> Color:
	return c * (1.0 + (float(_lot.randi() % 101) / 100.0 - 0.5) * 2.0 * spread)


## Tiles one slope, course by course from the eave. surf(u, s): the roof u metres along
## the eave from its middle and s metres (on plan) in from it; half(s): half the
## course's length there; depth: how far in the slope runs. Rows of "Slate" for shingles.
func _lay_tiles(xf: Transform3D, surf: Callable, half: Callable, depth: float, tint: Color, shingles := false) -> void:
	var course := 0.3 if shingles else 0.75
	var s := 0.0
	var first := true
	while s < depth - 0.05:
		var fall: Vector3 = (surf.call(0.0, s + 0.1) as Vector3) - (surf.call(0.0, s) as Vector3)
		var ds := minf(course * 0.1 / fall.length(), depth - s)
		var hw: float = half.call(s + ds * 0.5)
		var n := maxi(1, roundi(hw * 2.0))
		for i in n:
			var u := -hw + (i + 0.5) * hw * 2.0 / n
			var a: Vector3 = surf.call(u, s)
			var down := a - (surf.call(u, s + ds) as Vector3)
			var along := ((surf.call(u + 0.2, s) as Vector3) - (surf.call(u - 0.2, s) as Vector3)).normalized()
			var z := down.normalized()
			var y := z.cross(along).normalized()
			var b := Basis(y.cross(z) * hw * 2.0 / n, y, z)
			_piece("%s%d" % ["Slate" if shingles else "Kawara", _lot.randi() % 3], xf * Transform3D(b * Basis.from_scale(Vector3(1, 1, down.length() / course)), a), _tone(tint))
			if first and not shingles:
				_piece("KawaraEnd", xf * Transform3D(b, a), tint)
		first = false
		s += ds


## Ridge tiles from a to b.
func _ridge_tiles(a: Vector3, b: Vector3, size: float, tint: Color) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 0.5))
	var basis := Basis.looking_at((b - a).normalized(), Vector3.UP) * Basis.from_scale(Vector3(size, size, a.distance_to(b) / n / 0.5))
	for k in n:
		_piece("Ridge", Transform3D(basis, a.lerp(b, (k + 0.5) / n)), _tone(tint, 0.08))


## Cut stones over a plain face. xf: the middle of the face's top edge, x along it, z out of it.
func _stone_face(xf: Transform3D, w: float, h: float, tint := Color(0.80, 0.80, 0.82)) -> void:
	var n := maxi(1, roundi(w))
	for j in ceili(h / 1.08):
		for i in n:
			_piece("Foot%d" % (_lot.randi() % 3), xf * Transform3D(Basis.from_scale(Vector3(w / n, 1, 1)), Vector3(-w * 0.5 + (i + 0.5) * w / n, -j * 1.08, 0.0)), _tone(tint))


## The four faces of a plain stone block, from its top down h metres.
func _stone_block(top: Vector3, size: Vector2, h: float, yaw := 0.0) -> void:
	for k in 4:
		var turn := Basis(Vector3.UP, yaw + k * PI * 0.5)
		_stone_face(Transform3D(turn, top + turn * Vector3(0, 0, (size.y if k % 2 == 0 else size.x) * 0.5)), size.x if k % 2 == 0 else size.y, h)


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, solid := false) -> void:
	var b := BoxMesh.new()
	b.size = size
	_add(b, Transform3D(Basis.from_euler(rot), pos), mat)
	if solid:
		Structures.collider(self, size, pos, rot)


func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, sides := 12, rot := Vector3.ZERO) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	_add(c, Transform3D(Basis.from_euler(rot), pos), mat)


func _ball(r: float, pos: Vector3, mat: Material, scl := Vector3.ONE) -> void:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	_add(s, Transform3D(Basis.from_scale(scl), pos), mat)


func _light(pos: Vector3, rng := 14.0) -> void:
	var l := Structures.flame_light(self, pos, Color(1.0, 0.55, 0.3), 0.0, rng)
	l.visible = false
	lights.append(l)


# ---------- Roofs ----------

## Height of a swept hip-and-gable roof at local roof coords: concave slopes
## (shallow at the eaves, steep at the top), steeper hip ends and corners
## that curl up. w along x is the long side.
static func roof_y(x: float, z: float, w: float, d: float, rise: float) -> float:
	var hw := w * 0.5
	var hd := d * 0.5
	var t := clampf(minf((hw - absf(x)) * 1.7, hd - absf(z)) / hd, 0.0, 1.0)
	var corner := pow(absf(x) / hw * absf(z) / hd, 3.0) * pow(1.0 - t, 2.0)
	return rise * pow(t, 1.7) + rise * 0.28 * corner


## Tiled roof with a dark rafter soffit, fascia, ridge, hip ridges and ridge beasts.
func _roof(c: Vector3, w: float, d: float, rise: float, yaw := 0.0) -> void:
	var n := 22
	var top := SurfaceTool.new()
	var under := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	under.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := func(i: int, j: int, drop: float) -> Vector3:
		var x := (-0.5 + float(i) / n) * w
		var z := (-0.5 + float(j) / n) * d
		return Vector3(x, roof_y(x, z, w, d, rise) - drop, z)
	for j in n:
		for i in n:
			var a: Vector3 = p.call(i, j, 0.0)
			var b: Vector3 = p.call(i + 1, j, 0.0)
			var cc: Vector3 = p.call(i + 1, j + 1, 0.0)
			var dd: Vector3 = p.call(i, j + 1, 0.0)
			for v in [a, cc, b, a, dd, cc]:
				top.add_vertex(v)
			var a2: Vector3 = p.call(i, j, 0.3)
			var b2: Vector3 = p.call(i + 1, j, 0.3)
			var c2: Vector3 = p.call(i + 1, j + 1, 0.3)
			var d2: Vector3 = p.call(i, j + 1, 0.3)
			for v in [a2, b2, c2, a2, c2, d2]:
				under.add_vertex(v)
	# Fascia: close the gap between tiles and soffit all round the eaves.
	var rim := []
	for i in n:
		rim.append([i, 0])
	for j in n:
		rim.append([n, j])
	for i in range(n, 0, -1):
		rim.append([i, n])
	for j in range(n, 0, -1):
		rim.append([0, j])
	for k in rim.size():
		var e0: Array = rim[k]
		var e1: Array = rim[(k + 1) % rim.size()]
		var a: Vector3 = p.call(e0[0], e0[1], 0.0)
		var b: Vector3 = p.call(e1[0], e1[1], 0.0)
		var a2: Vector3 = p.call(e0[0], e0[1], 0.3)
		var b2: Vector3 = p.call(e1[0], e1[1], 0.3)
		for v in [a, b2, a2, a, b, b2]:
			under.add_vertex(v)
	# Godot's front faces wind clockwise, opposite to generate_normals' default.
	top.generate_normals(true)
	under.generate_normals(true)
	# Index them: merged with indexed primitives, unindexed triangles would be dropped.
	top.index()
	under.index()
	var xf := Transform3D(Basis(Vector3.UP, yaw), c)
	_add(top.commit(), xf, m.tiles)
	_add(under.commit(), xf, m.soffit)
	# Main ridge and its beasts.
	var hw := w * 0.5
	var hd := d * 0.5
	var rx := maxf(hw - hd / 1.7, 0.3)
	_box(Vector3(rx * 2.0 + 0.4, 0.55, 0.5), xf * Vector3(0, rise + 0.2, 0), m.ridge, Vector3(0, yaw, 0))
	_ridge_tiles(xf * Vector3(-rx - 0.2, rise, 0), xf * Vector3(rx + 0.2, rise, 0), 1.15, tile_tint)
	for s in [-1.0, 1.0]:
		_piece("RidgeEnd", xf * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (rx + 0.15), rise + 0.3, 0)), tile_tint)
	# The tiles on its four slopes, and the rafters' ends under the eaves.
	var surf := func(x: float, z: float) -> Vector3: return Vector3(x, roof_y(x, z, w, d, rise) + 0.02, z)
	_lay_tiles(xf, func(u: float, s: float) -> Vector3: return surf.call(u, hd - s), func(s: float) -> float: return hw - s / 1.7, hd, tile_tint)
	_lay_tiles(xf, func(u: float, s: float) -> Vector3: return surf.call(-u, s - hd), func(s: float) -> float: return hw - s / 1.7, hd, tile_tint)
	_lay_tiles(xf, func(u: float, s: float) -> Vector3: return surf.call(hw - s, -u), func(s: float) -> float: return hd - s * 1.7, hd / 1.7, tile_tint)
	_lay_tiles(xf, func(u: float, s: float) -> Vector3: return surf.call(s - hw, u), func(s: float) -> float: return hd - s * 1.7, hd / 1.7, tile_tint)
	for side in 4:
		var long := hw if side < 2 else hd
		var count := int(long * 2.0 / 0.6)
		for k in count:
			var u := -long + (k + 0.5) * long * 2.0 / count
			var sgn := 1.0 if side % 2 == 0 else -1.0
			var out: Vector3 = surf.call(u, sgn * (hd - 0.06)) if side < 2 else surf.call(sgn * (hw - 0.06), u)
			var inn: Vector3 = surf.call(u, sgn * (hd - 1.3)) if side < 2 else surf.call(sgn * (hw - 1.3), u)
			var b := Basis.looking_at((out - inn).normalized(), Vector3.UP) * Basis.from_scale(Vector3(0.11, 0.11, out.distance_to(inn)))
			_piece("Beam", xf * Transform3D(b, (out + inn) * 0.5 - Vector3(0, 0.38, 0)), rafter_tint)
	# Hip ridges follow the curve from the ridge ends out to the swept corners.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var prev := Vector3(sx * rx, rise + 0.15, 0)
			for k in range(1, 7):
				var t := float(k) / 6.0
				var q := Vector3(lerpf(sx * rx, sx * hw, t), 0, lerpf(0.0, sz * hd, t))
				q.y = roof_y(q.x * 0.995, q.z * 0.995, w, d, rise) + 0.15
				var mid := xf * ((prev + q) * 0.5)
				var dir := Basis(Vector3.UP, yaw) * (q - prev)
				var seg := Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), mid)
				var bm := BoxMesh.new()
				bm.size = Vector3(0.32, 0.32, dir.length() + 0.1)
				_add(bm, seg, m.ridge)
				_ridge_tiles(xf * (prev - Vector3(0, 0.12, 0)), xf * (q - Vector3(0, 0.12, 0)), 0.75, tile_tint)
				prev = q
			_piece("RidgeEnd", xf * Transform3D(Basis(Vector3.UP, atan2(sx * hw - sx * rx, sz * hd)) * Basis.from_scale(Vector3.ONE * 0.5), prev - Vector3(0, 0.05, 0)), tile_tint)


# ---------- Buildings ----------

## A hall: columns, lattice doors on the front, red plaster walls, a green and
## gold bracket frieze and a swept roof (double-eaved if `upper` > 0).
## c is the centre of the floor; the front faces +z rotated by yaw.
func _hall(c: Vector3, w: float, d: float, h: float, rise: float, yaw := 0.0, upper := 0.0, ground := true, room := "") -> void:
	var b := Basis(Vector3.UP, yaw)
	var at := func(x: float, y: float, z: float) -> Vector3: return c + b * Vector3(x, y, z)
	# Platform with a moulded edge (solid: it is the floor you walk on).
	_box(Vector3(w + 2.4, 0.8, d + 2.4), at.call(0, -0.4, 0), m.stone, Vector3(0, yaw, 0), true)
	_box(Vector3(w + 2.6, 0.18, d + 2.6), at.call(0, -0.05, 0), m.marble, Vector3(0, yaw, 0))
	# Columns around a 1.6 m veranda.
	var nx := maxi(int(w / 3.4), 2)
	var nz := maxi(int(d / 3.4), 2)
	for i in nx + 1:
		var x := -w * 0.5 + w * i / nx
		for z in [-d * 0.5, d * 0.5]:
			_column(at.call(x, 0, z), h)
	for k in range(1, nz):
		var z := -d * 0.5 + d * k / nz
		for x in [-w * 0.5, w * 0.5]:
			_column(at.call(x, 0, z), h)
	# Walls behind the veranda: lattice doors in front, plaster elsewhere.
	# Halls with a `room` are hollow, with a working door in the middle bay.
	var iw := w - 3.2
	var id := d - 3.2
	var bays := maxi(int(iw / 2.2), 1) | 1   # odd, so the door is the middle bay
	if room == "":
		_box(Vector3(iw, h, id), at.call(0, h * 0.5, 0), m.plaster, Vector3(0, yaw, 0))
		Structures.collider(self, Vector3(iw, h, id), at.call(0, h * 0.5, 0), Vector3(0, yaw, 0))
	else:
		_room(c, yaw, iw, id, h, room)
	for i in bays:
		var x := -iw * 0.5 + iw * (i + 0.5) / bays
		if room == "" or i != bays / 2:
			var q := QuadMesh.new()
			q.size = Vector2(iw / bays - 0.25, h - 0.9)
			_add(q, Transform3D(b, at.call(x, (h - 0.9) * 0.5 + 0.2, id * 0.5 + 0.03)), m.lattice)
			_piece("LatticeDoor", Transform3D(b * Basis.from_scale(Vector3(q.size.x, q.size.y, 1)), at.call(x, 0.2, id * 0.5 + 0.03)))
		_box(Vector3(0.18, h, 0.12), at.call(-iw * 0.5 + iw * i / bays, h * 0.5, id * 0.5 + 0.06), m.vermilion, Vector3(0, yaw, 0))
	# Architrave, bracket frieze (teal with blue bands and gold caps).
	_ring(at, w, d, h - 0.25, 0.5, 0.42, m.vermilion, yaw)
	_ring(at, w + 0.2, d + 0.2, h + 0.2, 0.42, 0.5, m.teal, yaw)
	_ring(at, w + 0.25, d + 0.25, h + 0.48, 0.14, 0.52, m.blue, yaw)
	_ring(at, w + 0.25, d + 0.25, h + 0.02, 0.06, 0.52, m.gold, yaw)
	for side in 4:
		var long := w if side < 2 else d
		var n := maxi(int(long / 1.7), 1)
		var turn := Basis(Vector3.UP, yaw + [0.0, PI, PI * 0.5, -PI * 0.5][side])
		for k in n + 1:    # bracket sets, over the columns and between them
			_piece("Bracket", Transform3D(turn, c + turn * Vector3(-long * 0.5 + long * k / n, h + 0.1, (d if side < 2 else w) * 0.5 + 0.32)))
	var eave := h + 0.75
	if upper > 0.0:
		# Double eave: a short skirt roof, a clerestory storey, then the main roof.
		_roof(at.call(0, eave, 0), w + 3.6, d + 3.6, rise * 0.55, yaw)
		var uw := w - 5.0
		var ud := d - 5.0
		var uy := eave + rise * 0.4
		_box(Vector3(uw, upper, ud), at.call(0, uy + upper * 0.5, 0), m.plaster, Vector3(0, yaw, 0))
		for i in 7:
			var q := QuadMesh.new()
			q.size = Vector2(uw / 7 - 0.4, upper - 0.8)
			_add(q, Transform3D(b, at.call(-uw * 0.5 + uw * (i + 0.5) / 7, uy + upper * 0.5, ud * 0.5 + 0.03)), m.lattice)
			_piece("LatticeDoor", Transform3D(b * Basis.from_scale(Vector3(q.size.x, q.size.y, 1)), at.call(-uw * 0.5 + uw * (i + 0.5) / 7, uy + 0.4, ud * 0.5 + 0.03)))
		_ring(at, uw + 0.3, ud + 0.3, uy + upper + 0.2, 0.42, 0.5, m.teal, yaw)
		_ring(at, uw + 0.35, ud + 0.35, uy + upper + 0.02, 0.06, 0.52, m.gold, yaw)
		_roof(at.call(0, uy + upper + 0.45, 0), uw + 4.2, ud + 4.0, rise, yaw)
		Structures.collider(self, Vector3(w + 2.0, rise + upper, d + 2.0), at.call(0, eave + (rise + upper) * 0.5, 0), Vector3(0, yaw, 0))
		# A gilt name board under the upper eave.
		_box(Vector3(4.0, 1.1, 0.15), at.call(0, uy + upper * 0.5, ud * 0.5 + 0.2), m.blue, Vector3(0, yaw, 0))
		_box(Vector3(4.3, 1.4, 0.1), at.call(0, uy + upper * 0.5, ud * 0.5 + 0.12), m.gold, Vector3(0, yaw, 0))
	else:
		_roof(at.call(0, eave, 0), w + 3.4, d + 3.2, rise, yaw)
		Structures.collider(self, Vector3(w + 2.0, rise, d + 2.0), at.call(0, eave + rise * 0.5, 0), Vector3(0, yaw, 0))
	if not ground:
		return   # pavilions on towers and the gate: no steps, no lanterns
	# Front steps down the platform.
	for k in 3:
		_box(Vector3(5.0, 0.27, 0.9), at.call(0, -0.27 * k - 0.13, d * 0.5 + 1.6 + 0.9 * k), m.marble, Vector3(0, yaw, 0))
	var ramp := Structures.collider(self, Vector3(5.0, 0.1, 3.2), at.call(0, -0.45, d * 0.5 + 2.6), Vector3(atan2(0.8, 2.7), yaw, 0))
	ramp.set_meta("walkable", true)
	for s in [-1.0, 1.0]:
		_lantern(at.call(s * (w * 0.5 - 1.6), h - 0.9, d * 0.5 + 0.2))


func _column(base: Vector3, h: float) -> void:
	_cyl(0.32, 0.36, h, base + Vector3(0, h * 0.5, 0), m.lacquer, 12)
	_cyl(0.5, 0.5, 0.3, base + Vector3(0, 0.15, 0), m.marble, 10)
	_piece("ColumnHead", Transform3D(Basis(), base + Vector3(0, h, 0)))
	_piece("ColumnFoot", Transform3D(Basis(), base))


## A rectangular band around a building (four boxes).
func _ring(at: Callable, w: float, d: float, y: float, hgt: float, thick: float, mat: Material, yaw: float) -> void:
	for s in [-1.0, 1.0]:
		_box(Vector3(w + thick, hgt, thick), at.call(0, y, s * d * 0.5), mat, Vector3(0, yaw, 0))
		_box(Vector3(thick, hgt, d), at.call(s * w * 0.5, y, 0), mat, Vector3(0, yaw, 0))


## Red paper lantern hanging on a short cord.
func _lantern(pos: Vector3) -> void:
	_cyl(0.02, 0.02, 0.6, pos + Vector3(0, 0.55, 0), m.wood, 4)
	_ball(0.32, pos, m.lantern, Vector3(1, 1.25, 1))
	_cyl(0.16, 0.16, 0.08, pos + Vector3(0, 0.42, 0), m.gold, 8)
	_cyl(0.16, 0.16, 0.08, pos - Vector3(0, 0.42, 0), m.gold, 8)


## Stone lantern (on the ground).
func _stone_lantern(pos: Vector3) -> void:
	_cyl(0.11, 0.13, 1.35, pos + Vector3(0, 0.68, 0), m.stone, 6)
	_box(Vector3(0.36, 0.38, 0.36), pos + Vector3(0, 1.58, 0), m.lantern)
	_cyl(0.05, 0.5, 0.3, pos + Vector3(0, 2.02, 0), m.stone, 6)
	_piece("StoneLantern", Transform3D(Basis(Vector3.UP, pos.x), pos))


# ---------- Walk-in rooms ----------

const DOOR_W := 2.4
const DOOR_H := 3.2
const WALL_T := 0.4

## Hollow walls with a doorway, a plank floor, a beamed ceiling, double doors
## that open from the prompt, a warm light and furniture you can use.
func _room(c: Vector3, yaw: float, iw: float, id: float, h: float, kind: String) -> void:
	var b := Basis(Vector3.UP, yaw)
	var r := Vector3(0, yaw, 0)
	var at := func(x: float, y: float, z: float) -> Vector3: return c + b * Vector3(x, y, z)
	var fz := id * 0.5 - WALL_T * 0.5
	_box(Vector3(iw, h, WALL_T), at.call(0, h * 0.5, -fz), m.plaster, r, true)
	for s in [-1.0, 1.0]:
		_box(Vector3(WALL_T, h, id), at.call(s * (iw * 0.5 - WALL_T * 0.5), h * 0.5, 0), m.plaster, r, true)
		var side := (iw - DOOR_W) * 0.5
		_box(Vector3(side, h, WALL_T), at.call(s * (DOOR_W * 0.5 + side * 0.5), h * 0.5, fz), m.plaster, r, true)
	_box(Vector3(DOOR_W, h - DOOR_H, WALL_T), at.call(0, DOOR_H + (h - DOOR_H) * 0.5, fz), m.plaster, r, true)
	_box(Vector3(iw - 0.1, 0.06, id - 0.1), at.call(0, 0.03, 0), m.planks)
	_box(Vector3(iw, 0.2, id), at.call(0, h - 0.1, 0), m.teal)
	var nb := maxi(int(iw / 2.5), 2)
	for k in range(1, nb):
		_box(Vector3(0.25, 0.32, id), at.call(-iw * 0.5 + iw * k / nb, h - 0.35, 0), m.vermilion, r)
		_box(Vector3(0.27, 0.06, id), at.call(-iw * 0.5 + iw * k / nb, h - 0.52, 0), m.gold, r)
	# Furniture lives in a node of its own (floor at y 0, front +z).
	var root := Node3D.new()
	root.name = "Room_" + kind
	root.position = c + Vector3(0, 0.06, 0)
	root.rotation.y = yaw
	add_child(root)
	# The room floor counts as a floor, so people stand on it (not on the terrace below).
	var gc := to_global(c)
	data.add_floor(Vector2(gc.x, gc.z), rotation.y + yaw, Vector2(iw, id), gc.y + 0.06)
	var entry := {"root": root, "open": false, "doors": []}
	for s in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(s * DOOR_W * 0.5, 0, fz)
		root.add_child(hinge)
		Structures.box(hinge, Vector3(DOOR_W * 0.5, DOOR_H - 0.06, 0.12), Vector3(-s * DOOR_W * 0.25, DOOR_H * 0.5, 0), m.vermilion, Vector3.ZERO, true)
		var q := MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		(q.mesh as QuadMesh).size = Vector2(DOOR_W * 0.5 - 0.2, DOOR_H - 0.5)
		q.material_override = m.lattice
		q.position = Vector3(-s * DOOR_W * 0.25, DOOR_H * 0.5 + 0.1, 0.065)
		hinge.add_child(q)
		Structures.sphere(hinge, 0.06, Vector3(-s * (DOOR_W * 0.5 - 0.15), 1.1, 0.1), m.gold)
		entry.doors.append(hinge)
	var it := Interactable.new("Open the doors", 2.4)
	it.position = Vector3(0, 0, fz)
	root.add_child(it)
	it.action = func(_n: Interactable) -> void: _toggle(entry)
	entry["prompt"] = it
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.5)
	l.omni_range = maxf(iw, id) * 0.9
	l.omni_attenuation = 0.6
	l.position = Vector3(0, h - 1.2, 0)
	l.visible = false
	root.add_child(l)
	entry["light"] = l
	rooms.append(entry)
	var bw := iw - WALL_T * 2.0
	var bd := id - WALL_T * 2.0
	match kind:
		"shrine":
			_shrine(root, bw, bd)
		"library":
			_library(root, bw, bd)
		"kitchen":
			_kitchen(root, bw, bd)
		"fightclub":
			fight_club = FightClub.new()
			root.add_child(fight_club)
			fight_club.setup(bw, bd)
		"hero_room":
			hero_room = root
			root.set_meta("size", Vector2(bw, bd))
			entry["lock_flag"] = "keep_room"
			entry["locked_text"] = "Locked. The castellan's guest quarters."


## Opens or closes a room's double doors (they swing inwards).
func _toggle(entry: Dictionary) -> void:
	if entry.has("lock_flag") and (state == null or not state.has_flag(entry.lock_flag)):
		if notify.is_valid():
			notify.call(entry.locked_text)
		return
	var open := not bool(entry.open)
	entry.open = open
	var tw := create_tween().set_parallel(true)
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		tw.tween_property(entry.doors[k], "rotation:y", deg_to_rad(100.0) * -s if open else 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	(entry.prompt as Interactable).label = "Close the doors" if open else "Open the doors"
	if play_sfx.is_valid():
		play_sfx.call("door", -8.0)


## Room lights only while you are close (phones keep few lights on).
func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or player == null:
		return
	_check = 0.5
	for e in rooms:
		var l: OmniLight3D = e.light
		l.visible = (e.root as Node3D).global_position.distance_to(player.global_position) < 30.0
		l.light_energy = lerpf(2.6, 3.0, _night)


func _rng(kind: String) -> RandomNumberGenerator:
	var g := RandomNumberGenerator.new()
	g.seed = hash(kind)
	return g


## Main hall: a gilded seated figure on an altar, an offering table where you
## can burn incense (restores health), cushioned pews, scripture shelves.
func _shrine(root: Node3D, w: float, d: float) -> void:
	var back := -d * 0.5
	var gold := m.gold as Material
	Structures.box(root, Vector3(8.0, 0.7, 2.6), Vector3(0, 0.35, back + 1.4), m.marble, Vector3.ZERO, true)
	Structures.cyl(root, 1.3, 1.0, 0.5, Vector3(0, 0.95, back + 1.4), m.vermilion, Vector3.ZERO, false, 16)
	Structures.cyl(root, 1.0, 1.25, 0.9, Vector3(0, 1.65, back + 1.4), gold, Vector3.ZERO, false, 16)
	Structures.cyl(root, 0.55, 0.85, 1.6, Vector3(0, 2.8, back + 1.4), gold, Vector3.ZERO, false, 16)
	Structures.sphere(root, 0.48, Vector3(0, 3.95, back + 1.4), gold)
	Structures.sphere(root, 0.22, Vector3(0, 4.45, back + 1.4), gold)
	Structures.cyl(root, 1.1, 1.1, 0.06, Vector3(0, 3.7, back + 0.55), m.teal, Vector3(PI * 0.5, 0, 0), false, 24)
	Structures.cyl(root, 1.2, 1.2, 0.04, Vector3(0, 3.7, back + 0.52), gold, Vector3(PI * 0.5, 0, 0), false, 24)
	for s in [-1.0, 1.0]:
		Furniture.candles(root, Vector3(s * 3.0, 0.7, back + 1.4), 3)
		Furniture.banner(root, Vector3(s * 5.5, 3.2, back + 0.05), Color(0.62, 0.1, 0.07))
		Furniture.banner(root, Vector3(s * 8.5, 3.2, back + 0.05), Color(0.85, 0.62, 0.22))
		for z in [-1.5, 2.0]:
			Structures.cyl(root, 0.3, 0.32, 6.0, Vector3(s * 6.5, 3.0, z), m.vermilion, Vector3.ZERO, true, 12)
		Furniture.shelf(root, Vector3(s * (w * 0.5 - 0.3), 0, -0.5), -s * PI * 0.5, Structures.wood(Color(0.4, 0.2, 0.12)), _rng("shrine"), "books")
		for row in 3:
			Furniture.pew(root, Vector3(s * 2.6, 0, back + 4.2 + row * 1.4), 0.0, 3.2, Structures.wood(Color(0.4, 0.18, 0.1)))
	Structures.box(root, Vector3(2.2, 0.8, 0.8), Vector3(0, 0.4, back + 3.1), m.vermilion, Vector3.ZERO, true)
	Structures.cyl(root, 0.3, 0.22, 0.3, Vector3(0, 0.95, back + 3.1), Structures.plain(Color(0.3, 0.26, 0.18), 0.4, 0.8))
	for k in 3:
		Structures.cyl(root, 0.012, 0.012, 0.45, Vector3(-0.1 + k * 0.1, 1.3, back + 3.1), Structures.glow_mat(Color(1.0, 0.5, 0.2), 1.5))
	var it := Interactable.new("Offer incense", 1.8)
	it.position = Vector3(0, 0, back + 3.6)
	it.action = func(_n: Interactable) -> void: _incense()
	root.add_child(it)


func _incense() -> void:
	var p := player as Player
	if p:
		p.health = p.max_health
		p.health_changed.emit(p.health, p.max_health)
	if state:
		state.notify.emit("You light a stick of incense. The smoke curls up past the golden face, and a calm settles on you. Health restored.", "info")


## West hall: scriptures to read and take, a reading table.
func _library(root: Node3D, w: float, d: float) -> void:
	var wood := Structures.wood(Color(0.4, 0.22, 0.13))
	var g := _rng("library")
	for k in 4:
		Furniture.shelf(root, Vector3(-w * 0.5 + 1.2 + k * (w - 2.4) / 3.0, 0, -d * 0.5 + 0.3), 0.0, wood, g, "books")
	Furniture.table(root, Vector3(0, 0, 0.3), 0.0, wood, 2)
	Furniture.candles(root, Vector3(w * 0.5 - 0.5, 0, 0.6), 3)
	Furniture.rug(root, Vector3(0, 0, 0.3), Vector2(3.0, 2.0), Color(0.55, 0.12, 0.08))


## East hall: the kitchen and refectory. Ale kegs, stores to search, a long table.
func _kitchen(root: Node3D, w: float, d: float) -> void:
	var wood := Structures.wood(Color(0.45, 0.3, 0.2))
	Furniture.table(root, Vector3(-0.8, 0, 0.2), 0.0, wood, 0, true, 2.0)
	for k in 2:
		Furniture.keg(root, Vector3(w * 0.5 - 0.6, 0, -d * 0.5 + 0.6 + k * 0.9))
	Structures.barrel(root, Vector3(-w * 0.5 + 0.6, 0, -d * 0.5 + 0.6))
	Furniture.usable(root, Vector3(-w * 0.5 + 0.6, 0, -d * 0.5 + 0.6), 0.0, "Search the barrel", "barrel", 1.2)
	Structures.crate(root, Vector3(-w * 0.5 + 1.6, 0, -d * 0.5 + 0.6), 0.2, 0.7)
	Furniture.usable(root, Vector3(-w * 0.5 + 1.6, 0, -d * 0.5 + 0.6), 0.0, "Search the crate", "crate", 1.2)
	Furniture.shelf(root, Vector3(1.2, 0, -d * 0.5 + 0.3), 0.0, wood, _rng("kitchen"), "jars")


# ---------- Terraces, stairs, walls ----------

func _terraces() -> void:
	# Middle and upper terraces: dressed stone faces, a coping course, flagged tops.
	for t in [[Vector2(0, -28), Vector2(88, 68), L1], [Vector2(0, -42), Vector2(76, 40), L2]]:
		var ctr: Vector2 = t[0]
		var size: Vector2 = t[1]
		var y: float = t[2]
		_box(Vector3(size.x, y + 8.0, size.y), Vector3(ctr.x, (y - 8.0) * 0.5, ctr.y), m.stone, Vector3.ZERO, true)
		_box(Vector3(size.x + 0.5, 0.25, size.y + 0.5), Vector3(ctr.x, y - 0.1, ctr.y), m.marble)
		_box(Vector3(size.x - 1.0, 0.06, size.y - 1.0), Vector3(ctr.x, y + 0.03, ctr.y), m.pave)
		_stone_block(Vector3(ctr.x, y - 0.22, ctr.y), size, y + 0.8 if y < 3.0 else y - L1 + 0.2)
	# Balustrades along the terrace fronts (gaps for the stairs).
	_balustrade(Vector3(-44, L1, 6), Vector3(-4.5, L1, 6))
	_balustrade(Vector3(4.5, L1, 6), Vector3(44, L1, 6))
	_balustrade(Vector3(-38, L2, -22), Vector3(-4.0, L2, -22))
	_balustrade(Vector3(4.0, L2, -22), Vector3(38, L2, -22))
	# Paved way from the gate to the grand stair, and the forecourt.
	var z := 39.0
	while z > 13.0:
		var y := maxf(_g(0, z), _g(0, z - 3.0))
		_box(Vector3(5.6, 0.5, 3.1), Vector3(0, y + 0.1, z - 1.5), m.pave, Vector3.ZERO, true)
		z -= 3.0


func _balustrade(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	var mid := (a + b) * 0.5
	var yaw := atan2(b.x - a.x, b.z - a.z) - PI * 0.5
	_box(Vector3(len, 0.14, 0.24), mid + Vector3(0, 0.95, 0), m.marble, Vector3(0, yaw, 0))
	_box(Vector3(len, 0.12, 0.3), mid + Vector3(0, 0.06, 0), m.marble, Vector3(0, yaw, 0))
	Structures.collider(self, Vector3(len, 1.0, 0.3), mid + Vector3(0, 0.5, 0), Vector3(0, yaw, 0))
	var n := int(len / 1.6)
	for k in n + 1:
		var p := a.lerp(b, float(k) / maxf(n, 1))
		_box(Vector3(0.22, 1.15, 0.22), p + Vector3(0, 0.57, 0), m.marble)
		var turn := Basis(Vector3.UP, yaw)
		_piece("RailPost", Transform3D(turn, p))
		if k < n:
			_piece("RailPanel", Transform3D(turn * Basis.from_scale(Vector3(len / n - 0.24, 1, 1)), a.lerp(b, (k + 0.5) / n)))
			_box(Vector3(0.1, 0.75, 0.1), a.lerp(b, (k + 0.5) / maxf(n, 1)) + Vector3(0, 0.5, 0), m.marble)


## A straight stair climbing towards -z, with stone cheeks and a hidden ramp.
func _stair(x: float, z0: float, z1: float, y0: float, y1: float, wide: float) -> void:
	var run := z0 - z1
	var n := maxi(int((y1 - y0) / 0.25), 1)
	for k in n:
		var t := (k + 0.5) / n
		_box(Vector3(wide, (y1 - y0) / n * (k + 1) + 0.5, run / n), Vector3(x, y0 - 0.5 + ((y1 - y0) / n * (k + 1) + 0.5) * 0.5, lerpf(z0, z1, t)), m.marble)
	var ang := atan2(y1 - y0, run)
	var ramp := Structures.collider(self, Vector3(wide, 0.1, sqrt(run * run + (y1 - y0) * (y1 - y0))), Vector3(x, (y0 + y1) * 0.5 - 0.05, (z0 + z1) * 0.5), Vector3(ang, 0, 0))
	ramp.set_meta("walkable", true)
	for s in [-1.0, 1.0]:
		var cheek := Vector3(x + s * (wide * 0.5 + 0.35), (y0 + y1) * 0.5, (z0 + z1) * 0.5)
		_box(Vector3(0.7, 0.5, sqrt(run * run + (y1 - y0) * (y1 - y0))), cheek + Vector3(0, 0.45, 0), m.stone, Vector3(ang, 0, 0), true)
		_box(Vector3(0.9, y1 - y0 + 1.0, 0.9), Vector3(cheek.x, y0 + 0.2, z0 - 0.2), m.stone)
		_ball(0.3, Vector3(cheek.x, y0 + 0.9, z0 - 0.2), m.marble)


func _stairs() -> void:
	_stair(0, 14.0, 6.0, _g(0, 14.0) + 0.3, L1, 7.0)
	_stair(0, -14.0, -22.0, L1, L2, 6.0)


## Wall with a stone footing, red plaster and a little tiled coping roof.
## Long runs are cut into short pieces so the footing follows the ground.
func _wall(a: Vector2, b: Vector2, h := 4.2) -> void:
	var len := a.distance_to(b)
	var n := maxi(int(ceil(len / 6.0)), 1)
	var yaw := atan2(b.x - a.x, b.y - a.y) - PI * 0.5
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		var seg := len / n + 0.05
		var y := minf(_top(a.lerp(b, float(k) / n).x, a.lerp(b, float(k) / n).y), _top(a.lerp(b, float(k + 1) / n).x, a.lerp(b, float(k + 1) / n).y))
		y = minf(y, _top(p.x, p.y))
		var c := Vector3(p.x, y, p.y)
		_box(Vector3(seg, 2.4, 1.3), c + Vector3(0, -0.4, 0), m.stone, Vector3(0, yaw, 0))
		_box(Vector3(seg, h - 0.8, 0.9), c + Vector3(0, 0.8 + (h - 0.8) * 0.5, 0), m.plaster, Vector3(0, yaw, 0))
		Structures.collider(self, Vector3(seg, h + 2.0, 1.3), c + Vector3(0, h * 0.5, 0), Vector3(0, yaw, 0))
		for s in [-1.0, 1.0]:
			var off := Basis(Vector3.UP, yaw) * Vector3(0, 0, s * 0.42)
			_box(Vector3(seg + 0.02, 0.12, 1.0), c + off + Vector3(0, h + 0.28, 0), m.tiles, Vector3(s * -0.5, yaw, 0))
		_box(Vector3(seg + 0.02, 0.26, 0.28), c + Vector3(0, h + 0.55, 0), m.ridge, Vector3(0, yaw, 0))
		_box(Vector3(seg, 0.3, 1.06), c + Vector3(0, h + 0.08, 0), m.teal, Vector3(0, yaw, 0))
		var turn := Basis(Vector3.UP, yaw)
		var caps := maxi(1, roundi(seg))
		for i in caps:
			_piece("WallCap", Transform3D(turn * Basis.from_scale(Vector3(seg / caps, 1, 1)), c + turn * Vector3(-seg * 0.5 + (i + 0.5) * seg / caps, h + 0.14, 0)), _tone(tile_tint, 0.06))
		for s in [0.0, PI]:
			var face := turn * Basis(Vector3.UP, s)
			_stone_face(Transform3D(face, c + Vector3(0, 0.8, 0) + face * Vector3(0, 0, 0.65)), seg, 1.9)


func _tower(p: Vector2) -> void:
	var y := _top(p.x, p.y)
	_box(Vector3(6.0, 8.0, 6.0), Vector3(p.x, y + 2.0, p.y), m.stone, Vector3.ZERO, true)
	_box(Vector3(6.4, 0.25, 6.4), Vector3(p.x, y + 6.1, p.y), m.stone)
	_stone_block(Vector3(p.x, y + 5.98, p.y), Vector2(6, 6), 6.4)
	_hall(Vector3(p.x, y + 6.25, p.y), 3.6, 3.6, 2.6, 2.0, 0.0, 0.0, false)
	_lantern(Vector3(p.x, y + 5.3, p.y + 3.2))


func _walls() -> void:
	# Outer ring, leaving the front gate and the side gate open.
	var ring := [Vector2(-44, 40), Vector2(44, 40), Vector2(48, 6), Vector2(44, -22), Vector2(38, -62), Vector2(-38, -62), Vector2(-44, -22), Vector2(-48, 6)]
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		if i == 0:
			_wall(a, Vector2(-7.5, 40))
			_wall(Vector2(7.5, 40), b)
		elif i == 1:
			_wall(a, a.lerp(b, 0.42))
			_wall(a.lerp(b, 0.58), b)
			var g := a.lerp(b, 0.5)
			_side_gate(g, atan2(b.x - a.x, b.y - a.y) - PI * 0.5)
		else:
			_wall(a, b)
		_tower(a)
	# Inner wall between the yard and the training ground, and a cross wall on L1.
	_wall(Vector2(8, 4), Vector2(8, -20), 3.0)
	_wall(Vector2(-38, -60), Vector2(38, -60), 3.0)


func _side_gate(p: Vector2, yaw: float) -> void:
	var y := _g(p.x, p.y)
	var b := Basis(Vector3.UP, yaw)
	for s in [-1.0, 1.0]:
		_box(Vector3(1.4, 5.0, 1.6), Vector3(p.x, y + 2.0, p.y) + b * Vector3(s * 2.6, 0, 0), m.stone, Vector3(0, yaw, 0), true)
	_box(Vector3(6.6, 0.6, 1.8), Vector3(p.x, y + 4.8, p.y), m.vermilion, Vector3(0, yaw, 0))
	_box(Vector3(6.6, 0.3, 1.9), Vector3(p.x, y + 5.25, p.y), m.teal, Vector3(0, yaw, 0))
	_roof(Vector3(p.x, y + 5.4, p.y), 8.0, 3.4, 1.4, yaw)


func _gatehouse() -> void:
	var y := _g(0, 40) - 0.2
	# Stone gate block with a central passage.
	for s in [-1.0, 1.0]:
		_box(Vector3(6.0, 7.0, 7.0), Vector3(s * 5.0, y + 2.5, 40), m.stone, Vector3.ZERO, true)
		_stone_block(Vector3(s * 5.0, y + 5.95, 40), Vector2(6, 7), 6.3)
		# Door leaves standing open against the passage walls, gold studs.
		_box(Vector3(0.18, 3.8, 2.0), Vector3(s * 1.9, y + 1.9, 42.2), m.vermilion)
		for r in 4:
			for k in 3:
				_ball(0.06, Vector3(s * 1.78, y + 0.8 + r * 0.8, 41.6 + k * 0.6), m.gold)
	_box(Vector3(4.2, 2.2, 7.0), Vector3(0, y + 5.0, 40), m.stone, Vector3.ZERO, true)
	_box(Vector3(16.4, 0.3, 7.4), Vector3(0, y + 6.1, 40), m.marble)
	_hall(Vector3(0, y + 6.25, 40), 12.0, 4.4, 3.2, 2.6, 0.0, 0.0, false)
	# A gilt name board over the passage and lanterns either side.
	_box(Vector3(3.2, 1.0, 0.12), Vector3(0, y + 4.8, 43.56), m.blue)
	_box(Vector3(3.5, 1.25, 0.08), Vector3(0, y + 4.8, 43.52), m.gold)
	for s in [-1.0, 1.0]:
		_lantern(Vector3(s * 2.8, y + 3.4, 43.9))
		_stone_lantern(Vector3(s * 4.5, _g(s * 4.5, 46.0), 46.0))
	_light(Vector3(0, y + 3.0, 45.0))


func _halls() -> void:
	# Main hall on its own platform, double-eaved, with a broad stair up.
	_box(Vector3(34.0, HALL_Y - L2 + 0.4, 22.0), Vector3(0, (HALL_Y + L2) * 0.5 - 0.2, -44), m.stone, Vector3.ZERO, true)
	_stone_block(Vector3(0, HALL_Y - 0.02, -44), Vector2(34, 22), HALL_Y - L2)
	_hall(Vector3(0, HALL_Y, -44), 26.0, 14.0, 6.0, 4.6, 0.0, 2.6, true, "shrine")
	_stair(0, -31.0, -33.0, L2, HALL_Y - 0.4, 10.0)
	_light(Vector3(0, HALL_Y + 4.0, -34.0), 20.0)
	# Guest quarters behind the library (yours after the siege), door facing the main hall.
	_hall(Vector3(-26.0, L2 + 0.8, -52.5), 11.0, 9.0, 4.2, 3.0, PI * 0.5, 0.0, true, "hero_room")
	# Side halls facing the main court.
	_hall(Vector3(-28, L2 + 0.8, -38), 13.0, 8.0, 4.4, 3.2, PI * 0.5, 0.0, true, "library")
	_hall(Vector3(28, L2 + 0.8, -38), 13.0, 8.0, 4.4, 3.2, -PI * 0.5, 0.0, true, "kitchen")
	# Bronze incense burner in the court.
	_cyl(0.9, 0.6, 1.0, Vector3(0, L2 + 0.9, -27.5), Structures.plain(Color(0.3, 0.26, 0.18), 0.4, 0.8), 10)
	for k in 3:
		_cyl(0.08, 0.08, 0.6, Vector3(cos(k * TAU / 3) * 0.55, L2 + 0.25, -27.5 + sin(k * TAU / 3) * 0.55), m.gold, 6)
	# The guard hall (the Pit) on the middle terrace, west side.
	# The guard hall, which after dark is the Pit (fight club).
	_hall(Vector3(-20, L1 + 0.8, -7), 26.0, 16.0, 5.6, 3.8, 0.0, 0.0, true, "fightclub")
	_light(Vector3(-20, L1 + 3.6, 2.6))
	# The quartermaster's stall at the west end of the court.
	Structures.market_stall(self, Vector3(-39, L1, 3.0), 0.0, Color(0.62, 0.1, 0.07), [Color(0.85, 0.2, 0.15), Color(0.95, 0.85, 0.6), Color(0.5, 0.7, 0.4)])
	# Ceremonial gate (paifang) at the top of the grand stair.
	for x in [-5.0, -1.8, 1.8, 5.0]:
		_column(Vector3(x, L1, 4.0), 5.0 if absf(x) < 3.0 else 4.0)
	_box(Vector3(11.5, 0.6, 0.7), Vector3(0, L1 + 4.3, 4.0), m.vermilion)
	_box(Vector3(11.8, 0.4, 0.9), Vector3(0, L1 + 4.75, 4.0), m.teal)
	_roof(Vector3(0, L1 + 5.1, 4.0), 7.0, 2.6, 1.2)
	for s in [-1.0, 1.0]:
		_roof(Vector3(s * 4.6, L1 + 4.95, 4.0), 3.4, 2.2, 0.9)
	_lantern(Vector3(-1.8, L1 + 3.5, 4.6))
	_lantern(Vector3(1.8, L1 + 3.5, 4.6))
	_light(Vector3(0, L1 + 3.0, 8.0))


func _training_yard() -> void:
	_box(Vector3(34.0, 0.08, 24.0), Vector3(26, L1 + 0.06, -8), m.earth)
	# Straw dummies.
	for p in [Vector2(16, -2), Vector2(20, -2), Vector2(24, -2), Vector2(16, -8), Vector2(20, -8)]:
		_cyl(0.1, 0.1, 2.0, Vector3(p.x, L1 + 1.0, p.y), m.wood, 6)
		_cyl(0.3, 0.32, 1.0, Vector3(p.x, L1 + 1.5, p.y), m.straw, 8)
		_box(Vector3(1.4, 0.12, 0.12), Vector3(p.x, L1 + 1.7, p.y), m.wood)
		_ball(0.22, Vector3(p.x, L1 + 2.2, p.y), m.straw)
	# Archery targets against the east wall.
	for z in [-4.0, -12.0]:
		_cyl(0.9, 0.9, 0.2, Vector3(38, L1 + 1.6, z), m.straw, 16, Vector3(0, 0, PI * 0.5))
		_cyl(0.6, 0.6, 0.22, Vector3(38, L1 + 1.6, z), m.vermilion, 16, Vector3(0, 0, PI * 0.5))
		_cyl(0.25, 0.25, 0.24, Vector3(38, L1 + 1.6, z), m.gold, 12, Vector3(0, 0, PI * 0.5))
		for s in [-1.0, 1.0]:
			_box(Vector3(0.12, 2.4, 0.12), Vector3(38.3, L1 + 1.0, z + s * 0.7), m.wood, Vector3(0, 0, 0.15))
	# Weapon racks with staves.
	for x in [14.0, 22.0, 30.0]:
		_box(Vector3(3.0, 0.12, 0.12), Vector3(x, L1 + 1.6, -18.5), m.wood)
		_box(Vector3(3.0, 0.12, 0.12), Vector3(x, L1 + 0.5, -18.5), m.wood)
		for s in [-1.4, 1.4]:
			_box(Vector3(0.12, 1.8, 0.12), Vector3(x + s, L1 + 0.9, -18.5), m.wood)
		for k in 5:
			_cyl(0.03, 0.03, 2.4, Vector3(x - 1.0 + k * 0.5, L1 + 1.2, -18.3), m.wood, 4, Vector3(0.12, 0, 0))
	# A great drum on its stand.
	_cyl(0.9, 0.9, 1.0, Vector3(34, L1 + 1.6, 2), m.vermilion, 16, Vector3(PI * 0.5, 0, 0))
	_cyl(0.92, 0.92, 1.04, Vector3(34, L1 + 1.6, 2), m.straw, 16, Vector3(PI * 0.5, 0, 0))
	for s in [-1.0, 1.0]:
		_box(Vector3(0.15, 1.8, 0.15), Vector3(34 + s * 1.0, L1 + 0.9, 2), m.wood)
	_box(Vector3(2.6, 0.3, 0.9), Vector3(34, L1 + 0.15, 2), m.wood)


func _maple(p: Vector3, s := 1.0) -> void:
	_tree(p, 7.0 * s, Color(2.1, 0.34, 0.14) if int(p.x) % 2 == 0 else Color(2.5, 0.72, 0.16))


func _pine(p: Vector3, s := 1.0) -> void:
	_tree(p, 8.5 * s, Color(0.55, 0.8, 0.5), true)


## A real tree (Trees: bark and photographed leaves), `tint` over the leaves' green.
func _tree(p: Vector3, height: float, tint: Color, fir := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(p.x, p.z))
	var cards := 240 if not OS.has_feature("mobile") else 130
	var meshes: Array = Trees.conifer(rng, height, cards / 2) if fir else Trees.broadleaf(rng, height, cards)
	var key := "leaf%s" % tint
	if not m.has(key):
		m[key] = Trees.leaf_material(Trees.LEAF_TEX, tint) if Trees.has_photo_leaves() else Structures.plain(Color(0.36, 0.5, 0.18) * tint, 0.9)
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[k]
		mi.material_override = Trees.bark_material() if k == 0 else m[key]
		mi.position = p
		add_child(mi)


func _garden() -> void:
	# Autumn maples and pines in the lower yard and on the terraces.
	for t in [[-30, 28, 1.1], [-18, 20, 0.9], [30, 30, 1.0], [-34, 12, 1.0], [20, 16, 0.8]]:
		_maple(Vector3(t[0], _g(t[0], t[1]), t[1]), t[2])
	for t in [[-24, 34, 1.0], [36, 18, 1.1], [-40, 22, 0.9]]:
		_pine(Vector3(t[0], _g(t[0], t[1]), t[1]), t[2])
	for t in [[-41, -10, 1.0], [34, -30, 0.9], [-33, -52, 1.0], [12, -54, 0.8]]:
		_maple(Vector3(t[0], _top(t[0], t[1]), t[1]), t[2])
	_pine(Vector3(-14, L2, -56), 1.0)
	# Stone lanterns along the way.
	for z in [32.0, 24.0, 17.0]:
		for s in [-1.0, 1.0]:
			_stone_lantern(Vector3(s * 4.2, _g(s * 4.2, z), z))
	for s in [-1.0, 1.0]:
		_stone_lantern(Vector3(s * 7.0, L2, -26.0))
	# Hexagonal pavilion in the north-east corner of the upper court.
	var c := Vector3(28, L2, -52)
	_cyl(3.2, 3.4, 0.5, c + Vector3(0, 0.25, 0), m.marble, 6)
	for k in 6:
		var a := k * TAU / 6.0
		_column(c + Vector3(cos(a) * 2.6, 0.5, sin(a) * 2.6), 3.0)
	_cyl(3.0, 3.0, 0.4, c + Vector3(0, 3.6, 0), m.teal, 6)
	_cyl(0.25, 4.4, 2.6, c + Vector3(0, 5.1, 0), m.tiles, 6)
	_cyl(4.3, 4.5, 0.3, c + Vector3(0, 3.85, 0), m.soffit, 6)
	_ball(0.35, c + Vector3(0, 6.6, 0), m.gold)
	_cyl(0.05, 0.12, 0.8, c + Vector3(0, 7.2, 0), m.gold, 6)
	_lantern(c + Vector3(0, 2.8, 0))
	Structures.collider(self, Vector3(4.6, 3.0, 4.6), c + Vector3(0, 5.0, 0))
	# Rocks where the ground meets the terrace walls.
	for t in [[-40, 8, 1.4], [-20, 8, 1.0], [26, 8, 1.2], [42, 9, 1.6]]:
		_ball(t[2], Vector3(t[0], _g(t[0], t[1]), t[1]), Structures.tex_mat("rock_face_03", Color(0.8, 0.78, 0.74), 0.4), Vector3(1.4, 0.7, 1.0))


func _pier() -> void:
	var lvl := float(info.get("bay_level", -3.6))
	var deck := lvl + 0.9
	# Dog-leg pier: out from the gate, a jog to the east, then on to the landing.
	var legs := [[Vector2(0, 44), Vector2(0, 62)], [Vector2(-1.6, 62), Vector2(11.6, 62)], [Vector2(10, 62), Vector2(10, 70)]]
	for l in legs:
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var len := a.distance_to(b)
		var mid := (a + b) * 0.5
		var yaw := atan2(b.x - a.x, b.y - a.y)
		_box(Vector3(3.2, 0.25, len), Vector3(mid.x, deck, mid.y), m.planks, Vector3(0, yaw, 0), true)
		var n := int(len / 3.0)
		for k in n + 1:
			var p := a.lerp(b, float(k) / maxf(n, 1))
			for s in [-1.0, 1.0]:
				var off := Basis(Vector3.UP, yaw) * Vector3(s * 1.5, 0, 0)
				_cyl(0.14, 0.14, 4.0, Vector3(p.x, deck - 1.8, p.y) + off, m.wood, 6)
	# Ramp from the shore up on to the deck.
	var g := _g(0, 41)
	var ramp := Structures.collider(self, Vector3(3.2, 0.1, 4.2), Vector3(0, (g + deck) * 0.5, 42.0), Vector3(atan2(deck - g, 4.0), 0, 0))
	ramp.set_meta("walkable", true)
	# Stone landing with lanterns and a mooring post (a floor: the boatman stands on it).
	var c := Vector3(10, deck, 73.5)
	var lc := to_global(Vector3(c.x, 0, c.z)) if is_inside_tree() else position + Vector3(c.x, 0, c.z).rotated(Vector3.UP, rotation.y)
	data.add_floor(Vector2(lc.x, lc.z), rotation.y, Vector2(8.6, 6.6), deck + 0.02)
	_box(Vector3(9.0, 6.0, 7.0), c + Vector3(0, -3.1, 0), m.stone, Vector3.ZERO, true)
	_box(Vector3(8.6, 0.12, 6.6), c + Vector3(0, -0.04, 0), m.planks)
	for s in [-1.0, 1.0]:
		_stone_lantern(c + Vector3(s * 3.6, 0.0, 2.6))
	_balustrade(c + Vector3(-4.5, 0.0, 3.5), c + Vector3(4.5, 0.0, 3.5))
	_cyl(0.25, 0.25, 1.0, c + Vector3(-3.6, 0.5, -2.6), m.wood, 8)
	_light(c + Vector3(0, 2.5, 3.0))
