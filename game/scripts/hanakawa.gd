class_name Hanakawa
extends Fortress
## Hanakawa: an Edo-period market town in the outer lands, south-west of the
## island, at the far end of the pass from the Vermilion Keep
## (data/landmarks.json; the pass and its road are baked by tools/bake_world.gd,
## the ground levelled by its pad in world_features.json). A wide main street
## of two-storey shops (machiya: lattice fronts, indigo noren, plaster upper
## floors with slatted windows under grey tiled roofs and pent eaves) runs out
## to the ring road between wooden town gates. The Hana River crosses it in a
## stone-walled channel under an arched wooden bridge (its water and its ponds
## are in data/water.json). A fire watchtower stands on the street, and Kasumi
## Keep, a three-storey castle tower, rises on a battered stone base behind
## the shops.
##
## Everything can be entered, every floor of it: each shop's stair climbs
## beside the wall to its upper floor, the watchtower's switchback stair to the
## lookout with its alarm bell, and the keep's stairs storey by storey to the
## top. Shops are furnished when you come near and cleared when you leave (like
## Brickton's houses); the keep the first time you come near.
##
## Local space: +z runs down the main street, out to the ring road; the river
## runs along x at z 0. Built with Fortress's batching (one mesh per material).

const STREET := 6.0          ## half width of the main street
const LEN := 75.0            ## the street runs z -LEN..LEN
const RIVER_HALF := 3.3      ## street centre-line of the river to each stone wall
const RIVER_X := 62.0        ## the stone walls run x -RIVER_X..RIVER_X
const BED := -1.8            ## river bed below the town ground (its water is 0.9 deep)
const SHOP_F := 9.0          ## shop frontage (along the street)
const SHOP_D := 11.0         ## shop depth
const SH1 := 3.2             ## shop ground storey
const SH2 := 2.8             ## shop upper storey
const WT := 0.2              ## timber-and-plaster walls
const SDOOR := Vector2(2.2, 2.4)
const SDOOR_X := 0.8         ## shop doorway (shop local x)
## The shop stair: along the left wall, climbing from z STAIR_Z0 (front) to STAIR_Z1 (back).
const STAIR_X := -3.8
const STAIR_Z0 := 1.6
const STAIR_Z1 := -2.6
## The shops: [z along the street, side (-1 west, +1 east), kind, name].
const SHOPS := [
	[-51.5, -1, "sake", "Matsuya Sake"], [-28.5, -1, "tea", "Kikuya Teahouse"], [-17.0, -1, "rice", "Fujiya Rice"],
	[17.0, -1, "cloth", "Umeya Kimono"], [28.5, -1, "pottery", "Takeya Pottery"], [40.0, -1, "sweets", "Sakuraya Sweets"], [51.5, -1, "iron", "Ishiya Ironware"],
	[-51.5, 1, "inn", "Tsuruya Inn"], [-40.0, 1, "books", "Kameya Books"], [-28.5, 1, "lanterns", "Hanabi Lanterns"], [-17.0, 1, "fish", "Kawaya Fish"],
	[17.0, 1, "medicine", "Momoya Medicine"], [28.5, 1, "umbrellas", "Nishiya Umbrellas"], [40.0, 1, "noodles", "Kumaya Noodles"], [51.5, 1, "charcoal", "Yamaya Charcoal"],
]
const TOWER := Vector2(-12.0, -40.0)   ## the fire watchtower (centre)
const TOWER_STEP := 2.5                ## rise of each of its four flights
const KEEP := Vector2(36.0, -50.0)     ## Kasumi Keep (centre of its stone base)
const BASE_H := 5.0                    ## height of the stone base
const BASE_W := 22.0                   ## width of its top
## The keep's storeys: [width, height], bottom up.
const STOREYS := [[14.0, 3.4], [11.0, 3.2], [8.0, 3.0]]
const KT := 0.4                        ## the keep's walls

var base := 0.0                        ## world y of the town's ground
var village: Village
## One per shop: {"root", "kind", "name", "interior" (Node3D while furnished)}.
var shops: Array[Dictionary] = []
## The keep's storeys, bottom up: {"root", "light", "name"}.
var keep_rooms: Array = []
var keep_furnished := false
## The watchtower's lookout (local, standing height) and its bell.
var lookout := Vector3.ZERO
var _shop_check := 0.0


