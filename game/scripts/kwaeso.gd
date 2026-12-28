class_name Kwaeso
extends Fortress
## Kwaeso: a village in a palm forest in the outer lands, south-east of the
## island, just off the ring road. Built after the user's two reference
## pictures (production/qa/reference/kwaeso_aerial.jpg, kwaeso_house.jpg):
## at its heart the round timber hall, a ring gallery under a ribbed roof that
## rises to an open ring over a courtyard pool; round it a paved ring path with
## eight pergola stalls; outside that, seven thatched round houses facing the
## hall, each with curved clay benches and red cushions round a stone fire pit,
## niches with pots, carved masks and a striped curtain; palms all round.
##
## The buildings are modelled in Blender (tools/blender/kwaeso_assets.py ->
## assets/village/*.glb) and instanced here; this script places them and adds
## their colliders, floors, paths, palms and hearth lights. Every building is
## one storey and can be walked into.
##
## Village space: +z runs out of the village to the ring road (its entrance);
## a place at bearing phi (degrees) and radius r is (sin phi * r, cos phi * r).

const ASSETS := "res://assets/village/"
const FLOOR := 0.12           ## floor tops of the hall, houses and stalls (one easy step)
## The hall (the Blender script's H_* values).
const HALL_COURT := 6.6       ## inner ring of posts round the courtyard
const HALL_WALL := 13.0       ## outer lattice wall
const HALL_DECK := 13.4       ## deck radius
const POOL_RIM := 4.75
const PATH_RING := Vector2(22.0, 27.0)   ## the paved ring path's inner and outer radius
const STALL_R := 33.0
const STALL_SIZE := Vector2(6.0, 4.5)
const HOUSE_R := 52.0
## The round houses (the Blender script's R_IN, R_OUT, WALL_H).
const R_IN := 4.3
const R_OUT := 4.6
const WALL_H := 3.0
## Clay benches inside a house: [from, to] degrees from its doorway.
const BENCHES := [[24.0, 82.0], [98.0, 138.0], [-108.0, -24.0], [162.0, 198.0]]
const STALLS := ["Weaver", "Potter", "Drum Maker", "Carver", "Bead Seller", "Spice Seller", "Basket Maker", "Smith"]
const HOUSES := ["Chief's House", "Elder Ama's House", "The Healer's House", "The Hunter's House", "The Storyteller's House", "Kofi's House", "Esi's House"]
const PALMS := 150

var base := 0.0
var village: Village
## Each round house: {"name", "phi", "xf" (its frame in village space, door at +z), "root"}.
var houses: Array[Dictionary] = []
## Each stall: {"name", "phi", "xf" (open side at +z), "root"}.
var stalls: Array[Dictionary] = []
var hall: Node3D
var palms: MultiMeshInstance3D
## Where each palm stands (village space): the multimesh keeps no transforms on a headless server.
var palm_spots: Array[Vector3] = []


func setup_village(world_data: WorldData, entry: Dictionary, v: Village) -> void:
	data = world_data
	info = entry
	village = v
	position = Vector3(entry.x, 0.0, entry.z)
	rotation.y = float(entry.rot)
	base = data.terrain_height(entry.x, entry.z)
	_materials()
	m.dirt = Structures.tex_mat("dirt_floor", Color(0.9, 0.74, 0.56), 0.3)
	_round_hall()
	for k in 8:
		var phi := 22.5 + 45.0 * k
		stalls.append({"name": STALLS[k], "phi": phi, "xf": frame(phi, STALL_R)})
	for k in 7:
		var phi := 45.0 * (k + 1)
		houses.append({"name": HOUSES[k], "phi": phi, "xf": frame(phi, HOUSE_R)})
	for s in stalls:
		_stall(s)
	for h in houses:
		_house(h)
	_paths()
	_palms()
	_commit()
	SolidParts.join(self)


## Village-space point at bearing phi (degrees), radius r, height y above the ground.
func at(phi: float, r: float, y := 0.0) -> Vector3:
	var a := deg_to_rad(phi)
	return Vector3(sin(a) * r, base + y, cos(a) * r)


## The frame of a building at bearing phi, radius r, its open side (+z) facing the hall.
func frame(phi: float, r: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(phi) + PI), at(phi, r))


func _place(file: String, xf: Transform3D) -> Node3D:
	var n: Node3D = (Preloader.fetch(ASSETS + file) as PackedScene).instantiate()
	n.transform = xf
	add_child(n)
	return n


## A box collider in frame xf: size, centre and yaw in that frame.
func _solid(xf: Transform3D, size: Vector3, c: Vector3, yaw := 0.0) -> void:
	Structures.collider(self, size, xf * c, Vector3(0, xf.basis.get_euler().y + yaw, 0))


