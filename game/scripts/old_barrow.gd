class_name OldBarrow
extends Node3D
## The Old Barrow: a Warden burial mound at the far end of the wood behind
## Hollow Farm, and the first dungeon of the First Oath's story. You walk in
## from the trees; there is no loading screen.
##
## Inside, from the door: a passage, the Hall of the Barrow-dead (shades), a
## passage where corruption bursts from the floor in turns, the chamber of the
## five stones (wake them in the order the mural tells), and the Warden's
## chamber with the cracked seal. What has been done here is kept in
## RegionStore, realm western_crowns, under "barrow.".
##
## Local frame: the door stands at the origin and faces +z; the way in is -z.

static var instance: OldBarrow

const REALM := "western_crowns"
const AT := Vector2(-322.0, 246.0)
const YAW := PI
## Rooms along the way in: [from z, to z, half width, height].
const ROOMS := [
	[0.6, -8.0, 1.5, 2.9], [-8.0, -17.0, 5.5, 3.7], [-17.0, -26.0, 1.5, 2.9],
	[-26.0, -35.0, 5.5, 3.9], [-35.0, -38.0, 1.6, 2.9], [-38.0, -51.0, 6.6, 5.2]]
const WALL := 0.6
const VENTS := [-18.5, -21.5, -24.5]
const VENT_CYCLE := 3.3
const VENT_ON := 1.1
const VENT_DAMAGE := 10.0
## The stones as they stand in the chamber (x, z), and the order that wakes them.
const STONES := [["drum", -3.9, -29.2], ["crown", -2.6, -33.0], ["wave", 0.0, -28.4], ["blade", 2.6, -33.0], ["coin", 3.9, -29.2]]
const ORDER := ["crown", "blade", "coin", "drum", "wave"]
const STONE_NAMES := {"crown": "the stone of the crown", "blade": "the stone of the blade", "coin": "the stone of the golden coin", "drum": "the stone of the drum", "wave": "the stone of the wave"}
const MURAL := "res://assets/sites/crowns/barrow_mural.png"
const VIOLET := Color(0.6, 0.25, 1.0)
const GOLD := Color(1.0, 0.78, 0.35)

var world: Node
var data: WorldData
var player: Player
var state: GameState
var hud: Hud
var quests: Quests
var floor_y := 0.0
var foes: Array[Creature] = []
var ally: Creature
var _inside: Node3D
var _door: Node3D
var _gate: Node3D
var _lit: Array = []          # stones woken so far
var _stone_nodes := {}        # id -> {node, glow material, light}
var _vents: Array = []        # {mat, puff, z}
var _lights: Array[OmniLight3D] = []
var _glows: Array[ShaderMaterial] = []     # carved stone that is lit: violet, then gold
var _fires: Array[MeshInstance3D] = []
var _crystal: ShaderMaterial
var _seal_mat: ShaderMaterial
var _door_mat: ShaderMaterial
var _gate_mat: ShaderMaterial
var _t := 0.0
var _vent_hurt := 0.0
var _epoch := -1
var _hall_seen := false


func _enter_tree() -> void:
	instance = self
	add_to_group("streamed")


func _exit_tree() -> void:
	if instance == self:
		instance = null


func get_v(key: String, fallback: Variant) -> Variant:
	return RegionStore.fetch(REALM, "barrow." + key, fallback)


func set_v(key: String, value: Variant) -> void:
	RegionStore.put(REALM, "barrow." + key, value)


## A point in the barrow (local x, z) as a world point on its floor.
func spot(x: float, z: float) -> Vector3:
	var p := global_transform * Vector3(x, 0, z)
	return Vector3(p.x, floor_y, p.z)