func setup_town(world_data: WorldData, entry: Dictionary, v: Village) -> void:
	data = world_data
	info = entry
	village = v
	position = Vector3(entry.x, 0.0, entry.z)
	rotation.y = float(entry.rot)
	# (Off the river, which is carved into the middle of the town.)
	var up := position + Basis(Vector3.UP, rotation.y) * Vector3(0, 0, -20.0)
	base = data.terrain_height(up.x, up.z)
	_materials()
	_edo_materials()
	_floors()
	_street()
	_river()
	for e in SHOPS:
		_shop(e)
	_watchtower()
	_keep()
	_trees()
	_commit()


func _edo_materials() -> void:
	# Grey kawara tiles and white shikkui plaster: the shared textures' relief, their colour
	# replaced (copies: the cached materials are shared).
	m.tiles = Structures.tex_mat("clay_roof_tiles_02", Color.WHITE, 0.7, 0.6).duplicate()
	m.tiles.albedo_texture = null
	m.tiles.albedo_color = Color(0.3, 0.31, 0.34)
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
	m.earth = Structures.tex_mat("dirt_floor", Color(0.9, 0.82, 0.68), 0.25)
	m.dark = Structures.plain(Color(0.08, 0.07, 0.07), 0.9)
	m.willow = Structures.plain(Color(0.32, 0.48, 0.2), 0.9)
	m.sakura = Structures.plain(Color(0.98, 0.78, 0.84), 0.85)
	m.bronze = Structures.plain(Color(0.36, 0.3, 0.2), 0.4, 0.7)
	m.gold = Structures.plain(Color(0.86, 0.66, 0.26), 0.35, 0.7)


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


## Local point at town-ground height + y.
func _q(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, base + y, z)


## The street, the shops, the watchtower and the keep's base count as floors
## (people and things placed there stand on them; grass and trees keep off).
func _floors() -> void:
	var b := Basis(Vector3.UP, rotation.y)
	var add := func(c: Vector2, size: Vector2, y: float, yaw := 0.0) -> void:
		var g := position + b * Vector3(c.x, 0, c.y)
		data.add_floor(Vector2(g.x, g.z), rotation.y + yaw, size, base + y)
	for z in [-(LEN + RIVER_HALF + 2.3) * 0.5, (LEN + RIVER_HALF + 2.3) * 0.5]:
		add.call(Vector2(0, z), Vector2(STREET * 2.0, LEN - RIVER_HALF - 2.3), 0.03)
	for e in SHOPS:
		var xf := shop_xform(e)
		add.call(Vector2(xf.origin.x, xf.origin.z), Vector2(SHOP_F, SHOP_D), 0.05, xf.basis.get_euler().y)
	add.call(TOWER, Vector2(5.8, 2.6), 0.03)   # (its long side runs across the street)
	add.call(KEEP, Vector2(BASE_W, BASE_W), BASE_H)


# ---------- The street, the gates and the river ----------

func _street() -> void:
	for seg in [[-LEN, -RIVER_HALF - 2.3], [RIVER_HALF + 2.3, LEN]]:
		var len: float = seg[1] - seg[0]
		_box(Vector3(STREET * 2.0, 0.06, len), _q(0, 0.03, (seg[0] + seg[1]) * 0.5), m.earth)
	# Wooden town gates (kido) at both ends: posts, a tie beam and a little tiled roof.
	for z in [-LEN + 3.0, LEN - 3.0]:
		for s in [-1.0, 1.0]:
			_box(Vector3(0.4, 4.2, 0.4), _q(s * (STREET + 0.4), 2.1, z), m.timber, Vector3.ZERO, true)
			_box(Vector3(2.4, 2.0, 0.25), _q(s * (STREET + 1.8), 1.0, z), m.koshi, Vector3.ZERO, true)
		_box(Vector3(STREET * 2.0 + 1.6, 0.35, 0.4), _q(0, 3.9, z), m.timber)
		for s in [-1.0, 1.0]:
			_box(Vector3(STREET * 2.0 + 3.0, 0.12, 1.1), _q(0, 4.45, z + s * 0.45), m.tiles, Vector3(-s * 0.45, 0, 0))
		_box(Vector3(STREET * 2.0 + 3.0, 0.2, 0.25), _q(0, 4.66, z), m.ridge)
		var name := Structures.label(self, "Hanakawa", _q(0, 3.3, z + (0.22 if z > 0 else -0.22)), 64, Color(0.95, 0.9, 0.8))
		name.rotation.y = 0.0 if z > 0 else PI   # read from outside the gate
		for s in [-1.0, 1.0]:
			_lantern(_q(s * (STREET - 0.2), 3.2, z + (0.5 if z > 0 else -0.5)))
		_light(_q(0, 3.0, z), 12.0)
	# Stone lanterns along the street.
	for z in [-62.0, -6.5, 6.5, 62.0]:
		for s in [-1.0, 1.0]:
			_stone_lantern(_q(s * (STREET - 0.6), 0, z))


