class_name VermilionLake
extends Node3D
## Vermilion Lake (data/lake.json): Lantern Bay before the Vermilion Keep,
## opened out into three more basins (data/landmarks.json bay.lobes) - the
## lotus shallows to the north, Willow Lagoon to the east and the Deep Water
## to the south - with a natural shore, wading shallows and deep water.
##
## Dressing: Willow Isle with its willows and a little vermilion pavilion,
## the Moon Bridge over the northern narrows (high enough to row under) and
## the Willow Bridge out to the isle, reeds along the shallows, lily pads and
## lotus flowers, rocks, waterweed in the deep, fish that dart away from a
## swimmer, two skiffs at a jetty anyone may take (real boats: Fishing.Boat),
## morning mist, and on PC a reflection probe so the keep shows in the water.
##
## Under the Deep Water: the drowned Lantern Grotto. A dark arch on the lake
## floor (north side) leads into the old fishers' hall: fallen pillars, a
## lantern altar still burning, three inscriptions, waterweed, a chest, and a
## chimney in the roof (south side) that comes up inside a ring of rocks at
## the surface. It is a hidden discovery: nothing marks it on the map.

var cfg: Dictionary = {}
var data: WorldData
var world: Node
var level := -3.6
var lobes: Array = []
var mobile := false
var grotto_center := Vector3.ZERO
var grotto_floor := 0.0
var chest: Interactable
var skiffs: Array = []
var fish: FishSchool
var _mist: Array[MeshInstance3D] = []
var _check := 0.0
var _rng := RandomNumberGenerator.new()


func setup(w: Node, bay: Dictionary) -> void:
	world = w
	data = w.data
	mobile = w.lite
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/lake.json"))
	level = float(bay.level)
	lobes = Water.lobes_of(bay)
	_rng.seed = 4141
	_willow_isle()
	for b in cfg.bridges:
		_bridge(b)
	_jetty_and_skiffs()
	_shore_willows()
	_plants()
	_rocks()
	fish = FishSchool.new()
	add_child(fish)
	fish.setup(self, int(cfg.fish[1 if mobile else 0]), float(cfg.fish_flee_radius))
	_grotto()
	_mist_layer()
	if not mobile and not w.lite:
		# The keep's red halls and the hills, reflected in the still water.
		var probe := ReflectionProbe.new()
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.size = Vector3(220, 60, 200)
		probe.max_distance = 400.0
		probe.intensity = 1.0
		probe.enable_shadows = false
		add_child(probe)
		probe.global_position = Vector3(-60, level + 12.0, 150)


# ---------- Helpers ----------

func g(x: float, z: float) -> float:
	return data.height(x, z)


## Water depth (surface to ground) at a point; negative on dry land.
func depth(x: float, z: float) -> float:
	for c in lobes:
		if Vector2(x, z).distance_to(c[0]) < c[1]:
			return level - g(x, z)
	return -1.0


## First dry ground (just above the water) along a line from `from` in `dir`.
func shore_along(from: Vector2, dir: Vector2, max_d := 60.0) -> Vector2:
	var d := 0.0
	while d < max_d:
		var p := from + dir * d
		if g(p.x, p.y) > level + 0.25:
			return p
		d += 0.5
	return from + dir * max_d


func _stone() -> StandardMaterial3D:
	return Structures.tex_mat("rock_face_03", Color(0.78, 0.76, 0.72), 0.4)


func _mound(c: Vector2, r: float, above: float, mat: Material) -> float:
	var floor_y := g(c.x, c.y) - 0.5
	var top := level + above
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r * 1.8
	m.height = top - floor_y
	m.radial_segments = 24
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	add_child(mi)
	mi.global_position = Vector3(c.x, floor_y + m.height * 0.5, c.y)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = m.create_convex_shape()
	body.add_child(cs)
	body.set_meta("walkable", true)
	add_child(body)
	body.global_position = mi.global_position
	return top


# ---------- Willow Isle, bridges, the jetty ----------

