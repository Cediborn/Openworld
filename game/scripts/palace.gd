class_name Palace
extends Chateau
## Valcourt Palace: a royal palace in the French Second Empire style, on the
## outer lands just west of Brickton's ridge, facing the ring road
## (data/landmarks.json). Cream stone, tall windows between pilasters, steep
## blue-slate mansard roofs with dormers and taller roofs over the centre and
## end pavilions; a curved arcade round a forecourt with a fountain, a rear
## service wing, a glass conservatory, a gazebo, lawns, hedges and lamps, all
## inside an iron fence with a gate on the road.
##
## Every room is walk-in, lit and furnished. On the ground floor: the Grand
## Foyer with its staircase, the Ballroom and Library one way and the Dining
## Room and Audience Chamber the other (doors in a line), the Kitchen and the
## Servants' Hall in the rear wing, and the Conservatory. Rooms are furnished
## the first time you come near (Chateau.furnish), like Swanmere. From the
## foyer's landing a third flight climbs to the upper storey: the Upper Hall
## round the stairwell, the two royal bedchambers, the Portrait Gallery and
## the Royal Study (doors in a line, as below).
##
## Local space: +z faces the gate and the road; the main block is centred on
## the origin. Reuses Chateau's walls with openings and Fortress's batching.

const MW := 68.0        ## main block width (x)
const MD := 18.0        ## main block depth (z)
const PH1 := 5.5        ## ground storey (the state rooms)
const PH2 := 5.0        ## upper storey
## The stairwell over the foyer's landing (local x0, z0, w, d), open to the upper storey.
const WELL := Rect2(-1.7, -MD * 0.5 + 0.35, 3.4, 6.75)
const WING := Rect2(14.0, -49.0, 12.0, 40.0)   ## rear service wing (x, z, w, d)
const WH1 := 4.5
const CONS := Rect2(-52.0, -6.0, 18.0, 12.0)   ## conservatory
const ARC_C := Vector2(0.0, 22.0)  ## the forecourt arcade: centre and radius
const ARC_R := 24.0
const FENCE := Vector2(70.0, 58.0) ## half size of the grounds
const GAZEBO := Vector2(-46.0, 36.0)
const PDOOR := Vector2(2.2, 3.6)   ## doorways between rooms


func setup_palace(world_data: WorldData, entry: Dictionary, v: Village) -> void:
	data = world_data
	info = entry
	village = v
	isle = float(entry.y) + 0.6
	position = Vector3(entry.x, 0.0, entry.z)
	rotation.y = float(entry.rot)
	_chateau_materials()
	_palace_materials()
	var c := Vector2(entry.x, entry.z)
	for r in [Rect2(-MW * 0.5, -MD * 0.5, MW, MD), WING, CONS]:
		var mid: Vector2 = r.get_center()
		data.add_floor(c + mid.rotated(-rotation.y), rotation.y, r.size, isle)
	_main_block()
	_wing()
	_conservatory()
	_arcade()
	_grounds()
	_commit()


func _palace_materials() -> void:
	if ResourceLoader.exists(Structures.TEX + "white_plaster_rough_01/albedo.jpg"):
		m.stone = Structures.tex_mat("white_plaster_rough_01", Color(1.0, 0.96, 0.88), 0.3)   # fine cream render
	else:
		m.stone = Structures.tex_mat("plastered_stone_wall", Color.WHITE, 0.3).duplicate()   # (shared: copy before changing)
		m.stone.albedo_texture = null   # smooth cream render; the normal map keeps the plaster's relief
		m.stone.albedo_color = Color(0.92, 0.89, 0.8)
	# Pale dressed ashlar for quoins, cornices and stairs; a slate mansard.
	m.dressed = Structures.tex_mat_any(["medieval_blocks_03", "castle_brick_07"], Color(1.25, 1.22, 1.15), 0.8)
	m.slate = Chateau.slate_mat(Color(0.15, 0.23, 0.5))
	m.mansard = (m.slate as StandardMaterial3D).duplicate()
	m.mansard.cull_mode = BaseMaterial3D.CULL_DISABLED   # the hipped roofs are built by hand: lit from either side
	m.marble = Structures.tex_mat("marble_01", Color(0.95, 0.93, 0.9), 0.4, 0.25)   # plain polished stone until marble_01 arrives
	m.iron = Structures.plain(Color(0.07, 0.07, 0.08), 0.5, 0.7)
	m.gold = Structures.plain(Color(0.78, 0.6, 0.25), 0.35, 0.8)
	m.gravel = Structures.tex_mat("cobblestone_floor_05", Color(0.95, 0.92, 0.85), 0.8)
	m.hedge = Structures.plain(Color(0.16, 0.32, 0.14), 0.95)
	var cg := StandardMaterial3D.new()
	cg.albedo_color = Color(0.75, 0.88, 0.92, 0.22)
	cg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cg.roughness = 0.05
	cg.metallic = 0.3
	m.cglass = cg


## A hipped (mansard) roof: a w-by-d base rising h to a top inset by `inset` on every side.
func _hip(w: float, d: float, h: float, inset: float, pos: Vector3, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := [Vector3(-w, 0, -d) * 0.5, Vector3(w, 0, -d) * 0.5, Vector3(w, 0, d) * 0.5, Vector3(-w, 0, d) * 0.5]
	var tw := maxf(w * 0.5 - inset, 0.05)
	var td := maxf(d * 0.5 - inset, 0.05)
	var t := [Vector3(-tw, h, -td), Vector3(tw, h, -td), Vector3(tw, h, td), Vector3(-tw, h, td)]
	for k in 4:
		var a: Vector3 = b[k]
		var bb: Vector3 = b[(k + 1) % 4]
		var ta: Vector3 = t[k]
		var tb: Vector3 = t[(k + 1) % 4]
		var n := (bb - a).cross(ta - a).normalized()
		for v in [a, bb, ta, bb, tb, ta]:
			st.set_normal(-n)
			st.set_uv(Vector2(v.x + v.z, v.y) * 0.25)
			st.add_vertex(v)
	for v in [t[0], t[2], t[1], t[0], t[3], t[2]]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(v.x, v.z) * 0.25)
		st.add_vertex(v)
	st.generate_tangents()   # the slate has a normal map
	_add(st.commit(), Transform3D(Basis(), pos), mat)