func _round_solid(xf: Transform3D, r: float, h: float, y0 := 0.0) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	col.shape = shape
	body.add_child(col)
	body.position = xf * Vector3(0, y0 + h * 0.5, 0)
	add_child(body)


## Boxes along a ring (radius r, depth d, height h from y0), from a0 to a1 degrees in frame xf.
func _arc_solid(xf: Transform3D, r: float, d: float, y0: float, h: float, a0: float, a1: float, step := 8.0) -> void:
	var n := maxi(1, ceili((a1 - a0) / step))
	var span := (a1 - a0) / n
	for i in n:
		var th := deg_to_rad(a0 + span * (i + 0.5))
		var chord := 2.0 * r * sin(deg_to_rad(span) * 0.5) + 0.06
		_solid(xf, Vector3(chord, h, d), Vector3(sin(th) * r, y0 + h * 0.5, cos(th) * r), th)


func _floor(c: Vector3, size: Vector2, yaw: float, y: float) -> void:
	var g := position + Basis(Vector3.UP, rotation.y) * Vector3(c.x, 0, c.z)
	data.add_floor(Vector2(g.x, g.z), rotation.y + yaw, size, y)


# ---------- The hall ----------

func _round_hall() -> void:
	var xf := Transform3D(Basis(), Vector3(0, base, 0))
	hall = _place("roundhall.glb", xf)
	_round_solid(xf, HALL_DECK, FLOOR)
	_round_solid(xf, POOL_RIM, 0.62)
	# Outer lattice wall: 32 bays, the four on the axes open.
	for k in 32:
		if k % 8 == 0:
			continue
		var th := deg_to_rad(k * 11.25)
		var chord := 2.0 * HALL_WALL * sin(deg_to_rad(5.625)) + 0.05
		_solid(xf, Vector3(chord, 3.6, 0.3), Vector3(sin(th) * HALL_WALL, FLOOR + 1.8, cos(th) * HALL_WALL), th)
	for k in 16:
		var th := deg_to_rad((k + 0.5) * 22.5)
		_solid(xf, Vector3(0.3, 4.0, 0.3), Vector3(sin(th) * HALL_COURT, 2.0, cos(th) * HALL_COURT), th)
	for q in 4:
		_arc_solid(xf, HALL_WALL - 0.45, 0.6, FLOOR, 0.45, q * 90.0 + 9.0, q * 90.0 + 81.0)
	_floor(Vector3.ZERO, Vector2(HALL_DECK, HALL_DECK) * 2.0, 0.0, base + FLOOR)
	_light(Vector3(0, base + 3.0, -10.0), 12.0)
	_light(Vector3(0, base + 3.0, 10.0), 12.0)


# ---------- Stalls and houses ----------

func _stall(s: Dictionary) -> void:
	var xf: Transform3D = s.xf
	s.root = _place("pavilion.glb", xf)
	var hw := STALL_SIZE.x * 0.5
	var hd := STALL_SIZE.y * 0.5
	_solid(xf, Vector3(STALL_SIZE.x + 0.5, FLOOR, STALL_SIZE.y + 0.5), Vector3(0, FLOOR * 0.5, 0))
	for x in [-hw, 0.0, hw]:
		_solid(xf, Vector3(0.22, 2.9, 0.22), Vector3(x, 1.45, hd))
	_solid(xf, Vector3(STALL_SIZE.x + 0.2, 2.9, 0.25), Vector3(0, 1.45, -hd))      # back wall and slats
	for sx in [-1.0, 1.0]:
		_solid(xf, Vector3(0.25, 1.0, hd), Vector3(sx * hw, 0.6, -hd * 0.5))      # half side walls
	_solid(xf, Vector3(2.1, 1.1, 0.65), Vector3(-hw + 1.1, 0.55, hd - 0.45))       # counter
	_solid(xf, Vector3(STALL_SIZE.x - 0.6, 1.7, 0.5), Vector3(0, 0.85, -hd + 0.35))  # shelves
	_floor(xf.origin, STALL_SIZE + Vector2(0.5, 0.5), xf.basis.get_euler().y, base + FLOOR)


func _house(h: Dictionary) -> void:
	var xf: Transform3D = h.xf
	h.root = _place("roundhouse.glb", xf)
	_round_solid(xf, R_OUT + 0.12, FLOOR)
	# The wall in 36 pieces, the two either side of the doorway (+z) left out.
	_arc_solid(xf, (R_IN + R_OUT) * 0.5, R_OUT - R_IN, 0.0, WALL_H, 10.0, 350.0, 10.0)
	for b in BENCHES:
		_arc_solid(xf, R_IN - 0.33, 0.68, 0.0, 0.56, b[0], b[1])
	for sx in [-1.0, 1.0]:
		_arc_solid(xf, R_IN - 0.27, 0.55, 0.0, 0.62, sx * 13.0 - 4.0, sx * 13.0 + 4.0)
	_round_solid(xf, 1.08, 0.45)   # fire pit
	_floor(xf.origin, Vector2(R_IN, R_IN) * 2.0, xf.basis.get_euler().y, base + FLOOR)
	_light(xf * Vector3(0, 1.3, 0), 9.0)


