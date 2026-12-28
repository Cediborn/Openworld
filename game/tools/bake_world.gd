extends SceneTree
## Bakes the world map into small data files the game loads instantly:
##   data/height.bin   513x513 float32 heights (metres)
##   data/biome.bin    513x513 RGBA8: R snow, G lava, B glow forest, A village (meadow = rest)
##   data/mask.bin     513x513 RG8: R dirt trail, G cobblestone road
##   data/village.json house placements
## Run: godot --headless --path game -s res://tools/bake_world.gd

const RES := WorldData.RES
const SIZE := WorldData.SIZE
const STEP := WorldData.STEP

var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var ridge := FastNoiseLite.new()
var basalt := FastNoiseLite.new()
var channel := FastNoiseLite.new()
var trail_d := PackedFloat32Array()
var pass_d := PackedFloat32Array()
var road_d := PackedFloat32Array()


func _init() -> void:
	hills.seed = 11; hills.frequency = 0.004; hills.fractal_octaves = 4
	detail.seed = 12; detail.frequency = 0.03; detail.fractal_octaves = 3
	ridge.seed = 13; ridge.frequency = 0.0055; ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED; ridge.fractal_octaves = 5
	basalt.seed = 14; basalt.frequency = 0.012; basalt.fractal_octaves = 3
	channel.seed = 15; channel.frequency = 0.006; channel.fractal_octaves = 2

	var t0 := Time.get_ticks_msec()
	var outward := _outer_trails()
	trail_d = _distance_field(_trails() + outward + _kwaeso_track() + _site_roads(), 60.0)
	pass_d = _distance_field(outward, 120.0)
	var houses := _village_layout()
	road_d = _distance_field(_village_roads(houses) + _town_streets(), 30.0)

	var heights := PackedFloat32Array(); heights.resize(RES * RES)
	var biome := PackedByteArray(); biome.resize(RES * RES * 4)
	var mask := PackedByteArray(); mask.resize(RES * RES * 2)
	for j in RES:
		for i in RES:
			var x := -SIZE * 0.5 + i * STEP
			var z := -SIZE * 0.5 + j * STEP
			var k := j * RES + i
			var w := WorldData.biome_weights(x, z)
			heights[k] = _height(x, z, w, trail_d[k])
			biome[k * 4] = int(w[1] * 255.0)
			biome[k * 4 + 1] = int(w[2] * 255.0)
			biome[k * 4 + 2] = int(w[3] * 255.0)
			biome[k * 4 + 3] = int(w[4] * 255.0)
			mask[k * 2] = int((1.0 - smoothstep(1.3, 2.6, trail_d[k])) * 255.0)
			mask[k * 2 + 1] = int((1.0 - smoothstep(2.0, 3.4, road_d[k])) * 255.0)
	_flatten_pads(heights)
	_flatten_houses(heights, houses)
	_tsukimi(heights, biome, mask)
	_write("res://data/height.bin", heights.to_byte_array())
	_write("res://data/biome.bin", biome)
	_write("res://data/mask.bin", mask)
	var f := FileAccess.open("res://data/village.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(houses, " "))
	f.close()
	var tf := FileAccess.open("res://data/town.json", FileAccess.WRITE)
	tf.store_string(JSON.stringify({"_comment": "Baked by tools/bake_world.gd: Brickton's street centre-lines (villager walking routes) and the market square.",
		"streets": _walk_lines(houses), "plaza": PLAZA}, " "))
	tf.close()
	print("baked in %d ms, %d houses" % [Time.get_ticks_msec() - t0, houses.size()])
	quit()


func _height(x: float, z: float, w: Array, td: float) -> float:
	var r := Vector2(x, z).length()
	var base := hills.get_noise_2d(x, z)
	var det := detail.get_noise_2d(x, z)
	var near_trail := 1.0 - smoothstep(10.0, 70.0, td)

	var meadow := base * 8.0 + det * 0.5
	var rid := ridge.get_noise_2d(x, z) * 0.5 + 0.5
	var snow := 14.0 + base * 6.0 + rid * 110.0 * smoothstep(170.0, 380.0, r) * (1.0 - near_trail * 0.85)
	var b := basalt.get_noise_2d(x, z) * 14.0
	var terraced := lerpf(b, floor(b / 2.5) * 2.5, 0.7)
	var lava := 9.0 + terraced * 0.6 + det * 0.6
	var ch := absf(channel.get_noise_2d(x, z))
	var carve := (1.0 - smoothstep(0.025, 0.06, ch)) * smoothstep(0.35, 0.7, w[2]) * (1.0 - near_trail) * smoothstep(200.0, 260.0, r)
	lava = lerpf(lava, WorldData.LAVA_LEVEL - 2.0, carve)
	var glow := -1.5 + base * 5.0 + det * 1.2
	var village := 2.0 + base * 1.5 + det * 0.3

	var h: float = w[0] * meadow + w[1] * snow + w[2] * lava + w[3] * glow + w[4] * village
	# Mountain wall around the edge of the island.
	var edge := smoothstep(430.0, 505.0, r)
	# It falls away again past the old rim to the outer lands, and the roads out
	# cut passes through it.
	var fall := smoothstep(WorldData.RING_INNER - 50.0, WorldData.RING_INNER + 30.0, r)
	var gap := 1.0 - smoothstep(30.0, 120.0, pass_d[_k(x, z)])
	h += edge * edge * (90.0 + rid * 140.0) * (1.0 - fall) * (1.0 - gap * 0.97)
	# The outer lands: long rolling hills, then the outer mountain wall.
	var land := smoothstep(WorldData.RING_INNER - 40.0, WorldData.RING_INNER + 40.0, r)
	h += land * (6.0 + hills.get_noise_2d(x * 0.45, z * 0.45) * 22.0) * (1.0 - gap * 0.6)
	var wall := smoothstep(WorldData.RING_OUTER, WorldData.RING_OUTER + 140.0, r)
	h += wall * wall * (110.0 + rid * 180.0)
	return h


func _k(x: float, z: float) -> int:
	return int(round((z + SIZE * 0.5) / STEP)) * RES + int(round((x + SIZE * 0.5) / STEP))


## Roads out of the island: on from the east, south and west trail ends through
## passes in the mountain wall, and a ring road round the outer lands joining
## them. (Not north: that trail ends at the Overlook, high in the peaks.)
func _outer_trails() -> Array:
	var lines := []
	for e in [Vector2(360, 0), Vector2(0, 360), Vector2(-330, 0)]:
		var dir: Vector2 = e.normalized()
		var side := Vector2(-dir.y, dir.x)
		var pts := []
		for s in 41:
			var t := float(s) / 40.0
			pts.append(e + dir * (760.0 - e.length()) * t + side * sin(t * PI) * 10.0 * sin(t * 5.0 + e.x * 0.01))
		lines.append(pts)
	var ring := []
	for s in 161:
		var a := TAU * s / 160.0
		ring.append(Vector2(cos(a), sin(a)) * (760.0 + sin(a * 5.0) * 25.0))
	lines.append(ring)
	# Spurs from the ring road to places out there: Valcourt Palace's gate.
	lines.append([Vector2(-692, -112), Vector2(-716, -111), Vector2(-740, -109)])
	# The south-west pass: from the Vermilion Keep's gate, round the keep and
	# Glimmer Pool, out through the old wall to Hanakawa's bridge (broken over
	# the river: the bridge carries it), up its main street to the keep's hill,
	# and on round the hill to the ring road.
	lines.append(_polyline([Vector2(-85, 146), Vector2(-88, 160), Vector2(-87, 178), Vector2(-96, 208), Vector2(-128, 232), Vector2(-190, 250), Vector2(-215, 290),
		HANAKAWA - HANA_DIR * 78.5], 8.0))
	lines.append(_polyline([HANAKAWA - HANA_DIR * 65.5, HANAKAWA + HANA_DIR * 53.0], 8.0))
	lines.append(_polyline([HANAKAWA + HANA_DIR * 30.0, HANAKAWA + HANA_X * 44.0 + HANA_DIR * 44.0, HANAKAWA + HANA_X * 44.0 + HANA_DIR * 110.0], 8.0))
	return lines


## Kwaeso, the palm-forest village (scripts/kwaeso.gd): a track from its ring path out to
## the ring road. A trail only (no pass: it must not reshape the hills or the old wall).
func _kwaeso_track() -> Array:
	return [_polyline([KWAESO * (1.0 + 27.0 / KWAESO.length()), KWAESO * (1.0 + 80.0 / KWAESO.length())], 8.0)]


const KWAESO := Vector2(470.23, 470.23)


## Roads to the Blender-built sites (BlenderSite). Trails only, like Kwaeso's: no pass is cut.
## Kesargarh, the red fort: its main gate down to the east pass, its rear gate out to the ring road.
## Whitecrest Castle: a road winding down its hill from the gate to the ring road.
func _site_roads() -> Array:
	return [_polyline([Vector2(665.0, 114.0), Vector2(676.0, 70.0), Vector2(690.0, 30.0), Vector2(700.0, 2.0)], 8.0),
		_polyline([Vector2(605.0, 299.0), Vector2(640.0, 322.0), Vector2(690.0, 340.0)], 8.0),
		_polyline([Vector2(-430.0, -592.0), Vector2(-448.0, -598.0), Vector2(-436.0, -612.0), Vector2(-455.0, -622.0), Vector2(-462.0, -636.0)], 4.0)]


## Hanakawa, the Edo-style town on the south-west pass (Hanakawa, scripts/hanakawa.gd).
const HANAKAWA := Vector2(-452.55, 452.55)
const HANA_DIR := Vector2(-0.70710678, 0.70710678)   ## up its main street (out, south-west)
const HANA_X := Vector2(0.70710678, 0.70710678)      ## across it


## Points every `step` metres along a path through the corners.
func _polyline(corners: Array, step: float) -> Array:
	var pts := []
	for k in corners.size() - 1:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[k + 1]
		var n := maxi(int(ceil(a.distance_to(b) / step)), 1)
		for s in n:
			pts.append(a.lerp(b, float(s) / n))
	pts.append(corners[-1])
	return pts


# ---------- Trails and roads ----------

func _trails() -> Array:
	var ends := [Vector2(0, -360), Vector2(360, 0), Vector2(0, 360), Vector2(-330, 0)]
	var lines := []
	for e in ends:
		var pts := []
		var steps := 60
		var side := Vector2(-e.y, e.x).normalized()
		for s in steps + 1:
			var t := float(s) / steps
			var p: Vector2 = e * t + side * (sin(t * 7.0 + e.x * 0.01) * 18.0 * sin(t * PI))
			pts.append(p)
		lines.append(pts)
	# Side trails up to the places worth visiting in the peaks and the wastes.
	for path in SIDE_TRAILS:
		var pts := []
		for k in path.size() - 1:
			var a := Vector2(path[k][0], path[k][1])
			var b := Vector2(path[k + 1][0], path[k + 1][1])
			var n := int(ceil(a.distance_to(b) / 6.0))
			for s in n:
				pts.append(a.lerp(b, float(s) / n))
		pts.append(Vector2(path[-1][0], path[-1][1]))
		lines.append(pts)
	# A loop around the hub meadow.
	var loop := []
	for s in 49:
		var a := TAU * s / 48.0
		loop.append(Vector2(cos(a), sin(a)) * (95.0 + sin(a * 3.0) * 12.0))
	lines.append(loop)
	return lines


const SIDE_TRAILS := [
	[[0, -250], [-60, -262], [-120, -280], [-170, -305], [-205, -330]],
	[[0, -232], [50, -236], [95, -242]],
	[[2, -285], [45, -300], [82, -330]],
	[[-8, -345], [-40, -368], [-62, -385]],
	[[240, -2], [290, -18], [320, -26]],
	[[205, -40], [235, -105], [262, -150]],
	[[320, -26], [345, -68], [368, -105]],
	[[355, 2], [366, 30], [369, 57]],
	[[-392, 6], [-396, 35], [-395, 56]],
]


func _village_layout() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var houses := []
	var center := WorldData.VILLAGE_CENTER
	# Two curving rows of houses facing a main street running east-west.
	for row in [-1, 1]:
		for n in 7:
			var x: float = center.x - 66.0 + n * 22.0 + rng.randf_range(-3, 3)
			var street_z: float = center.y + sin(x * 0.03) * 6.0
			var z: float = street_z + row * rng.randf_range(13.0, 16.0)
			houses.append({
				"x": x, "z": z,
				"rot": (0.0 if row < 0 else PI) + rng.randf_range(-0.12, 0.12),
				"w": rng.randf_range(7.0, 10.0), "d": rng.randf_range(6.5, 8.5),
				"floors": rng.randi_range(1, 2), "style": rng.randi_range(0, 3),
			})
	# Town expansion: market square, two residential streets and the craft quarter.
	# Each new building lists the street point its path joins ("spur").
	for h in NEW_BUILDINGS:
		var b: Dictionary = h.duplicate()
		b["rot"] = deg_to_rad(float(h.rot))
		houses.append(b)
	return houses


## Market square (centre x, z and half extents).
const PLAZA := {"x": -311.0, "z": -50.0, "hx": 18.0, "hz": 13.0}
const NORTH_ST := -100.0
const SOUTH_ST := 50.0
## rot in degrees: 0 = door faces south (+z), 180 = north, 90 = east, -90 = west.
const NEW_BUILDINGS := [
	{"x": -343.0, "z": -50.0, "rot": 90, "w": 12.0, "d": 10.0, "floors": 2, "style": 1, "kind": "inn", "name": "The Brickton Arms", "spur": [-329.0, -50.0]},
	{"x": -279.0, "z": -50.0, "rot": -90, "w": 10.0, "d": 8.5, "floors": 1, "style": 0, "kind": "shop", "name": "Tilly's Goods", "spur": [-293.0, -50.0]},
	{"x": -311.0, "z": -75.0, "rot": 0, "w": 12.0, "d": 9.0, "floors": 2, "style": 3, "kind": "hall", "name": "Town Hall", "spur": [-311.0, -63.0]},
	{"x": -360.0, "z": -114.0, "rot": 0, "w": 9.0, "d": 7.5, "floors": 2, "style": 2, "spur": [-360.0, -100.0]},
	{"x": -338.0, "z": -114.0, "rot": 0, "w": 8.0, "d": 7.0, "floors": 1, "style": 0, "spur": [-338.0, -100.0]},
	{"x": -316.0, "z": -115.0, "rot": 0, "w": 9.5, "d": 8.0, "floors": 2, "style": 3, "spur": [-316.0, -100.0]},
	{"x": -294.0, "z": -114.0, "rot": 0, "w": 8.5, "d": 7.0, "floors": 1, "style": 1, "spur": [-294.0, -100.0]},
	{"x": -272.0, "z": -115.0, "rot": 0, "w": 9.0, "d": 8.0, "floors": 2, "style": 2, "spur": [-272.0, -100.0]},
	{"x": -251.0, "z": -114.0, "rot": 0, "w": 8.0, "d": 7.0, "floors": 1, "style": 0, "spur": [-251.0, -100.0]},
	{"x": -361.0, "z": -87.0, "rot": 180, "w": 8.5, "d": 7.0, "floors": 1, "style": 3, "spur": [-361.0, -100.0]},
	{"x": -345.0, "z": -86.0, "rot": 180, "w": 7.5, "d": 6.5, "floors": 1, "style": 1, "spur": [-345.0, -100.0]},
	{"x": -275.0, "z": -86.0, "rot": 180, "w": 8.0, "d": 7.0, "floors": 2, "style": 0, "spur": [-275.0, -100.0]},
	{"x": -257.0, "z": -87.0, "rot": 180, "w": 8.0, "d": 6.5, "floors": 1, "style": 2, "spur": [-257.0, -100.0]},
	{"x": -365.0, "z": 37.0, "rot": 0, "w": 8.5, "d": 7.0, "floors": 1, "style": 2, "spur": [-365.0, 50.0]},
	{"x": -345.0, "z": 37.0, "rot": 0, "w": 8.0, "d": 7.0, "floors": 2, "style": 0, "spur": [-345.0, 50.0]},
	{"x": -325.0, "z": 37.0, "rot": 0, "w": 8.5, "d": 7.0, "floors": 1, "style": 3, "spur": [-325.0, 50.0]},
	{"x": -306.0, "z": 37.0, "rot": 0, "w": 8.0, "d": 6.5, "floors": 1, "style": 1, "spur": [-306.0, 50.0]},
	{"x": -272.0, "z": 37.0, "rot": 0, "w": 9.0, "d": 7.0, "floors": 2, "style": 2, "spur": [-272.0, 50.0]},
	{"x": -252.0, "z": 37.0, "rot": 0, "w": 8.0, "d": 7.0, "floors": 1, "style": 0, "spur": [-252.0, 50.0]},
	{"x": -364.0, "z": 64.0, "rot": 180, "w": 9.0, "d": 7.5, "floors": 2, "style": 1, "spur": [-364.0, 50.0]},
	{"x": -342.0, "z": 64.0, "rot": 180, "w": 8.0, "d": 7.0, "floors": 1, "style": 3, "spur": [-342.0, 50.0]},
	{"x": -320.0, "z": 65.0, "rot": 180, "w": 9.0, "d": 8.0, "floors": 1, "style": 2, "spur": [-320.0, 50.0]},
	{"x": -298.0, "z": 64.0, "rot": 180, "w": 8.0, "d": 7.0, "floors": 2, "style": 0, "spur": [-298.0, 50.0]},
	{"x": -276.0, "z": 64.0, "rot": 180, "w": 8.5, "d": 7.0, "floors": 1, "style": 1, "spur": [-276.0, 50.0]},
	{"x": -254.0, "z": 64.0, "rot": 180, "w": 8.0, "d": 7.0, "floors": 1, "style": 3, "spur": [-254.0, 50.0]},
	{"x": -214.0, "z": -17.0, "rot": 0, "w": 9.0, "d": 7.0, "floors": 1, "style": 0, "kind": "workshop", "name": "Carpenter", "spur": [-214.0, -2.0]},
	{"x": -213.0, "z": 20.0, "rot": 180, "w": 8.5, "d": 7.0, "floors": 1, "style": 2, "kind": "workshop", "name": "Tannery", "spur": [-213.0, 5.0]},
]


## Extra streets of the expanded town (not counting the spurs to front doors).
func _town_streets() -> Array:
	var lines := []
	var pz: float = PLAZA.z
	# Lane from the main street up to the square, and the square itself (filled with paving).
	lines.append([Vector2(-311, -1), Vector2(-311, pz + PLAZA.hz)])
	for k in range(0, int(PLAZA.hz * 2.0) + 1, 3):
		lines.append([Vector2(PLAZA.x - PLAZA.hx, pz - PLAZA.hz + k), Vector2(PLAZA.x + PLAZA.hx, pz - PLAZA.hz + k)])
	# Lanes from the square's corners to the north street, and the north street.
	lines.append([Vector2(-328, pz - PLAZA.hz), Vector2(-328, NORTH_ST)])
	lines.append([Vector2(-293, pz - PLAZA.hz), Vector2(-293, NORTH_ST)])
	lines.append([Vector2(-376, NORTH_ST), Vector2(-244, NORTH_ST)])
	# South lane and south street.
	lines.append([Vector2(-289.5, -4), Vector2(-289.5, SOUTH_ST)])
	lines.append([Vector2(-376, SOUTH_ST), Vector2(-244, SOUTH_ST)])
	# East end: the road on through the gate towards the meadow.
	lines.append([Vector2(-210, 1.5), Vector2(-182, 2.5)])
	return lines


## Walking routes for villagers: the main street, the new streets and lanes,
## and the path to every front door.
func _walk_lines(houses: Array) -> Array:
	var center := WorldData.VILLAGE_CENTER
	var out := []
	var street := []
	for s in 47:
		var x: float = center.x - 90.0 + s * 4.5
		street.append([x, center.y + sin(x * 0.03) * 6.0])
	out.append(street)
	for l in _town_streets():
		if (l[0] as Vector2).y == (l[1] as Vector2).y and absf((l[0] as Vector2).y - PLAZA.z) < PLAZA.hz + 0.1:
			continue   # paving fill lines inside the square
		out.append([[l[0].x, l[0].y], [l[1].x, l[1].y]])
	# A loop around the inside of the square.
	var px: float = PLAZA.x
	var pz: float = PLAZA.z
	out.append([[px - 14, pz - 10], [px + 14, pz - 10], [px + 14, pz + 10], [px - 14, pz + 10], [px - 14, pz - 10]])
	for h in houses:
		var door: Vector2 = Vector2(h.x, h.z) + Vector2(sin(h.rot), cos(h.rot)) * (h.d * 0.5 + 1.2)
		if h.has("spur"):
			out.append([[door.x, door.y], [h.spur[0], h.spur[1]]])
		else:
			out.append([[door.x, door.y], [h.x, center.y + sin(h.x * 0.03) * 6.0]])
	return out


## Levels the market square and the gate so they are walkable and flat.
func _flatten_pads(heights: PackedFloat32Array) -> void:
	_flatten_rect(heights, Vector2(PLAZA.x, PLAZA.z), Vector2(PLAZA.hx + 2.0, PLAZA.hz + 2.0), 6.0)
	_flatten_rect(heights, Vector2(-196, 2), Vector2(8, 10), 6.0)
	var feats := FileAccess.get_file_as_string("res://data/world_features.json")
	if feats != "":
		var d: Dictionary = JSON.parse_string(feats)
		for p in d.get("pads", []):
			var half := Vector2(float(p.get("rx", p.get("r", 0.0))), float(p.get("rz", p.get("r", 0.0))))
			_flatten_rect(heights, Vector2(p.x, p.z), half, float(p.get("blend", 8.0)), p.get("y", null), float(p.get("dig", 0.0)), float(p.get("rot", 0.0)))


## Sets a rectangle to the height at its centre (or y), blending out over `blend` metres.
## dig lowers the inside further (a pit), still blended at the edges. rot turns the
## rectangle like a node's rotation.y (half.x along its local x, half.y along its local z).
func _flatten_rect(heights: PackedFloat32Array, c: Vector2, half: Vector2, blend: float, y = null, dig := 0.0, rot := 0.0) -> void:
	var ci := int((c.x + SIZE * 0.5) / STEP)
	var cj := int((c.y + SIZE * 0.5) / STEP)
	var base: float = heights[cj * RES + ci] if y == null else float(y)
	base -= dig
	var reach := half if rot == 0.0 else Vector2.ONE * half.length()
	var rx := int(ceil((reach.x + blend) / STEP)) + 1
	var rz := int(ceil((reach.y + blend) / STEP)) + 1
	var cr := cos(rot)
	var sr := sin(rot)
	for j in range(cj - rz, cj + rz + 1):
		for i in range(ci - rx, ci + rx + 1):
			if i < 0 or j < 0 or i >= RES or j >= RES:
				continue
			var wx := (i - ci) * STEP
			var wz := (j - cj) * STEP
			var dx := maxf(absf(wx * cr - wz * sr) - half.x, 0.0)
			var dz := maxf(absf(wx * sr + wz * cr) - half.y, 0.0)
			var t := 1.0 - smoothstep(0.0, blend, Vector2(dx, dz).length())
			var k := j * RES + i
			heights[k] = lerpf(heights[k], base, t)


## Tsukimi (data/tsukimi.json): a valley carved into the south-west mountains, with its lake, and the
## pass that climbs to it from the ring road.
func _tsukimi(heights: PackedFloat32Array, biome: PackedByteArray, mask: PackedByteArray) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tsukimi.json"))
	var before := PackedInt32Array()
	var outcrop := FastNoiseLite.new()
	outcrop.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	outcrop.seed = 21; outcrop.frequency = 0.0085; outcrop.fractal_octaves = 2
	var c := Vector2(d.center[0], d.center[1])
	var ax := Vector2(cos(d.yaw), -sin(d.yaw))      # its own x and z, in the world
	var az := Vector2(sin(d.yaw), cos(d.yaw))
	var road := []                                  # [a, b, height at a, height at b], the part that shapes the land
	var all := []
	var up_road := _graded(_rounded(d.pass))
	for k in up_road.size() - 1:
		var a: Array = up_road[k]
		var b: Array = up_road[k + 1]
		all.append([Vector2(a[0], a[1]), Vector2(b[0], b[1])])
		if a[2] != null and b[2] != null:
			road.append([Vector2(a[0], a[1]), Vector2(b[0], b[1]), float(a[2]), float(b[2])])
	for line: Array in d.paths:
		var soft := _rounded(line)
		for k in soft.size() - 1:
			all.append([Vector2(soft[k][0], soft[k][1]), Vector2(soft[k + 1][0], soft[k + 1][1])])
	var fc := Vector2(d.floor.c[0], d.floor.c[1])
	var fh := Vector2(d.floor.half[0], d.floor.half[1])
	var ga := Vector2(d.gap.a[0], d.gap.a[1])
	var gb := Vector2(d.gap.b[0], d.gap.b[1])
	var water: float = d.level
	var stair_a := Vector2(d.stair.foot[0], d.stair.foot[1])
	var stair_b := Vector2(d.stair.top[0], d.stair.top[1])
	for j in range(int((560.0 + SIZE * 0.5) / STEP), RES):
		for i in range(0, int((-430.0 + SIZE * 0.5) / STEP)):
			var w := Vector2(-SIZE * 0.5 + i * STEP, -SIZE * 0.5 + j * STEP)
			var p := Vector2((w - c).dot(ax), (w - c).dot(az))
			if p.y > 440.0 or absf(p.x) > 290.0:
				continue
			var k := j * RES + i
			var rough := detail.get_noise_2d(w.x, w.y)
			var broad := hills.get_noise_2d(w.x * 3.0, w.y * 3.0)
			# Outcrops: here and there the slope breaks off in a step of bare rock.
			var step := smoothstep(0.16, 0.25, outcrop.get_noise_2d(w.x, w.y) + rough * 0.06)
			var step2 := smoothstep(0.30, 0.38, outcrop.get_noise_2d(w.x * 2.2 + 500.0, w.y * 2.2) + rough * 0.05)
			# The valley: a level floor, wooded slopes, crags over them. The right-hand side is the steeper.
			var e := (p - fc) / fh
			var out := maxf(e.length() - 1.0, 0.0) * minf(fh.x, fh.y)
			var right := smoothstep(-0.35, 0.75, e.normalized().x)
			var bowl: float = float(d.floor.y) + _roll(w) + out * lerpf(0.40, 0.56, right) * (1.0 + broad * 0.7) + out * out * lerpf(0.0016, 0.0048, right)
			# (Towards the saddle it climbs gently and has no crags: nothing stands in the first view.)
			var view := smoothstep(88.0, 40.0, absf(p.x - 6.0)) * smoothstep(30.0, 60.0, p.y)
			bowl = lerpf(bowl, float(d.floor.y) + _roll(w) + out * 0.33, view)
			bowl += (step * 15.0 + step2 * 8.0) * smoothstep(14.0, 40.0, out) * (1.0 - view) + rough * smoothstep(4.0, 30.0, out) * 2.0
			# Its far end stays open: a high side valley, up and away to the left.
			var g := Geometry2D.get_closest_point_to_segment(p, ga, gb + (gb - ga))
			var along := (g - ga).length() / ga.distance_to(gb)
			var wide := maxf(p.distance_to(g) - float(d.gap.half) - along * 9.0, 0.0)
			var far_end: float = lerpf(d.gap.a[2], d.gap.b[2], along) + _roll(w) * 2.0 + rough * 1.6 + wide * 0.46 * (1.0 + broad * 0.6) + wide * wide * 0.004 + step * smoothstep(8.0, 22.0, wide) * 9.0
			var h := _soft_min(heights[k], _soft_min(bowl, far_end, 7.0), 9.0)
			# The road lies on its own slope from the plain to the saddle and down to the floor: cut in where
			# the mountain stands higher, on a fan of scree where it is lower.
			var near := INF
			var sum := 0.0
			var weights := 0.0
			for r: Array in road:
				var q := Geometry2D.get_closest_point_to_segment(p, r[0], r[1])
				var t := q.distance_to(r[0]) / (r[1] as Vector2).distance_to(r[0])
				var off := p.distance_to(q)
				near = minf(near, off)
				var m := 1.0 / pow(maxf(off, 0.6), 3.0)
				sum += lerpf(r[2], r[3], t) * m
				weights += m
			var lies := sum / weights
			var side := maxf(near - 3.4, 0.0)
			var over := lies + side * 0.42 * (1.0 + broad * 0.5) + side * side * 0.028 + (step * 7.0 + step2 * 6.0) * smoothstep(7.0, 18.0, side) + rough * smoothstep(1.0, 8.0, side) * 1.5
			var under := lies - side * 0.50 - side * side * 0.005 + rough * smoothstep(1.0, 8.0, side) * 1.2
			h = maxf(_soft_min(h, over, 5.0), under)
			# The lake and its islands.
			var bed := INF
			for l: Array in d.lake:
				var far := p.distance_to(Vector2(l[0], l[1])) / float(l[2])
				var ashore := (far - 1.0) * float(l[2])
				bed = minf(bed, water + 0.9 - (float(l[3]) + 0.9) * (1.0 - far * far) if far < 1.0 else water + 0.9 + ashore * 0.12 + ashore * ashore * 0.02)
			h = _soft_min(h, bed, 0.5)
			for l: Array in d.isles:
				var far := p.distance_to(Vector2(l[0], l[1])) / float(l[2])
				if far < 1.6:
					h = maxf(h, water + float(l[3]) - (float(l[3]) + 2.2) * pow(maxf(far - 0.25, 0.0) / 1.1, 2.0) + rough * 0.2)
			# The temple's hill, and its stair.
			var on := Geometry2D.get_closest_point_to_segment(p, stair_a, stair_b)
			var up := on.distance_to(stair_a) / stair_b.distance_to(stair_a)
			h = lerpf(h, lerpf(d.stair.foot[2], d.stair.top[2], up) - 0.35, 1.0 - smoothstep(float(d.stair.half) + 1.0, float(d.stair.half) + 13.0, p.distance_to(on)))
			for f: Array in d.pads:
				var q := (p - Vector2(f[0], f[1])).rotated(float(f[6]))
				var past := Vector2(maxf(absf(q.x) - float(f[2]) - 1.5, 0.0), maxf(absf(q.y) - float(f[3]) - 1.5, 0.0)).length()
				h = lerpf(h, float(f[4]), 1.0 - smoothstep(0.0, float(f[5]), past))
			h = lerpf(h, heights[k], smoothstep(240.0, 288.0, absf(p.x)))
			# Snow from the foot of the pass up, and all round the valley.
			var white := smoothstep(908.0, 948.0, w.length() + rough * 14.0) * (1.0 - smoothstep(210.0, 280.0, absf(p.x) + rough * 20.0))
			var path := INF
			for l: Array in all:
				path = minf(path, p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])))
			var snow := maxi(biome[k * 4], int(white * 255.0))
			var trodden := maxi(mask[k * 2], int((1.0 - smoothstep(1.3, 2.6, path)) * 255.0))
			if w.length() < BEFORE_OUT and (absf(h - heights[k]) > 0.001 or snow != biome[k * 4] or trodden != mask[k * 2]):
				before.append_array([k, int(heights[k] * 1000.0), biome[k * 4], mask[k * 2]])
			heights[k] = h
			biome[k * 4] = snow
			mask[k * 2] = trodden
	_write("res://data/before_tsukimi.bin", before.to_byte_array())


