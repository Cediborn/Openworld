class_name BricktonFarm
extends Node3D
## Hollow Farm, on Brickton's western edge: a farmhouse and barn, a goat pen,
## a wheat field and a cabbage patch that grow day by day, and the family who
## work them by the clock. Behind it lies a wood with a wolves' den, and Elara
## Fenn's cottage by the trees.
##
## The farm is where cause meets effect. Something has driven the wolves out of
## the deep wood. First come the signs (howling, tracks, goats that will not go
## near the south fence); then one night, while you are elsewhere, they break
## in. In the morning the fence is down, goats are missing, the wheat is
## trampled and a trail leads into the trees. What you do about it (the quests
## "empty_pen" and "under_the_hill") decides how the farm and the wood live on.
## All of it is kept per save in RegionStore, realm western_crowns.
##
## The buildings and people are always there; fences, crops and props are laid
## out only while you are near (group "streamed", see RegionStreamer).

static var instance: BricktonFarm

const REALM := "western_crowns"

var cfg: Dictionary
var world: Node
var data: WorldData
var player: Player
var story: Story
var state: GameState
var hud: Hud
var quests: Quests
var sky: SkyCycle
var house: Cottage
var elara_home: Cottage
var people := {}            # id -> Villager
var place_of := {}          # id -> where the timetable has them
var fields: Array[Crops.Field] = []
var goats: Array[Creature] = []
var den_goats: Array[Creature] = []
var wolves: Array[Creature] = []
var wood_life: Array[Creature] = []
var animals: Array[Creature] = []
var _centre := Vector3.ZERO
const RADIUS := 170.0
var _dress: Node3D          # what is laid out only while you are near
var _barn_light: OmniLight3D      # what the open doors let in, by day
var _breach: Node3D         # the stretch of pen fence the wolves came through
var _signs: Node3D          # tracks and tufts after the raid
var _solid: StaticBody3D    # fences and walls (always there: wolves and people go round them)
var _breach_col: CollisionShape3D
var _tick := 0.0
var _epoch := -1
var _howl := 20.0
var _mending := 0.0


func _enter_tree() -> void:
	instance = self
	add_to_group("streamed")


func _exit_tree() -> void:
	if instance == self:
		instance = null


# ---------- What the farm remembers ----------

func get_v(key: String, fallback: Variant) -> Variant:
	return RegionStore.fetch(REALM, "farm." + key, fallback)


func set_v(key: String, value: Variant) -> void:
	RegionStore.put(REALM, "farm." + key, value)


## "well", "raided" (the pen broken, goats gone) or "mended".
func stage() -> String:
	return str(get_v("stage", "well"))


## What was done about the wolves: "", "hunt" or "spare".
func verdict() -> String:
	return str(state.flags.get("den_choice", ""))


func goat_count() -> int:
	return int(get_v("goats", int(cfg.goats)))


## Are the warning signs showing (howls, uneasy goats) before the raid?
func uneasy() -> bool:
	return stage() == "well" and (sky.day >= 1 or (get_v("seen", false) and Villager.hour >= 17.5))


# ---------- Building ----------

func setup(w: Node) -> void:
	world = w
	data = w.data
	player = w.player
	story = w.story
	state = w.state
	hud = w.hud
	quests = w.quests
	sky = w.sky
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/brickton_farm.json"))
	_centre = _at(cfg.centre)
	house = _cottage(cfg.farmhouse, "farm")
	elara_home = _cottage(cfg.elara_home, "herbs")
	_solids()
	for i in cfg.people.size():
		var p: Dictionary = (cfg.people[i] as Dictionary).duplicate(true)
		p["home"] = cfg.places.get(p.day[0][1], cfg.centre)
		p["mode"] = "work"
		p["role"] = "farm"
		p["keep"] = true       # this timetable is theirs alone (not Brickton's tavern and church)
		p["wander"] = 0.0
		p["walk_speed"] = 1.3
		p["lines"] = {"default": p.lines.well}
		if p.has("cast"):
			p.outfit = (Cast.ELARA as Dictionary).duplicate(true)
		var v := story.spawn_villager(p, 4200 + i)
		people[p.id] = v
		place_of[p.id] = ""
	if quests:
		quests.quest_event.connect(_on_quest_event)
		quests.quest_changed.connect(_place_people.bind(true))
	refresh()


func _at(a: Array) -> Vector3:
	return Vector3(a[0], data.height(a[0], a[1]), a[1])


func _cottage(d: Dictionary, kind: String) -> Cottage:
	var c := Cottage.new()
	add_child(c)
	c.play_sfx = Callable(world.audio, "sfx") if world.audio else Callable()
	c.build(data, Vector2(d.at[0], d.at[1]), deg_to_rad(float(d.yaw)), kind)
	return c


## Fences and barn walls are solid whether or not they are drawn.
func _solids() -> void:
	_solid = StaticBody3D.new()
	add_child(_solid)
	for f in cfg.fences:
		_rail_box(_v2(f[0]), _v2(f[1]))
	var b: Array = cfg.breach.at
	_breach_col = _rail_box(Vector2(b[0] - 3.0, b[1]), Vector2(b[0] + 3.0, b[1]))
	var bn: Dictionary = cfg.barn
	var yaw := deg_to_rad(float(bn.yaw))
	var c := _at(bn.at)
	var w := float(bn.size[0])
	var d := float(bn.size[1])
	for e in [[Vector3(w, 4, 0.2), Vector3(0, 2, -d * 0.5)], [Vector3(0.2, 4, d), Vector3(-w * 0.5, 2, 0)], [Vector3(0.2, 4, d), Vector3(w * 0.5, 2, 0)]]:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = e[0]
		cs.shape = s
		cs.transform = Transform3D(Basis(Vector3.UP, yaw), c) * Transform3D(Basis(), e[1])
		_solid.add_child(cs)


