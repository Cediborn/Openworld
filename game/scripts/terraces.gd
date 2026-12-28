class_name Terraces
extends Node3D
## The terraced hill behind Hanakawa (data/terraces.json): the land in steps, water standing on the
## lower ones between banks of earth, young rice in rows, tea in long round hedges above, a stair of
## stones, and a bench under a cherry tree at the top with the whole town below it.
## The hill itself is raised in the land's heights as they are loaded (WorldData), so everybody walks
## on it; what stands on it is worked out in the background when you come near, and goes when you leave.

## Corners, normals and tones of one thing to draw, while it is being worked out.
class Shell:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()


const GRID := 1.0             ## metres between the points the banks and shores are drawn through
const BUILD_AT := 240.0
const DROP_AT := 340.0
const WET_FROM := 0.115       ## where on a terrace (0 its outer edge, 1 the next one's) the water begins and ends
const WET_TO := 0.655
const BANK := 0.055
const ROWS := [0.15, 0.34, 0.53]     ## the tea hedges on a terrace

static var _cfg := {}
static var _ridge: Array[Vector2] = []
static var _stair: PackedVector2Array = []
## What the land was before: cell -> metres.
static var _natural := {}

var data: WorldData
var player: Player
var small := false
var built: Node3D
var _task := -1
var _got := {}
var _look := 0.0
var _wet: ShaderMaterial
var _dice := RandomNumberGenerator.new()
var _over := 0.0
var _twigs := {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/terraces.json"))
		_ridge = [Vector2(_cfg.ridge[0][0], _cfg.ridge[0][1]), Vector2(_cfg.ridge[1][0], _cfg.ridge[1][1])]
		var s := PackedVector2Array()
		for p: Array in _cfg.stair:
			s.append(Vector2(p[0], p[1]))
		_stair = s
	return _cfg


## World metres to the hill's own frame, and back.
static func in_here(x: float, z: float) -> Vector2:
	var c := config()
	var yaw := float(c.yaw)
	var d := Vector2(x - float(c.center[0]), z - float(c.center[1]))
	return Vector2(d.x * cos(yaw) - d.y * sin(yaw), d.x * sin(yaw) + d.y * cos(yaw))


static func out(p: Vector2) -> Vector2:
	var c := config()
	var yaw := float(c.yaw)
	return Vector2(float(c.center[0]) + p.x * cos(yaw) + p.y * sin(yaw), float(c.center[1]) - p.x * sin(yaw) + p.y * cos(yaw))


## Metres the hill would rise here if it had no steps (0: it has ended).
static func lift(p: Vector2) -> float:
	var c := config()
	var q := Geometry2D.get_closest_point_to_segment(p, _ridge[0], _ridge[1])
	var d := p - q
	if d.x < 0.0:
		d.x *= float(c.behind)
	if d.y > 0.0:
		d.y *= float(c.past)
	var far := d.length()
	if far > float(c.reach) + 9.0:
		return 0.0
	far += (sin(p.y / 15.0 + 0.6) * 4.6 + sin(p.y / 6.9 + p.x / 19.0) * 1.7) * smoothstep(4.0, 26.0, far)
	return maxf(0.0, (float(c.reach) - far) * float(c.slope))


## Metres it rises in steps: which one, and how high that is.
static func stepped(up: float) -> float:
	var c := config()
	var s := float(c.step)
	var n := floorf(up / s)
	return s * (n + smoothstep(float(c.level), 1.0, up / s - n))


## Is this on the side of the hill that is farmed? (No wild tree stands there.)
static func on(x: float, z: float) -> bool:
	var p := in_here(x, z)
	return lift(p) > 0.0 and p.x > _ridge_x(p.y) - 7.0


## Raises the hill in the land. The cells it changed, as they were (WorldData.as_before).
static func raise(land: WorldData) -> PackedInt32Array:
	var was := PackedInt32Array()
	if not FileAccess.file_exists("res://data/terraces.json"):
		return was
	var c := config()
	_natural.clear()
	var mid := out((_ridge[0] + _ridge[1]) * 0.5)
	var half := _ridge[0].distance_to(_ridge[1]) * 0.5 + float(c.reach) + 10.0
	var base := float(c.base)
	var s := float(c.step)
	for j in range(ceili((mid.y - half + WorldData.SIZE * 0.5) / WorldData.STEP), floori((mid.y + half + WorldData.SIZE * 0.5) / WorldData.STEP) + 1):
		for i in range(ceili((mid.x - half + WorldData.SIZE * 0.5) / WorldData.STEP), floori((mid.x + half + WorldData.SIZE * 0.5) / WorldData.STEP) + 1):
			var p := in_here(-WorldData.SIZE * 0.5 + i * WorldData.STEP, -WorldData.SIZE * 0.5 + j * WorldData.STEP)
			var up := lift(p)
			if up <= 0.0:
				continue
			var k := j * WorldData.RES + i
			var old := land.heights[k]
			_natural[k] = old
			was.append_array([k, roundi(old * 1000.0), land.biome[k * 4], land.mask[k * 2]])
			# Behind the ridge it is a hill like any other.
			var steps := smoothstep(-6.0, 0.0, p.x - _ridge_x(p.y))
			var now := lerpf(old, base + lerpf(up, stepped(up), steps), smoothstep(0.0, 1.2, up))
			var soft := 2.0 * smoothstep(base + 0.4, base + 3.0, old) + 0.001
			if old > now - soft:      # into the mountain's foot
				var t := clampf(0.5 + 0.5 * (old - now) / soft, 0.0, 1.0)
				now = lerpf(now, old, t) + soft * t * (1.0 - t)
			land.heights[k] = now
			# Mud under the water and between the tea, and nothing growing on the stair.
			var f := up / s
			var n := int(f)
			var bare := 0.0
			if steps > 0.9 and old < base + n * s:
				if n >= int(c.rice[0]) and n <= int(c.rice[1]):
					bare = smoothstep(0.08, 0.17, f - n) * (1.0 - smoothstep(0.58, 0.68, f - n))
				elif n >= int(c.tea[0]) and n <= int(c.tea[1]):
					bare = 0.6 * smoothstep(0.10, 0.17, f - n) * (1.0 - smoothstep(0.50, 0.58, f - n))
			bare = maxf(bare, 1.0 - smoothstep(0.7, 1.8, off_stair(p)))
			land.mask[k * 2] = maxi(land.mask[k * 2], int(bare * 255.0))
	return was


static func _ridge_x(z: float) -> float:
	return lerpf(_ridge[0].x, _ridge[1].x, clampf((z - _ridge[0].y) / (_ridge[1].y - _ridge[0].y), 0.0, 1.0))


## Metres to the middle of the stair.
static func off_stair(p: Vector2) -> float:
	var d := INF
	for i in _stair.size() - 1:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _stair[i], _stair[i + 1])))
	return d


