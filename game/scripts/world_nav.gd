class_name WorldNav
extends Node
## Finding the way round things, anywhere. A navigation mesh is baked in tiles
## round the player as they move (terrain heights plus every wall, fence, rock
## and house found in the tile), on worker threads, and thrown away behind them.
## Creatures, foes, livestock and people ask for the next point to walk to:
##
##   var step := WorldNav.next_point(self, from, to)   # `to` itself if the way is clear
##
## Where no tile is ready (far away, just arrived) they walk straight, as before.

## Metres along a tile's side, and tiles kept each way round the player's own.
const TILE := 48.0
const REACH := 1
## Terrain sample spacing (metres) and the walker the mesh is baked for.
const SAMPLE := 3.0
const CELL := 0.25
const AGENT_RADIUS := 0.5
const AGENT_HEIGHT := 1.75
const MAX_CLIMB := 0.5
const MAX_SLOPE := 46.0
## Seconds a walker keeps its path before asking again.
const REPATH := 0.6

static var instance: WorldNav

var data: WorldData
var player: Node3D
var _tiles := {}       # Vector2i -> {region: RID, ready: bool}
var _baking := Vector2i.MAX
var _map: RID
var _check := 0.0
var _paths := {}       # walker instance id -> {at, to, pts, i, t}


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null
	for t in _tiles.values():
		NavigationServer3D.free_rid(t.region)
	_tiles.clear()
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)


func setup(world_data: WorldData, p: Node3D) -> void:
	data = world_data
	player = p
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, CELL)
	NavigationServer3D.map_set_cell_height(_map, CELL)
	NavigationServer3D.map_set_edge_connection_margin(_map, 0.9)
	NavigationServer3D.map_set_active(_map, true)


func _physics_process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or player == null or _baking != Vector2i.MAX:
		return
	_check = 0.25
	var c := tile_of(player.global_position)
	for k: Vector2i in _tiles.keys():
		if absi(k.x - c.x) > REACH + 1 or absi(k.y - c.y) > REACH + 1:
			NavigationServer3D.free_rid(_tiles[k].region)
			_tiles.erase(k)
	# The nearest missing tile, one bake at a time.
	var best := Vector2i.MAX
	var best_d := INF
	for i in range(-REACH, REACH + 1):
		for j in range(-REACH, REACH + 1):
			var k := c + Vector2i(i, j)
			if _tiles.has(k):
				continue
			var d := Vector2(k.x + 0.5, k.y + 0.5).distance_to(Vector2(player.global_position.x, player.global_position.z) / TILE)
			if d < best_d:
				best_d = d
				best = k
	if best != Vector2i.MAX:
		_bake(best)


static func tile_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.z / TILE))


## True once the tile under `p` can be walked by path.
func covers(p: Vector3) -> bool:
	return _tiles.get(tile_of(p), {}).get("ready", false)


## Something solid was built or removed here (a fence mended, a gate opened): bake again.
func refresh(p: Vector3) -> void:
	var k := tile_of(p)
	if _tiles.has(k):
		NavigationServer3D.free_rid(_tiles[k].region)
		_tiles.erase(k)


func _bake(k: Vector2i) -> void:
	_baking = k
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, _map)
	_tiles[k] = {"region": region, "ready": false}
	var origin := Vector2(k) * TILE
	var border := CELL * 12.0
	var src := NavigationMeshSourceGeometryData3D.new()
	var lo := INF
	var hi := -INF
	var n := int(ceilf((TILE + border * 2.0) / SAMPLE))
	var h := PackedFloat32Array()
	h.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			var x := origin.x - border + i * SAMPLE
			var z := origin.y - border + j * SAMPLE
			var y := data.height(x, z)
			h[j * (n + 1) + i] = y
			lo = minf(lo, y)
			hi = maxf(hi, y)
	var faces := PackedVector3Array()
	for j in n:
		for i in n:
			var x := origin.x - border + i * SAMPLE
			var z := origin.y - border + j * SAMPLE
			if data.is_lava(x, z) or data.is_water(x + SAMPLE * 0.5, z + SAMPLE * 0.5):
				continue
			var a := Vector3(x, h[j * (n + 1) + i], z)
			var b := Vector3(x + SAMPLE, h[j * (n + 1) + i + 1], z)
			var c := Vector3(x, h[(j + 1) * (n + 1) + i], z + SAMPLE)
			var d := Vector3(x + SAMPLE, h[(j + 1) * (n + 1) + i + 1], z + SAMPLE)
			faces.append_array([a, b, c, b, d, c])
	src.add_faces(faces, Transform3D.IDENTITY)
	_add_solids(src, origin, lo, hi)
	var nm := NavigationMesh.new()
	nm.cell_size = CELL
	nm.cell_height = CELL
	nm.agent_radius = AGENT_RADIUS
	nm.agent_height = AGENT_HEIGHT
	nm.agent_max_climb = MAX_CLIMB
	nm.agent_max_slope = MAX_SLOPE
	nm.border_size = border
	nm.filter_baking_aabb = AABB(Vector3(origin.x - border, lo - 5.0, origin.y - border), Vector3(TILE + border * 2.0, hi - lo + 12.0, TILE + border * 2.0))
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _baked.bind(k, nm))


