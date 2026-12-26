class_name WeighingCourt
extends Node3D
## What stands and moves in the Weighing Court of Kesargarh and its treasury (the walls are a BlenderSite,
## tools/blender/weighing_court.py): the great scales, the fire baskets, and the three hundred whom the treasurer has
## paid for, in rows on the steps, each with a paper tag. ActThree builds it when you come near and says what is so.
##
## place(x, y) is the court's own ground: the scales in the middle, the fort towards -y, the treasury towards +y.

const TIP := 4.6              ## from the middle of the beam to where a pan hangs
const HANG := 7.45            ## how high the beam is
const PAN := 5.55             ## how far under its hook a pan's bottom is
## Where the fire baskets are (Zeenat has seen to it that there are eight).
const FIRES := [[-9.6, -3.6], [9.6, -3.6], [-9.6, 5.4], [9.6, 5.4], [-4.0, -10.6], [4.0, -10.6], [-14.4, 0.8], [14.4, 0.8]]
const HEAR := 60.0

var site: BlenderSite
var player: Player
var audio: Node
## The beam: -1 (the pan on -x is down) .. 1.
var lean := 0.0
var lean_to := 0.55
var _swing := 0.0
var _beam: Node3D
var _pans: Array[Node3D] = []
var _iron: AnimatableBody3D
var fires: Array = []         # {"node", "at", "flames", "light", "lit", "size"}
var hoard: Node3D
var _rows: Array = []         # [Transform3D, which of the twelve]
var _near := {}               # row -> MeshInstance3D: the few next to you, in full
var _mm: Array[MultiMeshInstance3D] = []
var _look := 0.0
var few := false
var _tag_mm: MultiMeshInstance3D
var _woken := false

## Somebody has rubbed his hand for luck.
signal rubbed


static func make(under: Node, s: BlenderSite, p: Player, sounds: Node, mobile: bool) -> WeighingCourt:
	var c := WeighingCourt.new()
	c.site = s
	c.player = p
	c.audio = sounds
	c.few = mobile
	under.add_child(c)
	c.global_transform = s.global_transform
	c._scales()
	for f: Array in FIRES:
		c._basket(f[0], f[1])
	return c


## A place in the court, in the world.
func place(x: float, y: float, h := 0.07) -> Vector3:
	return global_transform * Vector3(x, h, -y)


## Which way it is there: 0 looks at the treasury.
func facing(degrees: float) -> float:
	return deg_to_rad(degrees) + global_rotation.y + PI


# ---------- The scales ----------

func _scales() -> void:
	var m: Node3D = (load("res://assets/sites/great_scales.glb") as PackedScene).instantiate()
	Sandstone.dress(m)
	add_child(m)
	_beam = m.find_child("*Beam*", true, false)
	_beam.position = Vector3(0, HANG, 0)
	var pan: MeshInstance3D = m.find_child("*Pan*", true, false)
	for q in 2:
		var p := Node3D.new()
		m.add_child(p)
		var mi := MeshInstance3D.new()
		mi.mesh = pan.mesh
		for s in pan.mesh.get_surface_count():
			mi.set_surface_override_material(s, pan.get_surface_override_material(s))
		p.add_child(mi)
		_pans.append(p)
	pan.queue_free()
	Structures.collider(m, Vector3(1.0, 6.0, 1.0), Vector3(0, 3.0, 0))
	_gold_in(_pans[1])
	# In the other: what the king sits on.
	var red := Structures.plain(Color(0.46, 0.05, 0.06), 0.85)
	var seat := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.62
	c.bottom_radius = 0.70
	c.height = 0.24
	c.radial_segments = 24
	seat.mesh = c
	seat.material_override = red
	seat.position = Vector3(0, -PAN + 0.02, 0)
	_pans[0].add_child(seat)
	_weigh(0.0)