func _willow_isle() -> void:
	var w: Dictionary = cfg.willow_isle
	var c := Vector2(w.center[0], w.center[1])
	var grass := Structures.tex_mat("rocky_trail", Color(0.55, 0.7, 0.4), 0.4)
	var top := _mound(c, float(w.radius), float(w.above), grass)
	for k in 2:
		var a := k * 2.6 + 0.4
		_willow(Vector3(c.x + cos(a) * 2.4, top, c.y + sin(a) * 2.4), 7.0 + k)
	# A small hexagonal pavilion: vermilion columns under a swept red roof.
	var red := Structures.plain(Color(0.62, 0.09, 0.06), 0.55)
	var tiles := Structures.plain(Color(0.25, 0.08, 0.06), 0.7)
	var p := Vector3(c.x - 0.6, top, c.y - 0.4)
	Structures.cyl(self, 1.9, 2.0, 0.3, p + Vector3(0, 0.15, 0), _stone(), Vector3.ZERO, true, 6)
	for k in 6:
		var a := k * TAU / 6.0
		Structures.cyl(self, 0.1, 0.12, 2.4, p + Vector3(cos(a) * 1.6, 1.5, sin(a) * 1.6), red, Vector3.ZERO, true, 8)
	Structures.cyl(self, 0.1, 2.5, 1.2, p + Vector3(0, 3.2, 0), tiles, Vector3.ZERO, false, 6)
	Structures.sphere(self, 0.18, p + Vector3(0, 3.9, 0), Structures.plain(Color(0.85, 0.65, 0.2), 0.3, 0.6))
	Structures.bench(self, p + Vector3(0, 0.3, 0.7), PI)


## An arched stone bridge: across the narrows (Moon Bridge) or out to Willow Isle.
func _bridge(b: Dictionary) -> void:
	var a: Vector2
	var e: Vector2
	if b.get("to_isle", false):
		var w: Dictionary = cfg.willow_isle
		var c := Vector2(w.center[0], w.center[1])
		a = c + Vector2(float(w.radius) - 0.6, 0.4)
		e = shore_along(c + Vector2(float(w.radius) + 1.0, 0.4), Vector2(1, 0)) + Vector2(1.5, 0)
	else:
		var z := float(b.across_z)
		var x0 := float(b.from_x)
		a = shore_along(Vector2(x0, z), Vector2(-1, 0)) + Vector2(-1.5, 0)
		e = shore_along(Vector2(x0, z), Vector2(1, 0)) + Vector2(1.5, 0)
	var ya := maxf(g(a.x, a.y), level + float(cfg.willow_isle.above) - 0.05)
	var ye := g(e.x, e.y)
	var rise := float(b.rise)
	var width := float(b.width)
	var stone := Structures.old_stone(Color(0.78, 0.76, 0.7))
	var n := maxi(8, int(a.distance_to(e) / 1.4))
	var prev := Vector3(a.x, ya, a.y)
	for i in range(1, n + 1):
		var t := float(i) / n
		var q := a.lerp(e, t)
		var y := lerpf(ya, ye, t) + sin(t * PI) * rise
		var cur := Vector3(q.x, y, q.y)
		var mid := (prev + cur) * 0.5
		var d := cur - prev
		var yaw := atan2(d.x, d.z)
		var pitch := -atan2(d.y, Vector2(d.x, d.z).length())
		var len := d.length() + 0.08
		var rot := Vector3(pitch, yaw, 0)
		Structures.box(self, Vector3(width, 0.35, len), mid + Vector3(0, -0.12, 0), stone, rot)
		var col := Structures.collider(self, Vector3(width, 0.3, len), mid + Vector3(0, -0.1, 0), rot)
		col.set_meta("walkable", true)
		var side := Basis(Vector3.UP, yaw) * Vector3(width * 0.5 - 0.1, 0, 0)
		for s in [-1.0, 1.0]:
			Structures.box(self, Vector3(0.18, 0.5, len), mid + side * s + Vector3(0, 0.3, 0), stone, rot)
			Structures.collider(self, Vector3(0.2, 1.0, len), mid + side * s + Vector3(0, 0.5, 0), rot)
		prev = cur
	# Piers under the arch's ends.
	for p in [a.lerp(e, 0.12), a.lerp(e, 0.88)]:
		var top := lerpf(ya, ye, 0.12) + sin(0.12 * PI) * rise - 0.3
		var bot := g(p.x, p.y) - 0.3
		Structures.box(self, Vector3(width * 0.8, top - bot, 1.0), Vector3(p.x, (top + bot) * 0.5, p.y), stone, Vector3(0, atan2(e.x - a.x, e.y - a.y), 0))