func _baked(k: Vector2i, nm: NavigationMesh) -> void:
	_baking = Vector2i.MAX
	if not _tiles.has(k):
		return
	NavigationServer3D.region_set_navigation_mesh(_tiles[k].region, nm)
	_tiles[k].ready = true


## Every solid thing standing in the tile, as footprints cut out of the ground.
func _add_solids(src: NavigationMeshSourceGeometryData3D, origin: Vector2, lo: float, hi: float) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(TILE + 4.0, hi - lo + 8.0, TILE + 4.0)
	q.shape = box
	q.transform = Transform3D(Basis(), Vector3(origin.x + TILE * 0.5, (lo + hi) * 0.5 + 1.0, origin.y + TILE * 0.5))
	q.collision_mask = 1
	# (The ground answers once for every one of its triangles, and left no room for the walls.)
	var land: Array[RID] = []
	for b: CollisionObject3D in get_tree().get_nodes_in_group("terrain"):
		land.append(b.get_rid())
	q.exclude = land
	for hit in player.get_world_3d().direct_space_state.intersect_shape(q, 1024):
		var body := hit.collider as StaticBody3D
		if body == null or body.has_meta("walkable"):
			continue
		var owner_id := body.shape_find_owner(hit.shape)
		var shape := body.shape_owner_get_shape(owner_id, hit.shape - body.shape_owner_get_shape_index(owner_id, 0)) if body.shape_owner_get_shape_count(owner_id) > 0 else null
		if shape == null or shape is HeightMapShape3D or shape is ConcavePolygonShape3D:
			continue
		var xf := body.global_transform * body.shape_owner_get_transform(owner_id)
		var b := HorseNav._shape_aabb(shape)
		var world_box := xf * b
		var gc := world_box.get_center()
		var ground := data.height(gc.x, gc.z)
		# Floors, thresholds and things overhead do not stand in the way.
		if world_box.end.y < ground + 0.45 or world_box.position.y > ground + 1.6:
			continue
		var outline := PackedVector3Array()
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			outline.append(xf * (b.position + Vector3(b.size.x * c.x, 0, b.size.z * c.y)))
		src.add_projected_obstruction(outline, ground - 2.0, 6.0, false)


## The whole way from `from` to `to` (empty where the mesh is not ready).
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not covers(from) or NavigationServer3D.map_get_iteration_id(_map) == 0:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(_map, from, to, true)


## Where a walker at `from` should head now to reach `to`. Paths are kept for
## REPATH seconds per walker, so asking every frame is cheap.
static func next_point(walker: Object, from: Vector3, to: Vector3) -> Vector3:
	if instance == null or not instance.covers(from):
		return to
	var id := walker.get_instance_id()
	var now := Time.get_ticks_msec() * 0.001
	var e: Dictionary = instance._paths.get(id, {})
	if e.is_empty() or now - float(e.t) > REPATH or (e.to as Vector3).distance_squared_to(to) > 9.0:
		if instance._paths.size() > 200:
			instance._paths.clear()
		e = {"to": to, "pts": instance.path(from, to), "i": 1, "t": now + randf() * 0.2}
		instance._paths[id] = e
	var pts: PackedVector3Array = e.pts
	if pts.size() < 3:
		return to   # a straight walk (or no mesh here)
	while e.i < pts.size() - 1 and Vector2(pts[e.i].x - from.x, pts[e.i].z - from.z).length() < 0.7:
		e.i += 1
	return pts[e.i]