## The stone-walled channel (the water itself is in data/water.json, carved
## into the ground), the embankment walks on its banks and the arched bridge.
func _river() -> void:
	var wall_h := -BED + 0.55
	for s in [-1.0, 1.0]:
		var z: float = s * (RIVER_HALF + 0.3)
		for seg in [[-RIVER_X, -3.7], [3.7, RIVER_X]]:
			var len: float = seg[1] - seg[0]
			var cx: float = (seg[0] + seg[1]) * 0.5
			_box(Vector3(len, wall_h, 0.6), _q(cx, BED + wall_h * 0.5, z), m.ishigaki, Vector3.ZERO, true)
			_box(Vector3(len, 0.12, 0.75), _q(cx, 0.6, z), m.stone)
			# The walk on the bank: paving over the dip the channel cut.
			_box(Vector3(len, 0.25, 2.6), _q(cx, -0.1, z + s * 1.6), m.pave, Vector3.ZERO, true)
		# Under the bridge the walls run on (no parapet: the bridge's own rails).
		_box(Vector3(7.4, -BED, 0.6), _q(0, BED * 0.5, z), m.ishigaki, Vector3.ZERO, true)
	# The bridge: a gentle arch of planks on two ramps, posts with bronze caps.
	var span := RIVER_HALF * 2.0 + 4.6
	var rise := 0.9
	var half := span * 0.5
	var wide := 7.0
	var n := 14
	for k in n:
		var z0 := -half + span * k / n
		var z1 := -half + span * (k + 1) / n
		var y0 := rise * sin(PI * (z0 + half) / span)
		var y1 := rise * sin(PI * (z1 + half) / span)
		_box(Vector3(wide, 0.16, z1 - z0 + 0.03), _q(0, (y0 + y1) * 0.5 - 0.08, (z0 + z1) * 0.5), m.planks, Vector3(-atan2(y1 - y0, z1 - z0), 0, 0))
	var a := atan2(rise, half)
	var ramp_len := sqrt(half * half + rise * rise)
	for s in [-1.0, 1.0]:
		var ramp := Structures.collider(self, Vector3(wide, 0.12, ramp_len + 1.0), _q(0, rise * 0.5 - 0.1 - sin(a) * 0.5, s * (half * 0.5 + cos(a) * 0.5)), Vector3(s * a, 0, 0))
		ramp.set_meta("walkable", true)
		for x in [-wide * 0.5 - 0.1, wide * 0.5 + 0.1]:
			_box(Vector3(0.12, 0.12, ramp_len), _q(x, rise * 0.5 + 0.9, s * half * 0.5), m.vermilion, Vector3(s * a, 0, 0))
			Structures.collider(self, Vector3(0.15, 1.2, ramp_len), _q(x, rise * 0.5 + 0.5, s * half * 0.5), Vector3(s * a, 0, 0))
	for x in [-wide * 0.5 - 0.1, wide * 0.5 + 0.1]:
		for k in 5:
			var z := -half + span * k / 4.0
			var y := rise * sin(PI * (z + half) / span)
			_box(Vector3(0.22, 1.1, 0.22), _q(x, y + 0.5, z), m.vermilion)
			_ball(0.15, _q(x, y + 1.15, z), m.bronze, Vector3(1, 1.4, 1))
		_box(Vector3(0.3, -BED + 0.2, 0.5), _q(x, BED * 0.5, -half * 0.45), m.timber)
		_box(Vector3(0.3, -BED + 0.2, 0.5), _q(x, BED * 0.5, half * 0.45), m.timber)


# ---------- Shops ----------

## Shop i's transform: on its side of the street, its front (+z) to the street.
func shop_xform(e: Array) -> Transform3D:
	var side: float = e[1]
	var yaw := PI * 0.5 if side < 0 else -PI * 0.5
	return Transform3D(Basis(Vector3.UP, yaw), _q(side * (STREET + 0.5 + SHOP_D * 0.5), 0, e[0]))


