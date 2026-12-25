class_name Hanakawa
extends Fortress
## Hanakawa: an Edo-period market town in the outer lands, south-west of the
## island, at the far end of the pass from the Vermilion Keep. Built after the
## user's reference picture (production/qa/reference/hanakawa_reference.jpg):
## you cross the Hana River on a flat plank bridge into a wide sandy square,
## and a broad sandy main street, with wooden poles and wires along it, runs
## straight out towards the snowy mountains between rows of shops. Back lanes
## behind the shops hold long low houses of dark boards, white plaster
## storehouses (kura) and two open lattice fire watchtowers; roofs are mostly
## grey tile with brown, rust and plank ones among them. Kasumi Keep, a
## three-storey castle tower on a stone base, stands on a hill at the far end.
##
## data/landmarks.json places it; tools/bake_world.gd cuts its pass and road;
## the pads in world_features.json level the town and raise the keep's hill;
## the river and its two ponds are in data/water.json.
##
## Every building can be entered, every floor of it: shops and storehouses have
## a stair to their upper floor, the watchtowers a switchback stair to the
## lookout and bell, the keep a stair to each storey. Buildings are furnished
## when you come near and cleared when you leave; the keep the first time.
##
## Town space: +z runs up the main street, away from the river (south-west, out
## to the mountains). Built with Fortress's batching (one mesh per material).

const STREET := 8.0          ## half width of the main street
const STREET_Z := Vector2(-46.0, 30.0)   ## where the main street's rows begin and end
const SQUARE := Rect2(-22.0, -65.8, 44.0, 19.8)   ## the sandy square between the river and the street
## The town's rows run along z in three stretches, with cross streets between them.
const SEGS := [[-46.0, -23.0], [-17.0, 3.0], [9.0, 30.0]]
const CROSS := [-20.0, 6.0]  ## the cross streets' middles (6 m wide)
const LANE_B := 22.5         ## the back lanes' middles (either side), and the outer lanes'
const LANE_C := 37.5
const RIVER_Z := -72.0       ## the river runs along x here
const RIVER_HALF := 3.3      ## its middle to each stone wall
const RIVER_X := 58.0        ## the walls run x -RIVER_X..RIVER_X
const BED := -1.8            ## river bed below the town ground (its water is 0.9 deep)
const WT := 0.2              ## board and plaster walls
const SDOOR := Vector2(2.2, 2.4)
const SDOOR_X := 0.8         ## doorway (building local x)
## Shop names and wares, in the order the rows are filled: the main street's
## west side, its east side, then the square's west and east sides.
const SHOP_NAMES := [
	["sake", "Matsuya Sake"], ["tea", "Kikuya Teahouse"], ["rice", "Fujiya Rice"], ["cloth", "Umeya Kimono"], ["pottery", "Takeya Pottery"], ["sweets", "Sakuraya Sweets"],
	["books", "Kameya Books"], ["lanterns", "Hanabi Lanterns"], ["fish", "Kawaya Fish"], ["medicine", "Momoya Medicine"], ["umbrellas", "Nishiya Umbrellas"], ["noodles", "Kumaya Noodles"],
	["inn", "Tsuruya Inn"], ["charcoal", "Yamaya Charcoal"], ["iron", "Ishiya Ironware"], ["goods", "Hachiyama Store"],
]
const TOWER_STEP := 2.5      ## rise of each of a watchtower's four flights
const KEEP := Vector2(0.0, 74.0)   ## Kasumi Keep (centre of its stone base, on its hill)
const BASE_H := 5.0          ## height of the stone base
const BASE_W := 22.0         ## width of its top
## The keep's storeys: [width, height], bottom up.
const STOREYS := [[14.0, 3.4], [11.0, 3.2], [8.0, 3.0]]
const KT := 0.4              ## the keep's walls
const NEAR := 26.0           ## furnish a building this close; clear it again past NEAR + 15

var base := 0.0              ## town-space y of the town's ground
var village: Village
## Every building: {"xf", "f", "d", "h1", "h2", "kind", "name", "walls", "roof",
## "approach" (town-space points from the main street to its door), "root",
## "interior" (while furnished)}. Kind: a shop's wares, "house", "kura" or "tower".
var buildings: Array[Dictionary] = []
## The keep's storeys, bottom up: {"root", "light", "name"}.
var keep_rooms: Array = []
var keep_furnished := false
## The watchtowers: {"xf" (its own frame, door at -z), "lookout" (town space)}.
var towers: Array[Dictionary] = []
var _kx := Transform3D()     ## keep space to town space
var _check_t := 0.0


## With paced = true it waits a frame now and then (await it), so the loading
## screen keeps drawing; without, it builds in one go (tests).
func setup_town(world_data: WorldData, entry: Dictionary, v: Village, paced := false) -> void:
	data = world_data
	info = entry
	village = v
	position = Vector3(entry.x, 0.0, entry.z)
	rotation.y = float(entry.rot)
	base = data.terrain_height(entry.x, entry.z)
	var hill := position + Basis(Vector3.UP, rotation.y) * Vector3(KEEP.x, 0, KEEP.y)
	_kx = Transform3D(Basis(Vector3.UP, PI), Vector3(KEEP.x, data.terrain_height(hill.x, hill.z), KEEP.y))
	_materials()
	_edo_materials()
	layout()
	_floors()
	_street()
	_river()
	if paced:
		await get_tree().process_frame
	var n := 0
	for b in buildings:
		if b.kind == "tower":
			_watchtower(b)
		else:
			_building(b)
		n += 1
		if paced and n % 6 == 0:
			await get_tree().process_frame
	_keep()
	if paced:
		await get_tree().process_frame
	_trees()
	_commit()
	SolidParts.join(self)


func _edo_materials() -> void:
	# Grey kawara tiles and white shikkui plaster: the shared textures' relief, their colour
	# replaced (copies: the cached materials are shared).
	tile_tint = Color(0.085, 0.092, 0.112)
	rafter_tint = Color(0.42, 0.34, 0.28)
	m.tiles = Structures.tex_mat("clay_roof_tiles_02", Color.WHITE, 0.7, 0.6).duplicate()
	m.tiles.albedo_texture = null
	m.tiles.albedo_color = Color(0.3, 0.31, 0.34)
	m.tiles_brown = Structures.tex_mat("clay_roof_tiles_02", Color(0.6, 0.4, 0.27), 0.7, 0.6)
	m.roof_planks = Structures.tex_mat("weathered_brown_planks", Color(0.5, 0.36, 0.24), 0.5)
	m.boards = Structures.tex_mat("weathered_brown_planks", Color(1.28, 1.08, 0.92), 0.5)
	m.ridge = Structures.plain(Color(0.2, 0.21, 0.23), 0.7)
	m.soffit = Structures.plain(Color(0.22, 0.15, 0.1), 0.9)
	m.white = Structures.tex_mat("plastered_stone_wall", Color.WHITE, 0.35).duplicate()
	m.white.albedo_texture = null
	m.white.albedo_color = Color(0.93, 0.92, 0.88)
	m.timber = Structures.plain(Color(0.2, 0.13, 0.09), 0.85)
	m.koshi = _koshi_mat()
	m.indigo = Structures.plain(Color(0.12, 0.16, 0.34), 0.95)
	m.tatami = Structures.plain(Color(0.66, 0.62, 0.4), 0.95)
	m.ishigaki = Structures.tex_mat("rock_face_03", Color(0.72, 0.72, 0.7), 0.25)
	m.sand = Structures.tex_mat("dirt_floor", Color(0.98, 0.92, 0.82), 0.2)
	m.dark = Structures.plain(Color(0.08, 0.07, 0.07), 0.9)
	m.bronze = Structures.plain(Color(0.36, 0.3, 0.2), 0.4, 0.7)
	m.wire = Structures.plain(Color(0.1, 0.1, 0.1), 0.6)


## Dark timber lattice (koshi) for shop fronts: thin vertical slats over a dark gap.
func _koshi_mat() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.06, 0.05, 0.04))
	for x in 64:
		if x % 8 < 5:
			for y in 64:
				img.set_pixel(x, y, Color(0.32, 0.21, 0.13))
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.8
	mat.uv1_scale = Vector3(3, 2, 1)
	return mat