# ---------- What stands on it ----------

func setup(land: WorldData, lite := false) -> void:
	data = land
	small = lite
	name = "Terraces"
	set_process(true)


func _process(delta: float) -> void:
	_look -= delta
	if _look > 0.0 or player == null:
		return
	_look = 0.4
	var mid := out((_ridge[0] + _ridge[1]) * 0.5)
	var d := Vector2(player.global_position.x - mid.x, player.global_position.z - mid.y).length()
	if built == null and _task < 0 and d < BUILD_AT:
		_task = WorkerThreadPool.add_task(_work, true, "Hanakawa's terraces")
	elif _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_build()
	elif built and d > DROP_AT:
		built.queue_free()
		built = null
		_wet = null
	if _wet:
		_mirror()


## The water gives back the sky there is now.
func _mirror() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var at := get_viewport().get_camera_3d()
	var env := get_world_3d().environment
	if env == null and get_viewport().find_world_3d():
		env = get_viewport().find_world_3d().environment
	if at and at.environment:
		env = at.environment
	if env == null:
		return
	var low := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
	_wet.set_shader_parameter("horizon", Vector3(low.r, low.g, low.b))
	_wet.set_shader_parameter("zenith", Vector3(low.r * 0.36, low.g * 0.52, low.b * 1.0))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Everything that takes counting: only numbers, away from the main thread.