func _shop(e: Array) -> void:
	var xf := shop_xform(e)
	var yaw := xf.basis.get_euler().y
	var r := Vector3(0, yaw, 0)
	var at := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x, y, z)
	var hw := SHOP_F * 0.5
	var hd := SHOP_D * 0.5
	var h := SH1 + SH2
	# Walls: back and sides full height; the shopfront a lattice either side of the door.
	_box(Vector3(SHOP_F, h, WT), at.call(0, h * 0.5, -hd + WT * 0.5), m.white, r, true)
	for s in [-1.0, 1.0]:
		_box(Vector3(WT, h, SHOP_D), at.call(s * (hw - WT * 0.5), h * 0.5, 0), m.white, r, true)
	var d0 := SDOOR_X - SDOOR.x * 0.5
	var d1 := SDOOR_X + SDOOR.x * 0.5
	_box(Vector3(d0 + hw, SH1, WT), at.call((-hw + d0) * 0.5, SH1 * 0.5, hd - WT * 0.5), m.koshi, r, true)
	_box(Vector3(hw - d1, SH1, WT), at.call((d1 + hw) * 0.5, SH1 * 0.5, hd - WT * 0.5), m.koshi, r, true)
	_box(Vector3(SDOOR.x, SH1 - SDOOR.y, WT), at.call(SDOOR_X, SDOOR.y + (SH1 - SDOOR.y) * 0.5, hd - WT * 0.5), m.timber, r, true)
	# Upper front: plaster with a wide slatted window (mushiko-mado).
	_box(Vector3(SHOP_F, SH2, WT), at.call(0, SH1 + SH2 * 0.5, hd - WT * 0.5), m.white, r, true)
	_box(Vector3(SHOP_F - 2.4, 1.1, 0.04), at.call(0, SH1 + 1.5, hd + 0.02), m.dark, r)
	for k in 13:
		_box(Vector3(0.1, 1.1, 0.06), at.call(-hw + 1.2 + k * (SHOP_F - 2.4) / 12.0, SH1 + 1.5, hd + 0.05), m.white, r)
	# Dark timber posts at the corners and a beam at the upper floor.
	for s in [-1.0, 1.0]:
		_box(Vector3(0.24, h, 0.24), at.call(s * (hw - 0.05), h * 0.5, hd - 0.05), m.timber, r)
	_box(Vector3(SHOP_F + 0.1, 0.24, 0.26), at.call(0, SH1 + 0.05, hd - 0.05), m.timber, r)
	# Floors: boards below; the upper floor open over the stair; a ceiling under the roof.
	_box(Vector3(SHOP_F - WT * 2.0, 0.05, SHOP_D - WT * 2.0), at.call(0, 0.025, 0), m.planks, r)
	var well := Rect2(-hw + WT, STAIR_Z1, (STAIR_X + 0.6) - (-hw + WT), STAIR_Z0 - STAIR_Z1)
	for q: Rect2 in Palace._around(Rect2(-hw, -hd, SHOP_F, SHOP_D), well):
		var c := q.get_center()
		_box(Vector3(q.size.x, 0.2, q.size.y), at.call(c.x, SH1 - 0.1, c.y), m.planks, r, true)
	_box(Vector3(SHOP_F - WT * 2.0, 0.05, SHOP_D - WT * 2.0), at.call(0, h - 0.03, 0), m.white, r)
	_flight(xf, Vector3(STAIR_X, 0, STAIR_Z0), Vector3(STAIR_X, SH1, STAIR_Z1), 1.0)
	# Rails round the stairwell upstairs (its far side is the wall).
	var wx := well.end.x + 0.04
	_box(Vector3(0.08, 0.9, well.size.y), at.call(wx, SH1 + 0.45, well.get_center().y), m.timber, r, true)
	_box(Vector3(well.size.x + 0.08, 0.9, 0.08), at.call(well.get_center().x, SH1 + 0.45, STAIR_Z0 + 0.04), m.timber, r, true)
	# The pent roof over the shopfront and the main gable roof (ridge along the street).
	_box(Vector3(SHOP_F + 0.6, 0.12, 1.5), at.call(0, SH1 + 0.3, hd + 0.6), m.tiles, Vector3(0.38, yaw, 0))
	var span := hd + 0.8
	var rise := 1.9
	var pitch := atan2(rise, span)
	var slope := sqrt(span * span + rise * rise)
	for s in [-1.0, 1.0]:
		_box(Vector3(SHOP_F + 0.8, 0.18, slope), at.call(0, h + rise * 0.5, s * span * 0.5), m.tiles, Vector3(s * pitch, yaw, 0))
		_box(Vector3(SHOP_F + 0.9, 0.06, slope), at.call(0, h + rise * 0.5 - 0.14, s * span * 0.5), m.soffit, Vector3(s * pitch, yaw, 0))
	_box(Vector3(SHOP_F + 1.0, 0.3, 0.4), at.call(0, h + rise + 0.05, 0), m.ridge, r)
	_gables(xf, hw, hd, h, rise)
	# Noren over the door, a hanging lantern, the sign board.
	for k in 3:
		_box(Vector3(SDOOR.x / 3.0 - 0.04, 0.8, 0.03), at.call(d0 + SDOOR.x * (k + 0.5) / 3.0, SDOOR.y - 0.4, hd + 0.08), m.indigo, r)
	_lantern(at.call(d1 + 0.45, 2.3, hd + 0.35))
	_box(Vector3(3.4, 0.6, 0.08), at.call(-1.6, SH1 + SH2 * 0.5 - 0.95, hd + 0.08), m.timber, r)
	var sign := Structures.label(self, str(e[3]), at.call(-1.6, SH1 + SH2 * 0.5 - 0.95, hd + 0.13), 44, Color(0.98, 0.92, 0.78))
	sign.rotation.y = yaw
	var root := Node3D.new()
	root.name = "Shop_" + str(e[2])
	root.transform = xf
	add_child(root)
	shops.append({"root": root, "kind": e[2], "name": e[3], "interior": null})