## Town-space point at town-ground height + y.
func _q(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, base + y, z)


# ---------- The plan ----------

## Fills `buildings` (no geometry): two rows of shops along the main street,
## a row of houses and storehouses facing each back lane and each outer lane,
## two shops each side of the square; one watchtower in a back row, one in an
## outer row. Deterministic.
func layout() -> void:
	buildings.clear()
	var shop_i := 0
	# [front x, facing (+1: towards +x), depth, kind of row, lane middle (x) or null for the main street]
	var rows := [[-STREET - 0.5, 1.0, 11.0, "shop", 0.0], [STREET + 0.5, -1.0, 11.0, "shop", 0.0],
		[-LANE_B - 3.0, 1.0, 9.0, "back", -LANE_B], [LANE_B + 3.0, -1.0, 9.0, "back", LANE_B],
		[-LANE_C - 3.0, 1.0, 8.0, "outer", -LANE_C], [LANE_C + 3.0, -1.0, 8.0, "outer", LANE_C]]
	for ri in rows.size():
		var row: Array = rows[ri]
		var k := 0
		for seg in SEGS:
			var widths := []
			var z: float = seg[0]
			while true:
				var f: float = (7.5 + float((k * 37 + ri * 11) % 4) * 0.5) if row[3] == "shop" else (6.0 + float((k * 29 + ri * 7) % 4) * 0.4)
				if z + f > seg[1]:
					break
				widths.append(f)
				z += f + 0.7
				k += 1
			# Spread the slots evenly over the stretch.
			var used := 0.0
			for f in widths:
				used += f
			var gap: float = (seg[1] - seg[0] - used) / float(widths.size() + 1)
			z = seg[0] + gap
			for f in widths:
				var kind := "house"
				var name := ""
				var n := buildings.size()
				if row[3] == "shop":
					kind = SHOP_NAMES[shop_i][0]
					name = SHOP_NAMES[shop_i][1]
					shop_i += 1
				elif (ri == 2 and seg == SEGS[1] and z < seg[0] + gap + 0.1) or (ri == 5 and seg == SEGS[2] and z < seg[0] + gap + 0.1):
					kind = "tower"
					name = "Fire Watchtower"
				elif row[3] == "back" and (n % 4 == 1):
					kind = "kura"
					name = "Storehouse"
				_plan(Vector2(row[0], z + f * 0.5), row[1], f, row[2], kind, name, row[4])
				z += f + gap
	# The square's sides: two shops each, facing across it.
	for side in [-1.0, 1.0]:
		var z := SQUARE.position.y + 1.6
		for k in 2:
			var f := 7.8
			_plan(Vector2(side * (SQUARE.end.x), z + f * 0.5), -side, f, 10.0, SHOP_NAMES[shop_i][0], SHOP_NAMES[shop_i][1], null)
			shop_i += 1
			z += f + 1.2


## The back lanes, the outer lanes and the cross streets (town xz).
static func lanes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for lx in [LANE_B, LANE_C]:
		for s in [-1.0, 1.0]:
			out.append(Rect2(s * lx - 3.0, STREET_Z.x, 6.0, STREET_Z.y - STREET_Z.x))
	for cz in CROSS:
		out.append(Rect2(-LANE_C - 3.0, cz - 3.0, (LANE_C + 3.0) * 2.0, 6.0))
	return out


## One building: its front's middle at `front` (town xz), facing +x (1) or -x (-1).
func _plan(front: Vector2, facing: float, f: float, d: float, kind: String, name: String, lane: Variant) -> void:
	var yaw := PI * 0.5 if facing > 0 else -PI * 0.5
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(front.x - facing * d * 0.5, 0, front.y))
	var g := hash(str(front))
	var shop := kind not in ["house", "kura", "tower"]
	var b := {"xf": xf, "f": f, "d": d, "kind": kind, "name": name, "interior": null,
		"h1": 3.2 if shop else 3.0, "h2": 2.5 if shop else (2.6 if kind == "kura" else 0.0),
		"walls": "white" if kind == "kura" else "boards",
		"upper_white": shop and g % 3 == 0,
		"roof": ["tiles", "tiles", "tiles", "tiles_brown", "tiles", "tiles_brown", "roof_planks"][g % 7] if kind != "kura" else "tiles"}
	# How to walk to its door from the main street (by the nearest cross street and its lane).
	var door := xf * Vector3(-0.65 if kind == "tower" else SDOOR_X, 0, d * 0.5 + 2.0)
	if lane == null or float(lane) == 0.0:
		b.approach = [Vector3(0, 0, door.z), door]
	else:
		var cz: float = CROSS[0] if absf(door.z - CROSS[0]) < absf(door.z - CROSS[1]) else CROSS[1]
		b.approach = [Vector3(0, 0, cz), Vector3(float(lane), 0, cz), Vector3(float(lane), 0, door.z), door]
	buildings.append(b)


## The street, the square, the buildings, the towers and the keep's base count
## as floors (people and things placed there stand on them; grass keeps off).
func _floors() -> void:
	var bs := Basis(Vector3.UP, rotation.y)
	var add := func(c: Vector2, size: Vector2, y: float, yaw := 0.0) -> void:
		var g := position + bs * Vector3(c.x, 0, c.y)
		data.add_floor(Vector2(g.x, g.z), rotation.y + yaw, size, y)
	add.call(Vector2(0, (STREET_Z.x + STREET_Z.y) * 0.5), Vector2(STREET * 2.0, STREET_Z.y - STREET_Z.x), base + 0.03)
	add.call(SQUARE.get_center(), SQUARE.size, base + 0.03)
	for r in lanes():
		add.call(r.get_center(), r.size, base + 0.03)
	for b in buildings:
		var xf: Transform3D = b.xf
		add.call(Vector2(xf.origin.x, xf.origin.z), Vector2(b.f, b.d), base + 0.05, xf.basis.get_euler().y)
	add.call(KEEP, Vector2(BASE_W, BASE_W), _kx.origin.y + BASE_H)


# ---------- The street, the square, the river ----------