func _work() -> void:
	_dice.seed = 41
	_over = 0.0
	_twigs = {}
	var c := config()
	var s := float(c.step)
	var base := float(c.base)
	var lo := Vector2(minf(_ridge[0].x, _ridge[1].x) - 6.0, _ridge[0].y - 2.0)
	var hi := Vector2(maxf(_ridge[0].x, _ridge[1].x) + float(c.reach), _ridge[1].y + float(c.reach) / float(c.past))
	var w := int((hi.x - lo.x) / GRID) + 1
	var h := int((hi.y - lo.y) / GRID) + 1
	var f := PackedFloat32Array()       # which terrace, and where on it
	var room := PackedFloat32Array()    # metres to where the hill stops being ours (the ridge, the mountain)
	var way := PackedFloat32Array()     # metres to the stair
	f.resize(w * h)
	room.resize(w * h)
	way.resize(w * h)
	for j in h:
		for i in w:
			var p := lo + Vector2(i, j) * GRID
			var k := j * w + i
			f[k] = lift(p) / s
			way[k] = off_stair(p)
			var e := p.x - _ridge_x(p.y) + 3.0
			var at := out(p)
			var cell := roundi((at.y + WorldData.SIZE * 0.5) / WorldData.STEP) * WorldData.RES + roundi((at.x + WorldData.SIZE * 0.5) / WorldData.STEP)
			room[k] = minf(e, (base + floorf(f[k]) * s - float(_natural.get(cell, 0.0))) * 2.0 - 0.5)
	var water := Shell.new()
	var bank := Shell.new()
	var tea := Shell.new()
	var field := float(c.field)
	for j in h - 1:
		for i in w - 1:
			var ks := [j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i]
			var least := minf(minf(f[ks[0]], f[ks[1]]), minf(f[ks[2]], f[ks[3]]))
			var most := maxf(maxf(f[ks[0]], f[ks[1]]), maxf(f[ks[2]], f[ks[3]]))
			if most < 1.0 or maxf(maxf(room[ks[0]], room[ks[1]]), maxf(room[ks[2]], room[ks[3]])) <= 0.0:
				continue
			var at := [lo + Vector2(i, j) * GRID, lo + Vector2(i + 1, j) * GRID, lo + Vector2(i + 1, j + 1) * GRID, lo + Vector2(i, j + 1) * GRID]
			for n in range(maxi(1, int(least)), int(most) + 1):
				var y := base + n * s
				if n >= int(c.rice[0]) and n <= int(c.rice[1]):
					var poly := []       # [where, terrace, room, way, cross bank]
					for q in 4:
						poly.append([at[q], f[ks[q]] - n, room[ks[q]], way[ks[q]], _off_cross(at[q].y, n, field)])
					poly = _clip(poly, 1, WET_FROM, 1.0)
					poly = _clip(poly, 1, WET_TO, -1.0)
					poly = _clip(poly, 2, 0.0, 1.0)
					poly = _clip(poly, 3, 1.35, 1.0)
					poly = _clip(poly, 4, 0.5, 1.0)
					for q in range(1, poly.size() - 1):
						for v: Vector2 in [poly[0][0], poly[q][0], poly[q + 1][0]]:
							water.v.append(_up(v, y + 0.07))
							water.n.append(Vector3.UP)
				var last := int(c.tea[1])
				if n <= last:
					_along(at, ks, f, room, way, n + BANK, y, bank, 0)
				if n >= int(c.tea[0]) and n <= last:
					for r: float in ROWS:
						_along(at, ks, f, room, way, n + r, y, tea, 1)
	for n in range(int(c.rice[0]), int(c.rice[1]) + 1):
		_cross(lo, w, h, f, room, way, n, base + n * s, field, bank)
	_got = {"water": water, "bank": bank, "tea": tea, "rice": _sow(lo, w, h, f, room, way), "stones": _stones()}


static func _up(p: Vector2, y: float) -> Vector3:
	var at := out(p)
	return Vector3(at.x, y, at.y)


## Metres to the nearest bank that runs up the slope, on this terrace.
static func _off_cross(z: float, n: int, field: float) -> float:
	var t := fposmod(z + 6.3 * n, field)
	return minf(t, field - t)


## The part of a polygon where one of its numbers is over (way 1) or under (way -1) a value.
static func _clip(poly: Array, what: int, value: float, side: float) -> Array:
	var kept := []
	for q in poly.size():
		var a: Array = poly[q]
		var b: Array = poly[(q + 1) % poly.size()]
		var da := (float(a[what]) - value) * side
		var db := (float(b[what]) - value) * side
		if da >= 0.0:
			kept.append(a)
		if da * db < 0.0:
			var t := da / (da - db)
			var m := [(a[0] as Vector2).lerp(b[0], t)]
			for e in range(1, a.size()):
				m.append(lerpf(a[e], b[e], t))
			kept.append(m)
	return kept