## A storey of facade with tall windows between pilasters along a wall from a to b (local xz).
func _facade(a: Vector2, b: Vector2, y0: float, h: float, win: Vector2, skip := []) -> void:
	var len := a.distance_to(b)
	var dir := (b - a) / len
	var out := Vector2(dir.y, -dir.x)   # outward for walls drawn clockwise
	var yaw := atan2(dir.x, dir.y) - PI * 0.5
	var n := int(len / 4.2)
	for k in n + 1:
		var p := a + dir * (len * k / n) + out * 0.42
		_box(Vector3(0.6, h, 0.16), _p(p.x, y0 + h * 0.5, p.y), m.dressed, Vector3(0, yaw, 0))
	for k in n:
		var t := len * (k + 0.5) / n
		if skip.any(func(s: float) -> bool: return absf(s - t) < 2.0):
			continue
		var p := a + dir * t
		_box(Vector3(win.x, win.y, T + 0.08), _p(p.x, y0 + 0.9 + win.y * 0.5, p.y), m.glass, Vector3(0, yaw, 0))
		_box(Vector3(win.x + 0.4, 0.25, 0.3), _p(p.x + out.x * 0.35, y0 + 0.85, p.y + out.y * 0.35), m.dressed, Vector3(0, yaw, 0))
		_box(Vector3(win.x + 0.5, 0.35, 0.3), _p(p.x + out.x * 0.35, y0 + win.y + 1.15, p.y + out.y * 0.35), m.dressed, Vector3(0, yaw, 0))


## The parts of rect r around the hole (a rect inside it): up to four rects.
static func _around(r: Rect2, hole: Rect2) -> Array:
	var out := []
	if hole.position.y > r.position.y:
		out.append(Rect2(r.position.x, r.position.y, r.size.x, hole.position.y - r.position.y))
	if hole.end.y < r.end.y:
		out.append(Rect2(r.position.x, hole.end.y, r.size.x, r.end.y - hole.end.y))
	out.append(Rect2(r.position.x, hole.position.y, hole.position.x - r.position.x, hole.size.y))
	out.append(Rect2(hole.end.x, hole.position.y, r.end.x - hole.end.x, hole.size.y))
	return out


# ---------- The main block ----------

func _main_block() -> void:
	var hw := MW * 0.5
	var hd := MD * 0.5
	_box(Vector3(MW + 1.2, 1.2, MD + 1.2), _p(0, -0.6, 0), m.dressed, Vector3.ZERO, true)
	_box(Vector3(MW, 0.08, MD), _p(0, 0.02, 0), m.marble)
	# Ground storey: front with the main door, back with the door to the wing,
	# the west end opening into the conservatory, and the rooms in a line.
	_cwall(Vector2(-hw, hd), Vector2(hw, hd), [[hw, 2.8, 4.2]], PH1)
	_cwall(Vector2(-hw, -hd), Vector2(hw, -hd), [[hw + 20.0, 1.8, 3.0]], PH1)
	_cwall(Vector2(-hw, -hd), Vector2(-hw, hd), [[hd, 2.2, 3.2]], PH1)
	_cwall(Vector2(hw, -hd), Vector2(hw, hd), [], PH1)
	for x in [-24.0, -9.0, 9.0, 24.0]:
		_cwall(Vector2(x, -hd), Vector2(x, hd), [[hd, PDOOR.x, PDOOR.y]], PH1)
	_facade(Vector2(hw, hd), Vector2(-hw, hd), 0.0, PH1, Vector2(1.5, 3.2), [hw])
	_facade(Vector2(-hw, -hd), Vector2(hw, -hd), 0.0, PH1, Vector2(1.5, 3.2), [hw + 20.0])
	# Upper storey: a floor (open over the stairwell), walls and doors as below,
	# cornices and the mansard roofs.
	for r in _around(Rect2(-hw, -hd, MW, MD), WELL):
		var c: Vector2 = r.get_center()
		_box(Vector3(r.size.x, 0.3, r.size.y), _p(c.x, PH1 - 0.13, c.y), m.planks, Vector3.ZERO, true)
		_box(Vector3(r.size.x, 0.05, r.size.y), _p(c.x, PH1 - 0.3, c.y), m.stone)   # plaster ceilings
	_cwall(Vector2(-hw, hd), Vector2(hw, hd), [], PH2, PH1)
	_cwall(Vector2(-hw, -hd), Vector2(hw, -hd), [], PH2, PH1)
	_cwall(Vector2(-hw, -hd), Vector2(-hw, hd), [], PH2, PH1)
	_cwall(Vector2(hw, -hd), Vector2(hw, hd), [], PH2, PH1)
	for x in [-24.0, -9.0, 9.0, 24.0]:
		_cwall(Vector2(x, -hd), Vector2(x, hd), [[hd, PDOOR.x, 3.2]], PH2, PH1)
	_facade(Vector2(hw, hd), Vector2(-hw, hd), PH1, PH2, Vector2(1.3, 2.4))
	_facade(Vector2(-hw, -hd), Vector2(hw, -hd), PH1, PH2, Vector2(1.3, 2.4))
	for z in [-hd, hd]:
		_box(Vector3(MW + 0.8, 0.4, 0.9), _p(0, PH1 + 0.1, z), m.dressed)
	for x in [-hw, hw]:
		_box(Vector3(0.9, 0.4, MD + 0.8), _p(x, PH1 + 0.1, 0), m.dressed)
	_box(Vector3(MW + 1.2, 0.6, MD + 1.2), _p(0, PH1 + PH2, 0), m.dressed)
	var top := PH1 + PH2 + 0.3
	_hip(MW + 0.6, MD + 0.6, 4.8, 2.2, _p(0, top, 0), m.mansard)
	_box(Vector3(MW - 3.8, 0.25, 0.25), _p(0, top + 4.85, 0), m.iron)
	# Dormers on both slopes.
	for side in [-1.0, 1.0]:
		for k in 11:
			var x := -hw + 5.0 + k * (MW - 10.0) / 10.0
			if absf(x) < 9.0 or absf(absf(x) - 28.0) < 6.5:
				continue
			var z: float = side * (hd - 0.4)
			_box(Vector3(1.4, 2.0, 1.6), _p(x, top + 1.2, z), m.stone)
			_box(Vector3(0.9, 1.3, 0.1), _p(x, top + 1.2, z + side * 0.81), m.glass)
			_hip(1.7, 1.9, 0.8, 0.6, _p(x, top + 2.2, z), m.mansard)
	# Pavilions: the centre and the two ends stand forward and carry taller roofs.
	for p in [[0.0, 16.0, 8.5], [-28.0, 12.0, 7.0], [28.0, 12.0, 7.0]]:
		var x: float = p[0]
		var w: float = p[1]
		for s in [-1.0, 1.0]:   # (forward of the walls only: the rooms run on behind)
			_box(Vector3(w, PH2, 1.0), _p(x, PH1 + PH2 * 0.5, s * (hd + 0.5)), m.stone)
		_box(Vector3(w + 0.8, 0.6, MD + 2.8), _p(x, PH1 + PH2, 0), m.dressed)
		_hip(w + 0.4, MD + 2.4, p[2], w * 0.32, _p(x, top, 0), m.mansard)
		_box(Vector3(maxf(w * 0.36, 1.0), 0.3, MD + 2.4 - w * 0.64), _p(x, top + p[2], 0), m.iron)
		_cyl(0.05, 0.05, 2.0, _p(x, top + p[2] + 1.0, 0), m.gold, 6)
		for s in [-1.0, 1.0]:
			_box(Vector3(w - 2.0, 3.0, 0.1), _p(x, PH1 + 1.9, s * (hd + 1.02)), m.glass)
	# Portico: four columns, a balcony over the door, and steps.
	for x in [-5.4, -2.2, 2.2, 5.4]:
		_cyl(0.42, 0.48, PH1 - 0.3, _p(x, (PH1 - 0.3) * 0.5, hd + 3.4), m.dressed, 12)
		_box(Vector3(1.1, 0.4, 1.1), _p(x, PH1 - 0.1, hd + 3.4), m.dressed)
	Structures.collider(self, Vector3(0.9, PH1, 0.9), _p(-5.4, PH1 * 0.5, hd + 3.4))
	Structures.collider(self, Vector3(0.9, PH1, 0.9), _p(5.4, PH1 * 0.5, hd + 3.4))
	_box(Vector3(13.0, 0.5, 4.6), _p(0, PH1 + 0.15, hd + 2.3), m.dressed)
	for k in 9:
		_cyl(0.09, 0.12, 0.9, _p(-6.0 + k * 1.5, PH1 + 0.85, hd + 4.4), m.dressed, 6)
	_box(Vector3(13.0, 0.15, 0.3), _p(0, PH1 + 1.35, hd + 4.4), m.dressed)
	for k in 3:
		_box(Vector3(12.0 - k * 1.0, 0.2, 0.9), _p(0, -0.5 + 0.2 * k, hd + 4.3 - k * 0.9 + 0.9), m.dressed)
	var steps := Structures.collider(self, Vector3(12.0, 0.1, 4.6), _p(0, -0.3, hd + 3.6), Vector3(atan2(0.6, 4.4), 0, 0))
	steps.set_meta("walkable", true)
	_box(Vector3(2.7, 4.1, 0.15), _p(-1.55, 2.05, hd + 0.5), m.planks, Vector3(0, 0.9, 0))
	_box(Vector3(2.7, 4.1, 0.15), _p(1.55, 2.05, hd + 0.5), m.planks, Vector3(0, -0.9, 0))
	_lantern(_p(-3.6, 3.4, hd + 0.5))
	_lantern(_p(3.6, 3.4, hd + 0.5))
	_light(_p(0, 3.6, hd + 3.0), 14.0)