## Is this world point inside the mound's rooms?
func inside(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	return l.z < 0.0 and l.z > -51.5 and absf(l.x) < 7.2 and l.y < 6.0 and l.y > -1.5


func setup(w: Node) -> void:
	world = w
	data = w.data
	player = w.player
	state = w.state
	hud = w.hud
	quests = w.quests
	var centre := Vector3(AT.x, 0, AT.y) + Basis(Vector3.UP, YAW) * Vector3(0, 0, -25.0)
	floor_y = AncientSite.floor_height(data, centre, YAW, Vector2(7.2, 26.5)) + 0.1
	global_transform = Transform3D(Basis(Vector3.UP, YAW), Vector3(AT.x, floor_y, AT.y))
	data.add_floor(Vector2(centre.x, centre.z), YAW, Vector2(13.4, 51.6), floor_y)
	_build_mound()
	_build_front()
	_build_probe()
	if quests:
		quests.quest_event.connect(_on_quest_event)
	refresh()


# ---------- Streaming (RegionStreamer) ----------

func stream_center() -> Vector3:
	return spot(0, -20.0)


func stream_radius() -> float:
	return 130.0


func is_streamed_in() -> bool:
	return _inside != null


## The stones and everything under the mound are made as you come through the wood, and
## freed when you leave.
func stream_in() -> void:
	if _inside:
		return
	var held := []
	for f: String in CarvedStone.files("barrow") + CarvedStone.files("hart_ring") + [MURAL, BlightScar.MODEL]:
		Preloader.request(f)
		await Preloader.wait_for(get_tree(), f)
		if not is_inside_tree() or _inside:
			return
		held.append(Preloader.fetch(f))
	_inside = Node3D.new()
	add_child(_inside)
	_dress_front()
	_build_rooms()
	await get_tree().process_frame
	if _inside == null:
		return
	_dress_rooms()
	refresh()


func stream_out() -> void:
	if _inside == null:
		return
	for c in foes + ([ally] if ally else []):
		if is_instance_valid(c):
			c.queue_free()
	foes.clear()
	ally = null
	_inside.queue_free()
	_inside = null
	for c in _door.get_children():
		if c is MeshInstance3D:
			c.queue_free()
	_gate = null
	_crystal = null
	_seal_mat = null
	_door_mat = null
	_gate_mat = null
	_stone_nodes.clear()
	_vents.clear()
	_lights.clear()
	_glows.clear()
	_fires.clear()
	CarvedStone.forget("barrow")
	CarvedStone.forget("hart_ring")


# ---------- Stone ----------

## Everything indoors: the sun never reaches it (see StoneModel.SUNLESS).
func _in(n: Node) -> Node:
	for mi in [n] + n.find_children("*", "GeometryInstance3D", true, false):
		if mi is GeometryInstance3D:
			mi.layers = StoneModel.SUNLESS
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Stone that can be lit: a copy of the barrow's stone with a light of its own.
func _lit_stone(key: String, glow: float, place := "barrow", light := VIOLET) -> ShaderMaterial:
	var m := CarvedStone.material(place, key, light)
	m.set_shader_parameter("glow", glow)
	if light == VIOLET and not m in _glows:
		_glows.append(m)
	return m


## Rooms of old stone (tools/blender/wild_places.py): uprights side by side, dry stone
## stepping in over them, cap stones across, flags underfoot. What you bump into are
## plain boxes; dark ones behind the stones close the gaps between them.
func _build_rooms() -> void:
	var dark := AncientSite.slot_material("granite", Color(0.40, 0.38, 0.36))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20
	for i in ROOMS.size():
		var r: Array = ROOMS[i]
		var z0: float = r[0]
		var z1: float = r[1]
		var hw: float = r[2]
		var h: float = r[3]
		var mid := (z0 + z1) * 0.5
		var length := z0 - z1
		var hall := hw > 3.0
		var wide := hw * 2.0 + WALL * 2.0
		var lay := {}
		Structures.collider(_inside, Vector3(wide, 0.5, length), Vector3(0, -0.25, mid))
		Structures.collider(_inside, Vector3(wide, 0.5, length), Vector3(0, h + 0.25, mid))
		_in(Structures.box(_inside, Vector3(wide, 0.3, length), Vector3(0, -0.23, mid), dark))
		_in(Structures.box(_inside, Vector3(wide + 0.6, 0.3, length), Vector3(0, h + 0.75, mid), dark))
		for s in [-1.0, 1.0]:
			Structures.collider(_inside, Vector3(WALL, h, length), Vector3(s * (hw + WALL * 0.5), h * 0.5, mid))
			_in(Structures.box(_inside, Vector3(0.3, h + 0.8, length), Vector3(s * (hw + 0.45), h * 0.5, mid), dark))
			_wall(lay, rng, Vector2(s * hw, z0), Vector2(s * hw, z1), -s * PI * 0.5, h, hall)
		if hall:
			# End walls, open where the passages come in, each opening with its posts and lintel.
			for e in [[z0, float(ROOMS[i - 1][2]), float(ROOMS[i - 1][3]), PI], [z1, float(ROOMS[i + 1][2]) if i + 1 < ROOMS.size() else 0.0, float(ROOMS[i + 1][3]) if i + 1 < ROOMS.size() else 0.0, 0.0]]:
				var gap: float = e[1]
				var side := hw - gap
				for s in [-1.0, 1.0]:
					Structures.collider(_inside, Vector3(side, h, WALL), Vector3(s * (gap + side * 0.5), h * 0.5, e[0]))
				_in(Structures.box(_inside, Vector3(wide, h + 0.8 - float(e[2]), 0.3), Vector3(0, (h + 0.8 + float(e[2])) * 0.5, float(e[0]) - cos(e[3]) * 0.40), dark))
				if gap <= 0.0:
					_in(Structures.box(_inside, Vector3(wide, h + 0.8, 0.3), Vector3(0, h * 0.5, float(e[0]) - cos(e[3]) * 0.40), dark))
					_wall(lay, rng, Vector2(-hw, e[0]), Vector2(hw, e[0]), e[3], h, true)
					continue
				Structures.collider(_inside, Vector3(gap * 2.0, h - e[2], WALL), Vector3(0, (h + e[2]) * 0.5, e[0]))
				var into := cos(e[3])
				for s in [-1.0, 1.0]:
					_in(Structures.box(_inside, Vector3(side + 0.3, float(e[2]) + 0.1, 0.3), Vector3(s * (gap + side * 0.5 + 0.45), float(e[2]) * 0.5, float(e[0]) - into * 0.40), dark))
					_wall(lay, rng, Vector2(s * hw, e[0]), Vector2(s * (gap + 0.42), e[0]), e[3], minf(h, 2.8), true)
					_lay(lay, "Pillar", Transform3D(Basis(Vector3.UP, e[3]) * Basis.from_scale(Vector3(0.70, 0.70, 0.70)), Vector3(s * (gap + 0.20), 0.0, float(e[0]) + into * 0.05)))
				_lay(lay, "Lintel", Transform3D(Basis(Vector3.UP, e[3]) * Basis.from_scale(Vector3(0.74, 0.64, 0.46)), Vector3(0, 2.70, float(e[0]) + into * 0.08)))
				_courses(lay, rng, Vector2(-hw, e[0]), Vector2(hw, e[0]), e[3], 3.30, h, 0.0)
			# Pillars along the sides.
			var n := 2 if hw < 6.0 else 3
			for k in n:
				var z := lerpf(z0 - 1.4, z1 + 1.4, float(k) / (n - 1))
				for s in [-1.0, 1.0]:
					Structures.collider(_inside, Vector3(0.62, h, 0.62), Vector3(s * (hw - 0.3), h * 0.5, z))
					_lay(lay, "Pillar", Transform3D(Basis(Vector3.UP, rng.randi_range(0, 3) * PI * 0.5) * Basis.from_scale(Vector3(0.92, (h + 0.15) / 4.0, 0.92)), Vector3(s * (hw - 0.3), -0.05, z)))
		# Cap stones across, one or several in a row.
		var across := 1 if not hall else ceili(hw * 2.0 / 3.75)
		var rows := ceili(length / 1.42)
		for j in rows:
			for c in across:
				var span := (hw * 2.0 + (0.5 if not hall else 0.0)) / across
				var turn := Basis(Vector3.UP, (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.03, 0.03))
				_lay(lay, "CapA" if rng.randf() < 0.5 else "CapB", Transform3D(turn * Basis.from_scale(Vector3(span / 3.86, 1.0, length / rows / 1.40)),
					Vector3((c - (across - 1) * 0.5) * span, h + 0.16 + rng.randf_range(0.0, 0.07), z0 - (j + 0.5) * length / rows)))
		# Flags underfoot.
		if i != 2:          # (the passage that breathes has its own: see _dress_rooms)
			var nx := maxi(1, roundi(hw * 2.0 / 3.0))
			var nz := maxi(1, roundi(length / 3.0))
			for j in nz:
				for c in nx:
					_lay(lay, "Flag", Transform3D(Basis.from_scale(Vector3(hw * 2.0 / nx / 3.0 * 1.02, 1.0, length / nz / 3.0 * 1.02)) * Basis(Vector3.UP, rng.randi_range(0, 1) * PI),
						Vector3((c - (nx - 1) * 0.5) * hw * 2.0 / nx, 0.0, z0 - (j + 0.5) * length / nz)))
		for piece: String in lay:
			_in(CarvedStone.lay("barrow", piece, _inside, lay[piece]))


func _lay(lay: Dictionary, piece: String, at: Transform3D) -> void:
	(lay.get_or_add(piece, []) as Array).append(at)


## A wall of uprights from a to b (x, z), looking into the room along yaw; above them, up
## to h, dry stone that steps in a little with every course.
func _wall(lay: Dictionary, rng: RandomNumberGenerator, a: Vector2, b: Vector2, yaw: float, h: float, hall: bool) -> void:
	var way := (b - a).normalized()
	var l := a.distance_to(b)
	var turn := Basis(Vector3.UP, yaw)
	var into := turn * Vector3(0, 0, 1)
	var tall := minf(h - 0.02, 2.72 if h < 4.5 else 2.95) if hall else h - 0.02
	var at := 0.0
	var was := ""
	while at < l - 0.05:
		var k: String = ["OrthoA", "OrthoB", "OrthoA", "OrthoC"][rng.randi() % 4]
		if k == was and k != "OrthoA":
			k = "OrthoA"
		was = k
		var size: Vector2 = {"OrthoA": Vector2(1.34, 2.50), "OrthoB": Vector2(1.16, 2.36), "OrthoC": Vector2(1.46, 2.62)}[k]
		var w := size.x
		if l - at < w * 1.45:
			w = l - at
		var p := a + way * (at + w * 0.5)
		_lay(lay, k, Transform3D(turn * Basis(Vector3.FORWARD, rng.randf_range(-0.018, 0.018)) * Basis.from_scale(Vector3((w + 0.04) / size.x, (tall + 0.08) / size.y, 1.0)),
			Vector3(p.x, -0.07, p.y) - into * (0.14 + rng.randf_range(-0.03, 0.03))))
		at += w
	if hall:
		_courses(lay, rng, a, b, yaw, tall - 0.10, h, 0.07 if h < 4.5 else 0.24)


func _courses(lay: Dictionary, rng: RandomNumberGenerator, a: Vector2, b: Vector2, yaw: float, from: float, to: float, step: float) -> void:
	var way := (b - a).normalized()
	var l := a.distance_to(b)
	var turn := Basis(Vector3.UP, yaw)
	var into := turn * Vector3(0, 0, 1)
	var y := from
	var row := 0
	while y < to - 0.06:
		var x := 0.0
		while x < l - 0.05:
			var w := minf(rng.randf_range(1.9, 3.1), l - x)
			if l - x - w < 0.8:
				w = l - x
			var p := a + way * (x + w * 0.5)
			_lay(lay, "CourseA" if rng.randf() < 0.5 else "CourseB", Transform3D(turn * Basis(Vector3.UP, PI if step == 0.0 and rng.randf() < 0.0 else 0.0) * Basis.from_scale(Vector3(w / 2.0, 1.5, 1.5)),
				Vector3(p.x, y, p.y) - into * (0.30 - step * row)))
			x += w
		y += 0.50
		row += 1


const MOUND_X := 18.0
const MOUND_BACK := -62.0
const MOUND_FRONT := 0.55

## How high the mound stands over a point of the barrow (its own x and z, y = 0 the floor):
## gentle sides, a long back that rises towards the Warden's chamber, shoulders that come
## down with the dry stone on both sides of the door.
func _mound_height(x: float, z: float) -> float:
	var w := global_transform * Vector3(x, 0, z)
	var ground := data.terrain_height(w.x, w.z) - floor_y
	var top := lerpf(5.3, 7.3, smoothstep(-20.0, -38.0, z))
	var e := absf(x) / MOUND_X
	var f := pow(maxf(0.0, 1.0 - pow(e, 2.6)), 0.95) * (1.0 - pow(clampf((MOUND_BACK + 12.0 - z) / 12.0, 0.0, 1.0), 2.0))
	var bump := 0.16 * sin(x * 0.7 + z * 0.33) + 0.12 * sin(z * 0.61 - x * 0.2)
	var h := lerpf(ground - 0.4, top + bump, f)
	var front := lerpf(4.05, ground - 0.4, smoothstep(2.4, 9.4, absf(x))) + maxf(0.0, 0.2 - z) * 0.62
	return maxf(minf(h, front), ground - 0.4)


## The grassed mound over it all.
func _build_mound() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 34
	var nz := 48
	var faces := PackedVector3Array()
	var pts := []
	for j in nz + 1:
		var row := []
		for i in nx + 1:
			var x := lerpf(-MOUND_X - 1.0, MOUND_X + 1.0, float(i) / nx)
			var t := float(j) / nz
			var z := lerpf(MOUND_FRONT, MOUND_BACK - 1.0, t * t * 0.35 + t * 0.65)      # finer towards the front
			row.append(Vector3(x, _mound_height(x, z), z))
		pts.append(row)
	for j in nz:
		for i in nx:
			for q in [[j, i], [j + 1, i], [j, i + 1], [j, i + 1], [j + 1, i], [j + 1, i + 1]]:
				var p: Vector3 = pts[q[0]][q[1]]
				faces.append(p)
				st.set_smooth_group(0)
				st.set_uv(Vector2(p.x, p.z) * 0.25)
				st.add_vertex(p)
	# Its cut face, behind the stones: earth, down to the ground or to the lintel.
	for i in nx:
		var a: Vector3 = pts[0][i]
		var b: Vector3 = pts[0][i + 1]
		var low := 3.0 if maxf(absf(a.x), absf(b.x)) < 1.8 else -1.2
		for p in [a, b, Vector3(a.x, minf(low, a.y), a.z), b, Vector3(b.x, minf(low, b.y), b.z), Vector3(a.x, minf(low, a.y), a.z)]:
			st.set_smooth_group(1)
			st.set_uv(Vector2(p.x, p.y) * 0.25)
			st.add_vertex(p)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Structures.tex_mat_any(["leafy_grass", "sparse_grass", "forest_floor"], Color(0.56, 0.68, 0.36), 0.3)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)
	var body := StaticBody3D.new()
	body.set_meta("walkable", true)
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_let_grass_grow()