## [metres outwards, metres up] of what runs along a terrace: the bank at its edge, a tea hedge.
const BANK_SHAPE := [[1.05, -0.85], [0.55, 0.08], [0.26, 0.22], [-0.24, 0.22], [-0.62, -0.02]]
const TEA_SHAPE := [[0.60, -0.12], [0.68, 0.30], [0.50, 0.74], [0.18, 0.90], [-0.18, 0.90], [-0.50, 0.74], [-0.68, 0.30], [-0.60, -0.12]]

## Draws a shape along the line where the hill is `level` terraces high, as far as it crosses this cell.
func _along(at: Array, ks: Array, f: PackedFloat32Array, room: PackedFloat32Array, way: PackedFloat32Array, level: float, y: float, into: Shell, kind: int) -> void:
	var ends := []
	for q in 4:
		var a := f[ks[q]] - level
		var b := f[ks[(q + 1) % 4]] - level
		if (a < 0.0) != (b < 0.0):
			var t := a / (a - b)
			ends.append([(at[q] as Vector2).lerp(at[(q + 1) % 4], t), lerpf(room[ks[q]], room[ks[(q + 1) % 4]], t), lerpf(way[ks[q]], way[ks[(q + 1) % 4]], t)])
	if ends.size() < 2:
		return
	for pair in ends.size() / 2:
		_sweep(ends[pair * 2], ends[pair * 2 + 1], y, into, kind)


static func _downhill(p: Vector2) -> Vector2:
	var g := Vector2(lift(p + Vector2(0.4, 0)) - lift(p - Vector2(0.4, 0)), lift(p + Vector2(0, 0.4)) - lift(p - Vector2(0, 0.4)))
	return -g.normalized() if g.length() > 0.0001 else Vector2.RIGHT


## How big a hedge or a bank is here: it runs out before the stair and the mountain.
static func _size_at(e: Array, kind: int) -> float:
	return (smoothstep(0.0, 1.6, e[1]) * smoothstep(1.0, 1.9, e[2])) if kind == 1 else (smoothstep(0.0, 0.8, e[1]) * smoothstep(0.75, 1.2, e[2]))


## Twigs of young leaves all over a stretch of hedge, for when you stand beside it.
func _leaves(a: Array, b: Array, na: Vector2, nb: Vector2, ka: float, kb: float, y: float) -> void:
	var many := (a[0] as Vector2).distance_to(b[0]) * (20.0 if small else 44.0) + _over
	_over = fmod(many, 1.0)
	for i in int(many):
		var t := _dice.randf()
		var k := lerpf(ka, kb, t)
		if k < 0.25:
			continue
		var s := _dice.randf_range(0.6, TEA_SHAPE.size() - 1.6)
		var j := int(s)
		var o := lerpf(TEA_SHAPE[j][0], TEA_SHAPE[j + 1][0], s - j)
		var u := lerpf(TEA_SHAPE[j][1], TEA_SHAPE[j + 1][1], s - j)
		var where := (a[0] as Vector2).lerp(b[0], t)
		var way := na.lerp(nb, t).normalized()
		var spot := _up(where + way * o * lerpf(0.35, 1.0, k), y + u * k)
		var side := _up(where + way, 0.0) - _up(where, 0.0)
		var face := (side * o * 1.2 + Vector3.UP * maxf(u - 0.25, 0.1)).normalized()
		var x := face.cross(Vector3(_dice.randf() - 0.5, 0.2, _dice.randf() - 0.5)).normalized()
		var size := _dice.randf_range(0.75, 1.25)
		var key := Vector2i(floori(where.x / 26.0), floori(where.y / 26.0))
		(_twigs.get_or_add(key, []) as Array).append(Transform3D(Basis(x, face, x.cross(face)).scaled(Vector3.ONE * size), spot))