## A little unevenness for the valley floor.
func _roll(w: Vector2) -> float:
	return hills.get_noise_2d(w.x * 2.0, w.y * 2.0) * 1.6 + detail.get_noise_2d(w.x, w.y) * 0.25


## The same road, climbing evenly along its length from its foot to its highest point, and down again.
static func _graded(line: Array) -> Array:
	var first := 0
	while line[first][2] == null:
		first += 1
	var top := first
	for k in range(first, line.size()):
		if line[k][2] > line[top][2]:
			top = k
	for part: Array in [[first, top], [top, line.size() - 1]]:
		var walked := [0.0]
		for k in range(part[0], part[1]):
			walked.append(walked[-1] + Vector2(line[k][0], line[k][1]).distance_to(Vector2(line[k + 1][0], line[k + 1][1])))
		var from: float = line[part[0]][2]
		var to: float = line[part[1]][2]
		for k in range(part[0], part[1] + 1):
			line[k][2] = lerpf(from, to, walked[k - part[0]] / walked[-1])
	return line


## The lower of two heights, with the crease between them rounded off over k metres.
static func _soft_min(a: float, b: float, k: float) -> float:
	var t := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, t) - k * t * (1.0 - t)


## The outer lands' trees are thrown by one long run of dice that asks the land about every one of
## them. So that no tree anywhere else moves, what the land was before the pass came is kept (cell,
## height in mm, snow, trail: four whole numbers each) as far out as they are thrown.
const BEFORE_OUT := WorldData.RING_OUTER + 6.0