# ---------- Paths and palms ----------

func _paths() -> void:
	# The paved ring, the hall's four approaches; dirt paths out to the houses.
	var mid := (PATH_RING.x + PATH_RING.y) * 0.5
	var wide := PATH_RING.y - PATH_RING.x
	for i in 72:
		var th := TAU * i / 72.0
		_box(Vector3(2.0 * mid * sin(PI / 72.0) + 0.12, 0.06, wide), Vector3(sin(th) * mid, base + 0.03, cos(th) * mid), m.pave, Vector3(0, th, 0))
	for i in 12:
		var th := TAU * (i + 0.5) / 12.0
		_floor(Vector3(sin(th) * mid, 0, cos(th) * mid), Vector2(2.0 * mid * sin(PI / 12.0) + 1.0, wide), th, base + 0.06)
	for q in 4:
		var phi := q * 90.0
		_path(phi, HALL_DECK - 0.2, PATH_RING.x + 0.3, 3.0, m.pave)
	for h in houses:
		_path(h.phi, PATH_RING.y - 0.3, HOUSE_R - R_OUT - 0.1, 2.4, m.dirt)
	_path(0.0, PATH_RING.y - 0.3, 60.0, 4.0, m.dirt)


func _path(phi: float, r0: float, r1: float, w: float, mat: Material) -> void:
	var c := at(phi, (r0 + r1) * 0.5, 0.03)
	var yaw := deg_to_rad(phi)
	_box(Vector3(w, 0.06, r1 - r0), c, mat, Vector3(0, yaw, 0))
	_floor(c, Vector2(w, r1 - r0), yaw, base + 0.06)


## Is a village-space point (flat) clear of buildings and paths, by `gap` metres?
func clear_of_buildings(p: Vector2, gap: float) -> bool:
	var r := p.length()
	if r < HALL_DECK + gap or (r > PATH_RING.x - gap and r < PATH_RING.y + gap):
		return false
	for list in [houses, stalls]:
		for b in list:
			var o: Vector3 = b.xf.origin
			if p.distance_to(Vector2(o.x, o.z)) < 6.0 + gap:
				return false
	var phi := rad_to_deg(atan2(p.x, p.y))
	var on_line := func(a: float, w: float, r0: float, r1: float) -> bool:
		var d := absf(wrapf(phi - a, -180.0, 180.0))
		return d < 90.0 and r * sin(deg_to_rad(d)) < w and r > r0 and r < r1
	for q in 4:
		if on_line.call(q * 90.0, 1.5 + gap, 0.0, PATH_RING.x):
			return false
	for h in houses:
		if on_line.call(h.phi, 1.2 + gap, PATH_RING.y, HOUSE_R):
			return false
	return not on_line.call(0.0, 2.0 + gap, PATH_RING.y, 120.0)


func _palms() -> void:
	var src: Node = (Preloader.fetch(ASSETS + "palm.glb") as PackedScene).instantiate()
	var mesh: Mesh = (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	src.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var bs := Basis(Vector3.UP, rotation.y)
	var xfs: Array[Transform3D] = []
	var trunks := StaticBody3D.new()
	add_child(trunks)
	var guard := 0
	while xfs.size() < PALMS and guard < 5000:
		guard += 1
		# A few in the yard round the hall, most in the forest round the village.
		var r := rng.randf_range(15.5, 20.5) if xfs.size() < 10 else rng.randf_range(36.0, 98.0)
		var a := rng.randf() * TAU
		var p := Vector2(sin(a) * r, cos(a) * r)
		if not clear_of_buildings(p, 1.5):
			continue
		var crowded := false
		for t in xfs:
			if Vector2(t.origin.x, t.origin.z).distance_to(p) < 4.5:
				crowded = true
				break
		if crowded:
			continue
		var g := position + bs * Vector3(p.x, 0, p.y)
		if Vector2(g.x, g.z).length() > 728.0:
			continue   # keep off the ring road
		var y := data.terrain_height(g.x, g.z) - 0.15
		var s := rng.randf_range(0.8, 1.25)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, y, p.y)))
		var col := CollisionShape3D.new()
		var cap := CylinderShape3D.new()
		cap.radius = 0.26 * s
		cap.height = 3.0
		col.shape = cap
		col.position = Vector3(p.x, y + 1.5, p.y)
		trunks.add_child(col)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		palm_spots.append(xfs[i].origin)
	palms = MultiMeshInstance3D.new()
	palms.multimesh = mm
	palms.visibility_range_end = 700.0
	add_child(palms)