func _sweep(a: Array, b: Array, y: float, into: Shell, kind: int) -> void:
	var ka := _size_at(a, kind)
	var kb := _size_at(b, kind)
	if ka <= 0.0 and kb <= 0.0:
		return
	var na := _downhill(a[0])
	var nb := _downhill(b[0])
	var along := ((b[0] as Vector2) - (a[0] as Vector2))
	if along.cross(na) < 0.0:       # always the same way round, seen from outside
		var t: Array = a
		a = b
		b = t
		var tn := na
		na = nb
		nb = tn
		var tk := ka
		ka = kb
		kb = tk
	if kind == 1:
		_leaves(a, b, na, nb, ka, kb, y)
	var shape: Array = TEA_SHAPE if kind == 1 else BANK_SHAPE
	for i in shape.size() - 1:
		var p := []
		var ns := []
		for e: Array in [[a, na, ka, i], [b, nb, kb, i], [b, nb, kb, i + 1], [a, na, ka, i + 1]]:
			var o: float = shape[e[3]][0]
			var u: float = shape[e[3]][1]
			var where: Vector2 = e[0][0]
			if kind == 1:            # clipped by hand, not by a machine
				var lump := 1.0 + 0.10 * sin(where.x * 2.1 + e[3] * 1.7) * sin(where.y * 2.6 + e[3]) + 0.05 * sin(where.x * 6.3 + e[3] * 2.9 + where.y * 5.1)
				o *= lump
				u *= lump
			var on_plan := where + (e[1] as Vector2) * o * lerpf(0.35, 1.0, e[2])
			p.append(_up(on_plan, y + (u if u < 0.0 else u * float(e[2])) - (1.0 - float(e[2])) * 0.12))
			# A smooth normal from the shape's neighbours.
			var before: Array = shape[maxi(0, e[3] - 1)]
			var after: Array = shape[mini(shape.size() - 1, e[3] + 1)]
			var tan := Vector2(after[0] - before[0], after[1] - before[1]).normalized()
			var side := _up(where + (e[1] as Vector2), 0.0) - _up(where, 0.0)
			ns.append((side * tan.y + Vector3.UP * -tan.x).normalized())
		var order := [0, 1, 2, 0, 2, 3]
		if (Vector3(p[1]) - Vector3(p[0])).cross(Vector3(p[2]) - Vector3(p[0])).dot(ns[0]) > 0.0:
			order = [0, 2, 1, 0, 3, 2]
		for q: int in order:
			into.v.append(p[q])
			into.n.append(ns[q])
			if kind == 1:
				var rows: int = [i, i, i + 1, i + 1][q]
				var high: float = clampf(float(shape[rows][1]) / 0.9, 0.0, 1.0)
				into.c.append(Color(high, clampf(high + 0.12 * sin(p[q].x * 1.3) * sin(p[q].z * 1.7), 0.0, 1.0), high))


## The banks that run up the slope and part one paddy from the next.
func _cross(lo: Vector2, w: int, h: int, f: PackedFloat32Array, room: PackedFloat32Array, way: PackedFloat32Array, n: int, y: float, field: float, into: Shell) -> void:
	var z := lo.y + fposmod(-6.3 * n - lo.y, field)
	const SHAPE := [[-0.62, -0.05], [-0.22, 0.17], [0.22, 0.17], [0.62, -0.05]]
	while z < lo.y + (h - 1) * GRID:
		for i in w - 1:
			var ends := []
			for e in 2:
				var p := Vector2(lo.x + (i + e) * GRID, z)
				ends.append([p, _read(f, p, lo, w, h) - n, _read(room, p, lo, w, h), _read(way, p, lo, w, h)])
			var seg := ends
			for cut: Array in [[1, BANK, 1.0], [1, 0.74, -1.0], [2, 0.3, 1.0], [3, 1.0, 1.0]]:
				seg = _cut(seg, cut[0], cut[1], cut[2])
			if seg.size() < 2:
				continue
			for k in SHAPE.size() - 1:
				var q := []
				for e: Array in [[seg[0], k], [seg[1], k], [seg[1], k + 1], [seg[0], k + 1]]:
					q.append(_up((e[0][0] as Vector2) + Vector2(0, SHAPE[e[1]][0]), y + SHAPE[e[1]][1]))
				var nn := (Vector3(q[2]) - Vector3(q[0])).cross(Vector3(q[1]) - Vector3(q[0])).normalized()
				var order := [0, 1, 2, 0, 2, 3]
				if nn.y < 0.0:
					nn = -nn
					order = [0, 2, 1, 0, 3, 2]
				for v: int in order:
					into.v.append(q[v])
					into.n.append(nn)
		z += field