## Tells the meadow how high the mound stands, so that it grows over it like any hill.
func _let_grass_grow() -> void:
	var a := global_transform * Vector3(-MOUND_X, 0, MOUND_FRONT)
	var b := global_transform * Vector3(MOUND_X, 0, MOUND_BACK)
	var at := Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z))
	var img := Image.create(72, 124, false, Image.FORMAT_RH)
	var back := global_transform.affine_inverse()
	for j in img.get_height():
		for i in img.get_width():
			var x := at.position.x + at.size.x * (i + 0.5) / img.get_width()
			var z := at.position.y + at.size.y * (j + 0.5) / img.get_height()
			var l := back * Vector3(x, floor_y, z)
			var up := _mound_height(l.x, l.z) + floor_y - data.terrain_height(x, z)
			img.set_pixel(i, j, Color(maxf(0.0, up), 0, 0))
	GrassField.raise_ground(img, at)


## The way in, as you bump into it; its stones come with the rest (_dress_front).
func _build_front() -> void:
	for s in [-1.0, 1.0]:
		Structures.collider(self, Vector3(1.0, 3.7, 1.1), Vector3(s * 2.05, 1.6, 1.0))
		Structures.collider(self, Vector3(6.0, 3.2, 0.9), Vector3(s * 5.4, 1.2, 0.5))
	Structures.collider(self, Vector3(5.6, 0.95, 1.35), Vector3(0, 3.8, 0.95))
	_door = Node3D.new()
	add_child(_door)
	_door.position = Vector3(0, 0, 0.35)
	Structures.collider(_door, Vector3(3.1, 3.0, 0.4), Vector3(0, 1.45, 0))
	for e in AVENUE:
		var w := global_transform * Vector3(e[0], 0, e[1])
		Structures.collider(self, Vector3(0.8, 2.6, 0.7) * float(e[2]), Vector3(e[0], data.terrain_height(w.x, w.z) - floor_y + 1.0, e[1]), Vector3(0, e[3], 0))
	for k in _steps():
		Structures.collider(self, Vector3(3.4, 1.0, 0.42), Vector3(0, -0.5 - k * 0.13, 0.85 + k * 0.4))