## Coins and bars, in a heap.
func _gold_in(pan: Node3D) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 11
	var gold := Gilded.material(null, {"level": 100.0})
	for kind in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if kind == 0:
			var c := CylinderMesh.new()
			c.top_radius = 0.045
			c.bottom_radius = 0.045
			c.height = 0.012
			c.radial_segments = 10
			c.rings = 0
			mm.mesh = c
		else:
			var b := BoxMesh.new()
			b.size = Vector3(0.26, 0.075, 0.11)
			mm.mesh = b
		mm.instance_count = 420 if kind == 0 else 34
		for i in mm.instance_count:
			var a := g.randf() * TAU
			var r := 1.02 * sqrt(g.randf()) * (1.0 if kind == 0 else 0.62)
			var top := 0.62 * maxf(0.0, 1.0 - pow(r / 1.08, 1.5))
			var y := -PAN - 0.06 + top * (0.80 + 0.2 * g.randf()) + 0.03
			var tilt := Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), -0.5 * r + g.randf_range(-0.25, 0.25)) * Basis(Vector3.UP, g.randf() * TAU)
			mm.set_instance_transform(i, Transform3D(tilt, Vector3(cos(a) * r, y, sin(a) * r)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = gold
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 45.0
		pan.add_child(mi)
	var heap := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.04
	s.height = 1.24
	s.radial_segments = 24
	s.rings = 10
	s.is_hemisphere = true
	heap.mesh = s
	heap.material_override = gold
	heap.scale = Vector3(1, 0.92, 1)
	heap.position = Vector3(0, -PAN - 0.10, 0)
	pan.add_child(heap)


func _weigh(delta: float) -> void:
	_swing += (lean_to - lean) * delta * 7.0
	_swing *= exp(-1.1 * delta)
	lean += _swing * delta
	var a := lean * 0.20
	_beam.rotation.z = -a
	for q in 2:
		var s := -1.0 if q == 0 else 1.0
		var end := Vector3(0, HANG, 0) + Basis(Vector3.BACK, -a) * Vector3(TIP * s, -0.10, 0)
		_pans[q].position = end
		_pans[q].rotation.z = _swing * 0.10 + 0.006 * sin(Time.get_ticks_msec() * 0.0009 + q)


## Where somebody in the king's pan stands.
func in_pan(q := 0) -> Vector3:
	return _pans[q].global_transform * Vector3(0, -PAN + 0.14, 0)


# ---------- The fire baskets ----------

func _basket(x: float, y: float) -> void:
	var n: Node3D = (load("res://assets/sites/fire_basket.glb") as PackedScene).instantiate()
	Sandstone.dress(n)
	add_child(n)
	n.position = Vector3(x, 0.07, -y)
	n.rotation.y = x * 1.7
	Structures.collider(n, Vector3(0.9, 1.4, 0.9), Vector3(0, 0.7, 0))
	var f := {"node": n, "at": n.global_position, "flames": [], "lit": true, "size": 1.0, "home": n.position}
	for e: Array in [[Vector3(0, 1.10, 0), 1.25], [Vector3(0.20, 1.08, 0.10), 0.85], [Vector3(-0.17, 1.08, -0.14), 0.8]]:
		var fl := Structures.flame(n, e[0], e[1])
		f.flames.append([fl, e[1]])
	f["light"] = Structures.flame_light(n, Vector3(0, 1.9, 0), Color(1.0, 0.58, 0.24), 1.7, 9.0)
	fires.append(f)


func set_fire(i: int, lit: bool) -> void:
	fires[i].lit = lit


## The basket nearest to somewhere that burns (-1: none within reach).
func fire_near(at: Vector3, reach: float) -> int:
	var best := -1
	var d := reach
	for i in fires.size():
		var q: float = ((fires[i].node.global_position - at) * Vector3(1, 0, 1)).length()
		if fires[i].lit and q < d:
			d = q
			best = i
	return best


func _burn(delta: float) -> void:
	for f: Dictionary in fires:
		f.size = move_toward(f.size, 1.0 if f.lit else 0.0, delta * (0.8 if f.lit else 2.5))
		for e: Array in f.flames:
			e[0].scale = Vector3.ONE * maxf(0.001, float(e[1]) * f.size)
			e[0].visible = f.size > 0.02
		f.light.visible = f.size > 0.05
		f.light.light_energy = 1.7 * f.size * (0.9 + 0.1 * sin(Time.get_ticks_msec() * 0.013 + f.home.x))


# ---------- The three hundred ----------

const DEEP := 2.0
const RISE := 0.55

func fill(full: bool) -> void:
	if full == (hoard != null):
		return
	if not full:
		hoard.queue_free()
		hoard = null
		_mm.clear()
		_near.clear()
		return
	hoard = Node3D.new()
	add_child(hoard)
	_woken = false
	_rows.clear()
	var g := RandomNumberGenerator.new()
	g.seed = 300
	for q: float in [-1.0, 1.0]:
		for i in 4:
			for r in (1 if few else 2):
				var x := 15.0 - DEEP * (4 - i) + (1.0 if few else 0.50 + 0.98 * r)
				var y := 20.7 + 0.24 * (i % 2) + 0.2 * r
				while y < 35.3:
					var yaw := (-PI * 0.5 if q > 0.0 else PI * 0.5) + g.randfn(0.0, 0.32)
					var t := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * g.randf_range(0.95, 1.05)), Vector3(q * (x + g.randf_range(-0.10, 0.10)), 0.62 + RISE * (i + 1), -y))
					_rows.append([t, g.randi() % 12])
					y += g.randf_range(0.88, 1.06)
	var gold := Gilded.material(null, {"painted": 1.0})
	var far: Node3D = (load("res://assets/statues/paid_far.glb") as PackedScene).instantiate()
	for k in 12:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (far.find_child("Paid%d" % k, true, false) as MeshInstance3D).mesh
		var mine := _rows.filter(func(e: Array) -> bool: return e[1] == k)
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, mine[i][0])
			mine[i].append(i)                       # (its number among those)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = gold
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 75.0
		hoard.add_child(mi)
		_mm.append(mi)
	far.free()
	_tags()
	# Daylight by the two shafts, and the lamps: gold is nothing without a light on it.
	for e: Array in [[0.0, 7.0, 24.0, Color(1.0, 0.93, 0.80), 2.6, 15.0], [0.0, 7.0, 30.0, Color(1.0, 0.93, 0.80), 2.6, 15.0], [-8.2, 4.6, 27.0, Color(1.0, 0.70, 0.38), 1.6, 10.0], [8.2, 4.6, 27.0, Color(1.0, 0.70, 0.38), 1.6, 10.0]]:
		var l := Structures.flame_light(hoard, Vector3(e[0], e[1], -float(e[2])), e[3], e[4], e[5])
		l.omni_attenuation = 0.7
	for q in [-1.0, 1.0]:      # nobody climbs about among them
		Structures.collider(hoard, Vector3(8.0, 3.0, 16.0), Vector3(q * 11.1, 2.7, -28.0))


