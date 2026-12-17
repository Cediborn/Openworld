class_name PeopleNav
extends RefCounted
## The way round for people on foot. When something solid stands between a
## person and where they are going (a wall across an authored patrol line, a
## gatehouse, a stall), a 1 m grid is laid over the few dozen metres around
## both ends, every cell is tested against the physics world (walls, fences,
## furniture, rocks; floors, steps and bridges are walkable), and the
## shortest way through is returned. Results are cached per (from, to) cell
## pair, so a guard's patrol is planned once. Long trips between towns use
## the island grid (HorseNav) with roads preferred instead.

const CELL := 1.0
const MARGIN := 8.0
const MAX_SPAN := 64.0
## Highest a cell's floor may sit above its neighbour's and still be walked onto (m).
const STEP := 0.5

static var _cache := {}


## Waypoints (world, on the ground) from `from` to `to` round whatever is in
## the way, or [] when there is no way within the window.
static func detour(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, ground: Callable, exclude: Array[RID] = []) -> Array:
	var key := [Vector3i(from.floor()), Vector3i(to.floor())]
	if _cache.has(key):
		return _cache[key]
	var lo := Vector2(minf(from.x, to.x), minf(from.z, to.z)) - Vector2.ONE * MARGIN
	var hi := Vector2(maxf(from.x, to.x), maxf(from.z, to.z)) + Vector2.ONE * MARGIN
	if hi.x - lo.x > MAX_SPAN or hi.y - lo.y > MAX_SPAN:
		return []   # too far for a local plan
	var w := int(ceil((hi.x - lo.x) / CELL))
	var h := int(ceil((hi.y - lo.y) / CELL))
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, w, h)
	grid.cell_size = Vector2.ONE * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var floor_y := PackedFloat32Array()
	floor_y.resize(w * h)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.1, 0.6)
	q.shape = box
	q.exclude = exclude
	var near_y := (from.y + to.y) * 0.5
	for j in h:
		for i in w:
			var p := Vector3(lo.x + (i + 0.5) * CELL, 0, lo.y + (j + 0.5) * CELL)
			var g := _floor(space, p, ground, maxf(from.y, to.y) + 2.0, exclude)
			floor_y[j * w + i] = g
			if g == -INF or absf(g - near_y) > 6.0:
				grid.set_point_solid(Vector2i(i, j))
				continue
			q.transform = Transform3D(Basis(), Vector3(p.x, g + STEP + 0.6, p.z))
			for hit in space.intersect_shape(q, 4):
				if _solid(hit.collider):
					grid.set_point_solid(Vector2i(i, j))
					break
	# Steps up or down steeper than a stair are walls too.
	for j in h:
		for i in w:
			var c := Vector2i(i, j)
			if grid.is_point_solid(c):
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var o: Vector2i = c + d
				if o.x < w and o.y < h and not grid.is_point_solid(o) and absf(floor_y[o.y * w + o.x] - floor_y[j * w + i]) > STEP:
					grid.set_point_solid(o if floor_y[o.y * w + o.x] > floor_y[j * w + i] else c)
	var a := _cell(from, lo, grid)
	var b := _cell(to, lo, grid)
	var out := []
	if a.x >= 0 and b.x >= 0:
		var cells := grid.get_id_path(a, b)
		for k in range(1, cells.size()):
			var c: Vector2i = cells[k]
			# Only the corners: drop a point the walk goes straight through.
			if k < cells.size() - 1 and cells[k + 1] - c == c - cells[k - 1]:
				continue
			out.append(Vector3(lo.x + (c.x + 0.5) * CELL, floor_y[c.y * w + c.x], lo.y + (c.y + 0.5) * CELL))
	_cache[key] = out
	return out


## Cell of `p` in the window, or the nearest open one within 2 m; (-1, -1) if none.
static func _cell(p: Vector3, lo: Vector2, grid: AStarGrid2D) -> Vector2i:
	var c := Vector2i(int((p.x - lo.x) / CELL), int((p.z - lo.y) / CELL))
	for r in 3:
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var o := c + Vector2i(di, dj)
				if grid.is_in_boundsv(o) and not grid.is_point_solid(o):
					return o
	return Vector2i(-1, -1)


## The walkable floor under a point: the higher of the ground and any floor, step or deck below `top`.
static func _floor(space: PhysicsDirectSpaceState3D, p: Vector3, ground: Callable, top: float, exclude: Array[RID]) -> float:
	var g: float = ground.call(p.x, p.z)
	var r := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, g - 0.2, p.z))
	r.exclude = exclude
	var hit := space.intersect_ray(r)
	if not hit.is_empty() and _solid(hit.collider) and (hit.normal as Vector3).y > 0.55:
		return maxf(g, (hit.position as Vector3).y)
	return g


## Something a person can't walk through (not another person, the player or a door).
static func _solid(n: Object) -> bool:
	if n == null or n is CharacterBody3D or n is Area3D:
		return false
	var node := n as Node
	if node.has_meta("door") or node.has_meta("walkable"):
		return false
	return not (node.get_parent() is Villager)