func _street() -> void:
	_box(Vector3(STREET * 2.0, 0.06, STREET_Z.y - STREET_Z.x), _q(0, 0.03, (STREET_Z.x + STREET_Z.y) * 0.5), m.sand)
	_box(Vector3(SQUARE.size.x, 0.06, SQUARE.size.y), _q(0, 0.03, SQUARE.get_center().y), m.sand)
	for r in lanes():
		_box(Vector3(r.size.x, 0.05, r.size.y), _q(r.get_center().x, 0.025, r.get_center().y), m.sand)
	# Stone gutters along the street's edges.
	for s in [-1.0, 1.0]:
		_box(Vector3(0.35, 0.05, STREET_Z.y - STREET_Z.x), _q(s * (STREET - 0.3), 0.065, (STREET_Z.x + STREET_Z.y) * 0.5), m.stone)
	# Wooden poles in the gaps between the shopfronts (clear of doors and cross streets),
	# a cross-arm on each, and two sagging wires to the next pole along.
	for side in [-1.0, 1.0]:
		var spans := []
		for b in buildings:
			if b.approach.size() == 2 and absf((b.xf as Transform3D).origin.x) < LANE_B and signf((b.xf as Transform3D).origin.x) == side and (b.xf as Transform3D).origin.z > STREET_Z.x - 1.0:
				spans.append([(b.xf as Transform3D).origin.z - float(b.f) * 0.5, (b.xf as Transform3D).origin.z + float(b.f) * 0.5])
		spans.sort()
		var zs := [spans[0][0] - 0.35]
		for i in spans.size() - 1:
			zs.append((spans[i][1] + spans[i + 1][0]) * 0.5 if spans[i + 1][0] - spans[i][1] < 3.0 else spans[i][1] + 0.35)
			if spans[i + 1][0] - spans[i][1] >= 3.0:
				zs.append(spans[i + 1][0] - 0.35)
		zs.append(spans[-1][1] + 0.35)
		var x: float = side * (STREET + 0.1)
		for i in zs.size():
			var p := _q(x, 0, zs[i])
			_cyl(0.12, 0.15, 7.6, p + Vector3(0, 3.8, 0), m.timber, 6)
			Structures.collider(self, Vector3(0.3, 3.0, 0.3), p + Vector3(0, 1.5, 0))
			_box(Vector3(1.8, 0.12, 0.12), p + Vector3(0, 7.1, 0), m.timber)
			for wx in [-0.7, 0.7]:
				_ball(0.07, p + Vector3(wx, 7.22, 0), m.white)
				if i + 1 < zs.size():
					var a := p + Vector3(wx, 7.22, 0)
					var b := _q(x + wx, 7.22, zs[i + 1])
					var mid := (a + b) * 0.5 - Vector3(0, 0.45, 0)
					for pair in [[a, mid], [mid, b]]:
						var d: Vector3 = pair[1] - pair[0]
						_box(Vector3(0.03, 0.03, d.length()), (pair[0] + pair[1]) * 0.5, m.wire, Vector3(-atan2(d.y, d.z), 0, 0))
	# Things left about the square (between the side shops' doorways): crates, barrels,
	# a handcart, the town's notice board.
	for c in [Vector3(-13.0, 0, -56.6), Vector3(-12.2, 0, -56.0), Vector3(-12.6, 0.7, -56.3)]:
		_box(Vector3(0.8, 0.7, 0.8), _q(c.x, c.y + 0.35, c.z), m.planks, Vector3(0, c.x, 0), c.y == 0.0)
	for c in [Vector2(-10.6, -56.8), Vector2(-10.0, -56.0)]:
		_cyl(0.35, 0.35, 0.9, _q(c.x, 0.45, c.y), m.planks, 10)
		Structures.collider(self, Vector3(0.7, 0.9, 0.7), _q(c.x, 0.45, c.y))
	var cart := _q(13.0, 0, -55.6)
	_box(Vector3(1.4, 0.12, 2.4), cart + Vector3(0, 0.75, 0), m.planks, Vector3(0.12, 0, 0))
	Structures.collider(self, Vector3(1.6, 1.0, 2.4), cart + Vector3(0, 0.5, 0))
	for s in [-1.0, 1.0]:
		_cyl(0.55, 0.55, 0.1, cart + Vector3(s * 0.8, 0.55, 0.3), m.timber, 14, Vector3(0, 0, PI * 0.5))
		_box(Vector3(0.08, 0.08, 1.8), cart + Vector3(s * 0.5, 0.5, -1.9), m.timber, Vector3(-0.25, 0, 0))
	var board := _q(10.0, 0, -62.0)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.18, 2.6, 0.18), board + Vector3(s * 1.4, 1.3, 0), m.timber, Vector3.ZERO, true)
	_box(Vector3(3.2, 1.2, 0.1), board + Vector3(0, 1.8, 0), m.boards)
	_box(Vector3(3.6, 0.1, 0.7), board + Vector3(0, 2.6, 0), m.tiles, Vector3(0.2, 0, 0))
	var sign := Structures.label(self, "Hanakawa", board + Vector3(0, 1.9, -0.08), 56, Color(0.95, 0.9, 0.8))
	sign.rotation.y = PI   # read from the bridge
	_lantern(_q(-2.4, 2.6, SQUARE.position.y + 1.0))
	_lantern(_q(2.4, 2.6, SQUARE.position.y + 1.0))
	_light(_q(0, 3.0, SQUARE.position.y + 2.0), 12.0)


## The stone-walled channel across the front of the town (its water is in
## data/water.json, carved into the ground), a walk on its far bank, and the
## flat plank bridge with board sides onto stone landings.
func _river() -> void:
	var wall_h := -BED + 0.05
	for s in [-1.0, 1.0]:
		var z: float = RIVER_Z + s * (RIVER_HALF + 0.3)
		for seg in [[-RIVER_X, -3.4], [3.4, RIVER_X]]:
			var len: float = seg[1] - seg[0]
			var cx: float = (seg[0] + seg[1]) * 0.5
			_box(Vector3(len, wall_h, 0.6), _q(cx, BED + wall_h * 0.5, z), m.ishigaki, Vector3.ZERO, true)
			# Paving over the dip the channel cut behind its wall.
			_box(Vector3(len, 0.25, 2.6), _q(cx, -0.1, z + s * 1.6), m.pave, Vector3.ZERO, true)
		_box(Vector3(6.8, -BED, 0.6), _q(0, BED * 0.5, z), m.ishigaki, Vector3.ZERO, true)
	var half := RIVER_HALF + 2.4
	var wide := 6.4
	for k in 12:
		var z0 := RIVER_Z - half + half * 2.0 * k / 12.0
		_box(Vector3(wide, 0.14, half * 2.0 / 12.0 - 0.04), _q(0, -0.01, z0 + half / 12.0), m.planks)
	Structures.collider(self, Vector3(wide, 0.4, half * 2.0 + 1.0), _q(0, -0.2, RIVER_Z))
	for s in [-1.0, 1.0]:
		var x: float = s * (wide * 0.5 + 0.08)
		_box(Vector3(0.14, 0.95, half * 2.0), _q(x, 0.5, RIVER_Z), m.planks, Vector3.ZERO, true)
		_box(Vector3(0.22, 0.12, half * 2.0 + 0.2), _q(x, 1.02, RIVER_Z), m.timber)
		for k in 5:
			_box(Vector3(0.24, 1.2, 0.24), _q(x, 0.6, RIVER_Z - half + half * 2.0 * k / 4.0), m.timber)
		for side in [-1.0, 1.0]:
			_box(Vector3(0.3, -BED + 0.1, 0.4), _q(x, BED * 0.5, RIVER_Z + side * half * 0.45), m.timber)
		# Stone landings at either end.
		_box(Vector3(wide + 1.6, 0.06, 2.2), _q(0, 0.03, RIVER_Z + s * (half + 1.1)), m.stone)


# ---------- Buildings ----------