## On each a paper, on a thread, in the same neat hand: "Paid."
func _tags() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tag_mesh()
	mm.instance_count = _rows.size()
	for i in _rows.size():
		var t: Transform3D = _rows[i][0]
		var low: float = {6: 0.62, 4: 0.62, 9: 0.80, 10: 0.84}.get(_rows[i][1], 1.16)
		mm.set_instance_transform(i, t * Transform3D(Basis.from_euler(Vector3(-0.12, 0.2 * sin(i * 3.1), 0.15 * sin(i * 1.7))), Vector3(0.05, low, 0.27)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = tag_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	hoard.add_child(mi)
	_tag_mm = mi


static func tag_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.085, 0.13)
	return q


static func tag_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _paper()
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static var _paper_tex: ImageTexture

## A small paper with two lines of writing and a stamp on it.
static func _paper() -> ImageTexture:
	if _paper_tex:
		return _paper_tex
	var im := Image.create(40, 60, true, Image.FORMAT_RGB8)
	im.fill(Color(0.87, 0.80, 0.66))
	var g := RandomNumberGenerator.new()
	g.seed = 7
	for y in 60:
		for x in 40:
			im.set_pixel(x, y, im.get_pixel(x, y) * (0.94 + 0.08 * g.randf()))
	for line: Array in [[14, 6, 33], [22, 6, 27], [30, 6, 31]]:
		for x in range(line[1], line[2]):
			var y: int = line[0] + int(1.6 * sin(x * 1.9) + 1.1 * sin(x * 0.7))
			im.set_pixel(x, y, Color(0.12, 0.09, 0.10))
			im.set_pixel(x, y + 1, Color(0.25, 0.20, 0.19))
	for k in 60:
		var a := TAU * k / 60.0
		for r: float in [7.0, 7.7, 4.0]:
			im.set_pixel(clampi(int(27 + r * cos(a)), 0, 39), clampi(int(45 + r * sin(a)), 0, 59), Color(0.55, 0.12, 0.08))
	for x in range(18, 22):
		for y in range(3, 7):
			im.set_pixel(x, y, Color(0.3, 0.24, 0.18))
	im.generate_mipmaps()
	_paper_tex = ImageTexture.create_from_image(im)
	return _paper_tex


## Who it was that paid is settled: every thread lets go of its tag, the gold goes out of them from the top down, and they
## are three hundred people on some steps, wondering what they came in for.
func wake() -> void:
	if hoard == null or _woken:
		return
	_woken = true
	var mats := {}
	var all: Array = _near.values()
	all.append_array(_mm)
	for mi: GeometryInstance3D in all:
		if not mats.has(mi.material_override):
			mats[mi.material_override] = (mi.material_override as ShaderMaterial).duplicate()
		mi.material_override = mats[mi.material_override]
	var tw := hoard.create_tween()
	tw.tween_interval(0.5)
	tw.tween_method(func(k: float) -> void:
		for m: ShaderMaterial in mats.values():
			m.set_shader_parameter("alive", k), 0.0, 1.0, 2.0)
	var from: Array[Transform3D] = []
	var mm := _tag_mm.multimesh
	for i in mm.instance_count:
		from.append(mm.get_instance_transform(i))
	var fall := hoard.create_tween()
	fall.tween_method(func(q: float) -> void:
		for i in from.size():
			var k := clampf(q - 0.6 * fmod(i * 0.618, 1.0), 0.0, 1.0)
			if k <= 0.0:
				continue
			var t: Transform3D = from[i]
			var low: float = _rows[i][0].origin.y + 0.02
			var o := t.origin
			o.y = lerpf(o.y, low, k * k)
			o += Vector3(sin(i * 2.0 + k * 9.0), 0, cos(i * 3.0 + k * 8.0)) * 0.07 * sin(PI * k)
			mm.set_instance_transform(i, Transform3D(t.basis.slerp(Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, i * 1.0), k * k).orthonormalized(), o)), 0.0, 1.7, 1.9)