## Standing stones in a loose ring before the door: x, z, size, turn.
const AVENUE := [[-5.6, 6.0, 0.72, 0.5], [-3.4, 9.6, 0.56, 0.25], [3.8, 9.2, 0.64, -0.3], [6.2, 5.4, 0.50, -0.6]]


## Steps, if the ground falls away before the door.
func _steps() -> int:
	var foot := global_transform * Vector3(0, 0, 2.4)
	return clampi(ceili((floor_y - data.terrain_height(foot.x, foot.z)) / 0.14), 1, 9)


## Two great uprights under a lintel with the Wardens' sign, dry stone falling away on both
## sides, and the slab across the door with violet leaking through what is cut into it.
func _dress_front() -> void:
	for s in [-1.0, 1.0]:
		CarvedStone.put("barrow", "Jamb", _inside, Transform3D(Basis(Vector3.UP, 0.05 * s) * Basis(Vector3.FORWARD, 0.025 * s), Vector3(s * 2.05, -0.10, 1.0)))
	CarvedStone.put("barrow", "Lintel", _inside, Transform3D(Basis(Vector3.UP, 0.012) * Basis(Vector3.FORWARD, -0.012), Vector3(0, 3.30, 0.95))).material_override = _lit_stone("lintel", 0.35)
	CarvedStone.put("barrow", "Wing", _inside, Transform3D(Basis(Vector3.UP, 0.10), Vector3(2.62, -0.10, 0.62)))
	CarvedStone.put("barrow", "WingR", _inside, Transform3D(Basis(Vector3.UP, -0.13), Vector3(-2.62, -0.05, 0.62)))
	_door_mat = _lit_stone("door", 0.55)
	CarvedStone.put("barrow", "Door", _door, Transform3D(Basis(), Vector3(0, -0.05, 0))).material_override = _door_mat
	for e in AVENUE:
		var w := global_transform * Vector3(e[0], 0, e[1])
		CarvedStone.put("barrow", "Jamb", _inside, Transform3D(Basis(Vector3.UP, e[3]) * Basis(Vector3.FORWARD, 0.05 * sin(float(e[0]) * 3.0)) * Basis.from_scale(Vector3(0.85, 1.0, 0.7) * float(e[2])), Vector3(e[0], data.terrain_height(w.x, w.z) - floor_y, e[1])))
	for k in _steps():
		CarvedStone.put("barrow", "CapA" if k % 2 == 0 else "CapB", _inside, Transform3D(Basis(Vector3.UP, PI * (k % 2)) * Basis.from_scale(Vector3(0.86, 0.9, 0.42)), Vector3(0, -0.18 - k * 0.13, 0.90 + k * 0.4)))
	# What grows on the mound.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for k in 16:
		var x := rng.randf_range(-9.0, 9.0)
		var z := rng.randf_range(-1.5, -16.0) if k < 11 else rng.randf_range(-16.0, -44.0)
		var y := _mound_height(x, z)
		if y < 0.6 or absf(x) < 3.0 and z > -3.0:
			continue
		Structures.rock(_inside, ["fern_02", "shrub_02", "fern_02", "shrub_04"][k % 4], Vector3(x, y - 0.08, z), rng.randf_range(0.8, 1.5) * (1.0 if k % 2 == 0 else 0.7), rng.randf() * TAU, Color.WHITE)


