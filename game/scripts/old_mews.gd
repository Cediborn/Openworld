class_name OldMews
extends Node3D
## The Old Mews: the last king's falconer's hide in the hills above Whitecrest, half sunk in the
## bank, where Maelis has lived with his birds since she was four. The hut, its lean-to and the
## things in its yard are modelled (tools/blender/mews.py); walls to bump into, the beds and the
## fire are here. The ground under it is dug level (data/groundworks.json).
##
## On the way up from Whitecrest stand the king's falconers' old marks: a pole with an iron bird,
## and blocks for a real one to rest on (ActOne's falcon does). Numbers: data/act_one.json, "mews".
## Built only while you are near (group "streamed", see RegionStreamer).

static var instance: OldMews

const W := 7.4
const D := 4.8
const T := 0.52
const DOOR := Vector2(-2.35, -1.27)
const EAVE := 2.28
const RIDGE := 4.35

var world: Node
var data: WorldData
var cfg: Dictionary = {}
var middle := Vector3.ZERO
var _here: Node3D
var _night: Array[Light3D] = []
var _lit := -1.0


func _enter_tree() -> void:
	instance = self
	add_to_group("streamed")


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node, c: Dictionary) -> void:
	world = w
	data = w.data
	cfg = c
	middle = Vector3(cfg.at[0], float(cfg.floor), cfg.at[1])
	data.add_floor(Vector2(middle.x, middle.z), 0.0, Vector2(W - T * 2.0, D - T * 2.0), middle.y)


## A spot in the yard (x, z from the middle of the hut; +z is the way its door looks), on the ground.
func spot(x: float, z: float) -> Vector3:
	return Vector3(middle.x + x, data.height(middle.x + x, middle.z + z), middle.z + z)


## Where a bird would sit on the way up here: mark i of data "marks".
func perch(i: int) -> Vector3:
	var e: Array = cfg.marks[i]
	var y := data.terrain_height(e[1], e[2])
	return Vector3(e[1], y + (6.16 if e[0] == "MewsPole" else 0.51), e[2])


## The block by the bench.
func home_perch() -> Vector3:
	return spot(cfg.block[0], cfg.block[1]) + Vector3.UP * 0.51


# ---------- Streaming (RegionStreamer) ----------

func stream_center() -> Vector3:
	return middle + Vector3(40, 0, 45)


func stream_radius() -> float:
	return float(cfg.stream)


func is_streamed_in() -> bool:
	return _here != null


func stream_in() -> void:
	if _here:
		return
	_here = Node3D.new()
	add_child(_here)
	HouseKit.piece("Mews", _here, Transform3D(Basis(), middle))
	HouseKit.piece("MewsTree", _here, Transform3D(Basis(), middle + Vector3((DOOR.x + DOOR.y) * 0.5, 2.40, D * 0.5 + 0.045)))
	_walls()
	await get_tree().process_frame
	if _here == null:
		return
	_ground()
	_yard()
	await get_tree().process_frame
	if _here == null:
		return
	_room()


func stream_out() -> void:
	if _here == null:
		return
	_here.queue_free()
	_here = null
	_night.clear()


func _put(what: String, at: Vector3, yaw := 0.0, size := 1.0, reach := 140.0) -> Node3D:
	return HouseKit.piece(what, _here, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at), reach)


func _solid(size: Vector3, at: Vector3, rot := Vector3.ZERO, walk := false) -> void:
	var b := Structures.collider(_here, size, middle + at, rot)
	if walk:
		b.set_meta("walkable", true)


func _walls() -> void:
	var hw := W * 0.5
	var hd := D * 0.5
	var zf := hd - T * 0.5
	for e: Vector2 in [Vector2(-hw, DOOR.x), Vector2(DOOR.y, hw)]:
		_solid(Vector3(e.y - e.x, 3.3, T), Vector3((e.x + e.y) * 0.5, 0.65, zf))
	_solid(Vector3(DOOR.y - DOOR.x, 0.4, T), Vector3((DOOR.x + DOOR.y) * 0.5, 2.18, zf))
	_solid(Vector3(W, 3.3, T), Vector3(0, 0.65, -zf))
	for s in [-1.0, 1.0]:
		_solid(Vector3(T, 3.3, D), Vector3(s * (hw - T * 0.5), 0.65, 0))
		_solid(Vector3(0.3, RIDGE - EAVE, D * 0.55), Vector3(s * (hw - 0.15), (RIDGE + EAVE) * 0.5, 0))
		# The thatch.
		var run := hd + 0.5
		var rise := RIDGE - EAVE + 0.35
		_solid(Vector3(W + 0.8, 0.34, Vector2(run, rise).length()), Vector3(0, EAVE + rise * 0.5 + 0.02, s * run * 0.5), Vector3(s * atan2(rise, run), 0, 0))
	# Two steps down into the yard.
	_solid(Vector3(1.6, 0.22, 0.7), Vector3((DOOR.x + DOOR.y) * 0.5, -0.12, hd + 0.2), Vector3.ZERO, true)
	_solid(Vector3(1.8, 0.24, 0.66), Vector3((DOOR.x + DOOR.y) * 0.5 + 0.06, -0.31, hd + 0.56), Vector3.ZERO, true)
	# The lean-to: its posts, its back, the rail, the roof.
	for p: Vector2 in [Vector2(7.9, 1.75), Vector2(5.97, 1.75), Vector2(3.84, 1.75)]:
		_solid(Vector3(0.2, 2.6, 0.2), Vector3(p.x, 0.8, p.y))
	_solid(Vector3(4.3, 2.9, 0.16), Vector3(5.85, 0.95, -1.6))
	_solid(Vector3(3.9, 1.35, 0.14), Vector3(5.85, 0.65, -0.35))
	_solid(Vector3(4.7, 0.16, 4.3), Vector3(5.95, 2.36, 0.1), Vector3(0.155, 0, 0))


