class_name Desert
extends RefCounted
## The desert of Kesargarh, laid over the baked world when it is loaded: its heights and ways
## (data/desert_land.bin) and what its ground is made of (data/desert_ground.png), both made by
## tools/world_generation/desert.py from data/desert.json.

const LAND := "res://data/desert_land.bin"
const GROUND := "res://data/desert_ground.png"

static var _cfg := {}
static var _look: Image          ## red: sand, green: red rock, blue: dune (4 m to a pixel)


static func config() -> Dictionary:
	if _cfg.is_empty() and FileAccess.file_exists("res://data/desert.json"):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/desert.json"))
	return _cfg


## Lays the desert's cells into the land. What was there before goes to `land.under_sand`.
static func lay(land: WorldData) -> void:
	if config().is_empty() or not FileAccess.file_exists(LAND):
		return
	var box := _cells()
	var bytes := FileAccess.get_file_as_bytes(LAND)
	var many := box.size.x * box.size.y
	land.under_sand = [_cut(land.heights, box, 1), _cut(land.mask, box, 2)]
	land.heights = _paste(land.heights, bytes.slice(0, many * 4).to_float32_array(), box, 1)
	land.mask = _paste(land.mask, bytes.slice(many * 4), box, 2)


## Puts back what `lay` covered, in a copy of the land (WorldData.as_before).
static func lift(land: WorldData, was: Array) -> void:
	if was.is_empty():
		return
	land.heights = _paste(land.heights, was[0], _cells(), 1)
	land.mask = _paste(land.mask, was[1], _cells(), 2)


static func _cells() -> Rect2i:
	var p: Array = config().patch
	var a := Vector2i(int((float(p[0]) + WorldData.SIZE * 0.5) / WorldData.STEP), int((float(p[1]) + WorldData.SIZE * 0.5) / WorldData.STEP))
	var b := Vector2i(int((float(p[2]) + WorldData.SIZE * 0.5) / WorldData.STEP), int((float(p[3]) + WorldData.SIZE * 0.5) / WorldData.STEP))
	return Rect2i(a, b - a + Vector2i.ONE)


## (Whole rows at a time: cell by cell this would take a phone a second.)
static func _cut(all: Variant, box: Rect2i, wide: int) -> Variant:
	var out: Variant = all.slice(0, 0)
	for j in range(box.position.y, box.end.y):
		var k := (j * WorldData.RES + box.position.x) * wide
		out.append_array(all.slice(k, k + box.size.x * wide))
	return out


static func _paste(all: Variant, part: Variant, box: Rect2i, wide: int) -> Variant:
	var from := 0
	var out: Variant = all.slice(0, 0)
	for j in box.size.y:
		var k := ((box.position.y + j) * WorldData.RES + box.position.x) * wide
		out.append_array(all.slice(from, k))
		out.append_array(part.slice(j * box.size.x * wide, (j + 1) * box.size.x * wide))
		from = k + box.size.x * wide
	out.append_array(all.slice(from))
	return out


static func look() -> Image:
	if _look == null and ResourceLoader.exists(GROUND):
		_look = (load(GROUND) as Texture2D).get_image()
		if _look.is_compressed():
			_look.decompress()
	return _look


## 0..1: how much of the ground here is the desert's.
static func sand(x: float, z: float) -> float:
	return _read(x, z).r


## True among the houses of Jharna, round its dry well.
static func in_town(x: float, z: float) -> bool:
	var c := config()
	return not c.is_empty() and c.has("well") and Vector2(x - float(c.well.at[0]), z - float(c.well.at[1])).length() < 58.0


## 0..1: how much of it is loose, in dunes and in the dry river.
static func loose(x: float, z: float) -> float:
	return _read(x, z).b


static func _read(x: float, z: float) -> Color:
	var c := config()
	if c.is_empty():
		return Color(0, 0, 0)
	var g: Array = c.ground
	if x < g[0] + 2.0 or z < g[1] + 2.0 or x > g[2] - 2.0 or z > g[3] - 2.0 or look() == null:
		return Color(0, 0, 0)
	return _look.get_pixel(int((x - g[0]) / 4.0), int((z - g[1]) / 4.0))


## Gives a shader of the ground or of the grass what it needs to know (desert_map, desert_box).
static func tell(m: ShaderMaterial) -> void:
	if config().is_empty() or not ResourceLoader.exists(GROUND):
		return
	var g: Array = config().ground
	m.set_shader_parameter("desert_map", load(GROUND))
	m.set_shader_parameter("desert_box", Vector4(g[0], g[1], g[2] - g[0], g[3] - g[1]))