## A shop, a house or a storehouse (building space: its front at +z, d deep, f
## wide). Board walls (plaster for storehouses), a gable roof with its ridge
## along the street, a doorway; with an upper floor (h2 > 0) a stair along
## the left wall to it, the floor open over the stair with rails round.
func _building(b: Dictionary) -> void:
	var xf: Transform3D = b.xf
	var yaw := xf.basis.get_euler().y
	var r := Vector3(0, yaw, 0)
	var at := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x, base + y, z)
	var f: float = b.f
	var d: float = b.d
	var h1: float = b.h1
	var h2: float = b.h2
	var hw := f * 0.5
	var hd := d * 0.5
	var h := h1 + h2
	var kura: bool = b.kind == "kura"
	var shop: bool = not kura and b.kind != "house"
	var wall: Material = m.white if kura else m.boards
	var door := Vector2(1.5, 2.1) if kura else (SDOOR if shop else Vector2(1.4, 2.2))
	# Walls: back and sides full height; the front with its doorway (a lattice either side on a shop).
	_box(Vector3(f, h, WT), at.call(0, h * 0.5, -hd + WT * 0.5), wall, r, true)
	for s in [-1.0, 1.0]:
		_box(Vector3(WT, h, d), at.call(s * (hw - WT * 0.5), h * 0.5, 0), wall, r, true)
	var d0 := SDOOR_X - door.x * 0.5
	var d1 := SDOOR_X + door.x * 0.5
	var front: Material = m.koshi if shop else wall
	_box(Vector3(d0 + hw, h1, WT), at.call((-hw + d0) * 0.5, h1 * 0.5, hd - WT * 0.5), front, r, true)
	_box(Vector3(hw - d1, h1, WT), at.call((d1 + hw) * 0.5, h1 * 0.5, hd - WT * 0.5), front, r, true)
	_box(Vector3(door.x, h1 - door.y, WT), at.call(SDOOR_X, door.y + (h1 - door.y) * 0.5, hd - WT * 0.5), m.timber if not kura else wall, r, true)
	if kura:   # a dark stone skirt and a small barred window up top
		for z in [hd + 0.02, -hd - 0.02]:
			_box(Vector3(f + 0.04, 0.9, 0.04), at.call(0, 0.45, z), m.dark, r)
		_box(Vector3(1.0, 0.8, 0.06), at.call(SDOOR_X, h1 + 1.2, hd + 0.02), m.dark, r)
	elif h2 > 0.0:
		# The upper front: plaster or boards, with a wide slatted window.
		var up: Material = m.white if b.upper_white else m.boards
		_box(Vector3(f, h2, WT), at.call(0, h1 + h2 * 0.5, hd - WT * 0.5), up, r, true)
		_box(Vector3(f - 2.4, 0.9, 0.04), at.call(0, h1 + 1.3, hd + 0.02), m.dark, r)
		var n := int((f - 2.4) / 0.42)
		for k in n + 1:
			_box(Vector3(0.09, 0.9, 0.06), at.call(-hw + 1.2 + k * (f - 2.4) / n, h1 + 1.3, hd + 0.05), m.timber if not b.upper_white else m.white, r)
	else:
		_box(Vector3(1.2, 0.7, 0.04), at.call(-hw + 1.6, 1.6, hd + 0.02), m.dark, r)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.22, h, 0.22), at.call(s * (hw - 0.05), h * 0.5, hd - 0.05), m.timber, r)
	# Floors, the stair and the upper floor.
	_box(Vector3(f - WT * 2.0, 0.05, d - WT * 2.0), at.call(0, 0.025, 0), m.planks, r)
	if h2 > 0.0:
		var st := stair(b)
		var well := Rect2(-hw + WT, st.z1, (st.x + 0.6) - (-hw + WT), st.z0 - st.z1)
		for q: Rect2 in Palace._around(Rect2(-hw, -hd, f, d), well):
			var c := q.get_center()
			_box(Vector3(q.size.x, 0.2, q.size.y), at.call(c.x, h1 - 0.1, c.y), m.planks, r, true)
		_flight(Transform3D(xf.basis, xf.origin + Vector3(0, base, 0)), Vector3(st.x, 0, st.z0), Vector3(st.x, h1, st.z1), 1.0)
		var wx := well.end.x + 0.04
		_box(Vector3(0.08, 0.9, well.size.y), at.call(wx, h1 + 0.45, well.get_center().y), m.timber, r, true)
		_box(Vector3(well.size.x + 0.08, 0.9, 0.08), at.call(well.get_center().x, h1 + 0.45, st.z0 + 0.04), m.timber, r, true)
	_box(Vector3(f - WT * 2.0, 0.05, d - WT * 2.0), at.call(0, h - 0.03, 0), m.white if kura else m.planks, r)
	# Roofs: a pent roof over a shopfront, then the gable roof (ridge along the street).
	var roof: Material = m[b.roof]
	if shop:
		_box(Vector3(f + 0.6, 0.12, 1.5), at.call(0, h1 + 0.3, hd + 0.6), roof, Vector3(0.38, yaw, 0))
	var span := hd + 0.8
	var rise := span * (0.42 if kura else 0.33)
	var pitch := atan2(rise, span)
	var slope := sqrt(span * span + rise * rise)
	for s in [-1.0, 1.0]:
		_box(Vector3(f + 0.8, 0.18, slope), at.call(0, h + rise * 0.5, s * span * 0.5), roof, Vector3(s * pitch, yaw, 0))
		_box(Vector3(f + 0.9, 0.06, slope), at.call(0, h + rise * 0.5 - 0.14, s * span * 0.5), m.soffit, Vector3(s * pitch, yaw, 0))
	_box(Vector3(f + 1.0, 0.3, 0.4), at.call(0, h + rise + 0.05, 0), m.ridge, r)
	_gables(xf, hw, hd, h, rise, wall)
	_dress(b, Transform3D(xf.basis, xf.origin + Vector3(0, base, 0)), wall, shop, kura, door, rise, pitch, slope)
	if shop:
		for k in 3:
			_box(Vector3(door.x / 3.0 - 0.04, 0.8, 0.03), at.call(d0 + door.x * (k + 0.5) / 3.0, door.y - 0.4, hd + 0.08), m.indigo, r)
		_lantern(at.call(d1 + 0.45, 2.3, hd + 0.35))
		_box(Vector3(3.2, 0.6, 0.08), at.call(-1.5, h1 + h2 * 0.5 - 0.8, hd + 0.08), m.timber, r)
		var sign := Structures.label(self, str(b.name), at.call(-1.5, h1 + h2 * 0.5 - 0.8, hd + 0.13), 42, Color(0.98, 0.92, 0.78))
		sign.rotation.y = yaw
	var root := Node3D.new()
	root.name = "B%d_%s" % [buildings.find(b), b.kind]
	root.transform = Transform3D(xf.basis, xf.origin + Vector3(0, base, 0))
	add_child(root)
	b.root = root


## The modelled parts over a plain building (bx: building space): its tiles or shingles,
## ridge, rafters, posts and battens, stone footing, and a shop's lattice or a
## storehouse's diagonal plaster.
func _dress(b: Dictionary, bx: Transform3D, wall: Material, shop: bool, kura: bool, door: Vector2, rise: float, pitch: float, slope: float) -> void:
	var f: float = b.f
	var hw := f * 0.5
	var hd := float(b.d) * 0.5
	var h := float(b.h1) + float(b.h2)
	var span := hd + 0.8
	var shingles: bool = b.roof == "roof_planks"
	var tint: Color = {"tiles": tile_tint, "tiles_brown": Color(0.16, 0.062, 0.034), "roof_planks": Color(0.42, 0.30, 0.20)}[b.roof]
	var dark := Color(0.40, 0.33, 0.28)
	for s in [-1.0, 1.0]:
		var flip := Basis(Vector3.UP, 0.0 if s > 0 else PI)
		var eave := bx * Transform3D(flip, Vector3.ZERO)
		_lay_tiles(eave, func(u: float, t: float) -> Vector3: return Vector3(u, h + t * rise / span + 0.09 / cos(pitch), span - t), func(_t: float) -> float: return hw + 0.42, span, tint, shingles)
		for k in int(f / 0.55) + 1:
			var x := -hw + k * f / int(f / 0.55)
			_piece("Stick", eave * Transform3D(Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3(0.08, 0.1, 1.15)), Vector3(x, h + rise * 0.5 / span - 0.22, span - 0.5)), dark)
	var r0 := bx * Vector3(-hw - 0.5, h + rise - 0.05, 0)
	var r1 := bx * Vector3(hw + 0.5, h + rise - 0.05, 0)
	if shingles:
		_piece("Beam", Transform3D(bx.basis * Basis.from_scale(Vector3(f + 1.05, 0.34, 0.45)), (r0 + r1) * 0.5 + Vector3(0, 0.1, 0)), dark)
	else:
		_ridge_tiles(r0, r1, 1.0, tint)
		for s in [-1.0, 1.0]:
			_piece("RidgeEnd", bx * Transform3D(Basis(Vector3.UP, s * PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.55), Vector3(s * (hw + 0.42), h + rise + 0.1, 0)), tint)
	if shop:
		var pb := Basis(Vector3.RIGHT, 0.38)
		_lay_tiles(bx * Transform3D(pb, Vector3(0, float(b.h1) + 0.3, hd + 0.6) + pb * Vector3(0, 0.06, 0.75)), func(u: float, t: float) -> Vector3: return Vector3(u, 0, -t), func(_t: float) -> float: return hw + 0.3, 1.45, tint, shingles)
	# Posts, girts and battens on the sides and the back (the front has its own).
	var d0 := SDOOR_X - door.x * 0.5
	var d1 := SDOOR_X + door.x * 0.5
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var half := hw if side % 2 == 0 else hd
		var out := (hd if side % 2 == 0 else hw) + 0.02
		var n := maxi(2, roundi(half * 2.0 / 0.95))
		for k in n + 1:
			var x := -half + k * half * 2.0 / n
			var corner: bool = k == 0 or k == n
			if side > 0 and (corner or not kura):
				_piece("Beam" if corner else "Stick", bx * Transform3D(turn * Basis.from_scale(Vector3(0.2 if corner else 0.06, h, 0.1 if corner else 0.05)), turn * Vector3(x, h * 0.5, out)), dark)
		if side > 0:
			for y in ([0.35, float(b.h1) * 0.55, float(b.h1), h - 0.12] if not kura else [h - 0.12]):
				_piece("Stick", bx * Transform3D(turn * Basis.from_scale(Vector3(half * 2.0, 0.13, 0.09)), turn * Vector3(0, y, out + 0.01)), dark)
		# The footing, and a storehouse's plaster lattice over it (clear of the door).
		var runs := [[-half, half]] if side > 0 else [[-half, d0 - 0.12], [d1 + 0.12, half]]
		for run in runs:
			var len: float = run[1] - run[0]
			var mid: float = (run[0] + run[1]) * 0.5
			_stone_face(bx * Transform3D(turn, turn * Vector3(mid, 0.22, out + 0.03)), len, 1.0, Color(0.72, 0.72, 0.72))
			if kura:
				for k in roundi(len):
					_piece("Namako", bx * Transform3D(turn * Basis.from_scale(Vector3(len / roundi(len), 1, 1)), turn * Vector3(run[0] + (k + 0.5) * len / roundi(len), 0.2, out)))
			elif shop and side == 0:
				for k in maxi(1, roundi(len)):
					var wide := len / maxi(1, roundi(len))
					_piece("Koshi", bx * Transform3D(Basis.from_scale(Vector3(wide, float(b.h1) - 0.2, 1)), Vector3(run[0] + (k + 0.5) * wide, 0.2, out - 0.02)), Color(0.62, 0.46, 0.34))