# ---------- Rear wing and conservatory ----------

func _wing() -> void:
	var r := WING
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var c := r.get_center()
	_box(Vector3(r.size.x + 1.0, 1.2, r.size.y + 0.5), _p(c.x, -0.6, c.y - 0.25), m.dressed, Vector3.ZERO, true)
	_box(Vector3(r.size.x, 0.08, r.size.y), _p(c.x, 0.02, c.y), m.pave)
	_cwall(Vector2(x0, z0), Vector2(x0, z1), [], WH1)
	_cwall(Vector2(x1, z0), Vector2(x1, z1), [], WH1)
	_cwall(Vector2(x0, z0), Vector2(x1, z0), [[r.size.x * 0.5, 1.6, 2.8]], WH1)
	_cwall(Vector2(x0, -29.0), Vector2(x1, -29.0), [[r.size.x * 0.5, 1.8, 2.9]], WH1)
	_facade(Vector2(x0, z1), Vector2(x0, z0), 0.0, WH1, Vector2(1.2, 2.4))
	_facade(Vector2(x1, z0), Vector2(x1, z1), 0.0, WH1, Vector2(1.2, 2.4))
	_box(Vector3(r.size.x, 3.4, r.size.y), _p(c.x, WH1 + 1.7, c.y), m.stone, Vector3.ZERO, true)
	_box(Vector3(r.size.x + 0.8, 0.5, r.size.y + 0.8), _p(c.x, WH1 + 3.4, c.y), m.dressed)
	_box(Vector3(r.size.x - 0.4, 0.05, r.size.y - 0.4), _p(c.x, WH1 - 0.03, c.y), m.stone)
	_hip(r.size.x + 0.4, r.size.y + 0.4, 3.8, 2.0, _p(c.x, WH1 + 3.6, c.y), m.mansard)
	for z in [-40.0, -20.0]:
		_box(Vector3(1.0, 3.0, 1.0), _p(x1 - 2.5, WH1 + 6.2, z), m.dressed)
	_lantern(_p(c.x + 1.2, 3.0, z0 - 0.5))