func _v2(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


func _rail_box(a: Vector2, b: Vector2) -> CollisionShape3D:
	var mid := (a + b) * 0.5
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.16, 1.6, a.distance_to(b))
	cs.shape = s
	cs.position = Vector3(mid.x, data.terrain_height(mid.x, mid.y) + 0.6, mid.y)
	cs.rotation.y = atan2(b.x - a.x, b.y - a.y)
	_solid.add_child(cs)
	return cs


## Puts everything as this save has it (new game, load, or something changed).
func refresh() -> void:
	_epoch = RegionStore.epoch
	_breach_col.disabled = stage() == "raided"
	if WorldNav.instance:
		WorldNav.instance.refresh(_at(cfg.breach.at))
	for id in place_of:
		place_of[id] = ""
	if _dress:
		stream_out()
		if player.global_position.distance_to(_centre) < RADIUS:
			stream_in()
	_place_people(true)


# ---------- Streaming ----------

func stream_center() -> Vector3:
	return _centre


func stream_radius() -> float:
	return RADIUS


func is_streamed_in() -> bool:
	return _dress != null


func stream_out() -> void:
	if _dress:
		_dress.queue_free()
	_dress = null
	CarvedStone.forget("den")
	_breach = null
	_signs = null
	fields.clear()
	_clear_life()


func stream_in() -> void:
	if _dress:
		return
	# (The den's pictures come off storage in the background; the rest is there already.)
	for f: String in CarvedStone.files("den"):
		Preloader.request(f)
		await Preloader.wait_for(get_tree(), f)
		if not is_inside_tree() or _dress:
			return
	_dress = Node3D.new()
	add_child(_dress)
	for f: Dictionary in cfg.fields:
		var fd := Crops.Field.new()
		_dress.add_child(fd)
		fd.build(f, data, world.mobile)
		fields.append(fd)
	_sync_crops()
	_lay_ground()
	_lay_fences()
	_lay_barn()
	_lay_yard()
	_lay_den()
	_sync_breach()
	_sync_signs()
	_bring_life()


func _wood_mat() -> Material:
	return Structures.wood(Color(0.5, 0.41, 0.31))


func _lay_fences() -> void:
	var b := MeshBatch.new()
	var m := _wood_mat()
	for f in cfg.fences:
		var a := _v2(f[0])
		var z := _v2(f[1])
		var n := maxi(1, int(round(a.distance_to(z) / 2.0)))
		for i in n + 1:
			var p := a.lerp(z, float(i) / n)
			var y := data.terrain_height(p.x, p.y)
			b.post(0.07, 1.25 + 0.06 * sin(p.x * 3.1 + p.y), Vector3(p.x, y - 0.1, p.y), m, Basis(Vector3(1, 0, 0), 0.03 * sin(p.y * 2.3 + i)))
			if i < n:
				var q := a.lerp(z, float(i + 1) / n)
				var yq := data.terrain_height(q.x, q.y)
				var dir := Vector3(q.x - p.x, yq - y, q.y - p.y)
				var bs := Basis.looking_at(dir.normalized(), Vector3.UP)
				for h in [0.42, 0.78, 1.05]:
					b.box(Vector3(0.05, 0.095, dir.length() + 0.12), Vector3((p.x + q.x) * 0.5, (y + yq) * 0.5 + h, (p.y + q.y) * 0.5), m, bs * Basis(Vector3(1, 0, 0), 0.012 * sin(i * 4.0 + h * 9.0)))
	b.lay(_dress, 130.0)


## The timber barn: plank walls on a stone footing, a tiled roof, the front open to the yard.
func _lay_barn() -> void:
	var bn: Dictionary = cfg.barn
	var n := Node3D.new()
	_dress.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(bn.yaw))), _at(bn.at))
	HouseKit.piece("Barn", n)      # tools/blender/farm_kit.py; its doorway is in the middle of the +z side
	var w := float(bn.size[0])
	var d := float(bn.size[1])
	var bay := w / 6.0
	for e in [[Vector3(w, 3.4, 0.34), Vector3(0, 1.4, -d * 0.5)], [Vector3(0.34, 3.4, d), Vector3(-w * 0.5, 1.4, 0)], [Vector3(0.34, 3.4, d), Vector3(w * 0.5, 1.4, 0)],
			[Vector3(bay * 2.0, 3.4, 0.34), Vector3(-bay * 2.0, 1.4, d * 0.5)], [Vector3(bay * 2.0, 3.4, 0.34), Vector3(bay * 2.0, 1.4, d * 0.5)],
			[Vector3(bay * 2.0, 0.14, d), Vector3(-bay * 2.0, 2.2, 0)], [Vector3(bay * 2.0 - 0.3, 1.2, 0.12), Vector3(bay * 2.0, 0.6, -0.36)]]:
		Structures.collider(n, e[0], e[1])
	for s in [-1.0, 1.0]:          # the open leaves of its doors
		var yaw := deg_to_rad(-113.0 if s < 0.0 else 121.0)
		var at := Vector3(s * (bay - 0.13), 1.43, d * 0.5 + 0.13) + Basis(Vector3.UP, yaw) * Vector3(-s * 0.84, 0, 0)
		Structures.collider(n, Vector3(1.66, 2.8, 0.1), at, Vector3(0, yaw, 0))
	# Inside: hay in the loft and under it, Colm's bed in the dry corner.
	for e in [[-4.2, 2.28, -2.3, 0.3], [-3.0, 2.28, -1.5, 1.4], [-4.4, 2.28, -0.4, 2.6], [-4.4, 0.0, -2.7, 0.9], [-3.1, 0.0, -2.9, 2.0]]:
		Structures.hay(n, Vector3(e[0], e[1], e[2]), e[3])
	for e in [[-3.4, 0.01, -1.2, 0.5], [0.3, 0.01, 0.8, 1.9], [-3.2, 2.28, 1.3, 1.0]]:
		HouseKit.piece("LooseHay", n, Transform3D(Basis(Vector3.UP, e[3]), Vector3(e[0], e[1], e[2])), 60.0)
	# Daylight from the doorway, thrown back by the earth floor.
	var glow := Structures.flame_light(n, Vector3(0.6, 1.5, 0.8), Color(1.0, 0.93, 0.82), 0.9, 9.0)
	glow.light_specular = 0.0
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 32.0
	glow.distance_fade_length = 10.0
	_barn_light = glow
	Structures.bedroll(n, Vector3(w * 0.36, 0.02, -d * 0.3), 0.12, Color(0.4, 0.3, 0.24))
	Structures.barrel(n, Vector3(w * 0.42, 0, 0.6))
	Structures.crate(n, Vector3(w * 0.4, 0, 1.7), 0.3)