## A building's stair (building space): x along its left wall, climbing from
## z0 (the front) to z1 (the back), leaving room to step off at the top.
static func stair(b: Dictionary) -> Dictionary:
	var z0: float = float(b.d) * 0.5 - 3.6
	return {"x": -float(b.f) * 0.5 + WT + 0.55, "z0": z0, "z1": z0 - float(b.h1) * 1.3}


## Gable ends (seen from inside and out) over the side walls, in `mat`.
func _gables(xf: Transform3D, hw: float, hd: float, h: float, rise: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		var tri := [Vector3(s * hw, base + h, -hd), Vector3(s * hw, base + h, hd), Vector3(s * hw, base + h + rise * hd / (hd + 0.8), 0)]
		if s < 0:
			tri = [tri[1], tri[0], tri[2]]
		for v in tri:
			st.set_uv(Vector2(v.z, -v.y) * 0.5)
			st.add_vertex(v)
	# UVs and tangents for the normal-mapped materials; two-sided (seen from upstairs too).
	st.generate_normals()
	st.generate_tangents()
	var key := "two_sided_" + str(mat.get_instance_id())
	if not m.has(key):
		m[key] = (mat as StandardMaterial3D).duplicate()
		m[key].cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(st.commit(), xf, m[key])


## A straight stair from a (foot) to b (top), in the frame xf: open treads on
## two stringers and a hidden ramp to walk on that reaches on into the floor
## at the foot (no lip). Climbs along local z.
func _flight(xf: Transform3D, a: Vector3, b: Vector3, wide: float) -> void:
	var run := absf(b.z - a.z)
	var rise := b.y - a.y
	var dz := signf(b.z - a.z)          # which way it climbs
	var ang := atan2(rise, run)
	var slope := sqrt(run * run + rise * rise)
	var yaw := xf.basis.get_euler().y
	var tilt := Vector3(-dz * ang, yaw, 0)
	var n := maxi(ceili(rise / 0.24), 2)
	for k in n:
		var t := (k + 0.5) / n
		_box(Vector3(wide, 0.06, run / n + 0.03), xf * Vector3(a.x, a.y + rise * t - 0.02, a.z + (b.z - a.z) * t), m.planks, Vector3(0, yaw, 0))
	var mid := (a + b) * 0.5
	for s in [-1.0, 1.0]:
		_box(Vector3(0.06, 0.3, slope), xf * Vector3(a.x + s * (wide * 0.5 + 0.03), mid.y - 0.12, mid.z), m.timber, tilt)
	var down := Vector3(0, -sin(ang), -dz * cos(ang))   # towards the foot
	var ramp := Structures.collider(self, Vector3(wide, 0.1, slope + 1.0), xf * (mid + down * 0.5 + Vector3(0, -0.06, 0)), tilt)
	ramp.set_meta("walkable", true)


# ---------- Fire watchtowers ----------

## An open lattice timber tower (in a building's slot, its door to the lane)
## with a switchback stair inside: four flights in two columns either side of
## a plank core, landings at the ends; braced posts all round (invisible walls
## keep you in), and at the top a lookout with a rail, a roof on four posts
## and the alarm bell.
func _watchtower(b: Dictionary) -> void:
	var bx: Transform3D = b.xf
	var xf := Transform3D(bx.basis * Basis(Vector3.UP, PI), bx.origin + Vector3(0, base, 0))   # door (-z) to the lane
	var yaw := xf.basis.get_euler().y
	var r := Vector3(0, yaw, 0)
	var at := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x, y, z)
	var hx := 1.3
	var hz := 2.9
	var top := TOWER_STEP * 4.0
	# Invisible walls round the shaft (open at the door, flight 1's foot), and the core.
	for s in [-1.0, 1.0]:
		Structures.collider(self, Vector3(0.12, top, hz * 2.0), at.call(s * (hx + 0.06), top * 0.5, 0), r)
	Structures.collider(self, Vector3(hx * 2.0 + 0.24, top, 0.12), at.call(0, top * 0.5, hz + 0.06), r)
	Structures.collider(self, Vector3(hx + 0.12, top, 0.12), at.call(hx * 0.5 + 0.06, top * 0.5, -hz - 0.06), r)
	Structures.collider(self, Vector3(hx, top - 2.3, 0.12), at.call(-hx * 0.5, 2.3 + (top - 2.3) * 0.5, -hz - 0.06), r)
	_box(Vector3(0.1, top, 4.0), at.call(0, top * 0.5, 0), m.planks, r, true)
	# The lattice: corner posts, rails every storey and diagonal braces on each face.
	for s in [-1.0, 1.0]:
		for z in [-hz, hz]:
			_box(Vector3(0.24, top + 0.3, 0.24), at.call(s * (hx + 0.1), (top + 0.3) * 0.5, z), m.timber, r)
	for k in 5:
		var y := TOWER_STEP * k + 0.1
		for s in [-1.0, 1.0]:
			_box(Vector3(0.1, 0.12, hz * 2.0), at.call(s * (hx + 0.1), y, 0), m.timber, r)
			_box(Vector3(hx * 2.0 + 0.2, 0.12, 0.1), at.call(0, y, s * (hz + 0.06)), m.timber, r)
	var la := atan2(TOWER_STEP, hz * 2.0)
	var lb := atan2(TOWER_STEP, hx * 2.0)
	for k in 4:
		var y := TOWER_STEP * (k + 0.5)
		var sg := 1.0 if k % 2 == 0 else -1.0
		for s in [-1.0, 1.0]:
			_box(Vector3(0.08, 0.08, sqrt(hz * hz * 4.0 + TOWER_STEP * TOWER_STEP)), at.call(s * (hx + 0.12), y, 0), m.timber, Vector3(sg * la, yaw, 0))
			_box(Vector3(sqrt(hx * hx * 4.0 + TOWER_STEP * TOWER_STEP), 0.08, 0.08), at.call(0, y, s * (hz + 0.1)), m.timber, Vector3(0, yaw, sg * lb))
	# Flights and landings.
	for k in 4:
		var x := -0.65 if k % 2 == 0 else 0.65
		var y0 := TOWER_STEP * k
		var zf := -2.0 if k % 2 == 0 else 2.0
		_flight(xf, Vector3(x, y0, zf), Vector3(x, y0 + TOWER_STEP, -zf), 1.15)
		if k < 3:
			var lz := 2.45 if k % 2 == 0 else -2.45
			_box(Vector3(hx * 2.0, 0.16, 0.9), at.call(0, y0 + TOWER_STEP - 0.08, lz), m.planks, r, true)
	# The lookout: a floor open over the last flight, rails, posts and a roof, the bell.
	for q: Rect2 in Palace._around(Rect2(-hx, -hz, hx * 2.0, hz * 2.0), Rect2(0.05, -2.0, hx - 0.05, 4.0)):
		var c := q.get_center()
		_box(Vector3(q.size.x, 0.16, q.size.y), at.call(c.x, top - 0.08, c.y), m.planks, r, true)
	_box(Vector3(0.08, 1.0, 4.0), at.call(0.04, top + 0.5, 0), m.timber, r, true)
	_box(Vector3(hx - 0.05, 1.0, 0.08), at.call(hx * 0.5, top + 0.5, 2.0), m.timber, r, true)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.1, 1.1, hz * 2.0), at.call(s * hx, top + 0.55, 0), m.timber, r, true)
		_box(Vector3(hx * 2.0, 1.1, 0.1), at.call(0, top + 0.55, s * hz), m.timber, r, true)
		for z in [-hz, hz]:
			_box(Vector3(0.18, 2.6, 0.18), at.call(s * hx, top + 1.3, z), m.timber, r)
	_box(Vector3(hx * 2.0 + 1.4, 0.14, hz * 2.0 + 1.4), at.call(0, top + 2.65, 0), m.soffit, r)
	_roof(at.call(0, top + 2.7, 0), hz * 2.0 + 1.6, hx * 2.0 + 1.6, 1.3, yaw + PI * 0.5)
	_cyl(0.32, 0.4, 0.7, at.call(-0.7, top + 1.9, -1.8), m.bronze, 12)
	_cyl(0.03, 0.03, 0.4, at.call(-0.7, top + 2.4, -1.8), m.timber, 4)
	var bell := Interactable.new("Ring the alarm bell", 1.8)
	bell.position = at.call(-0.7, top, -1.6)
	add_child(bell)
	bell.action = func(_n: Interactable) -> void:
		if play_sfx.is_valid():
			play_sfx.call("alarm_bell", -4.0)
		if notify.is_valid():
			notify.call("The bell rings out over Hanakawa's roofs.")
	towers.append({"xf": xf, "lookout": at.call(-0.6, top, -1.4)})
	b.root = null