## An iron basket of witchfire (y = 0 is the floor).
func _brazier(x: float, z: float, lit := true) -> void:
	_in(HouseKit.piece("Brazier", _inside, Transform3D(Basis(Vector3.UP, x + z), Vector3(x, 0, z))))
	Structures.collider(_inside, Vector3(0.5, 1.1, 0.5), Vector3(x, 0.55, z))
	if lit:
		_lamp(x, 1.75, z, 2.4, 8.0)
		for e in [[0.0, 0.0, 0.95], [0.10, 0.06, 0.6], [-0.09, -0.05, 0.55]]:
			_fires.append(_in(Structures.flame(_inside, Vector3(x + float(e[0]), 0.93, z + float(e[1])), e[2], Structures.WITCHFIRE)))


func _lamp(x: float, y: float, z: float, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = VIOLET.lerp(Color.WHITE, 0.42)
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.position = Vector3(x, y, z)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 10.0
	_inside.add_child(l)
	_lights.append(l)


func _dress_rooms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	# The hall: stone biers with their dead long gone to bone, and a chest in the corner.
	var skulls := []
	var bones := []
	for s in [-1.0, 1.0]:
		for z in [-10.6, -14.4]:
			var at := Transform3D(Basis(), Vector3(s * 4.0, 0, z))
			_in(CarvedStone.put("barrow", "Bier", _inside, at))
			Structures.collider(_inside, Vector3(1.1, 0.75, 2.3), at.origin + Vector3(0, 0.375, 0))
			# On its back, as it was laid, more or less.
			skulls.append(at * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)) * Basis(Vector3.RIGHT, -PI * 0.5 + rng.randf_range(-0.2, 0.3)), Vector3(rng.randf_range(-0.05, 0.05), 0.855, -0.78)))
			for e in [[-0.21, -0.40, 1.62, 0.85], [0.22, -0.36, 1.50, 0.85], [-0.25, -0.03, 1.35, 0.72], [0.20, 0.0, 1.9, 0.72], [-0.10, 0.28, 1.60, 1.08], [0.11, 0.30, 1.50, 1.08], [-0.11, 0.74, 1.55, 0.98], [0.13, 0.76, 1.75, 0.98], [0.0, -0.56, 0.05, 0.42], [0.02, 0.05, 0.12, 0.40]]:
				if rng.randf() < 0.82:
					bones.append(at * Transform3D(Basis(Vector3.UP, float(e[2]) + rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * float(e[3])), Vector3(float(e[0]) + rng.randf_range(-0.03, 0.03), 0.745, float(e[1]))))
	# The oldest of them, moved aside to make room: a heap in the corner of each hall.
	for c in [[-4.9, -16.3, 0.6], [4.75, -27.0, 3.9]]:
		for k in 13:
			var ring := 0 if k < 7 else (1 if k < 11 else 2)
			var a := k * 2.4
			var d: float = [0.30, 0.17, 0.03][ring] * (1.0 if k != 0 else 0.0)
			skulls.append(Transform3D(Basis(Vector3.UP, float(c[2]) + rng.randf_range(-0.9, 0.9)) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.2)), Vector3(float(c[0]) + cos(a) * d, [0.0, 0.155, 0.30][ring], float(c[1]) + sin(a) * d)))
		for k in 9:
			bones.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(float(c[0]) + rng.randf_range(-0.6, 0.6), 0.02, float(c[1]) + rng.randf_range(-0.4, 0.6))))
	_in(CarvedStone.lay("barrow", "Skull", _inside, skulls))
	_in(CarvedStone.lay("barrow", "Bone", _inside, bones))
	_brazier(-2.4, -12.5)
	_brazier(2.4, -12.5)
	_lamp(0, 2.7, -12.5, 2.6, 12.0)
	_lamp(0, 2.2, -3.5, 2.0, 8.0)
	# The passage: cracks in the floor that breathe.
	for i in VENTS.size():
		var z: float = VENTS[i]
		var m := _lit_stone("vent%d" % i, 0.35)
		var tile := CarvedStone.put("barrow", "FlagCracked", _inside, Transform3D(Basis(Vector3.UP, PI * (i % 2)).scaled(Vector3(1.03, 1.0, 1.01)), Vector3(0, 0, z)))
		tile.material_override = m
		_in(tile)
		var p := CPUParticles3D.new()
		p.amount = 30
		p.lifetime = 0.55
		p.emitting = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.3, 0.05, 0.22)
		p.direction = Vector3.UP
		p.spread = 8.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 5.0
		p.gravity = Vector3.ZERO
		var q := QuadMesh.new()
		q.size = Vector2(0.3, 0.55)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pm.albedo_texture = ImpactFx._puff()
		pm.albedo_color = Color(VIOLET, 0.5)
		q.material = pm
		p.mesh = q
		p.position = Vector3(0, 0.05, z)
		_inside.add_child(p)
		_vents.append({"mat": m, "puff": p, "z": z})
	_lamp(0, 2.0, -21.6, 2.2, 8.5)
	# The chamber of the five stones (their cup marks count the order they swore in), and
	# the painted wall that tells it.
	for e in STONES:
		var n := Node3D.new()
		_inside.add_child(n)
		n.position = Vector3(e[1], 0, e[2])
		n.rotation.y = atan2(-float(e[1]), -30.5 - float(e[2]))
		var m := _lit_stone("sign_" + str(e[0]), 0.0, "barrow", GOLD)
		var stone := CarvedStone.put("barrow", "Sign" + str(e[0]).capitalize(), n, Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3.ZERO))
		stone.material_override = m
		_in(stone)
		Structures.collider(n, Vector3(0.9, 1.6, 0.4), Vector3(0, 0.8, 0))
		var it := Interactable.new("Touch " + STONE_NAMES[e[0]], 1.7, func(_i: Interactable) -> void: touch(e[0]))
		n.add_child(it)
		it.position = Vector3(0, 0.3, 0.7)
		_stone_nodes[e[0]] = {"node": n, "mat": m, "use": it}
	_lamp(-2.6, 2.6, -30.5, 3.0, 11.0)
	_lamp(2.8, 2.6, -31.0, 2.6, 10.0)
	_mural()
	# The inner gate: the door's twin. Its spirals fill with light as the stones wake.
	_gate = Node3D.new()
	_inside.add_child(_gate)
	_gate.position = Vector3(0, 0, -36.5)
	Structures.collider(_gate, Vector3(3.3, 2.95, 0.45), Vector3(0, 1.47, 0))
	_gate_mat = _lit_stone("gate", 0.0, "barrow", GOLD)
	var slab := CarvedStone.put("barrow", "Door", _gate, Transform3D(Basis.from_scale(Vector3(1.0, 0.96, 1.0)), Vector3(0, -0.04, 0)))
	slab.material_override = _gate_mat
	_in(slab)
	# The Warden's chamber: the floor that every one of the five locks has, and the seal on it, cracked.
	var dais := CarvedStone.put("hart_ring", "Floor", _inside, Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.31, -47.2)))
	dais.material_override = _lit_stone("barrow", 0.45, "hart_ring")
	_in(dais)
	_seal_mat = _lit_stone("seal", 0.9)
	var seal := CarvedStone.put("barrow", "Seal", _inside, Transform3D((Basis(Vector3.UP, 0.3) * Basis.from_euler(Vector3(0.03, 0, 0.04))).scaled(Vector3.ONE * 1.3), Vector3(0, 0.0, -47.2)))
	seal.material_override = _seal_mat
	_in(seal)
	Structures.collider(_inside, Vector3(1.05, 2.2, 1.05), Vector3(0, 1.1, -47.2))
	for s in [-1.0, 1.0]:
		_brazier(s * 4.6, -41.2)
		_brazier(s * 4.6, -48.6)
	_lamp(0, 3.8, -44.5, 4.0, 16.0)
	# Violet crystal where the corruption has come up through the floor.
	_crystal = ShaderMaterial.new()
	_crystal.shader = preload("res://shaders/spatial_blight_crystal.gdshader")
	var from: Node3D = (Preloader.fetch(BlightScar.MODEL) as PackedScene).instantiate()
	for e in [["ClusterM", -5.2, -45.0, 1.05], ["ClusterM", 5.4, -44.0, 0.85], ["ClusterL", -3.9, -50.1, 0.62], ["ClusterM", 3.8, -50.0, 1.0], ["ClusterS", 4.7, -9.3, 1.1], ["ClusterS", -4.8, -33.8, 1.3], ["ClusterS", -5.7, -47.6, 1.4], ["ClusterS", 1.3, -50.3, 1.2]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (from.find_child(e[0], true, false) as MeshInstance3D).mesh
		mi.material_override = _crystal
		_inside.add_child(mi)
		mi.transform = Transform3D(Basis(Vector3.UP, float(e[1]) * 2.0).scaled(Vector3.ONE * float(e[3])), Vector3(e[1], 0, e[2]))
		_in(mi)
		if e[0] != "ClusterS":
			Structures.collider(_inside, Vector3(0.9, 1.4, 0.9) * float(e[3]), Vector3(e[1], 0.7 * float(e[3]), e[2]))
	from.free()
	# Roots have found the joints of the roof.
	for e in [[-0.5, 2.88, -2.6, 0.9], [0.6, 2.88, -6.3, 0.8], [-3.2, 3.62, -9.6, 1.2], [1.8, 3.62, -15.7, 1.0], [0.4, 2.88, -19.9, 0.8], [2.7, 3.82, -28.0, 1.3], [-1.2, 3.82, -34.0, 1.1], [3.4, 5.1, -40.6, 1.7], [-4.0, 5.1, -46.0, 1.9]]:
		_in(HouseKit.piece("Roots", _inside, Transform3D(Basis(Vector3.UP, float(e[2])).scaled(Vector3.ONE * float(e[3])), Vector3(e[0], e[1], e[2])), 30.0))
	# What the grandmother left: her satchel and lantern, against the wall by the stones.
	_in(HouseKit.piece("Satchel", _inside, Transform3D(Basis(Vector3.UP, 0.9), Vector3(-4.75, 0, -27.25))))
	_in(HouseKit.piece("Lantern", _inside, Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-4.2, 0.09, -27.1))))
	_build_chest()