## The part of a line between two such points.
static func _cut(seg: Array, what: int, value: float, side: float) -> Array:
	if seg.size() < 2:
		return seg
	var da := (float(seg[0][what]) - value) * side
	var db := (float(seg[1][what]) - value) * side
	if da < 0.0 and db < 0.0:
		return []
	if da * db >= 0.0:
		return seg
	var t := da / (da - db)
	var m := [(seg[0][0] as Vector2).lerp(seg[1][0], t)]
	for e in range(1, seg[0].size()):
		m.append(lerpf(seg[0][e], seg[1][e], t))
	return [m, seg[1]] if da < 0.0 else [seg[0], m]


static func _read(a: PackedFloat32Array, p: Vector2, lo: Vector2, w: int, h: int) -> float:
	var g := (p - lo) / GRID
	var i := clampi(int(g.x), 0, w - 2)
	var j := clampi(int(g.y), 0, h - 2)
	var t := Vector2(clampf(g.x - i, 0.0, 1.0), clampf(g.y - j, 0.0, 1.0))
	return lerpf(lerpf(a[j * w + i], a[j * w + i + 1], t.x), lerpf(a[(j + 1) * w + i], a[(j + 1) * w + i + 1], t.x), t.y)


## Young rice, in rows, on six paddies of ten: a batch for each patch of 26 m.
func _sow(lo: Vector2, w: int, h: int, f: PackedFloat32Array, room: PackedFloat32Array, way: PackedFloat32Array) -> Dictionary:
	var c := config()
	var out_ := {}
	var g := RandomNumberGenerator.new()
	g.seed = 77
	var gap := 0.62 if small else 0.46
	var z := lo.y
	while z < lo.y + (h - 1) * GRID:
		var x := lo.x
		while x < lo.x + (w - 1) * GRID:
			var p := Vector2(x, z)
			x += gap
			var at := _read(f, p, lo, w, h)
			var n := int(at)
			if n < int(c.rice[0]) or n > int(c.rice[1]) or at - n < WET_FROM + 0.02 or at - n > WET_TO - 0.02:
				continue
			if hash(Vector2i(n, floori((z + 6.3 * n) / float(c.field)))) % 10 >= int(c.planted):
				continue
			if _off_cross(z, n, float(c.field)) < 0.8 or _read(room, p, lo, w, h) < 0.4 or _read(way, p, lo, w, h) < 1.7:
				continue
			var spot := _up(p + Vector2(g.randf_range(-0.07, 0.07), g.randf_range(-0.07, 0.07)), float(c.base) + n * float(c.step) + 0.05)
			var key := Vector2i(floori(p.x / 26.0), floori(p.y / 26.0))
			(out_.get_or_add(key, []) as Array).append(Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3.ONE * g.randf_range(0.8, 1.25)), spot))
		z += gap
	return out_


## The stair: a flat stone at every pace, closer together where it climbs.
func _stones() -> Array:
	var out_ := []
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var last := INF
	for i in _stair.size() - 1:
		var a := _stair[i]
		var b := _stair[i + 1]
		var long := a.distance_to(b)
		var t := 0.0
		while t < long:
			var p := a.lerp(b, t / long)
			var at := out(p)
			var y := data.terrain_height(at.x, at.y)
			var to := out(b) - out(a)
			var climbs := last != INF and absf(y - last) > 0.07
			out_.append(Transform3D(Basis(Vector3.UP, atan2(to.x, to.y) + g.randf_range(-0.06, 0.06)) * Basis.from_scale(Vector3(g.randf_range(1.35, 1.6), 0.24, 0.46 if climbs else 0.62)), Vector3(at.x, y - 0.03, at.y)))
			last = y
			t += 0.42 if climbs else 0.84
	return out_


# ---------- Drawing ----------

