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
## round bay with a spiral stair.
##
## Local space: +z faces the bridge (the gate). Built with Fortress's batching
## (one mesh per material) and its room lights (on only while you are close).

const W := 40.0       ## outer width of the ranges (x)
const D := 32.0       ## outer depth (z)
const R := 7.0        ## depth of a range
const T := 0.7        ## wall thickness
const H1 := 4.6       ## ground storey (the rooms)
const H2 := 3.6       ## half-timbered upper storey
const RISE := 5.5     ## roof height
const TOWER_R := 4.2
const TOWER_H := 13.0
const ISLE_W := 50.0  ## the island the chateau stands on
const ISLE_D := 42.0
const DOOR := Vector2(1.7, 2.7)  ## room doorways (width, height)
const GATE := Vector2(3.6, 3.9)  ## the gate passage

var isle := 0.0       ## world height of the island top (floors, courtyard)
var moat: Dictionary = {}
var window_mat: StandardMaterial3D
var village: Village
## Rooms are furnished the first time you come near (keeps memory down on phones).
var furnished := false
const FURNISH_AT := 120.0


func setup_chateau(world_data: WorldData, entry: Dictionary, v: Village) -> void:
	data = world_data
	info = entry
	village = v
	moat = entry.moat
	isle = float(moat.level) + 1.9
	position = Vector3(entry.x, 0.0, entry.z)
	rotation.y = float(entry.rot)
	_chateau_materials()
	var c := Vector2(entry.x, entry.z)
	data.add_floor(c, rotation.y, Vector2(ISLE_W, ISLE_D), isle)
	_island()
	_ranges()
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


func set_night(amount: float) -> void:
	super.set_night(amount)
	window_mat.emission_energy_multiplier = lerpf(0.0, 2.2, amount)


func _chateau_materials() -> void:
	m.stone = Structures.tex_mat("rock_face_03", Color(0.74, 0.77, 0.8), 0.35)
	m.dressed = Structures.tex_mat("rock_face_03", Color(0.92, 0.94, 0.96), 0.9)
	m.pave = Structures.tex_mat("cobblestone_floor_05", Color(0.9, 0.87, 0.8), 0.4)
	m.plaster = Structures.tex_mat("plastered_stone_wall", Color(1.05, 0.98, 0.86), 0.35)
	m.slate = Structures.tex_mat("clay_roof_tiles_02", Color(0.22, 0.3, 0.42), 0.7, 0.55)
	m.planks = Structures.tex_mat("weathered_brown_planks", Color(0.6, 0.45, 0.32), 0.6)
	m.timber = Structures.plain(Color(0.2, 0.13, 0.08), 0.85)
	m.copper = Structures.plain(Color(0.55, 0.38, 0.22), 0.4, 0.6)
	m.water = Structures.plain(Color(0.18, 0.3, 0.32), 0.05)
	m.leaf = Structures.plain(Color(0.2, 0.38, 0.16), 0.9)
	m.lily = Structures.plain(Color(0.24, 0.44, 0.18), 0.8)
	m.bloom = Structures.plain(Color(0.98, 0.86, 0.9), 0.7)
	m.wood = Structures.plain(Color(0.25, 0.17, 0.1), 0.85)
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


# ---------- The island and the ranges ----------

func _island() -> void:
	var bottom := float(moat.carve.floor) - 0.5
	var h := isle - bottom
	_box(Vector3(ISLE_W, h, ISLE_D), Vector3(0, bottom + h * 0.5, 0), m.dressed, Vector3.ZERO, true)
	_box(Vector3(ISLE_W - 0.2, 0.2, ISLE_D - 0.2), _p(0, -0.09, 0), m.pave)
	# Water stair at the back, for swimmers.
	var level := float(moat.level)
	for k in 6:
		_box(Vector3(3.0, 0.32, 0.6), Vector3(0, level - 0.3 + 0.32 * k, -ISLE_D * 0.5 - 3.3 + 0.6 * k), m.dressed)
	var ramp := Structures.collider(self, Vector3(3.0, 0.1, 4.0), Vector3(0, (level + isle) * 0.5 - 0.15, -ISLE_D * 0.5 - 1.6), Vector3(-atan2(isle - level, 3.6), 0, 0))
	ramp.set_meta("walkable", true)