## Five figures with raised hands round a small light, painted on the chamber's west wall.
func _mural() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(MURAL)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.97
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.7, 2.35)
	mi.mesh = q
	mi.material_override = m
	_inside.add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-5.27, 1.62, -30.4))
	_in(mi)
	var it := Interactable.new("Look at the painted wall", 2.4, func(_i: Interactable) -> void:
		world.story.open({"speaker": "", "lore": "The five who swore", "lines": [
			"Five figures, hands raised round a small light. Under each, a line in the old script. Elara has the words.",
			"\"The crown spoke first, for someone had to. The blade bowed, and answered.\"",
			"\"Gold came late, and loud. The drum remembered every name. The sea said nothing at all, and closed the ring.\""]}))
	_inside.add_child(it)
	it.position = Vector3(-4.28, 0.4, -30.4)


func _build_chest() -> void:
	var c := Node3D.new()
	_inside.add_child(c)
	c.position = Vector3(4.6, 0, -16.0)
	c.rotation.y = -PI * 0.5
	_in(HouseKit.piece("Chest", c))
	Structures.collider(c, Vector3(1.0, 0.72, 0.64), Vector3(0, 0.36, 0))
	var it := Interactable.new("Open the burial chest", 1.9)
	c.add_child(it)
	it.position = Vector3(0, 0.3, 0.6)
	it.action = func(i: Interactable) -> void:
		if get_v("chest", false):
			return
		set_v("chest", true)
		i.enabled = false
		player.body.play_once("PickUp_Table", 0.1, 1.3)
		if world.audio:
			world.audio.sfx("chest", -4.0)
		state.add_coins(45)
		state.add_item("starsteel", 1)
		state.add_item("elixir", 1)
	it.set_meta("chest", true)