## A road's corners, walked round instead of turned on the spot: each is cut off three times over.
## Points are [x, z] or [x, z, height]; where one has no height, what is made of it has none.
static func _rounded(line: Array) -> Array:
	for pass_ in 3:
		var out := [line[0]]
		for k in line.size() - 1:
			for t: float in [0.25, 0.75]:
				if (k == 0 and t < 0.5) or (k == line.size() - 2 and t > 0.5):
					continue
				var q := [lerpf(line[k][0], line[k + 1][0], t), lerpf(line[k][1], line[k + 1][1], t)]
				if line[k].size() > 2:
					q.append(null if line[k][2] == null or line[k + 1][2] == null else lerpf(line[k][2], line[k + 1][2], t))
				out.append(q)
		out.append(line[-1])
		line = out
	return line


func _village_roads(houses: Array) -> Array:
	var center := WorldData.VILLAGE_CENTER
	var street := []
	for s in 41:
		var x: float = center.x - 90.0 + s * 4.5
		street.append(Vector2(x, center.y + sin(x * 0.03) * 6.0))
	var lines := [street]
	for h in houses:
		if h.has("spur"):
			lines.append([Vector2(h.x, h.z), Vector2(h.spur[0], h.spur[1])])
			continue
		var street_z: float = center.y + sin(h.x * 0.03) * 6.0
		lines.append([Vector2(h.x, h.z), Vector2(h.x, street_z)])
	return lines


