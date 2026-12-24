class_name Tsukimi
extends Node3D
## Tsukimi, the village that isn't on the map (act 2): a high valley in the mountains
## south-west of Hanakawa, with a lake, and the snow pass up to it.
##
## data/tsukimi.json describes it, in the valley's own frame (x to the right, z back towards the
## pass, as you look over the lake at the temple); tools/bake_world.gd carves the land from it and
## tools/world_generation/plant_tsukimi.py sets its trees. This node stands at the middle of the
## lake, at the height of the sea, turned like that frame, so its places are the file's own.

const FILE := "res://data/tsukimi.json"

static var _cfg: Dictionary = {}

var data: WorldData
var lite := false
## How many of the lights in the willows burn (0 to 1): one for everyone who had a name here.
var remembered := 0.0:
	set(v):
		remembered = v
		Trees.willow_lights().set_shader_parameter("lit", v)


func setup(world_data: WorldData, small: bool) -> void:
	data = world_data
	lite = small
	var c := config()
	name = "Tsukimi"
	position = Vector3(c.center[0], 0.0, c.center[1])
	rotation.y = float(c.yaw)
	for w: Array in c.willows:
		Trees.willow(self, w[0], Vector3(w[1], ground(w[1], w[2]) - 0.1, w[2]), w[4], w[3], lite)
	remembered = 0.62


## The height of the ground at a place in the valley's own frame.
func ground(x: float, z: float) -> float:
	var at := out_there(x, z)
	return data.height(at.x, at.y)


func set_night(amount: float) -> void:
	Trees.willow_lights().set_shader_parameter("night", amount)


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _cfg


## A place in the valley's own frame (x, z), in the world.
static func out_there(x: float, z: float) -> Vector2:
	var c := config()
	var yaw := float(c.yaw)
	return Vector2(float(c.center[0]) + x * cos(yaw) + z * sin(yaw), float(c.center[1]) - x * sin(yaw) + z * cos(yaw))


## A place in the world, in the valley's own frame.
static func in_here(x: float, z: float) -> Vector2:
	var c := config()
	var yaw := float(c.yaw)
	var d := Vector2(x - float(c.center[0]), z - float(c.center[1]))
	return Vector2(d.x * cos(yaw) - d.y * sin(yaw), d.x * sin(yaw) + d.y * cos(yaw))


## The lake, as Water and WorldData know lakes. Its bed is in the baked land already.
static func lake() -> Dictionary:
	var c := config()
	var basins := []
	for l: Array in c.lake:
		var at := out_there(l[0], l[1])
		basins.append({"center": [at.x, at.y], "radius": float(l[2])})
	return {"name": "Tsukimi Lake", "center": basins[0].center, "radius": basins[0].radius, "level": float(c.level),
		"lobes": basins.slice(1), "glow": 0.0, "clarity": 2.6, "calm": 0.72,
		"shallow_color": Color(0.24, 0.33, 0.32), "deep_color": Color(0.045, 0.085, 0.105)}


## On the road up from the ring road, or in the bamboo it goes through: the outer lands' own trees
## make room there.
static func on_its_road(x: float, z: float) -> bool:
	var p := in_here(x, z)
	return absf(p.x - 3.0) < (46.0 if p.y < 300.0 else 27.0) and p.y > 100.0 and p.y < 434.0


# ---------- The village that isn't on the map ----------

## True once the road is back on the maps (the choice at the end of act 2).
static var on_the_map := false
## True once somebody has told you what the place is called.
static var named := false

static var _hills: FastNoiseLite
static var _ridge: FastNoiseLite


## Inside what the maps leave out: the valley, the pass, and the road from the ring road to it.
static func covers(x: float, z: float) -> bool:
	if x > -470.0 or z < 470.0:
		return false
	var p := in_here(x, z)
	return p.y < 408.0 and absf(p.x) < (292.0 if p.y < 300.0 else 30.0)


## How high the land is there according to the maps: unbroken mountains, as they stood before
## tools/bake_world.gd cut the valley into them (its own sums, _height).
static func on_paper(x: float, z: float) -> float:
	if _hills == null:
		_hills = FastNoiseLite.new()
		_hills.seed = 11
		_hills.frequency = 0.004
		_hills.fractal_octaves = 4
		_ridge = FastNoiseLite.new()
		_ridge.seed = 13
		_ridge.frequency = 0.0055
		_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		_ridge.fractal_octaves = 5
	var wall := smoothstep(WorldData.RING_OUTER, WorldData.RING_OUTER + 140.0, Vector2(x, z).length())
	return _hills.get_noise_2d(x, z) * 8.0 + 6.0 + _hills.get_noise_2d(x * 0.45, z * 0.45) * 22.0 + wall * wall * (110.0 + (_ridge.get_noise_2d(x, z) * 0.5 + 0.5) * 180.0)


## What people call the country here ("" if it is not Tsukimi's).
static func called(x: float, z: float) -> String:
	if x > -540.0 or z < 540.0 or Vector2(x, z).length() < 905.0:
		return ""
	var p := in_here(x, z)
	if absf(p.x) > 292.0:
		return ""
	if p.y > 128.0:
		return "The Old Pass"
	return "Tsukimi" if named else "A Valley on No Map"