func _jetty_and_skiffs() -> void:
	var j: Dictionary = cfg.jetty
	var a := Vector2(j.from[0], j.from[1])
	var b := Vector2(j.to[0], j.to[1])
	var plank := Structures.wood(Color(0.45, 0.32, 0.2))
	var deck := level + 0.75
	var mid := (a + b) * 0.5
	var len := a.distance_to(b)
	var yaw := atan2(b.x - a.x, b.y - a.y)
	Structures.box(self, Vector3(2.0, 0.2, len), Vector3(mid.x, deck, mid.y), plank, Vector3(0, yaw, 0))
	var col := Structures.collider(self, Vector3(2.0, 0.2, len), Vector3(mid.x, deck, mid.y), Vector3(0, yaw, 0))
	col.set_meta("walkable", true)
	for t in [0.0, 0.5, 1.0]:
		var p := a.lerp(b, t)
		for s in [-0.9, 0.9]:
			var off := Basis(Vector3.UP, yaw) * Vector3(s, 0, 0)
			Structures.cyl(self, 0.1, 0.1, 3.0, Vector3(p.x, deck - 1.4, p.y) + off, plank)
	var sign := Structures.label(self, "Skiffs: take one, bring her back", Vector3(a.x, deck + 1.6, a.y), 36)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var fishing: Fishing = world.expansion.fishing if world.expansion else null
	if fishing == null:
		return
	for s in cfg.moored_skiffs:
		var bt := Fishing.Boat.new()
		bt.fishing = fishing
		fishing.add_child(bt)
		bt.place(Vector3(s[0], 0, s[1]), float(s[2]))
		skiffs.append(bt)


# ---------- Trees, plants, rocks ----------

## A weeping willow: a leaning trunk and long green curtains hanging to the water.
func _willow(at: Vector3, h: float) -> void:
	var bark := Props.bark_material()
	var leaf := Props.leaf_material(Color(0.16, 0.27, 0.09), Color(0.34, 0.47, 0.17))
	var lean := Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12))
	Structures.cyl(self, 0.2, 0.42, h * 0.55, at + Vector3(0, h * 0.27, 0), bark, lean, true, 10)
	var crown := at + Vector3(lean.z * h * 0.5, h * 0.62, -lean.x * h * 0.5)
	Structures.sphere(self, h * 0.26, crown, leaf, Vector3(1.0, 0.42, 1.0))
	# Long, thin trailing curtains in two rings, swaying a little apart.
	var strand := CylinderMesh.new()
	strand.top_radius = 0.13
	strand.bottom_radius = 0.025
	strand.height = h * 0.55
	strand.radial_segments = 4
	strand.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = strand
	var n := 44 if not mobile else 20
	mm.instance_count = n
	for i in n:
		var a := i * TAU / (n * 0.5) + _rng.randf_range(-0.12, 0.12) + (0.3 if i % 2 else 0.0)
		var r := h * (0.3 if i % 2 == 0 else 0.2) * _rng.randf_range(0.85, 1.1)
		var len := _rng.randf_range(0.75, 1.1)
		var p := crown + Vector3(cos(a) * r, -h * 0.27 * len, sin(a) * r)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), 0.08).scaled(Vector3(1, len, 1)), p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = leaf
	add_child(mmi)


## Willows along the shore, where the ground is just above the water.
func _shore_willows() -> void:
	var placed := 0
	var tries := 0
	while placed < int(cfg.willows) and tries < 400:
		tries += 1
		var c: Array = lobes[_rng.randi() % lobes.size()]
		var a := _rng.randf() * TAU
		var p: Vector2 = shore_along(c[0], Vector2(cos(a), sin(a)), c[1] * 1.3) + Vector2(cos(a), sin(a)) * 2.5
		var h := g(p.x, p.y)
		if h < level + 0.3 or h > level + 3.0 or p.x < -84.0 or data.on_path(p.x, p.y) > 0.3:
			continue   # the keep's side, roads
		_willow(Vector3(p.x, h - 0.1, p.y), _rng.randf_range(6.5, 9.0))
		placed += 1