# ---------- The one who said "I do" and had it said for him ----------

var _statue: Node3D

## Jagat Soneri, for good, by the scales (if that is how it was settled).
func statue(there: bool) -> void:
	if there == (_statue != null):
		return
	if not there:
		_statue.queue_free()
		_statue = null
		return
	_statue = Node3D.new()
	add_child(_statue)
	_statue.position = Vector3(-1.7, 0.07, -3.4)
	_statue.rotation.y = deg_to_rad(10.0)
	var b := ExplorerBody.new()
	b.outfit = ActThree.PATCHED.duplicate(true)
	_statue.add_child(b)
	b.play("Hands_Behind", 0.0)
	b.anim.seek(0.5, true)
	(func() -> void:
		if is_instance_valid(b):
			Gilded.turn(b)).call_deferred()
	Structures.collider(_statue, Vector3(0.6, 1.8, 0.6), Vector3(0, 0.9, 0))
	var ask := Interactable.new("Rub his hand", 2.0, func(_i: Interactable) -> void: rubbed.emit())
	_statue.add_child(ask)
	ask.position.y = 1.1


## The few next to you are drawn in full.
func _closer() -> void:
	if hoard == null or player == null or _woken:
		return
	var me := to_local(player.camera.global_position if player.camera else player.global_position)
	var many := 4 if few else 10
	var close := []
	for i in _rows.size():
		var d: float = me.distance_squared_to(_rows[i][0].origin + Vector3.UP)
		if d < 64.0:
			close.append([d, i])
	close.sort()
	var want := {}
	for e: Array in close.slice(0, many):
		want[e[1]] = true
	for i: int in _near.keys():
		if not want.has(i):
			_near[i].queue_free()
			_near.erase(i)
			_mm[_rows[i][1]].multimesh.set_instance_transform(_rows[i][2], _rows[i][0])
	for i: int in want:
		if _near.has(i):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://assets/statues/paid_%d.res" % _rows[i][1])
		mi.material_override = Gilded.material(null, {"painted": 1.0})
		hoard.add_child(mi)
		mi.transform = _rows[i][0]
		_near[i] = mi
		_mm[_rows[i][1]].multimesh.set_instance_transform(_rows[i][2], (_rows[i][0] as Transform3D).scaled_local(Vector3.ONE * 0.001))


func _process(delta: float) -> void:
	if _beam == null:
		return
	_weigh(minf(delta, 0.05))
	_burn(delta)
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_closer()