## A ground-storey wall from a to b (local xz) with openings: [[t along, width, height]].
func _cwall(a: Vector2, b: Vector2, holes := [], h := H1, y0 := 0.0) -> void:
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
			_box(Vector3(s, h, T), _p(mid.x, y0 + h * 0.5, mid.y), m.stone, Vector3(0, yaw, 0), true)
	for hole in holes:
		var mid: Vector2 = a + dir * float(hole[0])
		var top := h - float(hole[2])
		_box(Vector3(hole[1], top, T), _p(mid.x, y0 + hole[2] + top * 0.5, mid.y), m.stone, Vector3(0, yaw, 0), true)
		_box(Vector3(hole[1] + 0.5, 0.35, T + 0.12), _p(mid.x, y0 + hole[2] + 0.17, mid.y), m.dressed, Vector3(0, yaw, 0))


## Upper storey, windows and roof over a range centred at c (size sx by sz).
func _range_top(c: Vector2, sx: float, sz: float, along_x: bool) -> void:
	_box(Vector3(sx, H2, sz), _p(c.x, H1 + H2 * 0.5, c.y), m.plaster, Vector3.ZERO, true)
	_box(Vector3(sx + 0.3, 0.3, sz + 0.3), _p(c.x, H1 + 0.1, c.y), m.dressed)
	# Timber framing and windows on the two long faces.
	var long := sx if along_x else sz
	var n := int(long / 1.6)
	for side in [-1.0, 1.0]:
		for k in n + 1:
			var s := -long * 0.5 + long * k / n
			var off := Vector2(s, side * (sz * 0.5 + 0.04)) if along_x else Vector2(side * (sx * 0.5 + 0.04), s)
			var post := Vector3(0.2, H2, 0.1) if along_x else Vector3(0.1, H2, 0.2)
			_box(post, _p(c.x + off.x, H1 + H2 * 0.5, c.y + off.y), m.timber)
			if k < n and k % 2 == 1:
				var w := Vector3(0.9, 1.3, 0.1) if along_x else Vector3(0.1, 1.3, 0.9)
				var wo := Vector2(long / n * 0.5, 0) if along_x else Vector2(0, long / n * 0.5)
				_box(w, _p(c.x + off.x + wo.x, H1 + 1.9, c.y + off.y + wo.y), m.glass)
			elif k < n:
				# A diagonal brace across the panel.
				var mid := Vector2(long / n * 0.5, 0) if along_x else Vector2(0, long / n * 0.5)
				var ang := atan2(H2, long / n) * (1.0 if k % 4 == 0 else -1.0)
				var rot := Vector3(0, 0, ang) if along_x else Vector3(ang, 0, 0)
				var size := Vector3(sqrt(H2 * H2 + pow(long / n, 2)), 0.16, 0.08) if along_x else Vector3(0.08, 0.16, sqrt(H2 * H2 + pow(long / n, 2)))
				_box(size, _p(c.x + off.x + mid.x, H1 + H2 * 0.5, c.y + off.y + mid.y), m.timber, rot)
		var rail := Vector3(long, 0.18, 0.1) if along_x else Vector3(0.1, 0.18, long)
		var ro := Vector2(0, side * (sz * 0.5 + 0.05)) if along_x else Vector2(side * (sx * 0.5 + 0.05), 0)
		_box(rail, _p(c.x + ro.x, H1 + H2 * 0.5, c.y + ro.y), m.timber)
	# Steep slate roof, ridge along the range.
	var pm := PrismMesh.new()
	var depth := sz if along_x else sx
	pm.size = Vector3(depth + 1.4, RISE, long + 1.0)
	var yaw := PI * 0.5 if along_x else 0.0
	_add(pm, Transform3D(Basis(Vector3.UP, yaw), _p(c.x, H1 + H2 + RISE * 0.5, c.y)), m.slate)
	_box(Vector3(long + 1.0, 0.22, 0.3) if along_x else Vector3(0.3, 0.22, long + 1.0), _p(c.x, H1 + H2 + RISE, c.y), m.copper)