func _conservatory() -> void:
	var r := CONS
	var c := r.get_center()
	var h := 5.0
	_box(Vector3(r.size.x + 0.6, 0.9, r.size.y + 0.6), _p(c.x, -0.45, c.y), m.dressed, Vector3.ZERO, true)
	_box(Vector3(r.size.x, 0.08, r.size.y), _p(c.x, 0.02, c.y), m.pave)
	# Iron and glass walls; a door to the garden at the far end.
	var sides := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)], [Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)]]
	for sd in sides:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var yaw := atan2(dir.x, dir.y) - PI * 0.5
		var door: bool = sd == sides[2]
		var n := int(len / 1.5)
		for k in n + 1:
			var p := a + dir * (len * k / n)
			_box(Vector3(0.12, h, 0.12), _p(p.x, h * 0.5, p.y), m.iron)
		_box(Vector3(len, 0.15, 0.2), _p((a.x + b.x) * 0.5, h, (a.y + b.y) * 0.5), m.iron, Vector3(0, yaw, 0))
		_box(Vector3(len, 0.5, 0.25), _p((a.x + b.x) * 0.5, 0.25, (a.y + b.y) * 0.5), m.dressed, Vector3(0, yaw, 0))
		if door:
			var mid := (a + b) * 0.5
			for s in [-1.0, 1.0]:
				var q: Vector2 = mid + dir * s * (len * 0.25 + 0.8)
				_box(Vector3(len * 0.5 - 1.6, h - 0.5, 0.04), _p(q.x, h * 0.5 + 0.25, q.y), m.cglass, Vector3(0, yaw, 0), true)
			_box(Vector3(2.0, h - 3.0, 0.04), _p(mid.x, 4.0, mid.y), m.cglass, Vector3(0, yaw, 0))
		else:
			_box(Vector3(len, h - 0.5, 0.04), _p((a.x + b.x) * 0.5, h * 0.5 + 0.25, (a.y + b.y) * 0.5), m.cglass, Vector3(0, yaw, 0), true)
	# Barrel vault of glass on iron ribs.
	var rad := r.size.y * 0.5
	for k in 8:
		var a0 := PI * k / 8.0
		var a1 := PI * (k + 1) / 8.0
		var am := (a0 + a1) * 0.5
		var pz := cos(am) * rad
		var py := sin(am) * rad * 0.6
		_box(Vector3(r.size.x, 0.04, rad * PI / 8.0 * 1.15), _p(c.x, h + py, c.y + pz), m.cglass, Vector3(-(PI * 0.5 - am) * 0.75, 0, 0))
	for k in 7:
		var x := r.position.x + r.size.x * k / 6.0
		for j in 8:
			var am := PI * (j + 0.5) / 8.0
			_box(Vector3(0.1, 0.1, rad * PI / 8.0 * 1.15), _p(x, h + sin(am) * rad * 0.6, c.y + cos(am) * rad), m.iron, Vector3(-(PI * 0.5 - am) * 0.75, 0, 0))
	_box(Vector3(r.size.x, 0.2, 0.2), _p(c.x, h + rad * 0.6, c.y), m.gold)


# ---------- Forecourt arcade and the grounds ----------

func _arcade() -> void:
	var hd := MD * 0.5
	var n := 14
	for k in n:
		if k == n / 2 - 1 or k == n / 2:
			continue   # the way in
		var a0 := PI * k / n
		var a1 := PI * (k + 1) / n
		var p0 := ARC_C + Vector2(cos(a0), sin(a0)) * ARC_R
		var p1 := ARC_C + Vector2(cos(a1), sin(a1)) * ARC_R
		var len := p0.distance_to(p1)
		_cwall(p0, p1, [[len * 0.5, len * 0.55, 3.4]], 5.0, -0.6)
		var mid := (p0 + p1) * 0.5
		var yaw := atan2((p1 - p0).x, (p1 - p0).y) - PI * 0.5
		_box(Vector3(len + 0.2, 0.5, 1.2), _p(mid.x, 4.65, mid.y), m.dressed, Vector3(0, yaw, 0))
		_box(Vector3(len + 0.2, 0.9, 0.5), _p(mid.x, 5.3, mid.y), m.slate, Vector3(0, yaw, 0))
		_cyl(0.12, 0.15, 1.0, _p(p0.x, 5.4, p0.y), m.dressed, 6)
	for s in [-1.0, 1.0]:
		_cwall(Vector2(s * ARC_R, hd + 0.6), Vector2(s * ARC_R, ARC_C.y), [], 5.0, -0.6)
		_box(Vector3(1.2, 0.5, ARC_C.y - hd), _p(s * ARC_R, 4.65, (hd + ARC_C.y) * 0.5), m.dressed)
	# Forecourt: gravel, the fountain, and lamps.
	_box(Vector3(ARC_R * 2.0, 0.06, ARC_C.y - hd + ARC_R), _p(0, -0.56, (hd + ARC_C.y + ARC_R) * 0.5), m.gravel)
	var f := Vector2(0, 30)
	_cyl(3.4, 3.5, 0.8, _p(f.x, -0.2, f.y), m.dressed, 24)
	Structures.collider(self, Vector3(6.6, 0.9, 6.6), _p(f.x, -0.15, f.y))
	_cyl(3.1, 3.1, 0.05, _p(f.x, 0.22, f.y), m.water, 24)
	_cyl(0.4, 0.55, 2.2, _p(f.x, 1.2, f.y), m.dressed, 12)
	_cyl(1.3, 0.4, 0.4, _p(f.x, 2.4, f.y), m.dressed, 16)
	_cyl(1.2, 1.2, 0.04, _p(f.x, 2.62, f.y), m.water, 16)
	_ball(0.35, _p(f.x, 3.0, f.y), m.gold)
	for p in [Vector2(-9, 18), Vector2(9, 18), Vector2(-14, 36), Vector2(14, 36)]:
		_cyl(0.08, 0.1, 3.4, _p(p.x, 1.1, p.y), m.iron, 6)
		_box(Vector3(0.4, 0.5, 0.4), _p(p.x, 2.95, p.y), m.lantern)
	_light(_p(0, 4.0, 30), 18.0)