## Distance (m) from every grid point to the nearest polyline, capped at max_d.
func _distance_field(lines: Array, max_d: float) -> PackedFloat32Array:
	var d := PackedFloat32Array(); d.resize(RES * RES); d.fill(max_d)
	var reach := int(ceil(max_d / STEP))
	for pts in lines:
		for s in pts.size() - 1:
			var a: Vector2 = pts[s]
			var b: Vector2 = pts[s + 1]
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y))
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
			var i0: int = clampi(int((lo.x + SIZE * 0.5) / STEP) - reach, 0, RES - 1)
			var i1: int = clampi(int((hi.x + SIZE * 0.5) / STEP) + reach, 0, RES - 1)
			var j0: int = clampi(int((lo.y + SIZE * 0.5) / STEP) - reach, 0, RES - 1)
			var j1: int = clampi(int((hi.y + SIZE * 0.5) / STEP) + reach, 0, RES - 1)
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var p := Vector2(-SIZE * 0.5 + i * STEP, -SIZE * 0.5 + j * STEP)
					var q := Geometry2D.get_closest_point_to_segment(p, a, b)
					var dd := p.distance_to(q)
					var k := j * RES + i
					if dd < d[k]:
						d[k] = dd
	return d


func _flatten_houses(heights: PackedFloat32Array, houses: Array) -> void:
	for h in houses:
		var ci := int((h.x + SIZE * 0.5) / STEP)
		var cj := int((h.z + SIZE * 0.5) / STEP)
		var base: float = heights[cj * RES + ci]
		h["y"] = base
		var rad := int(ceil(maxf(h.w, h.d) * 0.8 / STEP)) + 3
		for j in range(cj - rad, cj + rad + 1):
			for i in range(ci - rad, ci + rad + 1):
				if i < 0 or j < 0 or i >= RES or j >= RES:
					continue
				var dist := Vector2(i - ci, j - cj).length() * STEP
				var t := 1.0 - smoothstep(maxf(h.w, h.d) * 0.6, maxf(h.w, h.d) * 0.6 + 6.0, dist)
				var k := j * RES + i
				heights[k] = lerpf(heights[k], base, t)


func _write(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
