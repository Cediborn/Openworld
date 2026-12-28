class_name Savanna
extends RefCounted
## The country round Kwaeso (act 4), laid over the baked world when it is loaded, on top of the
## desert: dry golden grass, a slow brown river, the dark forest and the level ground of the old town
## (data/savanna_land.bin). Made by tools/world_generation/savanna.py from data/savanna.json. What its
## ground is made of is in the picture it shares with the desert (Desert.look): alpha says how much of
## a place is savanna, blue how much of that is forest floor.

const SILT := "5f3d22"       ## the river carries the red earth with it
const LAND := "res://data/savanna_land.bin"

static var _cfg := {}
static var _river := []


static func config() -> Dictionary:
	if _cfg.is_empty() and FileAccess.file_exists("res://data/savanna.json"):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/savanna.json"))
	return _cfg


## Lays its cells into the land, water too. What was there before goes to `land.under_savanna`.
static func lay(land: WorldData) -> void:
	if config().is_empty() or not FileAccess.file_exists(LAND):
		return
	var box := Desert.cells(config().patch)
	var bytes := FileAccess.get_file_as_bytes(LAND)
	var many := box.size.x * box.size.y
	land.under_savanna = [Desert.cut(land.heights, box, 1), Desert.cut(land.mask, box, 2)]
	land.heights = Desert.paste(land.heights, bytes.slice(0, many * 4).to_float32_array(), box, 1)
	land.mask = Desert.paste(land.mask, bytes.slice(many * 4, many * 6), box, 2)
	if not land.wet.is_empty():
		land.wet = Desert.paste(land.wet, bytes.slice(many * 6), box, 1)


## Puts back what `lay` covered, in a copy of the land (WorldData.as_before).
static func lift(land: WorldData, was: Array) -> void:
	if was.is_empty():
		return
	var box := Desert.cells(config().patch)
	land.heights = Desert.paste(land.heights, was[0], box, 1)
	land.mask = Desert.paste(land.mask, was[1], box, 2)


## 0..1: how much of the ground here is the savanna's (the forest is part of it).
static func here(x: float, z: float) -> float:
	return Desert.read(x, z).a


## 0..1: how deep in the forest this is.
static func forest(x: float, z: float) -> float:
	var c := Desert.read(x, z)
	return c.b if c.a > 0.3 else 0.0


## Where the old town stands: its middle, on the ground plan.
static func old_town() -> Vector2:
	var at: Array = config().level[0].at
	return Vector2(at[0], at[1])


## The river and the lake it ends in, for Water.build.
static func river() -> Dictionary:
	var c: Dictionary = config().river
	if _river.is_empty():
		_river = JSON.parse_string(FileAccess.get_file_as_string("res://data/savanna_river.json")).points
	return {"name": "Old Mother River", "points": _river, "width": float(c.wide) * 1.75, "depth": float(c.deep), "speed": 0.28, "murk": 1.0, "silt": SILT, "calm": 0.6, "rapids": [], "laid": true}


static func lake() -> Dictionary:
	var c: Dictionary = config().lake
	return {"name": "The Reed Lake", "center": c.at, "radius": float(c.r) + 4.0, "level": float(config().river.top[1]), "murk": 1.0, "silt": SILT, "calm": 0.7, "clarity": 1.0, "laid": true}