## The castle tower: a battered stone base with a stair up its front, a low
## wall round its top, and three white storeys under grey tiled roofs, each
## smaller than the one below, with a stair inside up to each.
func _keep() -> void:
	var kx := 0.0   # (keep space: _k maps it into the town)
	var kz := 0.0
	var bw := BASE_W
	# The stone base: a square frustum (battered walls), solid.
	var fr := CylinderMesh.new()
	fr.top_radius = bw * 0.5 * sqrt(2.0)
	fr.bottom_radius = (bw * 0.5 + 2.2) * sqrt(2.0)
	fr.height = BASE_H + 1.0
	fr.radial_segments = 4
	fr.rings = 1
	_add(fr, Transform3D(Basis(Vector3.UP, PI * 0.25), _k(kx, BASE_H * 0.5 - 0.5, kz)), m.ishigaki)
	Structures.collider(self, Vector3(bw + 2.0, BASE_H, bw + 2.0), _k(kx, BASE_H * 0.5, kz))
	_box(Vector3(bw, 0.06, bw), _k(kx, BASE_H + 0.03, kz), m.pave)
	for k in 4:    # its battered faces, stone by stone
		var lean := _kx * Transform3D(Basis(Vector3.UP, k * PI * 0.5) * Basis(Vector3.RIGHT, -atan2(2.2, BASE_H + 1.0)), Basis(Vector3.UP, k * PI * 0.5) * Vector3(0, BASE_H, bw * 0.5))
		_stone_face(lean, bw + 2.0, 6.0, Color(0.74, 0.75, 0.78))
	# Its stair, down the front towards the town.
	var z_top := kz + bw * 0.5 + 1.0
	var z_foot := z_top + 8.5
	for k in 17:
		var t := (k + 0.5) / 17.0
		var y := BASE_H * (1.0 - t)
		_box(Vector3(4.2, y + 0.12, 0.52), _k(kx, (y + 0.12) * 0.5, z_top + (z_foot - z_top) * t), m.stone)
	var ang := atan2(BASE_H, z_foot - z_top)
	var slope := sqrt(pow(z_foot - z_top, 2) + BASE_H * BASE_H)
	var ramp := Structures.collider(self, Vector3(4.2, 0.1, slope + 1.0), _k(kx, BASE_H * 0.5 - 0.06 - sin(ang) * 0.5, (z_top + z_foot) * 0.5 + cos(ang) * 0.5), Vector3(ang, PI, 0))
	ramp.set_meta("walkable", true)
	_box(Vector3(4.2, 0.2, 1.2), _k(kx, BASE_H - 0.1, kz + bw * 0.5 + 0.4), m.stone)   # (no collider: the base's own top is the floor)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.6, 1.0, slope), _k(kx + s * 2.4, BASE_H * 0.5 + 0.45, (z_top + z_foot) * 0.5), m.ishigaki, Vector3(ang, PI, 0), true)
	# A white wall with a tiled coping round the top, open at the stair.
	for side in 4:
		var horiz := side < 2
		var sgn := -1.0 if side % 2 == 0 else 1.0
		var segs := [[-bw * 0.5, -2.2], [2.2, bw * 0.5]] if side == 1 else [[-bw * 0.5, bw * 0.5]]
		for sg in segs:
			var len: float = sg[1] - sg[0]
			var mid: float = (sg[0] + sg[1]) * 0.5
			var p := _k(kx + mid, BASE_H + 0.6, kz + sgn * (bw * 0.5 - 0.2)) if horiz else _k(kx + sgn * (bw * 0.5 - 0.2), BASE_H + 0.6, kz + mid)
			var size := Vector3(len, 1.2, 0.35) if horiz else Vector3(0.35, 1.2, len)
			_box(size, p, m.white, Vector3.ZERO, true)
			_box(size + Vector3(0.25, -1.05, 0.25), p + Vector3(0, 0.66, 0), m.tiles)
	# The storeys.
	var y := BASE_H
	for i in STOREYS.size():
		var w: float = STOREYS[i][0]
		var h: float = STOREYS[i][1]
		_storey(i, w, h, y)
		y += h
	# The top roof: hip-and-gable, with gilt finials on the ridge.
	var tw: float = STOREYS[-1][0]
	_box(Vector3(tw + 2.6, 0.16, tw + 2.6), _k(kx, y + 0.02, kz), m.soffit)
	_roof(_k(kx, y + 0.1, kz), tw + 2.8, tw + 2.4, 2.8)