func _ranges() -> void:
	var hw := W * 0.5
	var hd := D * 0.5
	var ix := hw - R      # courtyard half width (13)
	var iz := hd - R      # courtyard half depth (9)
	var tr := TOWER_R
	var win := func(len: float) -> Array:
		var out := []
		for k in range(1, int(len / 4.0)):
			out.append(k * 4.0)
		return out
	# Outer walls (they stop at the towers), with small windows set in.
	for z in [-hd, hd]:
		var holes := [[hw - tr, GATE.x, GATE.y]] if z > 0 else []
		_cwall(Vector2(-hw + tr, z), Vector2(hw - tr, z), holes)
		for t in win.call(W - tr * 2.0):
			var x: float = -hw + tr + t
			if absf(x) > 4.0:
				_box(Vector3(0.8, 1.3, T + 0.06), _p(x, 2.3, z), m.glass)
	for x in [-hw, hw]:
		_cwall(Vector2(x, -hd + tr), Vector2(x, hd - tr))
		for t in win.call(D - tr * 2.0):
			_box(Vector3(T + 0.06, 1.3, 0.8), _p(x, 2.3, -hd + tr + t), m.glass)
	# Courtyard walls with the room doorways (see ROOMS) and the gate passage.
	_cwall(Vector2(-ix, -iz), Vector2(ix, -iz), [[ix - 9.0, DOOR.x, DOOR.y], [ix - 0.5, DOOR.x, DOOR.y], [ix + 8.5, DOOR.x, DOOR.y]])
	_cwall(Vector2(-ix, iz), Vector2(ix, iz), [[ix - 7.0, DOOR.x, DOOR.y], [ix, GATE.x, GATE.y], [ix + 7.0, DOOR.x, DOOR.y]])
	_cwall(Vector2(-ix, -iz), Vector2(-ix, iz), [[iz, DOOR.x, DOOR.y]])
	_cwall(Vector2(ix, -iz), Vector2(ix, iz), [[iz, DOOR.x, DOOR.y]])
	# Partitions between rooms.
	for s in [-1.0, 1.0]:
		_cwall(Vector2(s * hw, -iz), Vector2(s * ix, -iz))
		_cwall(Vector2(s * hw, iz), Vector2(s * ix, iz))
		_cwall(Vector2(s * 2.3, iz), Vector2(s * 2.3, hd))
	_cwall(Vector2(-5.0, -hd), Vector2(-5.0, -iz))
	_cwall(Vector2(4.0, -hd), Vector2(4.0, -iz))
	# Upper storeys and roofs.
	_range_top(Vector2(0, -hd + R * 0.5), W, R, true)
	_range_top(Vector2(0, hd - R * 0.5), W, R, true)
	_range_top(Vector2(-hw + R * 0.5, 0), R, iz * 2.0, false)
	_range_top(Vector2(hw - R * 0.5, 0), R, iz * 2.0, false)
	for p in [Vector2(-14, -hd + 1.5), Vector2(-1, -hd + 1.5), Vector2(12, hd - 1.5)]:
		_box(Vector3(1.3, 3.6, 1.0), _p(p.x, H1 + H2 + RISE * 0.6, p.y), m.dressed)
		_box(Vector3(1.5, 0.25, 1.2), _p(p.x, H1 + H2 + RISE * 0.6 + 1.9, p.y), m.dressed)


# ---------- Towers and gatehouse ----------