func _grounds() -> void:
	var g := _rng("grounds")
	var fx := FENCE.x
	var fz := FENCE.y
	var y := -0.6
	# Iron fence on stone piers, a gate on the road side.
	var runs := [[Vector2(-fx, -fz), Vector2(fx, -fz)], [Vector2(fx, -fz), Vector2(fx, fz)], [Vector2(-fx, fz), Vector2(-fx, -fz)], [Vector2(fx, fz), Vector2(4.0, fz)], [Vector2(-4.0, fz), Vector2(-fx, fz)]]
	for run in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var yaw := atan2(dir.x, dir.y) - PI * 0.5
		var mid := (a + b) * 0.5
		Structures.collider(self, Vector3(len, 2.4, 0.3), _p(mid.x, y + 1.2, mid.y), Vector3(0, yaw, 0))
		for h in [0.35, 2.0]:
			_box(Vector3(len, 0.08, 0.08), _p(mid.x, y + h, mid.y), m.iron, Vector3(0, yaw, 0))
		var n := int(len / 0.6)
		for k in n:
			var p := a + dir * (len * (k + 0.5) / n)
			_box(Vector3(0.04, 2.2, 0.04), _p(p.x, y + 1.1, p.y), m.iron)
		for k in int(len / 14.0) + 1:
			var p := a + dir * minf(14.0 * k, len)
			_box(Vector3(0.7, 2.7, 0.7), _p(p.x, y + 1.35, p.y), m.dressed)
			_box(Vector3(0.85, 0.2, 0.85), _p(p.x, y + 2.75, p.y), m.dressed)
	for s in [-1.0, 1.0]:
		_box(Vector3(1.1, 3.6, 1.1), _p(s * 4.0, y + 1.8, fz), m.dressed, Vector3.ZERO, true)
		_ball(0.4, _p(s * 4.0, y + 3.9, fz), m.dressed)
		for k in 9:   # gate leaves, open
			_box(Vector3(0.05, 2.5, 0.05), _p(s * 3.2, y + 1.25, fz - 0.4 - k * 0.4), m.iron)
		for h in [0.3, 1.4, 2.5]:
			_box(Vector3(0.07, 0.07, 3.4), _p(s * 3.2, y + h, fz - 2.0), m.iron)
		_lantern(_p(s * 4.0, y + 3.4, fz + 0.7))
	# The drive: from the road through the gate to the forecourt, and on out to the road.
	_box(Vector3(6.0, 0.08, fz - ARC_C.y - ARC_R + 1.0), _p(0, y + 0.03, (fz + ARC_C.y + ARC_R) * 0.5), m.gravel)
	# (On from the gate to the ring road it is a path in the ground: tools/bake_world.gd.)
	# Paths round the house, to the gazebo and the conservatory door.
	_box(Vector3(MW + 30.0, 0.06, 3.0), _p(-6.0, y + 0.03, -MD * 0.5 - 6.0), m.gravel)
	_box(Vector3(3.0, 0.06, 40.0), _p(GAZEBO.x, y + 0.03, 15.0), m.gravel)
	_box(Vector3(10.0, 0.06, 3.0), _p(-57.0, y + 0.03, 0.0), m.gravel)
	# Hedges, clipped cones and flower beds on the lawns.
	for s in [-1.0, 1.0]:
		_box(Vector3(1.2, 1.0, 9.0), _p(s * 5.5, y + 0.5, fz - 6.5), m.hedge, Vector3.ZERO, true)
		for k in 6:
			var p := Vector2(s * (ARC_R + 8.0 + k * 6.0), 30.0)
			_cyl(0.0, 0.9, 2.6, _p(p.x, y + 1.3, p.y), m.hedge, 10)
			_box(Vector3(2.4, 0.4, 1.4), _p(p.x, y + 0.2, p.y + 4.0), m.leaf)
			_ball(0.2, _p(p.x + g.randf_range(-0.8, 0.8), y + 0.5, p.y + 4.0), m.bloom)
	# Gazebo: eight columns under a domed roof, benches inside.
	var gz := GAZEBO
	_cyl(4.4, 4.6, 0.5, _p(gz.x, y + 0.25, gz.y), m.dressed, 8)
	Structures.collider(self, Vector3(6.0, 0.5, 6.0), _p(gz.x, y + 0.25, gz.y))
	for k in 8:
		var a := TAU * k / 8.0
		var p := gz + Vector2(cos(a), sin(a)) * 4.0
		_cyl(0.18, 0.2, 3.2, _p(p.x, y + 2.1, p.y), m.marble, 8)
		if k != 2:
			var b := gz + Vector2(cos(a + PI / 8.0), sin(a + PI / 8.0)) * 3.3
			_box(Vector3(2.2, 0.12, 0.5), _p(b.x, y + 0.95, b.y), m.planks, Vector3(0, -(a + PI / 8.0) + PI * 0.5, 0))
	_cyl(4.8, 4.8, 0.4, _p(gz.x, y + 3.9, gz.y), m.dressed, 8)
	_cyl(0.3, 4.6, 2.6, _p(gz.x, y + 5.4, gz.y), m.slate, 8)
	_ball(0.35, _p(gz.x, y + 6.9, gz.y), m.gold)


# ---------- Rooms ----------

## The ground floor rooms: [name, kind, centre, yaw, width, depth, door x, the room you come from].
## Width runs along the doorway wall; the doorway faces the room's +z.
func _room_defs() -> Array:
	var hd := MD * 0.5
	var w := MD - T
	return [
		["Grand Foyer", "foyer", Vector2(0, 0), 0.0, 18.0 - T, w, 0.0, ""],
		["Ballroom", "ballroom", Vector2(-16.5, 0), PI * 0.5, w, 15.0 - T, 0.0, "Grand Foyer"],
		["Library", "library", Vector2(-29.0, 0), PI * 0.5, w, 10.0 - T, 0.0, "Ballroom"],
		["Conservatory", "conservatory", CONS.get_center(), PI * 0.5, CONS.size.y - 0.3, CONS.size.x - 0.6, 0.0, "Library"],
		["Dining Room", "dining", Vector2(16.5, 0), -PI * 0.5, w, 15.0 - T, 0.0, "Grand Foyer"],
		["Audience Chamber", "audience", Vector2(29.0, 0), -PI * 0.5, w, 10.0 - T, 0.0, "Dining Room"],
		["Kitchen", "kitchen", Vector2(20.0, -hd - 10.0), 0.0, WING.size.x - T, 20.0 - T, 0.0, "Dining Room"],
		["Servants' Hall", "servants", Vector2(20.0, -hd - 30.0), 0.0, WING.size.x - T, 20.0 - T, 0.0, "Kitchen"],
	]


## A piece of furniture batched with the palace: a box in the room's frame.
func _rbox(rr: Node3D, size: Vector3, pos: Vector3, mat: Material, solid := false, rot := Vector3.ZERO) -> void:
	var xf := rr.transform * Transform3D(Basis.from_euler(rot), pos)
	var b := BoxMesh.new()
	b.size = size
	_add(b, xf, mat)
	if solid:
		Structures.collider(self, size, xf.origin, xf.basis.get_euler())


func _rcyl(rr: Node3D, r0: float, r1: float, h: float, pos: Vector3, mat: Material, sides := 10) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	_add(c, rr.transform * Transform3D(Basis(), pos), mat)


func _rball(rr: Node3D, r: float, pos: Vector3, mat: Material, scl := Vector3.ONE) -> void:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	_add(s, rr.transform * Transform3D(Basis.from_scale(scl), pos), mat)