## The light in there does not come from the sky.
func _build_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.17, 0.155, 0.21)
	probe.ambient_color_energy = 1.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.size = Vector3(15.0, 8.0, 52.0)
	probe.position = Vector3(0, 2.4, -26.5)
	probe.blend_distance = 1.5
	add_child(probe)


# ---------- State ----------

func refresh() -> void:
	_epoch = RegionStore.epoch
	for c in foes:
		if is_instance_valid(c):
			c.queue_free()
	foes.clear()
	if ally and is_instance_valid(ally):
		ally.queue_free()
	ally = null
	_hall_seen = false
	_lit = ORDER.duplicate() if get_v("gate", false) else []
	_set_solid(_door, not get_v("open", false))
	_door.position.x = 2.9 if get_v("open", false) else 0.0
	if _inside == null or _gate == null:
		_colour()
		return
	_set_solid(_gate, not get_v("gate", false))
	_gate.position.y = -2.7 if get_v("gate", false) else 0.0
	_show_stones()
	_colour()
	for it in _inside.find_children("*", "Interactable", true, false):
		if it.has_meta("chest"):
			it.enabled = not get_v("chest", false)


func _set_solid(n: Node3D, on: bool) -> void:
	for c in n.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", not on)


func cleansed() -> bool:
	return state != null and state.has_flag("barrow_cleansed")


## Violet while the seal bleeds; gold once it is quiet.
func _colour() -> void:
	var quiet := cleansed()
	var c := GOLD if quiet else VIOLET
	for m in _glows:
		m.set_shader_parameter("gold", c)
	for l in _lights:
		l.light_color = c.lerp(Color.WHITE, 0.42)
	for f in _fires:
		f.material_override = Structures.flame_mat(Structures.OATHFIRE if quiet else Structures.WITCHFIRE)
	if _crystal:        # burnt out, and no longer growing
		_crystal.set_shader_parameter("fade", 0.12 if quiet else 1.0)
		_crystal.set_shader_parameter("energy", 0.2 if quiet else 1.6)
	if _door_mat:
		_door_mat.set_shader_parameter("glow", 0.22 if quiet else 0.55)


func _show_stones() -> void:
	for id in _stone_nodes:
		_stone_nodes[id].mat.set_shader_parameter("glow", 1.15 if id in _lit else 0.0)
		_stone_nodes[id].use.enabled = not id in _lit
	if _gate_mat:
		_gate_mat.set_shader_parameter("glow", 0.95 * _lit.size() / ORDER.size())


## The five stones: right order opens the way; a wrong one silences them all and wakes something.
func touch(id: String) -> void:
	if get_v("gate", false) or id in _lit:
		return
	if ORDER[_lit.size()] == id:
		_lit.append(id)
		_show_stones()
		if world.audio:
			world.audio.sfx("discover", -8.0, 0.8 + 0.1 * _lit.size())
		if _lit.size() == ORDER.size():
			_open_gate()
	else:
		_lit.clear()
		_show_stones()
		hud.toast("The stones go dark. Something stirs.", "warn")
		if world.audio:
			world.audio.sfx("rubble", -6.0, 0.8)
		if foes.filter(func(c): return is_instance_valid(c) and c.alive()).size() < 2:
			_shade(spot(0.0, -33.6), 0.7)


func _open_gate() -> void:
	set_v("gate", true)
	state.set_flag("barrow_gate")
	_set_solid(_gate, false)
	create_tween().tween_property(_gate, "position:y", -2.7, 2.2).set_trans(Tween.TRANS_SINE)
	if world.audio:
		world.audio.sfx("rubble", 0.0, 0.7)
	player.shake = maxf(player.shake, 0.12)
	hud.toast("Stone grinds on stone. The way on is open.", "quest")


func open_door() -> void:
	if get_v("open", false):
		return
	set_v("open", true)
	create_tween().tween_property(_door, "position:x", 2.9, 2.4).set_trans(Tween.TRANS_SINE)
	get_tree().create_timer(1.2).timeout.connect(func() -> void: _set_solid(_door, false))
	if world.audio:
		world.audio.sfx("rubble", 0.0, 0.8)
	if BricktonFarm.instance and BricktonFarm.instance.verdict() == "spare":
		_call_ally()