func _towers_c() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector2(sx * W * 0.5, sz * D * 0.5)
			# Ground storey: an arc of wall outside the ranges, open to the corner room.
			var n := 16
			for k in n:
				var a0 := TAU * k / n
				var a1 := TAU * (k + 1) / n
				var mid := c + Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * TOWER_R
				if absf(mid.x) < W * 0.5 - 0.2 and absf(mid.y) < D * 0.5 - 0.2:
					continue
				var p0 := c + Vector2(cos(a0), sin(a0)) * TOWER_R
				var p1 := c + Vector2(cos(a1), sin(a1)) * TOWER_R
				_cwall(p0, p1)
				if k % 4 == 1:
					var d := (mid - c).normalized()
					_box(Vector3(0.5, 1.4, 0.5), _p(mid.x + d.x * 0.1, 2.4, mid.y + d.y * 0.1), m.glass, Vector3(0, atan2(d.x, d.y), 0))
			_cyl(TOWER_R + 0.15, TOWER_R + 0.15, 0.3, _p(c.x, 0.03, c.y), m.planks, 16)
			# Upper tower, string course, corbelled top and the cone roof.
			var up := TOWER_H - H1
			_cyl(TOWER_R + 0.35, TOWER_R + 0.35, up, _p(c.x, H1 + up * 0.5, c.y), m.stone, 16)
			var body := StaticBody3D.new()
			var col := CollisionShape3D.new()
			col.shape = CylinderShape3D.new()
			(col.shape as CylinderShape3D).radius = TOWER_R + 0.35
			(col.shape as CylinderShape3D).height = up
			body.add_child(col)
			body.position = _p(c.x, H1 + up * 0.5, c.y)
			add_child(body)
			_cyl(TOWER_R + 0.7, TOWER_R + 0.4, 0.6, _p(c.x, TOWER_H - 0.2, c.y), m.dressed, 16)
			_cyl(0.0, TOWER_R + 0.9, 7.5, _p(c.x, TOWER_H + 3.85, c.y), m.slate, 16)
			_cyl(0.05, 0.05, 1.6, _p(c.x, TOWER_H + 8.2, c.y), m.copper, 6)
			_ball(0.18, _p(c.x, TOWER_H + 7.7, c.y), m.copper)
			for k in 4:
				var a := TAU * (k + 0.5) / 4.0
				var q := c + Vector2(cos(a), sin(a)) * (TOWER_R + 0.38)
				_box(Vector3(0.6, 1.2, 0.6), _p(q.x, H1 + 4.2 + (k % 2) * 2.2, q.y), m.glass, Vector3(0, -a, 0))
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
	for s in [-1.0, 1.0]:
		var x: float = s * (GATE.x * 0.5 + 1.35)
		_box(Vector3(2.7, tall, dz), _p(x, tall * 0.5, z0 + dz * 0.5), m.stone, Vector3.ZERO, true)
		# Gate leaves standing open against the passage walls.
		_box(Vector3(0.12, GATE.y - 0.2, GATE.x * 0.5), _p(s * (GATE.x * 0.5 - 0.1), GATE.y * 0.5, z1 - GATE.x * 0.25 - 0.3), m.planks)
		# Corner turrets on corbels.
		var t := Vector2(s * (GATE.x * 0.5 + 2.6), z1 - 0.2)
		_cyl(1.0, 0.4, 1.4, _p(t.x, 5.3, t.y), m.dressed, 10)
		_cyl(1.0, 1.0, 4.4, _p(t.x, 8.2, t.y), m.stone, 10)
		_cyl(0.0, 1.3, 3.6, _p(t.x, 12.2, t.y), m.slate, 10)
	var top := tall - GATE.y
	_box(Vector3(GATE.x, top, dz), _p(0, GATE.y + top * 0.5, z0 + dz * 0.5), m.stone, Vector3.ZERO, true)
	_box(Vector3(GATE.x + 0.5, 0.45, 0.3), _p(0, GATE.y + 0.2, z1 + 0.05), m.dressed)
	# Raised portcullis.
	for k in 6:
		_box(Vector3(0.08, 1.4, 0.08), _p(-GATE.x * 0.5 + 0.3 + k * 0.6, GATE.y - 0.5, z1 - 0.6), m.timber)
	# Half-timbered upper storey and a steep spire roof.
	var gw := GATE.x + 5.4
	_box(Vector3(gw, 3.6, dz + 4.0), _p(0, tall + 1.8, z0 + dz * 0.5 - 1.5), m.plaster, Vector3.ZERO, true)
	for k in 7:
		var x := -gw * 0.5 + gw * k / 6.0
		_box(Vector3(0.2, 3.6, 0.1), _p(x, tall + 1.8, z1 + 0.54), m.timber)
	_box(Vector3(1.0, 1.4, 0.1), _p(0, tall + 2.0, z1 + 0.56), m.glass)
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = (gw + 1.2) * 0.72
	spire.height = 9.0
	spire.radial_segments = 4
	spire.rings = 1
	_add(spire, Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(1.0, 1.0, (dz + 5.0) / (gw + 1.2))), _p(0, tall + 3.6 + 4.5, z0 + dz * 0.5 - 1.5)), m.slate)
	_cyl(0.06, 0.06, 2.0, _p(0, tall + 3.6 + 9.6, z0 + dz * 0.5 - 1.5), m.copper, 6)
	_lantern(_p(-GATE.x * 0.5 - 0.3, 3.3, z1 + 0.5))
	_lantern(_p(GATE.x * 0.5 + 0.3, 3.3, z1 + 0.5))
	_light(_p(0, 3.2, z1 + 1.5), 12.0)