## Reeds in the shallows, lily pads and lotus on the calm water, waterweed in the deep.
func _plants() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in lobes:
		lo = lo.min(c[0] - Vector2.ONE * c[1])
		hi = hi.max(c[0] + Vector2.ONE * c[1])
	var k := 1 if mobile else 0
	var reeds := _scatter(int(cfg.reeds[k]), lo, hi, 0.05, 0.9)
	var reed := CylinderMesh.new()
	reed.top_radius = 0.006
	reed.bottom_radius = 0.025
	reed.height = 1.7
	reed.radial_segments = 4
	reed.rings = 1
	_multi(reed, reeds, Structures.plain(Color(0.42, 0.5, 0.22), 0.9), func(p: Vector2) -> Transform3D:
		var s := _rng.randf_range(0.7, 1.25)
		return Transform3D(Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.18)).scaled(Vector3(1, s, 1)), Vector3(p.x, g(p.x, p.y) + 0.85 * s, p.y)))
	var pads := _scatter(int(cfg.lily_pads[k]), lo, hi, 0.35, 2.2, true)
	var pad := CylinderMesh.new()
	pad.top_radius = 0.38
	pad.bottom_radius = 0.38
	pad.height = 0.02
	pad.radial_segments = 10
	pad.rings = 1
	_multi(pad, pads, Structures.plain(Color(0.2, 0.42, 0.16), 0.6), func(p: Vector2) -> Transform3D:
		var s := _rng.randf_range(0.6, 1.3)
		return Transform3D(Basis().scaled(Vector3(s, 1, s)), Vector3(p.x, level + 0.03, p.y)))
	var lotus := pads.slice(0, int(cfg.lotus[k]))
	var bloom := SphereMesh.new()
	bloom.radius = 0.16
	bloom.height = 0.22
	bloom.radial_segments = 8
	bloom.rings = 4
	_multi(bloom, lotus, Structures.plain(Color(0.95, 0.6, 0.72), 0.5), func(p: Vector2) -> Transform3D:
		return Transform3D(Basis(), Vector3(p.x + 0.1, level + 0.12, p.y)))
	var weed := _scatter(int(cfg.kelp[k]), lo, hi, 2.5, 30.0)
	var strand := BoxMesh.new()
	strand.size = Vector3(0.12, 2.2, 0.02)
	_multi(strand, weed, Structures.plain(Color(0.16, 0.32, 0.18), 0.9), func(p: Vector2) -> Transform3D:
		var s := _rng.randf_range(0.6, 1.4)
		return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1, s, 1)), Vector3(p.x, g(p.x, p.y) + 1.1 * s, p.y)))


## Random points over the lake where the water is `lo_d`..`hi_d` deep.
func _scatter(n: int, lo: Vector2, hi: Vector2, lo_d: float, hi_d: float, calm := false) -> Array:
	var out := []
	var tries := 0
	while out.size() < n and tries < n * 40:
		tries += 1
		var p := Vector2(_rng.randf_range(lo.x, hi.x), _rng.randf_range(lo.y, hi.y))
		var d := depth(p.x, p.y)
		if d < lo_d or d > hi_d:
			continue
		if calm and Vector2(p.x + 50, p.y - 145).length() < 22.0:
			continue   # lilies keep to the quiet water, away from the pier and the boats
		out.append(p)
	return out