## Storey i of the keep: width w (square), height h, floor at local y0. Walls
## with windows and (on the ground storey) a door; the floor above open over
## the stair to the next storey; a skirt of tiles round the next storey's foot.
func _storey(i: int, w: float, h: float, y0: float) -> void:
	var kx := 0.0   # (keep space: _k maps it into the town)
	var kz := 0.0
	var hw := w * 0.5
	for side in 4:
		var sgn := -1.0 if side % 2 == 0 else 1.0
		var horiz := side < 2
		var holes := [[hw, 1.6, 2.4]] if i == 0 and side == 1 else []
		var a := Vector2(kx - hw, kz + sgn * (hw - KT * 0.5)) if horiz else Vector2(kx + sgn * (hw - KT * 0.5), kz - hw)
		var b := Vector2(kx + hw, kz + sgn * (hw - KT * 0.5)) if horiz else Vector2(kx + sgn * (hw - KT * 0.5), kz + hw)
		_kwall(a, b, holes, h, y0)
		# Windows: dark openings with white bars, inside and out.
		for t in [-0.3, 0.3]:
			for face in [1.0, -1.0]:
				var off := sgn * (hw + 0.02) if face > 0 else sgn * (hw - KT - 0.02)
				var p := _k(kx + w * t, y0 + h * 0.55, kz + off) if horiz else _k(kx + off, y0 + h * 0.55, kz + w * t)
				_box(Vector3(1.2, 0.9, 0.04) if horiz else Vector3(0.04, 0.9, 1.2), p, m.dark)
		# A dark timber band under the eaves.
		var bp := _k(kx, y0 + h - 0.2, kz + sgn * (hw + 0.03)) if horiz else _k(kx + sgn * (hw + 0.03), y0 + h - 0.2, kz)
		_box(Vector3(w + 0.1, 0.4, 0.06) if horiz else Vector3(0.06, 0.4, w + 0.1), bp, m.timber)
	_box(Vector3(w - KT * 2.0, 0.05, w - KT * 2.0), _k(kx, y0 + 0.03, kz), m.tatami if i > 0 else m.planks)
	# The floor above: open over this storey's stair (none over the top one).
	var top := y0 + h
	if i < STOREYS.size() - 1:
		var nw: float = STOREYS[i + 1][0]
		var well := _keep_well(i)
		for q: Rect2 in Palace._around(Rect2(-hw, -hw, w, w), well):
			var c := q.get_center()
			_box(Vector3(q.size.x, 0.22, q.size.y), _k(kx + c.x, top - 0.11, kz + c.y), m.planks, Vector3.ZERO, true)
		_flight(_kx, Vector3(well.get_center().x, y0, well.end.y), Vector3(well.get_center().x, top, well.position.y), 1.0)
		# Rails round the well upstairs, on its open sides.
		var nh := nw * 0.5 - KT
		for x in [well.position.x - 0.04, well.end.x + 0.04]:
			if absf(x) < nh - 0.05:
				_box(Vector3(0.08, 0.9, minf(well.end.y, nh) - well.position.y), _k(kx + x, top + 0.45, kz + (well.position.y + minf(well.end.y, nh)) * 0.5), m.timber, Vector3.ZERO, true)
		if well.end.y < nh - 0.05:
			_box(Vector3(well.size.x, 0.9, 0.08), _k(kx + well.get_center().x, top + 0.45, kz + well.end.y + 0.04), m.timber, Vector3.ZERO, true)
		# The skirt roof between this storey and the next.
		var out := hw + 1.6
		var inn := nw * 0.5
		var depth := out - inn
		var pitch := 0.42
		for side in 4:    # its tiles, and a ridge down each corner
			var turn := _kx * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
			var eave := top - 0.04
			_lay_tiles(turn, func(u: float, t: float) -> Vector3: return Vector3(u, eave + t * tan(pitch), out - t), func(t: float) -> float: return out - t, depth, tile_tint)
			_ridge_tiles(turn * Vector3(out, eave, out), turn * Vector3(inn, eave + depth * tan(pitch), inn), 0.6, tile_tint)
		for side in 4:
			var sgn := -1.0 if side % 2 == 0 else 1.0
			var horiz := side < 2
			var mid := (out + inn) * 0.5
			var p := _k(kx, top + depth * tan(pitch) * 0.5 - 0.15, kz + sgn * mid) if horiz else _k(kx + sgn * mid, top + depth * tan(pitch) * 0.5 - 0.15, kz)
			var size := Vector3(out * 2.0, 0.16, depth / cos(pitch)) if horiz else Vector3(depth / cos(pitch), 0.16, out * 2.0)
			var rot := Vector3(sgn * pitch, PI, 0) if horiz else Vector3(0, PI, -sgn * pitch)
			_box(size, p, m.tiles, rot)
			_box(size + Vector3(0.05, -0.1, 0.05), p - Vector3(0, 0.1, 0), m.soffit, rot)


## The stairwell over keep storey i (keep-local rect): the first flight along
## the west side, the second along the east, both climbing towards -z.
func _keep_well(i: int) -> Rect2:
	if i == 0:
		return Rect2(-4.7, -0.5, 1.2, 4.5)
	return Rect2(1.9, -0.5, 1.2, 4.5)


## A keep wall from a to b (local xz) with openings [[t, width, height]].
func _kwall(a: Vector2, b: Vector2, holes: Array, h: float, y0: float) -> void:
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
			_box(Vector3(s, h, KT), _k(mid.x, y0 + h * 0.5, mid.y), m.white, Vector3(0, yaw, 0), true)
	for hole in holes:
		var mid: Vector2 = a + dir * float(hole[0])
		var top := h - float(hole[2])
		_box(Vector3(hole[1], top, KT), _k(mid.x, y0 + hole[2] + top * 0.5, mid.y), m.white, Vector3(0, yaw, 0), true)
		_box(Vector3(hole[1] + 0.4, 0.25, KT + 0.1), _k(mid.x, y0 + hole[2] + 0.12, mid.y), m.timber, Vector3(0, yaw, 0))


## Local point at the keep's door (outside, on top of the base).
func keep_door() -> Vector3:
	return _k(0, BASE_H, float(STOREYS[0][0]) * 0.5 + 1.2)


## Local point at the foot (just in front) of the keep's front stair.
func keep_stair_foot() -> Vector3:
	return _k(0, 0, BASE_W * 0.5 + 10.5)


## Keep space (its stair at +z, towards the town) to town space.
func _k(x: float, y: float, z: float) -> Vector3:
	return _kx * Vector3(x, y, z)


# ---------- Trees ----------

func _trees() -> void:
	# Willows along the river banks, cherry trees round the keep.
	for x in [-50.0, -38.0, -26.0, 26.0, 38.0, 50.0]:
		for s in [-1.0, 1.0]:
			var p := _q(x, 0, RIVER_Z + s * (RIVER_HALF + 2.0))
			_tree(p, 5.6, Color(1.31, 1.24, 1.2))
			Structures.collider(self, Vector3(0.5, 3.0, 0.5), p + Vector3(0, 1.5, 0))
	for c in [Vector2(-14, 8), Vector2(14, 8), Vector2(-14, -8), Vector2(14, -8)]:
		var g := _k(c.x, 0, c.y)
		_tree(g, 6.2, Color(2.56, 1.63, 3.4))
		Structures.collider(self, Vector3(0.6, 2.6, 0.6), g + Vector3(0, 1.3, 0))
	# And one by itself on top of the terraces.
	var hill := Terraces.out(Vector2(Terraces.config().top[0], Terraces.config().top[1]))
	var up := to_local(Vector3(hill.x, data.terrain_height(hill.x, hill.y), hill.y))
	_tree(up, 7.4, Color(2.56, 1.63, 3.4))
	Structures.collider(self, Vector3(0.7, 2.8, 0.7), up + Vector3(0, 1.4, 0))


# ---------- Furnishing ----------

func _process(delta: float) -> void:
	super._process(delta)
	_check_t -= delta
	if _check_t > 0.0 or player == null:
		return
	_check_t = 0.5
	for b in buildings:
		if b.root == null:
			continue
		var d := (b.root as Node3D).global_position.distance_to(player.global_position)
		if d < NEAR and b.interior == null:
			b.interior = _furnish(b)
			# Its hundreds of books, jars and boards become a handful of things to draw, small ones only from
			# near by. One house at a time: the next in a moment.
			Quality.merge_static(b.interior)
			Quality.limit_draw_distance(b.interior, "--mobile" in OS.get_cmdline_user_args() or OS.has_feature("mobile"))
			_check_t = 0.05
			break
		elif d > NEAR + 15.0 and b.interior != null:
			(b.interior as Node3D).queue_free()
			b.interior = null
	if not keep_furnished and to_global(_k(0, 0, 0)).distance_to(player.global_position) < 90.0:
		_furnish_keep()
	for e in keep_rooms:
		e.light.visible = (e.root as Node3D).global_position.distance_to(player.global_position) < 30.0