# ---------- Courtyard, bridge and moat ----------

func _courtyard() -> void:
	# Fountain: a round basin, a pillar and a spilling bowl.
	_cyl(2.4, 2.5, 0.7, _p(0, 0.35, 0), m.dressed, 20)
	Structures.collider(self, Vector3(4.6, 0.7, 4.6), _p(0, 0.35, 0))
	_cyl(2.15, 2.15, 0.05, _p(0, 0.72, 0), m.water, 20)
	_cyl(0.3, 0.4, 1.8, _p(0, 1.3, 0), m.dressed, 10)
	_cyl(0.9, 0.3, 0.35, _p(0, 2.2, 0), m.dressed, 14)
	_cyl(0.8, 0.8, 0.04, _p(0, 2.39, 0), m.water, 14)
	# Box hedges and clipped bushes in the four corners of the yard.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector2(sx * 9.0, sz * 5.5)
			_box(Vector3(3.6, 0.7, 2.2), _p(c.x, 0.35, c.y), m.leaf, Vector3.ZERO, true)
			_ball(0.7, _p(c.x, 1.2, c.y), m.leaf)
			_ball(0.25, _p(c.x + 1.2, 0.8, c.y), m.bloom)
			_ball(0.25, _p(c.x - 1.2, 0.8, c.y), m.bloom)
	for x in [-6.0, 6.0]:
		_cyl(0.07, 0.09, 2.6, _p(x, 1.3, 2.0), m.timber, 6)
		_box(Vector3(0.35, 0.45, 0.35), _p(x, 2.75, 2.0), m.lantern)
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
	_box(Vector3(GATE.x + 0.4, 0.5, len + 0.6), Vector3(0, ym - 0.25, mid), m.pave, Vector3(-tilt, 0, 0))
	var deck := Structures.collider(self, Vector3(GATE.x + 0.4, 0.3, len + 1.0), Vector3(0, ym - 0.15, mid), Vector3(-tilt, 0, 0))
	deck.set_meta("walkable", true)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.45, 0.9, len + 0.6), Vector3(s * (GATE.x * 0.5 + 0.4), ym + 0.45, mid), m.dressed, Vector3(-tilt, 0, 0), true)
	# Two arches on piers standing in the water.
	var level := float(moat.level)
	for k in 2:
		var z := z0 + len * (0.33 + 0.34 * k)
		_box(Vector3(GATE.x + 1.0, ym - level + 4.0, 1.4), Vector3(0, (ym + level - 4.0) * 0.5 - 0.4, z), m.dressed)


func _moat_dressing() -> void:
	var r := float(moat.radius)
	var level := float(moat.level)
	var g := _rng("moat")
	# Stone kerb round the bank (scenery: the bank behind it can be climbed).
	var n := 56
	for k in n:
		var a := TAU * (k + 0.5) / n
		var p := Vector2(sin(a), cos(a)) * (r + 0.4)
		if absf(p.x) < GATE.x and p.y > 0.0:
			continue
		var gp := to_global(Vector3(p.x, 0, p.y))
		var top := maxf(data.terrain_height(gp.x, gp.z) + 0.3, level + 0.6)
		var h := top - (level - 1.0)
		_box(Vector3(TAU * (r + 0.4) / n + 0.1, h, 0.8), Vector3(p.x, top - h * 0.5, p.y), m.dressed, Vector3(0, a, 0))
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
	var wood := Structures.wood(Color(0.42, 0.28, 0.18))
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