func _multi(mesh: Mesh, pts: Array, mat: Material, xf: Callable) -> void:
	if pts.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, xf.call(pts[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _rocks() -> void:
	var n := int(cfg.rocks[1 if mobile else 0])
	var mat := Props.rock_material()
	var pts := []
	for c in lobes:
		for i in n / lobes.size():
			var a := _rng.randf() * TAU
			var p: Vector2 = shore_along(c[0], Vector2(cos(a), sin(a)), c[1] * 1.3) - Vector2(cos(a), sin(a)) * _rng.randf_range(-1.0, 4.0)
			pts.append(p)
	for p in pts:
		var mi := MeshInstance3D.new()
		mi.mesh = Props.make_rock(_rng)
		mi.material_override = mat
		add_child(mi)
		var s := _rng.randf_range(0.5, 1.4)
		mi.scale = Vector3(s, s * 0.7, s)
		mi.global_position = Vector3(p.x, g(p.x, p.y) - 0.1, p.y)
		mi.rotation.y = _rng.randf() * TAU


# ---------- The drowned Lantern Grotto ----------

func _grotto() -> void:
	var gc: Dictionary = cfg.grotto
	var c := Vector2(gc.center[0], gc.center[1])
	var r := float(gc.radius)
	grotto_floor = g(c.x, c.y)
	grotto_center = Vector3(c.x, grotto_floor, c.y)
	var roof := level - float(gc.roof_below_surface)
	var rock := _stone()
	var dark := Structures.tex_mat("rock_face_03", Color(0.45, 0.5, 0.52), 0.4)
	var root := Node3D.new()
	root.name = "LanternGrotto"
	add_child(root)
	# Walls: a ring of rock with a gap facing north (the way in).
	var segs := 16
	for k in segs:
		var a := k * TAU / segs
		var dir := Vector2(cos(a), sin(a))
		if dir.dot(Vector2(0, -1)) > 0.93:
			continue   # the entrance
		var p := c + dir * r
		var base := g(p.x, p.y) - 0.6
		var h := roof - base + 0.4
		Structures.box(root, Vector3(2.9, h, 1.4), Vector3(p.x, base + h * 0.5, p.y), dark, Vector3(0, -a + PI * 0.5, 0), true)
	# Roof: stone slabs over the hall, leaving the chimney open.
	var ch := c + Vector2(gc.chimney[0], gc.chimney[1])
	for i in range(-5, 6):
		for j in range(-5, 6):
			var p := c + Vector2(i, j) * 1.4
			if p.distance_to(c) > r + 0.6 or p.distance_to(ch) < 1.4:
				continue
			Structures.box(root, Vector3(1.5, 0.9, 1.5), Vector3(p.x, roof + 0.45, p.y), dark, Vector3.ZERO, true)
	# The chimney: up through the roof to a ring of rocks at the surface (open on its south side).
	for k in 7:
		var a := k * TAU / 8.0 - PI * 0.5
		var p := ch + Vector2(cos(a), sin(a)) * 1.6
		Structures.box(root, Vector3(1.2, level + 0.7 - roof, 1.2), Vector3(p.x, (roof + level + 0.7) * 0.5, p.y), rock, Vector3(0, a, 0), true)
	# The entrance arch, with a faint light that a diver can see.
	var door := c + Vector2(0, -r)
	for s in [-1.0, 1.0]:
		Structures.pillar(root, Vector3(door.x + s * 1.5, g(door.x + s * 1.5, door.y), door.y), roof - grotto_floor - 1.2, 0.4)
	Structures.box(root, Vector3(4.0, 0.6, 0.8), Vector3(door.x, roof - 0.4, door.y), Structures.old_stone(Color(0.6, 0.62, 0.6)))
	var amber := Structures.glow_mat(Color(1.0, 0.62, 0.28), 3.0)
	for s in [-1.0, 1.0]:
		var l := Structures.sphere(root, 0.14, Vector3(door.x + s * 1.5, roof - 1.0, door.y - 0.5), amber)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Inside: a flagstone floor, fallen pillars, the lantern altar, waterweed.
	Structures.box(root, Vector3(r * 1.7, 0.25, r * 1.7), grotto_center + Vector3(0, 0.05, 0), Structures.old_stone(Color(0.5, 0.55, 0.52)))
	Structures.pillar(root, grotto_center + Vector3(-3.2, 0.2, -1.5), 3.6, 0.42, true)
	Structures.pillar(root, grotto_center + Vector3(3.4, 0.2, -0.8), 2.2, 0.42, true)
	Structures.cyl(root, 0.4, 0.42, 3.0, grotto_center + Vector3(1.0, 0.6, 2.6), Structures.old_stone(), Vector3(PI * 0.5, 0.7, 0), true, 10)
	var altar := grotto_center + Vector3(0, 0.2, 2.2)
	Structures.box(root, Vector3(2.2, 1.0, 0.9), altar + Vector3(0, 0.5, 0), Structures.old_stone(Color(0.55, 0.58, 0.56)), Vector3.ZERO, true)
	for k in 4:
		var lp := altar + Vector3(-0.75 + k * 0.5, 1.15, 0)
		Structures.cyl(root, 0.1, 0.12, 0.3, lp, Structures.plain(Color(0.25, 0.4, 0.3), 0.4, 0.6))
		var flame := Structures.sphere(root, 0.09, lp + Vector3(0, 0.08, 0), Structures.glow_mat(Color(0.55, 1.0, 0.75) if k % 2 == 0 else Color(1.0, 0.7, 0.35), 3.5))
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.95, 0.8)
	light.light_energy = float(gc.light_energy)
	light.omni_range = r * 1.8
	light.shadow_enabled = false
	root.add_child(light)
	light.global_position = altar + Vector3(0, 2.0, -0.5)
	var weed := BoxMesh.new()
	weed.size = Vector3(0.1, 1.8, 0.02)
	var wm := Structures.plain(Color(0.14, 0.3, 0.2), 0.9)
	for k in 14:
		var a := k * TAU / 14.0 + 0.2
		var p := c + Vector2(cos(a), sin(a)) * _rng.randf_range(r * 0.55, r * 0.85)
		var mi := MeshInstance3D.new()
		mi.mesh = weed
		mi.material_override = wm
		root.add_child(mi)
		mi.global_position = Vector3(p.x, g(p.x, p.y) + 0.9, p.y)
		mi.rotation.y = a
	# The fishers' story, cut into three stones round the hall.
	var story: Story = world.story
	var spots := [[-4.3, 1.5, PI * 0.5], [4.3, 1.8, -PI * 0.5], [-2.4, -3.8, 0.0]]
	for i in gc.inscriptions.size():
		var ins: Array = gc.inscriptions[i]
		var s: Array = spots[i]
		var at := grotto_center + Vector3(s[0], 0.15, s[1])
		Structures.tablet(root, at, s[2], Color(0.5, 0.95, 0.8))
		var it := Interactable.new("Read the inscription", 2.4, func(_n: Interactable) -> void:
			if story:
				story.open({"speaker": "", "lines": [ins[1]], "lore": ins[0]}))
		root.add_child(it)
		it.global_position = at + Basis(Vector3.UP, s[2]) * Vector3(0, 0.8, 0.9)
	# The chest the keeper left for whoever came looking.
	var cpos := grotto_center + Vector3(2.6, 0.2, 2.4)
	Structures.box(root, Vector3(1.0, 0.6, 0.6), cpos + Vector3(0, 0.3, 0), Structures.wood(Color(0.3, 0.22, 0.14)), Vector3(0, -0.4, 0), true)
	Structures.box(root, Vector3(1.04, 0.08, 0.64), cpos + Vector3(0, 0.55, 0), Structures.plain(Color(0.4, 0.5, 0.35), 0.4, 0.7), Vector3(0, -0.4, 0))
	chest = Interactable.new("Open the drowned chest", 2.2, func(n: Interactable) -> void: open_chest(n))
	root.add_child(chest)
	chest.global_position = cpos + Vector3(0, 0.6, 0)
	chest.enabled = not world.state.has_flag("grotto_depths_chest")


## The keeper's chest: coins, the drowned lantern and a starsteel ingot (once).
func open_chest(n: Interactable) -> void:
	var st: GameState = world.state
	if st.has_flag("grotto_depths_chest"):
		return
	st.set_flag("grotto_depths_chest")
	n.enabled = false
	var rw: Dictionary = cfg.grotto.reward
	st.add_coins(int(rw.coins))
	st.add_xp(int(rw.xp))
	for id in rw.items:
		st.add_item(id, int(rw.items[id]))
	if world.story:
		world.story.open({"speaker": "", "lines": ["The lid comes up in a cloud of silt. Inside, wrapped in oilcloth that has kept out the lake for longer than Brickton has stood: coins, an ingot of starsteel, and a fisher's lantern of green bronze that still holds a little light."]})


# ---------- Mist ----------

func _mist_layer() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = Water._puff()
	mat.albedo_color = Color(0.9, 0.92, 0.95, 0.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	var n := 10 if not mobile else 5
	for i in n:
		var c: Array = lobes[i % lobes.size()]
		var q := QuadMesh.new()
		q.size = Vector2(c[1] * 1.3, c[1] * 1.3)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var off: Vector2 = Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4)) * float(c[1])
		mi.global_position = Vector3(c[0].x + off.x, level + 0.6 + i * 0.12, c[0].y + off.y)
		mi.rotation.x = -PI * 0.5
		_mist.append(mi)