## Plaster gable ends (seen from inside and out) over the side walls.
func _gables(xf: Transform3D, hw: float, hd: float, h: float, rise: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		var tri := [Vector3(s * hw, h, -hd), Vector3(s * hw, h, hd), Vector3(s * hw, h + rise * hd / (hd + 0.8), 0)]
		if s < 0:
			tri = [tri[1], tri[0], tri[2]]
		for v in tri:
			st.set_uv(Vector2(v.z, -v.y) * 0.5)
			st.add_vertex(v)
	# UVs and tangents for the normal-mapped plaster; two-sided (seen from upstairs too).
	st.generate_normals()
	st.generate_tangents()
	if not m.has("white2"):
		m.white2 = (m.white as StandardMaterial3D).duplicate()
		m.white2.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(st.commit(), xf, m.white2)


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


# ---------- The fire watchtower ----------

## A tall timber tower on the street with a switchback stair inside: four
## flights in two columns either side of a plank core, landings at the ends,
## plank walls all round, and an open lookout at the top with a rail, a roof
## on four posts and the alarm bell.
func _watchtower() -> void:
	var xf := Transform3D(Basis(Vector3.UP, -PI * 0.5), _q(TOWER.x, 0, TOWER.y))   # its door (-z) faces the street
	var yaw := -PI * 0.5
	var r := Vector3(0, yaw, 0)
	var at := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x, y, z)
	var hx := 1.3
	var hz := 2.9
	var top := TOWER_STEP * 4.0
	# Walls: the long sides, the far end, and the near end with its door (flight 1's foot).
	for s in [-1.0, 1.0]:
		_box(Vector3(0.12, top, hz * 2.0), at.call(s * (hx + 0.06), top * 0.5, 0), m.planks, r, true)
	_box(Vector3(hx * 2.0 + 0.24, top, 0.12), at.call(0, top * 0.5, hz + 0.06), m.planks, r, true)
	_box(Vector3(hx + 0.12, top, 0.12), at.call(hx * 0.5 + 0.06, top * 0.5, -hz - 0.06), m.planks, r, true)
	_box(Vector3(hx, top - 2.3, 0.12), at.call(-hx * 0.5, 2.3 + (top - 2.3) * 0.5, -hz - 0.06), m.planks, r, true)
	_box(Vector3(0.1, top, 4.0), at.call(0, top * 0.5, 0), m.planks, r, true)   # the core between the flights
	for s in [-1.0, 1.0]:
		for z in [-hz, hz]:
			_box(Vector3(0.3, top + 0.3, 0.3), at.call(s * (hx + 0.1), (top + 0.3) * 0.5, z), m.timber, r)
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
	lookout = Vector3(TOWER.x, top, TOWER.y)
	var bell := Interactable.new("Ring the alarm bell", 1.8)
	bell.position = at.call(-0.7, top, -1.6) - Vector3(0, 0, 0)
	add_child(bell)
	bell.action = func(_n: Interactable) -> void:
		if play_sfx.is_valid():
			play_sfx.call("alarm_bell", -4.0)
		if notify.is_valid():
			notify.call("The bell rings out over Hanakawa's roofs.")


# ---------- Kasumi Keep ----------