func _palm(rr: Node3D, pos: Vector3, h: float) -> void:
	_rcyl(rr, 0.12, 0.2, h, pos + Vector3(0, h * 0.5, 0), m.wood, 6)
	for k in 6:
		var a := TAU * k / 6.0
		_rball(rr, 0.8, pos + Vector3(cos(a) * 0.8, h, sin(a) * 0.8), m.leaf, Vector3(1.4, 0.25, 0.6))
	_rcyl(rr, 0.55, 0.45, 0.6, pos + Vector3(0, 0.3, 0), m.dressed, 10)


func furnish() -> void:
	if furnished:
		return
	furnished = true
	Furniture.grand = true
	var wood := Structures.tex_mat_any(["dark_wooden_planks", "weathered_brown_planks"], Color(0.5, 0.3, 0.2), 0.9)
	var red := Color(0.5, 0.08, 0.1)
	var blue := Color(0.12, 0.18, 0.42)
	for d in _room_defs():
		var root := Node3D.new()
		root.name = "Room_" + str(d[1])
		root.position = _p(d[2].x, 0.06, d[2].y)
		root.rotation.y = d[3]
		add_child(root)
		var bw: float = d[4]
		var bd: float = d[5]
		var tall := WH1 if str(d[1]) in ["kitchen", "servants"] else PH1
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.6)
		l.omni_range = maxf(bw, bd) * 0.85
		l.omni_attenuation = 0.6
		l.position = Vector3(0, tall - 1.2, 0)
		l.visible = false
		root.add_child(l)
		rooms.append({"root": root, "light": l, "name": d[0], "door": Vector3(d[6], 0, bd * 0.5), "from": d[7]})
		match str(d[1]):
			"foyer":
				# A double staircase up to a landing under a great portrait; a runner to the door.
				var back := -bd * 0.5
				_rbox(root, Vector3(10.6, 2.4, 2.4), Vector3(0, 1.2, back + 1.2), m.marble, true)
				for s in [-1.0, 1.0]:
					for k in 8:
						_rbox(root, Vector3(1.8, 0.3 * (k + 1), 0.45), Vector3(s * 4.4, 0.15 * (k + 1), back + 6.0 - k * 0.45), m.marble)
					# (Reaches 0.5 m on into the floor, so the foot has no lip to stop you.)
					var a := atan2(2.4, 3.6)
					var ramp := Structures.collider(self, Vector3(1.8, 0.1, 5.0), (root.transform * Vector3(s * 4.4, 1.2 - sin(a) * 0.5, back + 4.4 + cos(a) * 0.5)), Vector3(0, root.rotation.y, 0) + Vector3(a, 0, 0))
					ramp.set_meta("walkable", true)
					_rbox(root, Vector3(0.12, 0.9, 4.2), Vector3(s * 5.35, 1.8, back + 4.4), m.gold, false, Vector3(atan2(2.4, 3.6), 0, 0))
				for s in [-1.0, 1.0]:   # the landing's rail, open in the middle to the flight up
					_rbox(root, Vector3(1.9, 0.12, 0.12), Vector3(s * 2.55, 3.3, back + 2.35), m.gold)
				_upper_flight(root, back)
				_rbox(root, Vector3(3.4, 2.4, 0.1), Vector3(0, 4.0, back + 0.06), m.gold)
				_rbox(root, Vector3(3.0, 2.0, 0.12), Vector3(0, 4.0, back + 0.08), Structures.plain(Color(0.2, 0.26, 0.3), 0.6))
				Furniture.rug(root, Vector3(0, 0, 3.0), Vector2(3.0, 9.0), red)
				Furniture.chandelier(root, Vector3(0, 4.2, 2.0), 1.2)
				for s in [-1.0, 1.0]:
					_rcyl(root, 0.35, 0.4, 1.1, Vector3(s * 6.5, 0.55, 5.5), m.marble, 12)
					_rball(root, 0.35, Vector3(s * 6.5, 1.5, 5.5), m.marble, Vector3(0.8, 1.3, 0.8))
					_palm(root, Vector3(s * 7.6, 0, -4.0), 2.2)
				Furniture.chair(root, Vector3(-7.4, 0, 3.6), PI * 0.5, wood, 0.8)
				Furniture.chair(root, Vector3(7.4, 0, 3.6), -PI * 0.5, wood, 0.8)
			"ballroom":
				for z in [-3.5, 0.5, 4.5]:
					Furniture.chandelier(root, Vector3(0, 4.4, z), 1.3)
				for k in [0, 1, 3, 4]:   # not over the door to the library
					var x: float = -bw * 0.5 + 1.8 + k * (bw - 3.6) / 4.0
					_rbox(root, Vector3(1.6, 3.4, 0.08), Vector3(x, 2.2, -bd * 0.5 + 0.05), m.glass)
					_rbox(root, Vector3(1.9, 3.7, 0.06), Vector3(x, 2.2, -bd * 0.5 + 0.03), m.gold)
				for x in [-6.5, -4.5, 4.5, 6.5]:
					Furniture.chair(root, Vector3(x, 0, -bd * 0.5 + 1.2), 0.0, wood, 0.8)
				# A grand piano in the corner.
				_rbox(root, Vector3(1.5, 0.35, 2.2), Vector3(6.2, 0.95, 3.6), m.iron, true)
				_rbox(root, Vector3(1.45, 0.06, 2.0), Vector3(6.2, 1.6, 3.2), m.iron, false, Vector3(-0.6, 0, 0))
				for p in [Vector3(5.6, 0.4, 2.7), Vector3(6.8, 0.4, 2.7), Vector3(6.2, 0.4, 4.5)]:
					_rcyl(root, 0.06, 0.07, 0.8, p, m.iron, 6)
				Furniture.chair(root, Vector3(6.2, 0, 2.0), PI, wood, 0.3)
				Furniture.rug(root, Vector3(0, 0, 0.5), Vector2(10.0, 7.0), Color(0.55, 0.45, 0.25))
			"library":
				for k in 4:
					Furniture.shelf(root, Vector3(-bw * 0.5 + 2.0 + k * 1.3, 0, -bd * 0.5 + 0.35), 0.0, wood, _rng("lib%d" % k), "books")
					Furniture.shelf(root, Vector3(bw * 0.5 - 2.0 - k * 1.3, 0, -bd * 0.5 + 0.35), 0.0, wood, _rng("lib%d" % (k + 4)), "books")
				Furniture.fireplace(root, Vector3(-bw * 0.5 + 0.6, 0, 0.5), PI * 0.5, village)
				Furniture.table(root, Vector3(3.0, 0, 0.6), 0.0, wood, 2)
				Furniture.chair(root, Vector3(-5.6, 0, -0.6), PI * 0.4, wood, 1.0)
				Furniture.chair(root, Vector3(-5.6, 0, 1.8), PI * 0.6, wood, 1.0)
				_rcyl(root, 0.08, 0.25, 0.9, Vector3(6.4, 0.45, 2.6), wood, 8)
				_rball(root, 0.45, Vector3(6.4, 1.35, 2.6), Structures.plain(Color(0.3, 0.45, 0.5), 0.6))
				Furniture.rug(root, Vector3(-4.0, 0, 0.6), Vector2(3.0, 3.6), blue)
			"conservatory":
				for p in [Vector3(-3.6, 0, -6.0), Vector3(3.6, 0, -6.0), Vector3(-3.6, 0, -1.5), Vector3(3.6, 0, -1.5), Vector3(-3.6, 0, 3.0), Vector3(3.6, 0, 3.0)]:
					_palm(root, p, 3.4)
					Structures.collider(self, Vector3(1.0, 1.0, 1.0), root.transform * (p + Vector3(0, 0.5, 0)))
				_rcyl(root, 1.4, 1.5, 0.6, Vector3(0, 0.3, -4.0), m.dressed, 16)
				_rcyl(root, 1.25, 1.25, 0.04, Vector3(0, 0.62, -4.0), m.water, 16)
				Structures.collider(self, Vector3(2.8, 0.6, 2.8), root.transform * Vector3(0, 0.3, -4.0))
				for s in [-1.0, 1.0]:
					Furniture.pew(root, Vector3(s * 4.8, 0, 0.8), s * PI * 0.5, 1.6, wood)
					for k in 3:
						_rbox(root, Vector3(0.9, 0.5, 0.9), Vector3(s * 5.3, 0.25, -6.5 + k * 2.6), m.leaf)
						_rball(root, 0.3, Vector3(s * 5.3, 0.65, -6.5 + k * 2.6), m.bloom)
			"dining":
				# Table to the front of the room: the back stays clear for the kitchen door.
				Furniture.table(root, Vector3(2.8, 0, -0.5), PI * 0.5, wood, 0, false, 3.6)
				for k in 5:
					var z := -4.0 + k * 1.75
					Furniture.chair(root, Vector3(1.8, 0, z), PI * 0.5, wood, 1.0)
					Furniture.chair(root, Vector3(3.8, 0, z), -PI * 0.5, wood, 1.0)
				Furniture.chandelier(root, Vector3(2.8, 4.3, -2.0), 1.1)
				Furniture.chandelier(root, Vector3(2.8, 4.3, 2.0), 1.1)
				Furniture.counter(root, Vector3(bw * 0.5 - 0.5, 0, 4.5), -PI * 0.5, 3.0, wood)
				Furniture.fireplace(root, Vector3(-bw * 0.5 + 0.5, 0, 3.0), PI * 0.5, village)
				Furniture.rug(root, Vector3(2.8, 0, -0.5), Vector2(4.0, 10.0), red)
			"audience":
				# The throne on a dais at the far end, banners, a red carpet to it.
				_rbox(root, Vector3(4.0, 0.5, 2.6), Vector3(0, 0.25, -bd * 0.5 + 1.4), m.marble, true)
				Furniture.chair(root, Vector3(0, 0.5, -bd * 0.5 + 1.2), 0.0, Structures.plain(Color(0.7, 0.55, 0.22), 0.35, 0.7), 1.8)
				for x in [-3.2, 3.2]:
					Furniture.banner(root, Vector3(x, 3.2, -bd * 0.5 + 0.05), blue)
					Furniture.candles(root, Vector3(x * 0.7, 0, -bd * 0.5 + 0.9), 3)
				Furniture.banner(root, Vector3(0, 4.0, -bd * 0.5 + 0.05), red)
				Furniture.rug(root, Vector3(0, 0, 0.5), Vector2(2.4, 7.0), red)
				Furniture.chandelier(root, Vector3(0, 4.3, 0.5), 1.1)
				for z in [-0.5, 2.0]:
					Furniture.chair(root, Vector3(-3.5, 0, z), PI * 0.5, wood, 0.9)
					Furniture.chair(root, Vector3(3.5, 0, z), -PI * 0.5, wood, 0.9)
			"kitchen":
				Furniture.fireplace(root, Vector3(-bw * 0.5 + 0.6, 0, -3.0), PI * 0.5, village)
				Furniture.counter(root, Vector3(bw * 0.5 - 0.5, 0, -2.0), -PI * 0.5, 5.0, wood)
				Furniture.table(root, Vector3(-2.6, 0, 2.0), PI * 0.5, wood, 0, true, 1.6)
				Furniture.shelf(root, Vector3(-bw * 0.5 + 0.35, 0, 3.6), PI * 0.5, wood, _rng("pk"), "jars")
				for z in [-8.0, -6.6]:
					Structures.barrel(root, Vector3(bw * 0.5 - 0.7, 0, z))
					Furniture.usable(root, Vector3(bw * 0.5 - 0.7, 0, z), 0.0, "Search the barrel", "barrel", 1.2)
				Furniture.keg(root, Vector3(-bw * 0.5 + 0.7, 0, -8.0))
			"servants":
				Furniture.table(root, Vector3(0, 0, 3.0), PI * 0.5, wood, 0, true, 1.8)
				for k in 3:
					Furniture.bed(root, Vector3(-bw * 0.5 + 1.2 + k * 1.6, 0, -bd * 0.5 + 1.3), 0.0, Color(0.42, 0.38, 0.3), wood, 0.9)
				Furniture.chest(root, Vector3(bw * 0.5 - 0.8, 0, -bd * 0.5 + 0.8), 0.0, wood)
				Furniture.usable(root, Vector3(bw * 0.5 - 0.8, 0, -bd * 0.5 + 0.8), 0.0, "Search the chest", "crate", 1.3)
				Furniture.shelf(root, Vector3(bw * 0.5 - 0.35, 0, 0.0), -PI * 0.5, wood, _rng("ps"), "pots")
				Furniture.candles(root, Vector3(-bw * 0.5 + 0.6, 0, 6.0), 1)
	_furnish_palace_upper(wood, red, blue)
	Furniture.grand = false
	_commit()