func _build() -> void:
	built = Node3D.new()
	add_child(built)
	_wet = ShaderMaterial.new()
	_wet.shader = preload("res://shaders/spatial_paddy.gdshader")
	_mirror()
	_mesh(_got.water, _wet, false)
	_mesh(_got.bank, Structures.tex_mat_any(["sparse_grass", "dirt_floor"], Color(1.0, 0.95, 0.66), 0.6, 1.0), true)
	var leaf := ShaderMaterial.new()
	leaf.shader = preload("res://shaders/spatial_tea_hedge.gdshader")
	_mesh(_got.tea, leaf, true)
	var tuft := _tuft()
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.46, 0.68, 0.16)
	green.vertex_color_use_as_albedo = true
	green.cull_mode = BaseMaterial3D.CULL_DISABLED
	green.roughness = 0.9
	for key: Vector2i in _got.rice:
		_many(tuft, green, _got.rice[key], 46.0 if small else 80.0, false)
	var fresh := green.duplicate() as StandardMaterial3D
	fresh.albedo_color = Color(0.44, 0.60, 0.20)
	for key: Vector2i in _twigs:
		_many(_twig(), fresh, _twigs[key], 40.0 if small else 70.0, false)
	_twigs = {}
	HouseKit._load()
	for slot: String in HouseKit._pieces["Slab"]:
		_many(HouseKit._pieces["Slab"][slot], HouseKit._material(slot), _got.stones, 0.0, true)
	_top()
	_got = {}


func _mesh(a: Shell, mat: Material, shadows: bool) -> void:
	if a.v.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = a.v
	arrays[Mesh.ARRAY_NORMAL] = a.n
	if not a.c.is_empty():
		arrays[Mesh.ARRAY_COLOR] = a.c
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and not small else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	built.add_child(mi)


func _many(mesh: Mesh, mat: Material, list: Array, reach: float, shadows: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	var mid := Vector3.ZERO
	for xf: Transform3D in list:
		mid += xf.origin / list.size()
	var room := AABB()
	for i in list.size():
		var xf: Transform3D = list[i]
		xf.origin -= mid
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, Color.WHITE)
		var one := xf * mesh.get_aabb()
		room = one if i == 0 else room.merge(one)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = room
	mi.material_override = mat
	mi.position = mid
	mi.visibility_range_end = reach
	mi.visibility_range_end_margin = 4.0 if reach > 0.0 else 0.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and not small else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	built.add_child(mi)


## A handful of seedlings: six blades, leaning out.
static func _tuft() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var way := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-way.z, 0, way.x) * 0.026
		var high := 0.34 + 0.08 * (i % 3)
		for v: Array in [[way * 0.02 - side, 0.55], [way * 0.02 + side, 0.55], [way * (0.10 + 0.03 * (i % 2)) + Vector3.UP * high, 1.25]]:
			st.set_color(Color(v[1], v[1], v[1]))
			st.set_normal((Vector3.UP + way * 0.4).normalized())
			st.add_vertex(v[0])
	return st.commit()


## A spray of young leaves, a hand wide, standing off the hedge every which way.
static func _twig() -> Mesh:
	if _twig_mesh:
		return _twig_mesh
	var g := RandomNumberGenerator.new()
	g.seed = 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var at := Vector3(g.randf_range(-0.13, 0.13), g.randf_range(-0.02, 0.02), g.randf_range(-0.13, 0.13))
		var a := g.randf() * TAU
		var way := Vector3(cos(a), g.randf_range(0.35, 1.3), sin(a)).normalized()
		var side := way.cross(Vector3.UP).normalized() * g.randf_range(0.013, 0.019)
		var long := g.randf_range(0.06, 0.095)
		var tone := g.randf_range(0.55, 1.15)
		for v: Array in [[at + way * long * 0.25 - side, tone * 0.8], [at + way * long * 0.25 + side, tone * 0.8], [at + way * long, tone]]:
			st.set_color(Color(v[1], v[1], v[1] * 0.8))
			st.set_normal((Vector3.UP + way * 0.5).normalized())
			st.add_vertex(v[0])
	_twig_mesh = st.commit()
	return _twig_mesh

static var _twig_mesh: Mesh


## Two benches and a lantern under the cherry tree (which Hanakawa plants), and the town below.
func _top() -> void:
	var c := config()
	var p := Vector2(c.top[0], c.top[1])
	for e: Array in [["Bench", Vector2(2.6, 1.5), 90.0], ["Bench", Vector2(2.6, -1.3), 90.0], ["StoneLantern", Vector2(2.0, 4.4), 0.0]]:
		var at := out(p + (e[1] as Vector2))
		var y := data.terrain_height(at.x, at.y)
		HouseKit.piece(e[0], built, Transform3D(Basis(Vector3.UP, float(c.yaw) + deg_to_rad(e[2])), Vector3(at.x, y, at.y)))