## The castle tower: a battered stone base with a stair up its front, a low
## wall round its top, and three white storeys under grey tiled roofs, each
## smaller than the one below, with a stair inside up to each.
func _keep() -> void:
	var kx := KEEP.x
	var kz := KEEP.y
	var bw := BASE_W
	# The stone base: a square frustum (battered walls), solid.
	var fr := CylinderMesh.new()
	fr.top_radius = bw * 0.5 * sqrt(2.0)
	fr.bottom_radius = (bw * 0.5 + 2.2) * sqrt(2.0)
	fr.height = BASE_H + 1.0
	fr.radial_segments = 4
	fr.rings = 1
	_add(fr, Transform3D(Basis(Vector3.UP, PI * 0.25), _q(kx, BASE_H * 0.5 - 0.5, kz)), m.ishigaki)
	Structures.collider(self, Vector3(bw + 2.0, BASE_H, bw + 2.0), _q(kx, BASE_H * 0.5, kz))
	_box(Vector3(bw, 0.06, bw), _q(kx, BASE_H + 0.03, kz), m.pave)
	# Its stair, down the front towards the river.
	var z_top := kz + bw * 0.5 + 1.0
	var z_foot := z_top + 8.5
	for k in 17:
		var t := (k + 0.5) / 17.0
		var y := BASE_H * (1.0 - t)
		_box(Vector3(4.2, y + 0.12, 0.52), _q(kx, (y + 0.12) * 0.5, z_top + (z_foot - z_top) * t), m.stone)
	var ang := atan2(BASE_H, z_foot - z_top)
	var slope := sqrt(pow(z_foot - z_top, 2) + BASE_H * BASE_H)
	var ramp := Structures.collider(self, Vector3(4.2, 0.1, slope + 1.0), _q(kx, BASE_H * 0.5 - 0.06 - sin(ang) * 0.5, (z_top + z_foot) * 0.5 + cos(ang) * 0.5), Vector3(ang, 0, 0))
	ramp.set_meta("walkable", true)
	_box(Vector3(4.2, 0.2, 1.2), _q(kx, BASE_H - 0.1, kz + bw * 0.5 + 0.4), m.stone)   # (no collider: the base's own top is the floor)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.6, 1.0, slope), _q(kx + s * 2.4, BASE_H * 0.5 + 0.45, (z_top + z_foot) * 0.5), m.ishigaki, Vector3(ang, 0, 0), true)
	# A white wall with a tiled coping round the top, open at the stair.
	for side in 4:
		var horiz := side < 2
		var sgn := -1.0 if side % 2 == 0 else 1.0
		var segs := [[-bw * 0.5, -2.2], [2.2, bw * 0.5]] if side == 1 else [[-bw * 0.5, bw * 0.5]]
		for sg in segs:
			var len: float = sg[1] - sg[0]
			var mid: float = (sg[0] + sg[1]) * 0.5
			var p := _q(kx + mid, BASE_H + 0.6, kz + sgn * (bw * 0.5 - 0.2)) if horiz else _q(kx + sgn * (bw * 0.5 - 0.2), BASE_H + 0.6, kz + mid)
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
	_box(Vector3(tw + 2.6, 0.16, tw + 2.6), _q(kx, y + 0.02, kz), m.soffit)
	_roof(_q(kx, y + 0.1, kz), tw + 2.8, tw + 2.4, 2.8)