## Top of the flight to the upper storey (local xz), where you step off onto the upper floor.
func upper_top() -> Vector3:
	return _p(0, PH1, WELL.end.y + 0.6)


## The flight from the foyer's landing (2.4 m) up through the stairwell to the
## upper storey: open treads on gilt stringers, a hidden ramp to walk on, and
## rails round the well upstairs.
func _upper_flight(rr: Node3D, back: float) -> void:
	var z0 := back + 2.4                 # front edge of the landing
	var z1 := WELL.end.y                 # the upper floor's edge
	var y0 := 2.4
	var y1 := PH1 + 0.02
	var run := z1 - z0
	var rise := y1 - y0
	var ang := atan2(rise, run)
	var slope := sqrt(run * run + rise * rise)
	var wide := 2.8
	var n := 12
	for k in n:
		var t := (k + 0.5) / n
		_rbox(rr, Vector3(wide, 0.08, run / n + 0.04), Vector3(0, y0 + rise * t - 0.02, z0 + run * t), m.marble)
	for s in [-1.0, 1.0]:
		_rbox(rr, Vector3(0.12, 0.35, slope), Vector3(s * (wide * 0.5 + 0.06), (y0 + y1) * 0.5 - 0.1, (z0 + z1) * 0.5), m.gold, false, Vector3(-ang, 0, 0))
		_rbox(rr, Vector3(0.08, 0.08, slope), Vector3(s * (wide * 0.5 + 0.06), (y0 + y1) * 0.5 + 0.95, (z0 + z1) * 0.5), m.gold, true, Vector3(-ang, 0, 0))
	var ramp := Structures.collider(self, Vector3(wide, 0.1, slope), rr.transform * Vector3(0, (y0 + y1) * 0.5 - 0.06, (z0 + z1) * 0.5), Vector3(-ang, 0, 0))
	ramp.set_meta("walkable", true)
	# Rails along the well's open sides upstairs (its back is the wall).
	for s in [-1.0, 1.0]:
		var x: float = WELL.get_center().x + s * (WELL.size.x * 0.5 + 0.05)
		_rbox(rr, Vector3(0.1, 1.0, WELL.size.y), Vector3(x, PH1 + 0.5, WELL.get_center().y), m.gold, true)
		_rbox(rr, Vector3(0.16, 0.08, WELL.size.y), Vector3(x, PH1 + 1.0, WELL.get_center().y), m.gold)


