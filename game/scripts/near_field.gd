class_name NearField
extends Node3D
## What can only be made out from near by (plants, pebbles, the modelled trees of the woods), drawn
## as a few batches that hold just what stands round you. The land is cut into cells, and each cell
## knows its copies as the rows of numbers a MultiMesh wants. Every few steps the rows of the cells
## within reach are put together again: one batch under your feet and one for each direction, so
## that nothing behind you is worked on. (As fixed squares of land, a wood cost a phone seven million
## triangles a frame, most of them out of sight.)

## Side of a cell (m), and how far you go before the batches are made again.
const CELL := 16.0
const STEP := 5.0
## Further than this in one go is a jump: everything is made at once.
const JUMP := 24.0
const DIRECTIONS := 6
const PER_FRAME := 3

var eye := Vector3.INF
var _kinds := {}                       # name -> Kind
var _todo: Array[String] = []


class Kind:
	var mesh: Mesh
	var reach := 40.0
	var tall := 1.0
	var shadows := false
	var custom := false
	var cells := {}                    # Vector2i -> PackedFloat32Array
	var low := {}                      # Vector2i -> the lowest and the highest ground in it
	var fans: Array[MultiMeshInstance3D] = []
	var rows: Array[PackedFloat32Array] = []      # what was last put into each of them


## A kind of thing: its mesh, from how far it can be seen (m) and how tall the tallest is.
## custom: every copy has a colour of its own to tell its shader something (INSTANCE_CUSTOM).
func add_kind(id: String, mesh: Mesh, reach: float, tall: float, shadows := false, custom := false) -> void:
	var k := Kind.new()
	k.mesh = mesh
	k.reach = reach
	k.tall = tall
	k.shadows = shadows
	k.custom = custom
	_kinds[id] = k


func has_kind(id: String) -> bool:
	return _kinds.has(id)


## Puts copies of it into the land.
func plant(id: String, at: Transform3D, look := Color()) -> void:
	var k: Kind = _kinds[id]
	var key := Vector2i(floori(at.origin.x / CELL), floori(at.origin.z / CELL))
	var row := PackedFloat32Array([at.basis.x.x, at.basis.y.x, at.basis.z.x, at.origin.x, at.basis.x.y, at.basis.y.y, at.basis.z.y, at.origin.y, at.basis.x.z, at.basis.y.z, at.basis.z.z, at.origin.z])
	if k.custom:
		# (Without a colour of its own the OpenGL renderer turns the mesh's black.)
		row.append_array(PackedFloat32Array([1, 1, 1, 1, look.r, look.g, look.b, look.a]))
	var rows: PackedFloat32Array = k.cells.get(key, PackedFloat32Array())
	rows.append_array(row)
	k.cells[key] = rows
	var y: Vector2 = k.low.get(key, Vector2(at.origin.y, at.origin.y))
	k.low[key] = Vector2(minf(y.x, at.origin.y), maxf(y.y, at.origin.y))


## Looks from here. Call it as often as you like: it only works when you have gone a few steps.
func look(from: Vector3) -> void:
	var gone := INF if eye == Vector3.INF else Vector2(from.x - eye.x, from.z - eye.z).length()
	if gone > STEP:
		eye = from
		for id: String in _kinds:      # (whoever is still waiting from last time goes first)
			if not id in _todo:
				_todo.push_front(id)
	for i in (_todo.size() if gone > JUMP else mini(PER_FRAME, _todo.size())):
		_gather(_kinds[_todo.pop_back()])


## All of it again at the next look (something was planted, or a reach changed).
func again() -> void:
	eye = Vector3.INF


func _gather(k: Kind) -> void:
	var rows: Array[PackedFloat32Array] = []
	var boxes: Array[AABB] = []
	for i in DIRECTIONS + 1:
		rows.append(PackedFloat32Array())
		boxes.append(AABB())
	var far := k.reach + STEP
	var c0 := Vector2i(floori((eye.x - far) / CELL), floori((eye.z - far) / CELL))
	var c1 := Vector2i(floori((eye.x + far) / CELL), floori((eye.z + far) / CELL))
	for i in range(c0.x, c1.x + 1):
		for j in range(c0.y, c1.y + 1):
			var key := Vector2i(i, j)
			if not k.cells.has(key):
				continue
			var x := i * CELL
			var z := j * CELL
			if Vector2(eye.x - clampf(eye.x, x, x + CELL), eye.z - clampf(eye.z, z, z + CELL)).length() > far:
				continue
			var way := Vector2(x + CELL * 0.5 - eye.x, z + CELL * 0.5 - eye.z)
			var f := 0 if way.length() < CELL * 1.2 else 1 + posmod(floori(way.angle() / TAU * DIRECTIONS), DIRECTIONS)
			var y: Vector2 = k.low[key]
			var box := AABB(Vector3(x, y.x, z), Vector3(CELL, y.y - y.x + k.tall, CELL)).grow(k.tall * 0.6)
			boxes[f] = box if rows[f].is_empty() else boxes[f].merge(box)
			rows[f].append_array(k.cells[key])
	k.rows = rows
	var wide := 20 if k.custom else 12
	for f in rows.size():
		var n := rows[f].size() / wide
		if n == 0 and (k.fans.size() <= f or k.fans[f] == null):
			continue
		while k.fans.size() <= f:
			k.fans.append(null)
		if k.fans[f] == null:
			k.fans[f] = _fan(k)
		var mi := k.fans[f]
		mi.visible = n > 0
		if n == 0:
			mi.multimesh.visible_instance_count = 0
			continue
		var mm := mi.multimesh
		if mm.instance_count < n:
			mm.instance_count = n + n / 4 + 8
		rows[f].resize(mm.instance_count * wide)
		mm.custom_aabb = boxes[f]
		mi.custom_aabb = boxes[f]
		mm.buffer = rows[f]
		mm.visible_instance_count = n


func _fan(k: Kind) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = k.custom
	mm.use_custom_data = k.custom
	mm.mesh = k.mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	# The rows change places from one gathering to the next: nothing to slide between.
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k.shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## How many copies of it are being drawn, all round you (tests, the census).
func count(id: String) -> int:
	var n := 0
	for mi: MultiMeshInstance3D in (_kinds[id] as Kind).fans:
		if mi != null and mi.visible:
			n += mi.multimesh.visible_instance_count
	return n


## The triangles in all of its batches.
func triangles() -> int:
	var n := 0
	for id: String in _kinds:
		var m: Mesh = (_kinds[id] as Kind).mesh
		var each := 0
		for s in m.get_surface_count():
			each += (m as ArrayMesh).surface_get_array_index_len(s) / 3
		n += each * count(id)
	return n