## Storey i of the keep: width w (square), height h, floor at local y0. Walls
## with windows and (on the ground storey) a door; the floor above open over
## the stair to the next storey; a skirt of tiles round the next storey's foot.
func _storey(i: int, w: float, h: float, y0: float) -> void:
	var kx := KEEP.x
	var kz := KEEP.y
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
				var p := _q(kx + w * t, y0 + h * 0.55, kz + off) if horiz else _q(kx + off, y0 + h * 0.55, kz + w * t)
				_box(Vector3(1.2, 0.9, 0.04) if horiz else Vector3(0.04, 0.9, 1.2), p, m.dark)
		# A dark timber band under the eaves.
		var bp := _q(kx, y0 + h - 0.2, kz + sgn * (hw + 0.03)) if horiz else _q(kx + sgn * (hw + 0.03), y0 + h - 0.2, kz)
		_box(Vector3(w + 0.1, 0.4, 0.06) if horiz else Vector3(0.06, 0.4, w + 0.1), bp, m.timber)
	_box(Vector3(w - KT * 2.0, 0.05, w - KT * 2.0), _q(kx, y0 + 0.03, kz), m.tatami if i > 0 else m.planks)
	# The floor above: open over this storey's stair (none over the top one).
	var top := y0 + h
	if i < STOREYS.size() - 1:
		var nw: float = STOREYS[i + 1][0]
		var well := _keep_well(i)
		for q: Rect2 in Palace._around(Rect2(-hw, -hw, w, w), well):
			var c := q.get_center()
			_box(Vector3(q.size.x, 0.22, q.size.y), _q(kx + c.x, top - 0.11, kz + c.y), m.planks, Vector3.ZERO, true)
		var fx := Transform3D(Basis(), _q(kx, 0, kz))
		_flight(fx, Vector3(well.get_center().x, y0, well.end.y), Vector3(well.get_center().x, top, well.position.y), 1.0)
		# Rails round the well upstairs, on its open sides.
		var nh := nw * 0.5 - KT
		for x in [well.position.x - 0.04, well.end.x + 0.04]:
			if absf(x) < nh - 0.05:
				_box(Vector3(0.08, 0.9, minf(well.end.y, nh) - well.position.y), _q(kx + x, top + 0.45, kz + (well.position.y + minf(well.end.y, nh)) * 0.5), m.timber, Vector3.ZERO, true)
		if well.end.y < nh - 0.05:
			_box(Vector3(well.size.x, 0.9, 0.08), _q(kx + well.get_center().x, top + 0.45, kz + well.end.y + 0.04), m.timber, Vector3.ZERO, true)
		# The skirt roof between this storey and the next.
		var out := hw + 1.6
		var inn := nw * 0.5
		var depth := out - inn
		var pitch := 0.42
		for side in 4:
			var sgn := -1.0 if side % 2 == 0 else 1.0
			var horiz := side < 2
			var mid := (out + inn) * 0.5
			var p := _q(kx, top + depth * tan(pitch) * 0.5 - 0.15, kz + sgn * mid) if horiz else _q(kx + sgn * mid, top + depth * tan(pitch) * 0.5 - 0.15, kz)
			var size := Vector3(out * 2.0, 0.16, depth / cos(pitch)) if horiz else Vector3(depth / cos(pitch), 0.16, out * 2.0)
			var rot := Vector3(sgn * pitch, 0, 0) if horiz else Vector3(0, 0, -sgn * pitch)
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
			_box(Vector3(s, h, KT), _q(mid.x, y0 + h * 0.5, mid.y), m.white, Vector3(0, yaw, 0), true)
	for hole in holes:
		var mid: Vector2 = a + dir * float(hole[0])
		var top := h - float(hole[2])
		_box(Vector3(hole[1], top, KT), _q(mid.x, y0 + hole[2] + top * 0.5, mid.y), m.white, Vector3(0, yaw, 0), true)
		_box(Vector3(hole[1] + 0.4, 0.25, KT + 0.1), _q(mid.x, y0 + hole[2] + 0.12, mid.y), m.timber, Vector3(0, yaw, 0))


## Local point at the keep's door (outside, on top of the base).
func keep_door() -> Vector3:
	return _q(KEEP.x, BASE_H, KEEP.y + float(STOREYS[0][0]) * 0.5 + 1.2)


## Local point at the foot (just in front) of the keep's front stair.
func keep_stair_foot() -> Vector3:
	return _q(KEEP.x, 0, KEEP.y + BASE_W * 0.5 + 10.5)


# ---------- Trees ----------

func _trees() -> void:
	# Willows along the river walks, cherry trees by the keep.
	for x in [-50.0, -36.0, -22.0, 22.0, 36.0, 50.0]:
		for s in [-1.0, 1.0]:
			var p := _q(x, 0, s * (RIVER_HALF + 2.0))
			_cyl(0.15, 0.25, 3.0, p + Vector3(0, 1.5, 0), m.bark, 7)
			for k in 5:
				var a: float = TAU * k / 5.0 + x
				_ball(0.9, p + Vector3(cos(a) * 1.0, 2.6, sin(a) * 1.0), m.willow, Vector3(1, 1.8, 1))
			Structures.collider(self, Vector3(0.5, 3.0, 0.5), p + Vector3(0, 1.5, 0))
	for p in [Vector2(20, -36), Vector2(52, -36), Vector2(58, -62), Vector2(20, -66)]:
		var g := _q(p.x, 0, p.y)
		_cyl(0.18, 0.3, 2.6, g + Vector3(0, 1.3, 0), m.bark, 7)
		for k in 5:
			var a := TAU * k / 5.0
			_ball(1.3, g + Vector3(cos(a) * 1.2, 3.0 + (k % 2) * 0.6, sin(a) * 1.2), m.sakura, Vector3(1, 0.75, 1))
		Structures.collider(self, Vector3(0.6, 2.6, 0.6), g + Vector3(0, 1.3, 0))


# ---------- Furnishing ----------

func _process(delta: float) -> void:
	super._process(delta)
	_shop_check -= delta
	if _shop_check > 0.0 or player == null:
		return
	_shop_check = 0.5
	for e in shops:
		var d := (e.root as Node3D).global_position.distance_to(player.global_position)
		if d < 30.0 and e.interior == null:
			e.interior = _furnish_shop(e)
		elif d > 45.0 and e.interior != null:
			(e.interior as Node3D).queue_free()
			e.interior = null
	if not keep_furnished and global_position.distance_to(player.global_position) < 140.0:
		_furnish_keep()
	for e in keep_rooms:
		e.light.visible = (e.root as Node3D).global_position.distance_to(player.global_position) < 30.0