## What feet and hooves have made of the grass, and the way up.
func _ground() -> void:
	var earth := Structures.earth(Color(0.55, 0.535, 0.50))
	BricktonFarm.patch(_here, data, Vector2(middle.x + 0.4, middle.z + 5.4), Vector2(5.8, 3.3), 0.0, earth, 0.95)
	BricktonFarm.patch(_here, data, Vector2(middle.x + 5.8, middle.z + 0.2), Vector2(2.3, 2.0), 0.0, earth, 0.9)
	var floor_ := Structures.box(_here, Vector3(W - T * 2.0 + 0.1, 0.05, D - T * 2.0 + 0.1), middle + Vector3.UP * 0.005, Structures.tex_mat("dirt_floor", Color(0.62, 0.56, 0.48), 0.5))
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_solid(Vector3(W - T, 0.3, D - T), Vector3(0, -0.12, 0), Vector3.ZERO, true)
	BricktonFarm.lane(_here, data, cfg.lane, 0.55, earth)


func _yard() -> void:
	for e: Array in cfg.marks:
		var at := Vector3(e[1], data.terrain_height(e[1], e[2]), e[2])
		_put(e[0], at, float(e[3]), 1.0, 0.0 if e[0] == "MewsPole" else 160.0)
		if e[0] == "MewsPole":
			Structures.collider(_here, Vector3(0.24, 4.0, 0.24), at + Vector3.UP * 2.0)
	_put("MewsBlock", spot(cfg.block[0], cfg.block[1]))
	_put("MewsPole", spot(7.4, 7.6), 0.8, 1.0, 0.0)
	Structures.collider(_here, Vector3(0.24, 4.0, 0.24), spot(7.4, 7.6) + Vector3.UP * 2.0)
	_put("MewsBath", spot(3.9, 5.2), 0.3)
	var pool := Structures.cyl(_here, 0.5, 0.5, 0.02, spot(3.9, 5.2) + Vector3.UP * 0.145, Structures.plain(Color(0.10, 0.14, 0.14), 0.06), Vector3.ZERO, false, 18)
	pool.scale = Vector3(1.05, 1, 0.84)
	Structures.collider(_here, Vector3(1.2, 0.4, 1.0), spot(3.9, 5.2) + Vector3.UP * 0.1)
	Structures.bench(_here, spot(1.3, 3.0), 0.0)
	_put("Firewood", spot(-3.0, 3.05), 0.0)
	_put("Barrel", spot(3.3, 2.95), 0.4)
	_put("Basket", spot(2.55, 3.0), 1.1)
	_put("Crate", spot(7.2, -0.95), 0.2, 0.8)
	_put("Hay", spot(4.6, -1.0), 0.1, 0.8)
	Structures.campfire(_here, spot(-0.6, 6.6))
	# The pear tree, and the man under it. His own block stands at his head, with nobody on it.
	var tree := spot(cfg.pear[0], cfg.pear[1])
	Trees.stand(_here, Trees.OAK + 2, tree - Vector3.UP * 0.1, 0.7, 7.4, Color(1.12, 1.16, 0.86), world.mobile)
	Structures.collider(_here, Vector3(0.45, 3.0, 0.45), tree + Vector3.UP * 1.4)
	var g := spot(cfg.pear[0] + 1.7, cfg.pear[1] + 1.1)
	var mound := Structures.sphere(_here, 0.62, g - Vector3.UP * 0.10, Structures.tex_mat("forest_floor", Color(0.62, 0.62, 0.52), 0.6), Vector3(0.72, 0.42, 1.65))
	mound.rotation.y = 0.35
	_put("MewsBlock", g + Vector3(-0.38, -0.03, -1.05), 0.6)


## One room: his bed, hers, a table, and everything two people and nine birds needed for a winter.
func _room() -> void:
	var wood := Structures.wood(Color(0.48, 0.38, 0.28))
	var r := Node3D.new()
	_here.add_child(r)
	r.global_position = middle + Vector3.UP * 0.03
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	Furniture.bed(r, Vector3(-2.35, 0, -0.85), 0.0, Color(0.28, 0.33, 0.20), wood, 0.85)
	Furniture.table(r, Vector3(1.0, 0, -0.55), 0.0, wood, 0)
	Furniture.chair(r, Vector3(1.0, 0, 0.35), PI, wood)
	Furniture.shelf(r, Vector3(2.75, 0, -1.55), 0.0, wood, rng, "jars")
	Furniture.chest(r, Vector3(-0.75, 0, -1.5), 0.0, wood)
	Furniture.candles(r, Vector3(1.4, 0.78, -0.6), 2)
	Furniture.rug(r, Vector3(-0.4, 0, 0.35), Vector2(1.7, 1.2), Color(0.30, 0.22, 0.14))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.omni_range = 5.0
	lamp.light_energy = 0.0
	lamp.shadow_enabled = false
	r.add_child(lamp)
	lamp.position = Vector3(0.9, 1.7, -0.3)
	_night.append(lamp)
	_lit = -1.0


func _process(_delta: float) -> void:
	if _here == null or world == null or world.sky == null:
		return
	var n: float = 0.35 + 0.9 * world.sky.night
	if absf(n - _lit) > 0.02:
		_lit = n
		for l in _night:
			l.light_energy = n