## Mist over the water at dawn (and in fog): how thick, 0..1.
func mist_amount(hour: float, fog: float) -> float:
	var h: Array = cfg.mist_hours
	var dawn := smoothstep(float(h[0]), float(h[0]) + 1.0, hour) * (1.0 - smoothstep(float(h[1]) - 1.5, float(h[1]), hour))
	return clampf(maxf(dawn, fog), 0.0, 1.0)


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or _mist.is_empty():
		return
	_check = 0.5
	var fog := 0.0
	if world.weather:
		fog = clampf(float(world.weather.current().get("fog", 0.0)) / 0.006, 0.0, 1.0)
	var a := mist_amount(Villager.hour, fog) * 0.45
	(_mist[0].material_override as StandardMaterial3D).albedo_color.a = a
	for m in _mist:
		m.visible = a > 0.01


## Fish under the lake: a few small schools that circle, and dart off when a swimmer comes near.
class FishSchool:
	extends MultiMeshInstance3D
	var lake: VermilionLake
	var fish: Array = []      # [pos, heading, centre, radius, speed, y]
	var flee := 4.5
	var _t := 0.0

	func setup(l: VermilionLake, n: int, flee_radius: float) -> void:
		lake = l
		flee = flee_radius
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process
		var m := BoxMesh.new()
		m.size = Vector3(0.08, 0.12, 0.42)
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = m
		multimesh.instance_count = n
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.4
		mat.metallic = 0.3
		material_override = mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top_level = true
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for i in n:
			var c: Array = l.lobes[i % l.lobes.size()]
			var centre: Vector2 = c[0] + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * c[1]
			var d := maxf(0.8, l.depth(centre.x, centre.y))
			var y := l.level - rng.randf_range(0.4, minf(d - 0.3, 3.0))
			fish.append([centre + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), rng.randf() * TAU, centre, rng.randf_range(3.0, 7.0), rng.randf_range(0.6, 1.2), y])
			multimesh.set_instance_color(i, Color(1.0, 0.45, 0.15) if i % 4 == 0 else Color(0.75, 0.78, 0.72))

	func _process(delta: float) -> void:
		var p: Player = lake.world.player
		if p == null or p.global_position.distance_to(Vector3(-45, lake.level, 150)) > 120.0:
			return   # nobody near the lake: the fish keep still (and cost nothing)
		_t += delta
		var me := Vector2(p.global_position.x, p.global_position.z)
		var under := p.swim_state != "dry"
		for i in fish.size():
			var f: Array = fish[i]
			var pos: Vector2 = f[0]
			var head: float = f[1]
			var to_c: Vector2 = f[2] - pos
			# Circle round the school's centre, turning back when they stray.
			var want := atan2(to_c.y, to_c.x) + PI * 0.5 if to_c.length() < f[3] else atan2(to_c.y, to_c.x)
			var spd: float = f[4]
			if under and pos.distance_to(me) < flee and absf(p.global_position.y - f[5]) < 3.0:
				var away := pos - me
				want = atan2(away.y, away.x)
				spd *= 4.0
			head = lerp_angle(head, want, clampf(delta * 1.5, 0.0, 1.0))
			var nxt := pos + Vector2(cos(head), sin(head)) * spd * delta
			if lake.depth(nxt.x, nxt.y) < 0.6:
				head += PI * 0.7   # shallows ahead: turn away
			else:
				pos = nxt
			f[0] = pos
			f[1] = head
			var bob := sin(_t * 2.0 + i) * 0.05
			multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -head + PI * 0.5).rotated(Vector3.UP, sin(_t * 9.0 + i) * 0.12), Vector3(pos.x, f[5] + bob, pos.y)))