## A shop's furniture and lamps, ground floor and upstairs (shop local: front +z).
func _furnish_shop(e: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Interior"
	(e.root as Node3D).add_child(root)
	var wood := Structures.wood(Color(0.4, 0.26, 0.16))
	var g := RandomNumberGenerator.new()
	g.seed = hash(e.name)
	var back := -SHOP_D * 0.5 + WT + 0.3
	var hw := SHOP_F * 0.5 - WT
	match str(e.kind):
		"tea", "noodles", "sweets":
			Furniture.table(root, Vector3(2.9, 0, 0.4), 0.0, wood, 4, true, 0.9)   # (clear of the doorway)
			Furniture.counter(root, Vector3(1.2, 0, back + 1.3), 0.0, 3.6, wood)
			Furniture.shelf(root, Vector3(1.2, 0, back), 0.0, wood, g, "pots")
			Furniture.keg(root, Vector3(hw - 0.5, 0, back + 0.4))
		"sake":
			for k in 3:
				Furniture.keg(root, Vector3(hw - 0.6, 0, back + 0.3 + k * 1.1))
			Furniture.counter(root, Vector3(0.4, 0, back + 2.2), 0.0, 3.0, wood)
			Furniture.shelf(root, Vector3(0.4, 0, back), 0.0, wood, g, "bottles")
			_searchable(root, Vector3(hw - 0.6, 0, 3.6), "barrel")
		"rice", "charcoal", "fish":
			Furniture.counter(root, Vector3(1.0, 0, back + 1.6), 0.0, 3.4, wood)
			for k in 3:
				_searchable(root, Vector3(-1.4 + k * 1.2, 0, back + 0.2), "crate" if k % 2 == 0 else "barrel")
			_searchable(root, Vector3(hw - 0.6, 0, 3.0), "barrel")
			_searchable(root, Vector3(hw - 0.6, 0, 4.0), "crate")
		"inn":
			Furniture.table(root, Vector3(2.8, 0, 0.6), 0.0, wood, 4, true, 1.0)
			Furniture.counter(root, Vector3(1.2, 0, back + 1.2), 0.0, 3.0, wood)
			Furniture.fireplace(root, Vector3(hw - 0.5, 0, -1.2), -PI * 0.5, village)
		_:
			var stock: String = {"books": "books", "cloth": "cloth", "umbrellas": "cloth", "lanterns": "goods", "pottery": "pots", "medicine": "jars", "iron": "goods"}.get(str(e.kind), "goods")
			Furniture.counter(root, Vector3(1.0, 0, back + 1.5), 0.0, 3.4, wood)
			for x in [-1.2, 1.2, 3.2]:
				Furniture.shelf(root, Vector3(x, 0, back), 0.0, wood, g, stock)
			Furniture.shelf(root, Vector3(hw - 0.25, 0, 2.2), -PI * 0.5, wood, g, stock)
	# Upstairs: the family's room (guest rooms over the inn).
	var up := Vector3(0, SH1, 0)
	var quilt: Color = [Color(0.62, 0.2, 0.18), Color(0.18, 0.26, 0.5), Color(0.3, 0.42, 0.26)][g.randi() % 3]
	Furniture.bed(root, up + Vector3(2.4, 0, back + 1.0), 0.0, quilt, wood, 0.85)
	if e.kind == "inn":
		Furniture.bed(root, up + Vector3(0.4, 0, back + 1.0), 0.0, quilt.darkened(0.25), wood, 0.85)
		Furniture.bed(root, up + Vector3(2.4, 0, 3.6), PI, quilt.lightened(0.15), wood, 0.85)
	else:
		Furniture.table(root, up + Vector3(0.6, 0, 2.6), 0.0, wood, 2)
	Furniture.chest(root, up + Vector3(hw - 0.5, 0, 0.6), -PI * 0.5, wood)
	Furniture.rug(root, up + Vector3(1.0, 0, 0.6), Vector2(2.6, 1.8), Color(0.6, 0.56, 0.36))
	Furniture.candles(root, up + Vector3(-1.4, 0, back + 0.2), 1)
	for y in [2.4, SH1 + 2.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.55)
		l.omni_range = 10.0
		l.omni_attenuation = 0.6
		l.light_energy = lerpf(2.6, 3.0, _night)
		l.shadow_enabled = false
		l.position = Vector3(0.6, y, 0)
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
		root.position = _q(KEEP.x, y + 0.06, KEEP.y)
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