func _shade(at: Vector3, health := 1.0) -> Creature:
	if world.features == null:
		return null
	var c: Creature = world.features.spawn_creature("frost_spirit", at, "barrow", {"tint": [VIOLET.r, VIOLET.g, VIOLET.b], "health": health, "name": ""})
	if c:
		c.set_meta("corrupted", true)
		c.mat.set_shader_parameter("use_tex", false)   # not ice: smoke and violet light
		c.mat.set_shader_parameter("tint", 0.1)
		c.mat.set_shader_parameter("body_alpha", 0.8)
		c.mat.set_shader_parameter("glow_energy", 1.7)
		c.mat.set_shader_parameter("glow_color", Color(0.42, 0.12, 0.85))
		c.cfg.leash = 30.0
		c.cfg["drops"] = {}
		c.state = Creature.State.CHASE
		c.timer = 20.0
		foes.append(c)
	return c


# ---------- The Grey Mother at your side ----------

## If you spared the pack, she is waiting at the barrow, and comes in with you.
func _call_ally() -> void:
	if ally or world.features == null or BricktonFarm.instance == null:
		return
	ally = BricktonFarm.instance._animal("wolf", spot(-3.0, 5.0), 2.0, {"flee_radius": 0.0, "calm_radius": 1.0, "scale": [1.28, 1.28], "health": 260, "walk_speed": 3.6, "damage": 15, "scavenger": false, "leash": 200.0})
	if ally:
		ally.ally = true
		ally.unique = true
		var l := Structures.label(ally, "The Grey Mother", Vector3(0, 1.75, 0), 40, Color(1.0, 0.9, 0.7))
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.visibility_range_end = 22.0
		hud.toast("The Grey Mother steps out of the trees, and does not growl.", "quest")


func _ally_update() -> void:
	if ally == null or not is_instance_valid(ally) or not ally.alive():
		return
	var best: Node3D = null
	var near := 13.0
	for c in get_tree().get_nodes_in_group("creatures"):
		if c == ally or not c.alive() or not (c in foes or c is Boss):
			continue
		var d: float = c.global_position.distance_to(ally.global_position)
		if d < near:
			near = d
			best = c
	if best:
		ally.threat = best
		ally.temper = "threaten"
		ally.cfg.aggro_radius = 14.0
		if ally.state in [Creature.State.IDLE, Creature.State.GRAZE, Creature.State.WALK, Creature.State.RETURN]:
			ally.state = Creature.State.CHASE
			ally.timer = 12.0
	else:
		ally.temper = "flee"
		ally.threat = null
		var to := player.global_position - ally.global_position
		ally.home = player.global_position
		if to.length() > 40.0:
			ally.global_position = player.global_position - to.normalized() * 6.0
		elif to.length() > 4.0:
			ally.state = Creature.State.WALK
			ally.target = player.global_position - to.normalized() * 2.6
	if cleansed() and not inside(ally.global_position) and ally.global_position.distance_to(player.global_position) > 14.0:
		ally.queue_free()   # back to her pups
		ally = null


# ---------- Every frame ----------

func _process(delta: float) -> void:
	if world == null or not world.booted:
		return
	if _epoch != RegionStore.epoch:
		refresh()
	if _inside == null:
		return
	_t += delta
	var here := inside(player.global_position)
	if not cleansed():
		var beat := 0.75 + 0.25 * sin(_t * 1.6)
		if _seal_mat:
			_seal_mat.set_shader_parameter("glow", 0.95 * beat)
	_vents_update(delta, here)
	_ally_update()
	if not here:
		return
	var l := global_transform.affine_inverse() * player.global_position
	# The hall wakes when you walk into it.
	if l.z < -9.0 and not _hall_seen and not get_v("hall", false):
		_hall_seen = true
		for e in [[-2.6, -15.0], [2.6, -15.0], [0.0, -16.2]]:
			_shade(spot(e[0], e[1]))
		hud.toast("Something rises off the biers.", "warn")
	if _hall_seen and not get_v("hall", false) and foes.filter(func(c): return is_instance_valid(c) and c.alive()).is_empty():
		set_v("hall", true)
		state.set_flag("barrow_hall")


## The floor bursts in turns: count, then run.
func _vents_update(delta: float, here: bool) -> void:
	_vent_hurt = maxf(0.0, _vent_hurt - delta)
	var quiet := cleansed()
	for i in _vents.size():
		var v: Dictionary = _vents[i]
		var t := fposmod(_t - i * 0.75, VENT_CYCLE)
		var on := t < VENT_ON and not quiet
		var warn := t > VENT_CYCLE - 0.6 and not quiet
		(v.mat as ShaderMaterial).set_shader_parameter("glow", 2.6 if on else (1.3 if warn else (0.0 if quiet else 0.35)))
		var puff: CPUParticles3D = v.puff
		puff.emitting = on and here
		puff.visible = t < VENT_ON + puff.lifetime and not quiet      # (at rest its sparks all sit in one bright spot)
		if on and here and _vent_hurt <= 0.0:
			var l := global_transform.affine_inverse() * player.global_position
			if absf(l.z - float(v.z)) < 0.75 and l.y < 1.0:
				_vent_hurt = 0.8
				player.take_damage(VENT_DAMAGE, Vector3.INF)


func _on_quest_event(what: String) -> void:
	match what:
		"barrow_open":
			open_door()
		"oath_mark":
			_mark()


## The seal goes quiet under your hand, and leaves its mark on you.
func _mark() -> void:
	state.set_flag("barrow_cleansed")
	state.set_flag("oath_mark")
	_colour()
	if _seal_mat:
		_seal_mat.set_shader_parameter("glow", 1.2)
	player.body.set_mark(true)
	player.shake = maxf(player.shake, 0.2)
	if player.fx:
		player.fx.parry(player.global_position + Vector3.UP * 1.2, Vector3.UP)
	if world.audio:
		world.audio.sfx("oath", 0.0)
	if BricktonFarm.instance:
		BricktonFarm.instance.refresh()