## Bare, trodden earth: the yard, the lane to Brickton, the goats' favourite corners.
## ("bare" in the data: [x, z, half width, half depth, turn in degrees].) The grass
## map (tools/bake_grass_clear.gd) reads these, so no grass grows through them.
func _lay_ground() -> void:
	var mat := Structures.earth()
	for l: Dictionary in cfg.lanes:
		_lay_lane(l.points, float(l.half), mat)
	for e: Array in cfg.bare:
		patch(_dress, data, Vector2(e[0], e[1]), Vector2(e[2], e[3]), deg_to_rad(float(e[4])), mat)


## Ground worn bare: an oval with an uneven edge that thins out into the turf over its last
## two metres. worn: 1 = nothing grows here, less = the grass is coming back.
static func patch(under: Node3D, data: WorldData, at: Vector2, half: Vector2, turn: float, mat: Material, worn := 1.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := Basis(Vector3.UP, turn)
	var rings := maxi(4, int(maxf(half.x, half.y) / 1.6))
	var segs := 36
	half += Vector2(0.9, 0.9)
	for r in rings + 1:
		for s in segs:
			var a := TAU * s / segs
			var f := float(r) / rings
			var wob := 1.0 + (0.1 * sin(a * 3.0 + at.x) + 0.07 * sin(a * 7.0 + at.y) + 0.04 * sin(a * 13.0)) * f
			var l := way * Vector3(cos(a) * half.x * f * wob, 0, sin(a) * half.y * f * wob)
			var x := at.x + l.x
			var z := at.y + l.z
			st.set_uv(Vector2(x, z) * 0.3)
			st.set_color(Color(1, 1, 1, worn * clampf((1.0 - f) * minf(half.x, half.y) / 2.0, 0.0, 1.0)))
			st.add_vertex(Vector3(x, data.terrain_height(x, z) + 0.045, z))
	for r in rings:
		for s in segs:
			var i := r * segs + s
			var j := r * segs + (s + 1) % segs
			for k in [i, i + segs, j, j, i + segs, j + segs]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.set_meta("soft", true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(mi)
	return mi


## A lane worn by feet and carts, curving through these points: two ruts and a low,
## greener crown between them, its edges running out into the turf.
func _lay_lane(points: Array, half: float, mat: Material) -> void:
	lane(_dress, data, points, half, mat)


static func lane(under: Node3D, data: WorldData, points: Array, half: float, mat: Material) -> MeshInstance3D:
	var curve := Curve3D.new()
	for i in points.size():
		var here := Vector2(points[i][0], points[i][1])
		var ahead: Array = points[mini(i + 1, points.size() - 1)]
		var behind: Array = points[maxi(i - 1, 0)]
		var way := Vector2(ahead[0] - behind[0], ahead[1] - behind[1]) / 6.0
		curve.add_point(Vector3(here.x, 0, here.y), Vector3(-way.x, 0, -way.y), Vector3(way.x, 0, way.y))
	var n := maxi(4, int(curve.get_baked_length() / 1.2))
	# [across, height, how worn]
	var across := [[-1.35, 0.03, 0.0], [-0.8, 0.04, 0.72], [-0.48, 0.025, 1.0], [0.0, 0.055, 0.58], [0.48, 0.025, 1.0], [0.8, 0.04, 0.72], [1.35, 0.03, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1:
		var at := curve.sample_baked(curve.get_baked_length() * i / n, true)
		var on := curve.sample_baked(minf(curve.get_baked_length(), curve.get_baked_length() * i / n + 0.4), true)
		var back := curve.sample_baked(maxf(0.0, curve.get_baked_length() * i / n - 0.4), true)
		var dir := (on - back).normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		for e: Array in across:
			var wide := half * (1.0 + 0.16 * sin(at.x * 0.9 + e[0] * 2.0) + 0.1 * sin(at.z * 1.7 + at.x))
			var p := at + side * float(e[0]) * wide
			p.y = data.terrain_height(p.x, p.z) + float(e[1])
			st.set_normal(data.normal(p.x, p.z))
			st.set_uv(Vector2(p.x, p.z) * 0.4)
			st.set_color(Color(1, 1, 1, float(e[2]) * smoothstep(0.0, 1.5, minf(i, n - i) + 0.4)))
			st.add_vertex(p)
	var w := across.size()
	for i in n:
		for k in w - 1:
			var a := i * w + k
			for q: int in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(q)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.set_meta("soft", true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(mi)
	return mi


func _lay_yard() -> void:
	var p: Dictionary = cfg.places
	Structures.well(_dress, _at([p.well[0] - 1.8, p.well[1] + 0.6]))
	Structures.wagon(_dress, _at([-352, 98]), 0.4)
	Structures.hay(_dress, _at([-357.6, 112.2]), 0.4, "Rick")
	Structures.hay(_dress, _at([-355.2, 110.2]), 1.1)
	for e in [[-355.6, 113.4, 0.8], [-353.4, 100.9, 2.2], [-349.8, 107.4, 4.0]]:
		_put_piece("LooseHay", _at([e[0], e[1]]), e[2])
	for e in [[-388.6, 126.0, 0.2], [-386.9, 128.4, 1.0], [-390.8, 128.9, 2.1]]:
		Structures.hay(_dress, _at([e[0], e[1]]), e[2], "Stook")
	# The goats' trough and hay rack.
	var pen := _at([-390.5, 84])
	_put_piece("Trough", pen, 0.2)
	Structures.box(_dress, Vector3(2.3, 0.03, 0.47), pen + Vector3(0, 0.415, 0), Structures.plain(Color(0.05, 0.09, 0.1), 0.05), Vector3(0, 0.2, 0))
	Structures.collider(_dress, Vector3(2.6, 0.5, 0.66), pen + Vector3(0, 0.25, 0), Vector3(0, 0.2, 0))
	_put_piece("HayRack", _at([-408, 84]), 1.2)
	Structures.collider(_dress, Vector3(1.9, 1.2, 0.8), _at([-408, 84]) + Vector3(0, 0.6, 0), Vector3(0, 1.2, 0))
	# Chopping block and firewood by the farmhouse.
	var chop := _at([-347.5, 93.5])
	_put_piece("Block", chop, 0.7)
	Structures.collider(_dress, Vector3(0.55, 0.55, 0.55), chop + Vector3(0, 0.27, 0))
	_put_piece("Firewood", _at([-345.2, 93.2]), 0.0)
	Structures.collider(_dress, Vector3(1.8, 0.85, 0.9), _at([-345.2, 93.2]) + Vector3(0, 0.42, 0))
	_put_piece("Scarecrow", _at([-392, 123]), 0.4, 160.0)
	# Baskets of cabbages at the patch, a sign at the gate.
	_put_piece("Basket", _at([-366.6, 121.0]), 0.6)
	_put_piece("Basket", _at([-366.2, 126.4]), 2.1)
	var gate := _at([cfg.yard_gate[0] - 2.4, cfg.yard_gate[1] + 0.1])
	_put_piece("Sign", gate, PI, 160.0)
	var sign_l := Structures.label(_dress, "HOLLOW FARM", gate + Vector3(0, 1.73, -0.055), 44, Color(0.16, 0.1, 0.06))
	sign_l.rotation.y = PI
	sign_l.outline_size = 0
	# Bunches of herbs drying under Elara's eaves, and her bench.
	var e0 := elara_home.global_transform
	for k in 6:
		HouseKit.piece("Herbs", _dress, Transform3D(Basis(Vector3.UP, k * 1.7), e0 * Vector3(0.6 + k * 0.36, 2.55, 2.75)), 60.0, [Color(0.3, 0.4, 0.2), Color(0.5, 0.42, 0.6), Color(0.62, 0.55, 0.3)][k % 3])
	Structures.bench(_dress, _at([cfg.places.doorstep[0] + 2.6, cfg.places.doorstep[1] + 2.2]), PI)


## One of the yard's modelled things (HouseKit.piece), standing on the ground at `at`.
const DEN_SUNK := -0.12       # the ground falls away a little before its mouth

func _put_piece(what: String, at: Vector3, yaw: float, reach := 110.0) -> Node3D:
	var n := HouseKit.piece(what, _dress, Transform3D(), reach)
	n.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	return n


## The wolves' den: slabs of limestone fallen against the foot of the hill, with a dry
## hollow under them (tools/blender/wild_places.py), and what the pack has carried home.
func _lay_den() -> void:
	var at := _at(cfg.den.at)
	var n := Node3D.new()
	_dress.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(cfg.den.yaw))), at)
	var den := CarvedStone.put("den", "Den", n, Transform3D(Basis(), Vector3(0, DEN_SUNK, 0)))
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = den.mesh.create_trimesh_shape()
	b.add_child(cs)
	den.add_child(b)
	var on_ground := func(x: float, z: float, up := 0.0) -> Vector3:
		var w := n.global_transform * Vector3(x, 0, z)
		return Vector3(x, data.terrain_height(w.x, w.z) - at.y + up, z)
	# Ferns in the wet places, a bed of dead grass, bones.
	for e in [[-5.2, 1.9, 1.1, 0.4], [-4.0, 2.2, 0.8, 2.2], [5.1, 0.5, 1.0, 1.2], [3.3, 2.5, 0.7, 3.4], [-6.2, 0.2, 1.2, 5.0], [5.2, -1.6, 1.1, 4.1]]:
		Structures.rock(n, "fern_02", on_ground.call(e[0], e[1], -0.03), e[2], e[3], Color.WHITE)
	var rock := den.mesh.generate_triangle_mesh()
	for e in [[-2.6, -1.1, 0.8, 0.9], [1.5, -2.2, 0.7, 2.6], [-0.4, -2.6, 0.6, 4.4], [-4.7, -2.0, 0.7, 1.7]]:      # and on its back
		var top := rock.intersect_ray(Vector3(e[0], 8.0, e[1]), Vector3.DOWN)
		if not top.is_empty():
			Structures.rock(n, "fern_02", (top.position as Vector3) + Vector3(0, DEN_SUNK - 0.05, 0), e[2], e[3], Color.WHITE)
	for e in [[0.3, -2.3, 0.4, 1.15], [-0.7, -3.1, 1.9, 1.0]]:
		HouseKit.piece("LooseHay", n, Transform3D(Basis(Vector3.UP, e[2]).scaled(Vector3.ONE * float(e[3])), on_ground.call(e[0], e[1], 0.0)), 45.0)
	for e in [[1.9, 1.7, 0.5, 1.0], [-1.7, 2.6, 2.4, 0.9]]:
		HouseKit.piece("Bones", n, Transform3D(Basis(Vector3.UP, e[2]).scaled(Vector3.ONE * float(e[3])), on_ground.call(e[0], e[1], 0.01)), 60.0)


## The stretch of fence the wolves came through: whole, broken, or mended in pale new wood.
func _sync_breach() -> void:
	if _dress == null:
		return
	if _breach:
		_breach.queue_free()
	var b: Array = cfg.breach.at
	_breach = EventSetPieces.fence_run(_dress, _at(b), deg_to_rad(float(cfg.breach.yaw)), stage() == "raided", data)


## After the raid: paw prints out through the gap and into the wood, tufts of wool on the rails.
func _sync_signs() -> void:
	if _signs:
		_signs.queue_free()
		_signs = null
	if _dress == null or stage() != "raided":
		return
	_signs = Node3D.new()
	_dress.add_child(_signs)
	var t: Array = cfg.tracks
	for i in t.size() - 1:
		Structures.footprints(_signs, _at(t[i]), _at(t[i + 1]), data.terrain_height)
	var wool := Structures.plain(Color(0.86, 0.83, 0.76), 1.0)
	var b: Array = cfg.breach.at
	for k in 7:
		var p := _at([b[0] - 2.0 + k * 0.7, b[1] + 0.5 * sin(k * 2.0) + k * 0.25])
		var tuft := Structures.sphere(_signs, 0.07 + 0.03 * (k % 3), p + Vector3(0, 0.05, 0), wool, Vector3(1.4, 0.5, 1.0))
		tuft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Long gouges where something heavy was dragged.
	var mud := Structures.tex_mat_any(["dirt_floor", "forest_floor"], Color(0.34, 0.26, 0.19), 0.6)
	for k in 6:
		var a := _v2(t[0]).lerp(_v2(t[1]), 0.05 + k * 0.12)
		Structures.sphere(_signs, 0.5, Vector3(a.x + 0.8, data.terrain_height(a.x + 0.8, a.y) + 0.0, a.y), mud, Vector3(0.5, 0.05, 1.8))


# ---------- Crops ----------

func _grow_of(f: Dictionary) -> float:
	return float(get_v("grow." + f.id, float(f.start)))


func _sync_crops() -> void:
	for f in fields:
		var flat := []
		if f.def.id == "wheat" and float(get_v("trampled", 0.0)) > 0.0:
			var b: Array = cfg.breach.at
			flat = [Vector2(b[0] + float(get_v("trample_x", 0.0)), b[1] + 9.0), 9.0 * float(get_v("trampled", 0.0))]
		f.set_grow(_grow_of(f.def), flat)


## A day has passed on the farm.
func _new_day(days: int) -> void:
	for n in mini(days, 30):
		for f: Dictionary in cfg.fields:
			var g := _grow_of(f)
			if g >= 1.0:
				g = 0.05   # cut and sown again; the grain goes to Brickton's stores
				if Economy.instance and f.crop == "wheat":
					Economy.instance.add("brickton", "grain", 8.0 * (1.0 - 0.4 * float(get_v("trampled", 0.0))))
			else:
				g = minf(1.0, g + float(cfg.grow_per_day))
			set_v("grow." + f.id, snappedf(g, 0.001))
		set_v("trampled", snappedf(maxf(0.0, float(get_v("trampled", 0.0)) - 0.25), 0.01))
		if stage() == "mended":
			var since := int(get_v("since_mended", 0)) + 1
			set_v("since_mended", since)
			if since % 2 == 0 and goat_count() < int(cfg.goats):
				set_v("goats", goat_count() + 1)   # a kid, or a neighbour's gift
			# No wolves left in the wood: the boars have nothing to fear, and find the wheat.
			if verdict() == "hunt" and since % 3 == 0:
				set_v("trampled", 0.7)
				set_v("trample_x", 6.0)
				if since == 3:
					hud.toast("Boars have been at Hollow Farm's wheat. Nothing hunts them in that wood now.", "warn")
	_sync_crops()
	if _dress:
		_clear_life()
		_bring_life()


# ---------- Animals ----------

func _clear_life() -> void:
	for list in [goats, den_goats, wolves, wood_life, animals]:
		for c in list:
			if is_instance_valid(c):
				c.queue_free()
		list.clear()


func _animal(sp: String, at: Vector3, wander: float, extra := {}) -> Creature:
	var species: Dictionary = world.features.species if world.features else {}
	if not species.has(sp):
		return null
	var c := Creature.new()
	add_child(c)
	var sc: Dictionary = species[sp].duplicate(true)
	sc["wander_radius"] = wander
	sc["respawn_time"] = 1.0e9
	sc.merge(extra, true)
	c.setup(sc, hash(sp + str(at)))
	c.home = at
	c.threat = player
	c.height_at = func(x: float, z: float) -> float: return data.height(x, z)
	c.global_position = Vector3(at.x, data.height(at.x, at.z), at.z)
	c.rotation.y = randf() * TAU
	if world.audio:
		world.audio.attach_creature(c)
	return c


func _bring_life() -> void:
	if world.features == null:
		return
	# Kept goats are used to people: they step aside but do not bolt.
	var tame := {"flee_radius": 1.3, "calm_radius": 4.0, "run_speed": 2.6}
	var out: int = 2 if stage() == "raided" else 0
	var here := goat_count()
	for i in here:
		var a := TAU * i / maxf(here, 1.0)
		var at := _at([-400.0 + cos(a) * 6.0, 91.0 + sin(a) * 5.0])
		if uneasy() or stage() == "raided":
			at = _at([-403.0 + (i % 3) * 2.2, 83.0 + (i / 3) * 2.0])   # as far from the wood as the fence allows
		var g := _animal("goat", at, 1.5 if uneasy() or stage() == "raided" else 7.0, tame)
		if g:
			goats.append(g)
	for i in 4:
		var h := _animal("hen", _at([-355.0 + (i % 2) * 2.0, 99.0 + (i / 2) * 2.0]), 4.5, {"flee_radius": 1.4, "calm_radius": 4.0})
		if h:
			animals.append(h)
	var dog := _animal("dog", _at([-364, 90]), 7.0, {"flee_radius": 0.0, "calm_radius": 1.0, "scavenger": false})
	if dog:
		animals.append(dog)
	var ass := _animal("donkey", _at([-352, 112]), 3.0, tame)
	if ass:
		animals.append(ass)
	var den := _at(cfg.den.at)
	var fwd := Vector3(sin(deg_to_rad(float(cfg.den.yaw))), 0, cos(deg_to_rad(float(cfg.den.yaw))))
	if stage() == "raided" and not state.has_flag("goats_freed"):
		for i in out:
			var g2 := _animal("goat", den + fwd * 1.5 + Vector3(i * 1.1 - 0.5, 0, 0), 0.6, {"flee_radius": 0.0, "calm_radius": 1.0})
			if g2:
				den_goats.append(g2)
	if stage() == "raided" and not state.has_flag("den_cleared") and not (verdict() == "spare" and state.has_flag("barrow_cleansed")):
		_bring_pack(den, fwd)
	if stage() == "mended":
		if verdict() == "spare":
			# The pack went back to the deep wood; now and then you see them between the trees.
			for i in 2:
				var w := _animal("wolf", _at([-368 + i * 9, 244 + i * 4]), 18.0, {"flee_radius": 16.0})
				if w:
					wood_life.append(w)
		else:
			for i in 3:
				var b := _animal("boar", _at([-366 + i * 7, 226 + i * 5]), 16.0)
				if b:
					wood_life.append(b)


## The pack at the den: they stand between you and the pups, and watch.
func _bring_pack(den: Vector3, fwd: Vector3) -> void:
	var side := fwd.cross(Vector3.UP)
	for i in 3:
		var w := _animal("wolf", den + fwd * 4.0 + side * (i - 1) * 3.0, 2.0, {"flee_radius": 0.0, "calm_radius": 1.0, "scavenger": false, "leash": 60.0,
			"aggro_radius": 0.0, "scale": [1.28, 1.28] if i == 1 else [0.98, 1.04], "health": 190 if i == 1 else 75, "chase_time": 14.0, "respawn_time": 1.0e9})
		if w == null:
			continue
		w.unique = true
		w.quest_tag = "den"
		w.mat.set_shader_parameter("glow_color", Color(0.55, 0.25, 0.95))
		w.mat.set_shader_parameter("glow_energy", 0.25)   # a sickness under the fur
		if i == 1:
			w.set_meta("grey_mother", true)
			var l := Structures.label(w, "The Grey Mother", Vector3(0, 1.75, 0), 44, Color(0.9, 0.86, 0.95))
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.visibility_range_end = 26.0
		w.killed.connect(_wolf_down)
		wolves.append(w)
		w.rotation.y = atan2(-fwd.x, -fwd.z)
	for i in 3:
		var pup := _animal("wolf", den - fwd * 0.6 + side * (i - 1) * 0.7, 0.5, {"flee_radius": 0.0, "calm_radius": 1.0, "scavenger": false, "fights_back": false,
			"scale": [0.42, 0.46], "health": 20, "sounds": {}})
		if pup:
			pup.remove_from_group("creatures")   # nobody's sword finds the pups
			animals.append(pup)


## Blood drawn at the den decides it, whatever was said.
func _wolf_down(_c: Creature) -> void:
	if verdict() != "hunt":
		choose("hunt")
	var left := wolves.filter(func(w): return is_instance_valid(w) and w.alive())
	if left.is_empty():
		state.set_flag("den_cleared")
		hud.toast("The den is quiet.", "quest")


## The pack turns on you.
func rouse() -> void:
	for w in wolves:
		if is_instance_valid(w) and w.alive():
			w.temper = "threaten"
			w.cfg.aggro_radius = 26.0
			w.state = Creature.State.CHASE
			w.timer = 14.0


## The big choice of the farm: "hunt" or "spare". Counts towards the hidden score.
func choose(what: String) -> void:
	state.flags["den_choice"] = what
	var oath: Dictionary = state.flags.get("oath", {"score": 0, "choices": {}})
	oath.choices["empty_pen"] = what
	oath.score = int(oath.score) + (1 if what == "spare" else -1)
	state.flags["oath"] = oath
	if what == "hunt":
		rouse()
	if quests:
		quests.nudge()
		if what == "spare" and quests.status("under_the_hill") == "available":
			quests.start("under_the_hill")   # that was the promise


# ---------- The clock ----------

func _process(delta: float) -> void:
	if world == null or not world.booted:
		return
	if _mending > 0.0:
		_mend_update(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	if is_instance_valid(_barn_light):
		var h: float = sky.time_of_day
		_barn_light.light_energy = 0.9 * smoothstep(5.6, 8.0, h) * smoothstep(20.2, 17.6, h)
	if _epoch != RegionStore.epoch:
		refresh()
	var day: int = sky.day
	var last := int(get_v("day", day))
	if day > last:
		_new_day(day - last)
	if day != last or RegionStore.fetch(REALM, "farm.day", null) == null:
		set_v("day", day)
	var d := player.global_position.distance_to(_centre)
	if d < 60.0 and not get_v("seen", false):
		set_v("seen", true)
		set_v("seen_day", day)
	_raid_check(day, d)
	if stage() == "raided" and not get_v("told", false) and Villager.hour > 6.0 and Villager.hour < 21.0 and not world.in_title and not story.in_dialogue() and not player.dead \
			and not quests.is_active("last_quiet_day"):
		set_v("told", true)
		if quests.status("empty_pen") == "available":
			quests.start("empty_pen")
			var home: Vector3 = world.expansion.home_gate()
			if home != Vector3.INF and player.global_position.distance_to(home) < 30.0:
				# You wake to someone hammering on the door.
				if world.audio:
					world.audio.sfx("knock", -2.0)
				story.open({"speaker": "Tansy", "lines": ["Are you awake? Are you awake? Mama says come. The wolves got in, in the night.", "They took Button."]})
			elif d > 60.0:
				hud.show_notice("Word from Hollow Farm, on Brickton's western edge:\nwolves broke in overnight. Maren Holloway is asking for you.")
	_howls(d)
	_place_people()
	if verdict() == "" and wolves.any(func(w): return is_instance_valid(w) and w.temper == "threaten"):
		choose("hunt")   # you struck first
	for g in goats:
		# Goats stay inside the pen whatever frightens them.
		if is_instance_valid(g) and g.alive():
			var r: Array = cfg.pen.rect
			g.global_position.x = clampf(g.global_position.x, r[0] + 0.8, r[2] - 0.8)
			g.global_position.z = clampf(g.global_position.z, r[1] + 0.8, r[3] - 0.8)


func _raid_check(day: int, d: float) -> void:
	if stage() != "well" or day < int(cfg.raid.first_day) or world.in_title:
		return
	var h := Villager.hour
	var night: bool = h >= float(cfg.raid.hours[0]) or h < float(cfg.raid.hours[1])
	# They do not come while you stand there; a night you slept through counts too.
	var slept_through := int(get_v("day", day)) >= int(get_v("seen_day", day)) + 1 and not night
	if (night and d > float(cfg.raid.keep_away)) or (slept_through and d > float(cfg.raid.keep_away)) or day >= int(cfg.raid.first_day) + 2:
		raid()


## The wolves break in. Four goats are gone by morning: two dead, two driven to the den.
func raid() -> void:
	if stage() != "well":
		return
	set_v("stage", "raided")
	set_v("goats", maxi(0, goat_count() - 4))
	set_v("trampled", 1.0)
	set_v("trample_x", 0.0)
	set_v("raid_day", sky.day)
	if quests and quests.is_active("last_quiet_day") and not quests.at_step("last_quiet_day", ["sleep"]):
		quests.overtaken("last_quiet_day")   # you never came: the quiet day has been and gone
	state.set_flag("farm_raided")
	if Economy.instance:
		Economy.instance.report_danger("brickton", 0.6)
		Economy.instance.add("brickton", "grain", -3.0)
	refresh()
	if player.global_position.distance_to(_centre) < 400.0 and not world.in_title:
		hud.toast("Far off, wolves. Then a goat's scream, cut short.", "warn")
		if world.audio:
			world.audio.sfx("goat", -14.0, 0.8)
	if quests:
		quests.quest_changed.emit()


## Nights before the raid: howling from the wood, closer each time.
func _howls(d: float) -> void:
	var h := Villager.hour
	if stage() != "well" or not uneasy() or d > 190.0 or not (h > 20.5 or h < 4.5):
		return
	_howl -= 0.5
	if _howl <= 0.0:
		_howl = randf_range(35.0, 70.0)
		if world.audio and world.audio.has_method("sfx_at"):
			world.audio.sfx_at("wolf_howl", _at(cfg.den.at), -4.0)


# ---------- People ----------

func _slots(p: Dictionary) -> Array:
	return p.raided if stage() == "raided" and p.has("raided") else p.day


func _wanted(p: Dictionary) -> Array:
	var h := Villager.hour
	var slots := _slots(p)
	var cur: Array = slots[-1]
	for s in slots:
		if h >= float(s[0]):
			cur = s
	return cur


func _door_of(p: Dictionary) -> Vector3:
	match p.sleeps:
		"farmhouse":
			return house.door_out
		"elara_home":
			return elara_home.door_out
	return _at(cfg.places.barn)


## Maren and Elara go where the story needs them, whatever the hour, so the marker
## never leads you to somebody asleep; "" = their own day.
func _story_place(id: String) -> String:
	if quests == null:
		return ""
	if id == "maren":
		if quests.at_step("last_quiet_day", ["maren"]):
			return "yard"
		return "gap" if quests.at_step("empty_pen", ["hear", "report"]) else ""
	if id != "elara":
		return ""
	if quests.at_step("last_quiet_day", ["elara"]):
		return "doorstep"
	if quests.is_active("stone_hart"):      # she waits at the end of the avenue, and comes in when it is over
		return "avenue" if quests.at_step("stone_hart", ["ring", "hart"]) else "ring"
	if quests.is_active("under_the_hill"):
		return "barrow"
	if quests.is_active("empty_pen") and quests.at_step("empty_pen", ["den", "ask", "choose", "wolves", "hill"]):
		return "den" if not (verdict() == "spare" and not state.has_flag("barrow_cleansed")) else "barrow"
	if quests.status("under_the_hill") == "available" and state.has_flag("met_elara") and not state.has_flag("barrow_cleansed"):
		return "barrow" if verdict() == "spare" else ""
	return ""


func _place_people(now := false) -> void:
	if people.is_empty() or world == null or story == null:
		return
	for p: Dictionary in cfg.people:
		var v: Villager = people[p.id]
		if not is_instance_valid(v):
			continue
		_say_lines(p, v)
		if v.driver.is_valid():
			place_of[p.id] = "away"     # she is on the road with you (Companion)
			continue
		var slot := _wanted(p)
		var want: String = slot[1]
		var held := _story_place(p.id)
		if held != "":
			want = held
		if v.talking or _mending > 0.0:
			continue
		var far: bool = v.process_mode == Node.PROCESS_MODE_DISABLED or player.global_position.distance_to(v.global_position) > 90.0
		if want == place_of[p.id]:
			if want == "bed" and not v.hiding and (far or v.global_position.distance_to(_door_of(p)) < 1.6):
				v.set_hiding(true, _door_of(p))
			elif not v.walking and want != "bed" and v.global_position.distance_to(v.home) > 2.5 and not v.hiding:
				if far:
					v.global_position = v.home
				else:
					_walk(v, v.home)   # held up on the way: on again
			continue
		var was: String = place_of[p.id]
		place_of[p.id] = want
		if v.hiding:
			v.set_hiding(false)
			v.global_position = _door_of(p)
		var to := _door_of(p) if want in ["bed", "doorway"] else _at(cfg.places[want])
		v.home = to
		v.mode = "work"
		v.cfg.idle_anim = "Idle_Talking" if held != "" else (slot[2] if slot[2] != "" else "Idle")
		v.cfg.face = _facing(want, to)
		if far or was == "" or now and v.global_position.distance_to(player.global_position) > 60.0:
			v.path = []
			v.walking = false
			v.global_position = to
			v.rotation.y = deg_to_rad(float(v.cfg.face))
			if want == "bed":
				v.set_hiding(true, to)
		else:
			_walk(v, to)


## Somebody who has been away with you takes up their own day again.
func reclaim(id: String) -> void:
	place_of[id] = "away"
	_place_people()


## Which way someone faces at a place (degrees): towards what they are doing there.
func _facing(place: String, at: Vector3) -> float:
	var look: Dictionary = {"wheat": [-392, 120], "wheat2": [-390, 124], "cabbage": [-350, 126], "cabbage2": [-350, 126], "pen": [-396, 92], "gap": [-399, 104], "gap2": [-399, 104],
		"well": [-367.8, 100.6], "hens": [-354, 100], "herbs": [-330, 167], "den": [-366, 200], "barrow": [-332, 232], "gate": [-363, 60], "doorstep": [-345, 146], "wood_edge": [-354, 180], "barn": [-343, 106],
		"avenue": [-790, -320], "ring": [-790, -320]}
	var t: Array = look.get(place, cfg.centre)
	return rad_to_deg(atan2(t[0] - at.x, t[1] - at.z))


func _walk(v: Villager, to: Vector3) -> void:
	v.path = _route(v.global_position, to)
	v.walking = true


func _in_pen(p: Vector3) -> bool:
	var r: Array = cfg.pen.rect
	return p.x > r[0] and p.x < r[2] and p.z > r[1] and p.z < r[3]


## By the pen's gate and round its corner, not over the fence.
func _route(from: Vector3, to: Vector3) -> Array:
	var out: Array = []
	var gate := Vector3(cfg.pen.gate[0], 0, cfg.pen.gate[1])
	var corner := Vector3(-383.5, 0, 107.0)
	var lane := func(p: Vector3) -> bool: return p.x < -384.0 and p.z > 104.0 and p.z < 110.0   # between the pen and the wheat
	if _in_pen(from) and not _in_pen(to):
		out.append(gate + Vector3(1.8, 0, 0))
	if lane.call(from) != lane.call(to):
		out.append(corner)
	if _in_pen(to) and not _in_pen(from):
		out.append(gate + Vector3(1.8, 0, 0))
		out.append(gate - Vector3(1.8, 0, 0))
	out.append(Vector3(to.x, 0, to.z))
	return out


func _say_lines(p: Dictionary, v: Villager) -> void:
	var key := stage()
	if key == "well" and uneasy():
		key = "signs"
	v.cfg.lines = {"default": p.lines.get(key, p.lines.well)}


# ---------- Quest hooks ----------

func _on_quest_event(what: String) -> void:
	match what:
		"mend_fence":
			_start_mending()
		"free_goats":
			state.set_flag("goats_freed")
			set_v("goats", goat_count() + 2)
			for g in den_goats:
				if is_instance_valid(g):
					g.cfg.wander_radius = 1.0
					g.home = _at([-398, 92])
					g.state = Creature.State.RETURN
					g.target = g.home
					g.cfg.walk_speed = 2.4
			hud.toast("The goats bolt for home, one after the other.", "quest")
		"choose:hunt":
			choose("hunt")
		"choose:spare":
			choose("spare")


## You, Garrick and Colm put the fence back: a few seconds of hammering, then it stands.
func _start_mending() -> void:
	if stage() != "raided" or _mending > 0.0:
		return
	_mending = 5.2
	var b := _at(cfg.breach.at)
	for e in [["garrick", 1.3, 1.1], ["maren", -1.4, 1.3]]:
		var v: Villager = people[e[0]]
		if v.hiding:
			v.set_hiding(false)
		var at := Vector3(b.x + e[1], 0, b.z + e[2])
		v.home = Vector3(at.x, data.height(at.x, at.z), at.z)
		if v.global_position.distance_to(v.home) > 25.0:
			v.global_position = v.home
		else:
			_walk(v, v.home)
		v.cfg.idle_anim = "Interact"
		v.cfg.face = 180.0
		v.body.wake()


var _knock := 0.0

func _mend_update(delta: float) -> void:
	_mending -= delta
	_knock -= delta
	if _knock <= 0.0:
		_knock = 0.62
		player.body.play_once("Interact", 0.1)
		if world.audio:
			world.audio.sfx("hammer", -6.0, randf_range(0.9, 1.1))
	if _mending <= 0.0:
		_mending = 0.0
		set_v("stage", "mended")
		set_v("since_mended", 0)
		_breach_col.disabled = false
		_sync_breach()
		_sync_signs()
		if WorldNav.instance:
			WorldNav.instance.refresh(_at(cfg.breach.at))
		for id in ["garrick", "maren"]:
			place_of[id] = ""
			(people[id] as Villager).body.play_once("Cheer", 0.2)
		_clear_life()
		_bring_life()
		if world.has_method("save_game") and not world.in_title:
			world.save_game()


## Lines for the admin panel and tests: how the farm stands.
func report() -> String:
	return "farm %s, %d goats, wheat %.0f%%, cabbage %.0f%%, choice '%s'" % [stage(), goat_count(), _grow_of(cfg.fields[0]) * 100.0, _grow_of(cfg.fields[1]) * 100.0, verdict()]