## The upper storey's rooms over the state rooms: the Upper Hall round the
## stairwell, the Queen's and King's Bedchambers, the Portrait Gallery and the
## Royal Study.
func _furnish_palace_upper(wood: Material, red: Color, blue: Color) -> void:
	var g := _rng("pupper")
	var hall := _upper_room("Upper Hall", Vector2(0, 0), 20.0, PH1, PH2)
	Furniture.rug(hall, Vector3(0, 0, 4.5), Vector2(6.0, 3.0), red)
	Furniture.chandelier(hall, Vector3(0, PH2 - 1.0, 3.0), 1.1)
	for s in [-1.0, 1.0]:
		Furniture.pew(hall, Vector3(s * 5.5, 0, -3.0), -s * PI * 0.5, 2.4, wood)
		Furniture.banner(hall, Vector3(s * 5.0, 2.6, -MD * 0.5 + T * 0.5 + 0.06), blue)
		_rball(hall, 0.35, Vector3(s * 7.4, 1.3, 6.8), m.marble, Vector3(0.8, 1.3, 0.8))
		_rcyl(hall, 0.35, 0.4, 0.9, Vector3(s * 7.4, 0.45, 6.8), m.marble, 12)
	for e in [["Queen's Bedchamber", -16.5, Color(0.3, 0.2, 0.45)], ["King's Bedchamber", 16.5, Color(0.12, 0.18, 0.42)]]:
		var x: float = e[1]
		var s := signf(x)
		var b := _upper_room(e[0], Vector2(x, 0), 18.0, PH1, PH2)
		Furniture.bed(b, Vector3(0, 0, -6.4), 0.0, e[2], wood, 1.4)
		for dx in [-2.4, 2.4]:
			Furniture.candles(b, Vector3(dx, 0, -7.6), 2)
		Furniture.fireplace(b, Vector3(s * 6.6, 0, 3.5), -s * PI * 0.5, village)
		Furniture.chest(b, Vector3(0, 0, -4.2), 0.0, wood)
		Furniture.usable(b, Vector3(0, 0, -4.2), 0.0, "Search the chest", "crate", 1.3)
		Furniture.shelf(b, Vector3(-s * 2.5, 0, 8.3), PI, wood, g, "cloth")
		Furniture.table(b, Vector3(2.5 * s, 0, 4.0), 0.0, wood, 2)
		Furniture.rug(b, Vector3(0, 0, -4.5), Vector2(4.0, 3.0), red)
		Furniture.chandelier(b, Vector3(0, PH2 - 1.0, 0), 1.0)
	var gal := _upper_room("Portrait Gallery", Vector2(-29, 0), 14.0, PH1, PH2)
	for z in [-6.0, -2.0, 2.0, 6.0]:
		Furniture.banner(gal, Vector3(-4.6, 2.4, z), [red, blue, Color(0.8, 0.66, 0.3), Color(0.2, 0.35, 0.25)][int(z + 6.0) / 4])
	Furniture.pew(gal, Vector3(0.5, 0, -3.0), PI * 0.5, 2.4, wood)
	Furniture.pew(gal, Vector3(0.5, 0, 3.0), PI * 0.5, 2.4, wood)
	Furniture.rug(gal, Vector3(0, 0, 0), Vector2(3.0, 14.0), blue)
	var st := _upper_room("Royal Study", Vector2(29, 0), 14.0, PH1, PH2)
	for z in [-6.5, -5.2, -3.9, 3.9, 5.2, 6.5]:
		Furniture.shelf(st, Vector3(4.55, 0, z), -PI * 0.5, wood, g, "books")
	Furniture.table(st, Vector3(-0.5, 0, 0), PI * 0.5, wood, 2)
	Furniture.chair(st, Vector3(1.4, 0, 0), -PI * 0.5, wood, 1.1)
	_rcyl(st, 0.08, 0.25, 0.9, Vector3(-3.5, 0.45, 5.5), wood, 8)
	_rball(st, 0.45, Vector3(-3.5, 1.35, 5.5), Structures.plain(Color(0.3, 0.45, 0.5), 0.6))
	Furniture.rug(st, Vector3(0, 0, 0), Vector2(3.6, 4.0), red)