## A building's furniture and lamps (building space: front +z, floor at 0):
## the wares of a shop, a home's futon, table and chest, a storehouse's stores;
## upstairs the family's room (guest rooms over the inn) or more stores.
func _furnish(b: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Interior"
	(b.root as Node3D).add_child(root)
	var wood := Structures.wood(Color(0.4, 0.26, 0.16))
	var g := RandomNumberGenerator.new()
	g.seed = hash(str(b.xf.origin))
	var back: float = -float(b.d) * 0.5 + WT + 0.3
	var front: float = float(b.d) * 0.5 - WT
	var hw: float = float(b.f) * 0.5 - WT
	var h1: float = b.h1
	var quilt: Color = [Color(0.62, 0.2, 0.18), Color(0.18, 0.26, 0.5), Color(0.3, 0.42, 0.26)][g.randi() % 3]
	match str(b.kind):
		"house":
			Furniture.bed(root, Vector3(hw - 1.0, 0, back + 1.0), 0.0, quilt, wood, 0.85)
			Furniture.chest(root, Vector3(-hw + 0.5, 0, back + 0.6), PI * 0.5, wood)
			Furniture.table(root, Vector3(-0.6, 0, 0.2), 0.0, wood, 2, true, 0.8)
			Furniture.shelf(root, Vector3(-hw + 0.25, 0, front - 1.6), PI * 0.5, wood, g, ["pots", "jars", "cloth"][g.randi() % 3])
			Furniture.rug(root, Vector3(0.4, 0, -0.4), Vector2(2.4, 1.6), Color(0.6, 0.56, 0.36))
			Furniture.candles(root, Vector3(hw - 0.3, 0, back + 0.2), 1)
		"kura":
			for z in [back + 0.4, back + 1.4, back + 2.4]:
				_searchable(root, Vector3(hw - 0.6, 0, z), "crate" if g.randf() < 0.6 else "barrel")
			_searchable(root, Vector3(hw - 0.6, 0, front - 1.0), "barrel")
			for z in [back + 0.5, back + 1.7]:
				Furniture.chest(root, Vector3(hw - 0.5, h1, z), -PI * 0.5, wood)
			Furniture.shelf(root, Vector3(0.6, h1, back), 0.0, wood, g, "jars")
			_searchable(root, Vector3(hw - 0.6, h1, front - 1.0), "crate")
		"tea", "noodles", "sweets":
			Furniture.table(root, Vector3(hw - 1.1, 0, 0.4), 0.0, wood, 4, true, 0.9)
			Furniture.counter(root, Vector3(1.0, 0, back + 1.3), 0.0, 3.2, wood)
			Furniture.shelf(root, Vector3(1.0, 0, back), 0.0, wood, g, "pots")
		"sake":
			for k in 3:
				Furniture.keg(root, Vector3(hw - 0.6, 0, back + 0.3 + k * 1.1))
			Furniture.counter(root, Vector3(0.4, 0, back + 2.2), 0.0, 2.8, wood)
			Furniture.shelf(root, Vector3(0.4, 0, back), 0.0, wood, g, "bottles")
			_searchable(root, Vector3(hw - 0.6, 0, front - 1.6), "barrel")
		"rice", "charcoal", "fish":
			Furniture.counter(root, Vector3(0.8, 0, back + 1.6), 0.0, 3.0, wood)
			for k in 3:
				_searchable(root, Vector3(-1.2 + k * 1.1, 0, back + 0.2), "crate" if k % 2 == 0 else "barrel")
			_searchable(root, Vector3(hw - 0.6, 0, front - 2.2), "barrel")
			_searchable(root, Vector3(hw - 0.6, 0, front - 1.2), "crate")
		"inn":
			Furniture.table(root, Vector3(hw - 1.1, 0, 0.6), 0.0, wood, 4, true, 1.0)
			Furniture.counter(root, Vector3(1.0, 0, back + 1.2), 0.0, 3.0, wood)
			Furniture.fireplace(root, Vector3(hw - 0.5, 0, -1.4), -PI * 0.5, village)
		_:
			var stock: String = {"books": "books", "cloth": "cloth", "umbrellas": "cloth", "lanterns": "goods", "pottery": "pots", "medicine": "jars", "iron": "goods"}.get(str(b.kind), "goods")
			Furniture.counter(root, Vector3(0.8, 0, back + 1.5), 0.0, 3.0, wood)
			for x in [-1.1, 1.0, hw - 0.6]:
				Furniture.shelf(root, Vector3(x, 0, back), 0.0, wood, g, stock)
			Furniture.shelf(root, Vector3(hw - 0.25, 0, 2.0), -PI * 0.5, wood, g, stock)
	if float(b.h2) > 0.0 and b.kind != "kura":
		var up := Vector3(0, h1, 0)
		Furniture.bed(root, up + Vector3(hw - 1.1, 0, back + 1.0), 0.0, quilt, wood, 0.85)
		if b.kind == "inn":
			Furniture.bed(root, up + Vector3(0.2, 0, back + 1.0), 0.0, quilt.darkened(0.25), wood, 0.85)
			Furniture.bed(root, up + Vector3(hw - 1.1, 0, front - 1.4), PI, quilt.lightened(0.15), wood, 0.85)
		else:
			Furniture.table(root, up + Vector3(0.4, 0, front - 2.6), 0.0, wood, 2)
		Furniture.chest(root, up + Vector3(hw - 0.5, 0, 0.4), -PI * 0.5, wood)
		Furniture.rug(root, up + Vector3(0.6, 0, 0.4), Vector2(2.4, 1.8), Color(0.6, 0.56, 0.36))
		Furniture.candles(root, up + Vector3(-1.2, 0, back + 0.2), 1)
	var lamps := [2.4] if float(b.h2) == 0.0 else [2.4, h1 + 1.9]
	for y in lamps:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.55)
		l.omni_range = 9.0
		l.omni_attenuation = 0.6
		l.light_energy = lerpf(2.6, 3.0, _night)
		l.shadow_enabled = false
		l.position = Vector3(0.4, y, 0)
		root.add_child(l)
	return root


func _searchable(root: Node3D, pos: Vector3, kind: String) -> void:
	if kind == "barrel":
		Structures.barrel(root, pos)
		Furniture.usable(root, pos, 0.0, "Search the barrel", "barrel", 1.2)
	else:
		Structures.crate(root, pos, 0.3, 0.7)
		Furniture.usable(root, pos, 0.0, "Search the crate", "crate", 1.2)


## The keep's storeys: a guard room, the lord's hall and the lookout room at the top.
func _furnish_keep() -> void:
	keep_furnished = true
	var wood := Structures.wood(Color(0.34, 0.22, 0.14))
	var names := ["Guard Room", "Lord's Hall", "Lookout Room"]
	var y := BASE_H
	for i in STOREYS.size():
		var root := Node3D.new()
		root.name = "Keep_" + str(i)
		root.transform = _kx.translated_local(Vector3(0, y + 0.06, 0))
		add_child(root)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.58)
		l.omni_range = float(STOREYS[i][0]) * 1.1
		l.omni_attenuation = 0.6
		l.position = Vector3(0, float(STOREYS[i][1]) - 0.9, 0)
		l.visible = false
		root.add_child(l)
		keep_rooms.append({"root": root, "light": l, "name": names[i]})
		var hw: float = float(STOREYS[i][0]) * 0.5 - KT
		match i:
			0:
				for z in [-4.0, -1.5]:
					Furniture.tool_rack(root, Vector3(z, 1.6, -hw + 0.1))
				Furniture.table(root, Vector3(2.5, 0, 1.0), 0.0, wood, 4, true)
				Furniture.chest(root, Vector3(hw - 0.7, 0, -hw + 0.7), 0.0, wood)
				Furniture.usable(root, Vector3(hw - 0.7, 0, -hw + 0.7), 0.0, "Search the chest", "crate", 1.3)
				Furniture.banner(root, Vector3(2.5, 2.2, -hw + 0.05), Color(0.12, 0.16, 0.34))
			1:
				Structures.box(root, Vector3(3.0, 0.3, 2.0), Vector3(-1.6, 0.15, -hw + 1.2), Structures.plain(Color(0.7, 0.62, 0.38), 0.8), Vector3.ZERO, true)
				Furniture.chair(root, Vector3(-1.6, 0.3, -hw + 1.0), 0.0, wood, 0.4)
				Furniture.banner(root, Vector3(-1.6, 2.2, -hw + 0.05), Color(0.55, 0.1, 0.1))
				Furniture.shelf(root, Vector3(hw - 0.3, 0, -2.0), -PI * 0.5, wood, _rng("keep_books"), "books")
				Furniture.candles(root, Vector3(0.4, 0, -hw + 0.6), 3)
			2:
				Furniture.chair(root, Vector3(-1.2, 0, -1.6), PI, wood, 0.6)
				Furniture.table(root, Vector3(-1.2, 0, -2.6), 0.0, wood, 0)
				Furniture.candles(root, Vector3(-hw + 0.4, 0, -hw + 0.4), 2)
		y += float(STOREYS[i][1])
