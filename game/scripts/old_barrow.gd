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
const VENTS := [-19.2, -21.6, -24.0]
const VENT_CYCLE := 3.3
const VENT_ON := 1.1
const VENT_DAMAGE := 10.0
## The stones as they stand in the chamber (x, z), and the order that wakes them.
const STONES := [["drum", -3.9, -29.2], ["crown", -2.6, -33.0], ["wave", 0.0, -28.4], ["blade", 2.6, -33.0], ["coin", 3.9, -29.2]]
const ORDER := ["crown", "blade", "coin", "drum", "wave"]
const STONE_NAMES := {"crown": "the stone of the crown", "blade": "the stone of the blade", "coin": "the stone of the golden coin", "drum": "the stone of the drum", "wave": "the stone of the wave"}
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
var _violet_mats: Array[StandardMaterial3D] = []
var _seal_mat: StandardMaterial3D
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
	return 95.0


func is_streamed_in() -> bool:
	return _inside != null


## Everything under the mound is made as you come through the wood, and freed when you leave.
func stream_in() -> void:
	if _inside:
		return
	_inside = Node3D.new()
	add_child(_inside)
	_build_rooms()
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
	_gate = null
	_seal_mat = null
	_stone_nodes.clear()
	_vents.clear()
	_lights.clear()
	_violet_mats = _violet_mats.slice(0, 1)   # the sign over the door stays


# ---------- Stone ----------

## Everything indoors: the sun never reaches it (see StoneModel.SUNLESS).
func _in(mi: GeometryInstance3D) -> GeometryInstance3D:
	mi.layers = StoneModel.SUNLESS
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _block(size: Vector3, pos: Vector3, mat: Material, solid := true, rot := Vector3.ZERO) -> MeshInstance3D:
	return _in(Structures.box(_inside, size, pos, mat, rot, solid))


func _build_rooms() -> void:
	var stone := AncientSite.slot_material("stone", Color(0.8, 0.78, 0.74))
	var rough := AncientSite.slot_material("granite", Color(0.82, 0.82, 0.8))
	var slab := AncientSite.slot_material("floor", Color(0.9, 0.88, 0.86))
	for i in ROOMS.size():
		var r: Array = ROOMS[i]
		var z0: float = r[0]
		var z1: float = r[1]
		var hw: float = r[2]
		var h: float = r[3]
		var mid := (z0 + z1) * 0.5
		var length := z0 - z1
		var hall := hw > 3.0
		_block(Vector3(hw * 2.0 + WALL * 2.0, 0.5, length), Vector3(0, -0.25, mid), slab)
		_block(Vector3(hw * 2.0 + WALL * 2.0, 0.5, length), Vector3(0, h + 0.25, mid), rough)
		for s in [-1.0, 1.0]:
			_block(Vector3(WALL, h, length), Vector3(s * (hw + WALL * 0.5), h * 0.5, mid), stone if not hall else rough)
		if hall:
			# End walls, open where the passages come in.
			for e in [[z0, float(ROOMS[i - 1][2]), float(ROOMS[i - 1][3])], [z1, float(ROOMS[i + 1][2]) if i + 1 < ROOMS.size() else 0.0, float(ROOMS[i + 1][3]) if i + 1 < ROOMS.size() else 0.0]]:
				var gap: float = e[1]
				var side := hw - gap
				for s in [-1.0, 1.0]:
					_block(Vector3(side, h, WALL), Vector3(s * (gap + side * 0.5), h * 0.5, e[0]), rough)
				if gap > 0.0:
					_block(Vector3(gap * 2.0, h - e[2], WALL), Vector3(0, (h + e[2]) * 0.5, e[0]), stone)
			# Corbelled corners and pillars: rough courses stepping in under the roof.
			for s in [-1.0, 1.0]:
				_block(Vector3(0.5, 0.45, length), Vector3(s * (hw - 0.2), h - 0.22, mid), stone, false)
				_block(Vector3(0.28, 0.4, length), Vector3(s * (hw - 0.1), h - 0.62, mid), stone, false)
				var n := 2 if hw < 6.0 else 3
				for k in n:
					var z := lerpf(z0 - 1.4, z1 + 1.4, float(k) / (n - 1))
					_block(Vector3(0.62, h, 0.62), Vector3(s * (hw - 0.3), h * 0.5, z), stone)
					_block(Vector3(0.84, 0.3, 0.84), Vector3(s * (hw - 0.3), 0.15, z), rough, false)
		else:
			# Upright slabs along the passages, a little out of true.
			for k in int(length / 1.5):
				for s in [-1.0, 1.0]:
					_block(Vector3(0.16, h * 0.92, 0.95), Vector3(s * (hw - 0.05), h * 0.46, z0 - 0.75 - k * 1.5), rough, false, Vector3(0, 0, s * 0.03 * sin(k * 2.7 + s)))


## The grassed mound over it all.
func _build_mound() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 26
	var nz := 44
	var hx := 13.5
	var z_front := 1.4
	var z_back := -59.0
	var faces := PackedVector3Array()
	var pts := []
	for j in nz + 1:
		var row := []
		for i in nx + 1:
			var x := lerpf(-hx, hx, float(i) / nx)
			var z := lerpf(z_front, z_back, float(j) / nz)
			var w := global_transform * Vector3(x, 0, z)
			var ground := data.terrain_height(w.x, w.z) - floor_y
			# Steep sides, a flat-topped ridge that rises towards the Warden's chamber.
			var top := lerpf(4.1, 6.5, smoothstep(-20.0, -42.0, z))
			var ex := pow(absf(x) / hx, 3.2)
			var ez := pow(clampf((z - (z_back + 9.0)) / -9.0, 0.0, 1.0), 2.4)
			# The shoulders slope down to the front; only the doorway is cut straight.
			var ef := pow(clampf((z + 5.0) / 6.4, 0.0, 1.0), 1.6) * smoothstep(2.6, 7.0, absf(x))
			var f := clampf(1.0 - maxf(ex, maxf(ez, ef)), 0.0, 1.0)
			var bump := 0.18 * sin(x * 1.1 + z * 0.4) + 0.12 * sin(z * 0.9)
			row.append(Vector3(x, maxf(lerpf(ground - 0.35, top + bump, smoothstep(0.0, 0.75, f)), ground - 0.35), z))
		pts.append(row)
	for j in nz:
		for i in nx:
			for q in [[j, i], [j + 1, i], [j, i + 1], [j, i + 1], [j + 1, i], [j + 1, i + 1]]:
				var p: Vector3 = pts[q[0]][q[1]]
				faces.append(p)
				st.set_smooth_group(0)
				st.set_uv(Vector2(p.x, p.z) * 0.25)
				st.add_vertex(p)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Structures.tex_mat_any(["leafy_grass", "sparse_grass", "forest_floor"], Color(0.46, 0.6, 0.3), 0.3)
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


## The way in: two great uprights and a lintel, dry-stone wings, the slab across the door.
func _build_front() -> void:
	var stone := Structures.old_stone(Color(0.74, 0.73, 0.68))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for s in [-1.0, 1.0]:
		Structures.box(self, Vector3(1.0, 3.7, 1.1), Vector3(s * 2.05, 1.6, 1.0), stone, Vector3(0.02, 0.06 * s, 0.03 * s), true)
		for c in 6:
			for k in 6 - c / 2:
				Structures.box(self, Vector3(rng.randf_range(0.8, 1.25), 0.56, rng.randf_range(0.7, 0.95)), Vector3(s * (3.1 + k * 1.05 + rng.randf_range(-0.1, 0.1)), 0.05 + c * 0.55, 0.75 - k * 0.12 - c * 0.08), stone,
					Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.04, 0.04)))
		Structures.collider(self, Vector3(6.4, 3.4, 0.9), Vector3(s * 5.6, 1.5, 0.6))
	Structures.box(self, Vector3(5.6, 0.95, 1.35), Vector3(0, 3.75, 0.95), stone, Vector3(0.02, 0.0, 0.015), true)
	# The Wardens' sign over the door: an eye in a broken circle, faintly violet.
	var sign_m := Structures.glow_mat(VIOLET, 1.1).duplicate() as StandardMaterial3D
	_violet_mats.append(sign_m)
	for k in 9:
		var a := TAU * k / 11.0 - 0.6
		Structures.box(self, Vector3(0.05, 0.17, 0.03), Vector3(cos(a) * 0.3, 3.76 + sin(a) * 0.3, 1.64), sign_m, Vector3(0, 0, a))
	Structures.sphere(self, 0.075, Vector3(0, 3.76, 1.63), sign_m, Vector3(1.5, 0.8, 0.4))
	# Standing stones in a loose ring before it.
	for e in [[-5.6, 6.0, 2.4], [-3.4, 9.6, 1.9], [3.8, 9.2, 2.2], [6.2, 5.4, 1.7]]:
		var w := global_transform * Vector3(e[0], 0, e[1])
		Structures.standing_stone(self, Vector3(e[0], data.terrain_height(w.x, w.z) - floor_y, e[1]), e[2], e[0])
	_door = Node3D.new()
	add_child(_door)
	_door.position = Vector3(0, 0, 0.35)
	Structures.box(_door, Vector3(3.1, 3.0, 0.4), Vector3(0, 1.45, 0), stone, Vector3.ZERO, true)
	Structures.box(_door, Vector3(0.07, 2.2, 0.05), Vector3(0.35, 1.4, 0.2), sign_m, Vector3(0, 0, 0.12))   # the crack it leaks from
	# Steps, if the ground falls away before the door.
	var foot := global_transform * Vector3(0, 0, 2.4)
	var rise := floor_y - data.terrain_height(foot.x, foot.z)
	for k in clampi(ceili(rise / 0.14), 1, 9):
		Structures.box(self, Vector3(3.4, 1.0, 0.42), Vector3(0, -0.5 - k * 0.13, 0.85 + k * 0.4), stone, Vector3.ZERO, true)


func _brazier(x: float, z: float, lit := true) -> void:
	var iron := Structures.plain(Color(0.12, 0.11, 0.11), 0.6, 0.6)
	_in(Structures.cyl(_inside, 0.3, 0.16, 0.24, Vector3(x, 0.98, z), iron, Vector3.ZERO, false, 12))
	_in(Structures.cyl(_inside, 0.05, 0.07, 0.95, Vector3(x, 0.47, z), iron, Vector3.ZERO, true, 8))
	if lit:
		var m := Structures.glow_mat(VIOLET, 2.2).duplicate() as StandardMaterial3D
		_violet_mats.append(m)
		var f := _in(Structures.sphere(_inside, 0.17, Vector3(x, 1.2, z), m, Vector3(1, 1.5, 1)))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lamp(x: float, y: float, z: float, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = VIOLET.lerp(Color.WHITE, 0.25)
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
	var bone := Structures.plain(Color(0.76, 0.72, 0.62), 0.9)
	var rough := AncientSite.slot_material("granite", Color(0.9, 0.88, 0.84))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	# The hall: stone biers with their dead long gone to bone, and a chest in the corner.
	for s in [-1.0, 1.0]:
		for z in [-10.6, -14.4]:
			_block(Vector3(1.0, 0.7, 2.2), Vector3(s * 4.0, 0.35, z), rough)
			for k in 7:
				_in(Structures.cyl(_inside, 0.022, 0.03, rng.randf_range(0.25, 0.48), Vector3(s * 4.0 + rng.randf_range(-0.3, 0.3), 0.74, z + rng.randf_range(-0.8, 0.8)), bone, Vector3(PI * 0.5, rng.randf() * TAU, 0), false, 6))
			_in(Structures.sphere(_inside, 0.11, Vector3(s * 4.0, 0.8, z - 0.85), bone, Vector3(0.9, 1, 1.15)))
	_brazier(-2.4, -12.5)
	_brazier(2.4, -12.5)
	_lamp(0, 2.6, -12.5, 2.0, 11.0)
	_lamp(0, 2.2, -3.5, 0.7, 7.0)
	# The passage: cracks in the floor that breathe.
	for z in VENTS:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.02, 0.08)
		m.emission_enabled = true
		m.emission = VIOLET
		m.emission_energy_multiplier = 0.4
		for k in 4:
			var c := _in(Structures.box(_inside, Vector3(1.9 - k * 0.3, 0.03, 0.08), Vector3(0, 0.02, z + (k - 1.5) * 0.2), m, Vector3(0, 0.5 * sin(k * 2.2), 0)))
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p := CPUParticles3D.new()
		p.amount = 26
		p.lifetime = 0.55
		p.emitting = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.1, 0.05, 0.4)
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
	_lamp(0, 2.0, -21.6, 0.8, 7.0)
	# The chamber of the five stones, and the mural that tells their order.
	for e in STONES:
		var n := Node3D.new()
		_inside.add_child(n)
		n.position = Vector3(e[1], 0, e[2])
		n.rotation.y = atan2(-float(e[1]), -30.5 - float(e[2]))
		_in(Structures.box(n, Vector3(0.75, 1.5, 0.4), Vector3(0, 0.75, 0), rough, Vector3(-0.05, 0, 0.02), true))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.24, 0.22, 0.2)
		m.emission_enabled = true
		m.emission = GOLD
		m.emission_energy_multiplier = 0.0
		_carve(n, e[0], m)
		var it := Interactable.new("Touch " + STONE_NAMES[e[0]], 1.7, func(_i: Interactable) -> void: touch(e[0]))
		n.add_child(it)
		it.position = Vector3(0, 0.3, 0.7)
		_stone_nodes[e[0]] = {"node": n, "mat": m, "use": it}
	_lamp(0, 3.0, -30.5, 1.7, 10.0)
	_mural()
	# The inner gate.
	_gate = Node3D.new()
	_inside.add_child(_gate)
	_gate.position = Vector3(0, 0, -36.5)
	_in(Structures.box(_gate, Vector3(3.3, 2.95, 0.45), Vector3(0, 1.47, 0), AncientSite.slot_material("stone", Color(0.7, 0.68, 0.66)), Vector3.ZERO, true))
	for k in 5:
		var a := TAU * k / 5.0 - PI * 0.5
		_in(Structures.sphere(_gate, 0.1, Vector3(cos(a) * 0.55, 1.5 + sin(a) * 0.55, 0.23), Structures.plain(Color(0.3, 0.28, 0.25), 0.7), Vector3(1, 1, 0.4)))
	# The Warden's chamber: the seal stone, cracked, on a stepped dais.
	for k in 3:
		_in(Structures.cyl(_inside, 2.3 - k * 0.5, 2.35 - k * 0.5, 0.18, Vector3(0, 0.09 + k * 0.18, -47.2), rough, Vector3.ZERO, true, 28))
	_seal_mat = StandardMaterial3D.new()
	_seal_mat.albedo_color = Color(0.08, 0.04, 0.12)
	_seal_mat.emission_enabled = true
	_seal_mat.emission = VIOLET
	_seal_mat.emission_energy_multiplier = 2.4
	_in(Structures.cyl(_inside, 0.42, 0.52, 1.5, Vector3(0, 1.25, -47.2), rough, Vector3(0.03, 0, 0.04), true, 5))
	for k in 5:
		var a := TAU * k / 5.0
		_in(Structures.box(_inside, Vector3(0.05, 1.3, 0.05), Vector3(cos(a) * 0.44, 1.3, -47.2 + sin(a) * 0.44), _seal_mat, Vector3(0.1 * sin(a), 0, 0.18 * cos(a))))
	for s in [-1.0, 1.0]:
		_brazier(s * 4.6, -41.2)
		_brazier(s * 4.6, -48.6)
	_lamp(0, 3.8, -44.5, 2.6, 15.0)
	# Violet crystal where the corruption has come up through the floor.
	for e in [[-5.2, -45.0, 1.4], [5.4, -44.0, 1.1], [-3.4, -50.0, 1.7], [3.6, -50.0, 1.2], [4.6, -9.4, 0.7], [-4.7, -33.6, 0.8]]:
		var cl := Structures.crystal_cluster(_inside, Vector3(e[0], 0, e[1]), VIOLET, 5, e[2], hash(str(e)), 1.6)
		for mi in cl.find_children("*", "MeshInstance3D", true, false):
			_in(mi)
			var m2 := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if m2 and not m2 in _violet_mats:
				_violet_mats.append(m2)
	# What the grandmother left: her satchel and lantern, against the wall by the stones.
	_in(Structures.box(_inside, Vector3(0.42, 0.3, 0.2), Vector3(-4.7, 0.16, -27.2), Structures.plain(Color(0.34, 0.2, 0.12), 0.8), Vector3(0.1, 0.6, 0.2)))
	_in(Structures.cyl(_inside, 0.07, 0.08, 0.2, Vector3(-4.2, 0.1, -27.0), Structures.plain(Color(0.4, 0.32, 0.16), 0.4, 0.7), Vector3(PI * 0.5, 0.4, 0), false, 8))
	_build_chest()


## Each stone's sign, cut into its face.
func _carve(n: Node3D, id: String, m: Material) -> void:
	var z := 0.215
	var bar := func(size: Vector2, at: Vector2, turn := 0.0) -> void:
		_in(Structures.box(n, Vector3(size.x, size.y, 0.03), Vector3(at.x, 0.95 + at.y, z), m, Vector3(-0.05, 0, turn)))
	match id:
		"crown":
			bar.call(Vector2(0.36, 0.05), Vector2(0, -0.12))
			for x in [-0.16, 0.0, 0.16]:
				bar.call(Vector2(0.045, 0.24), Vector2(x, 0.02 + (0.05 if x == 0.0 else 0.0)))
			for x in [-0.08, 0.08]:
				bar.call(Vector2(0.045, 0.16), Vector2(x, -0.03), 0.5 * signf(x))
		"blade":
			bar.call(Vector2(0.05, 0.46), Vector2(0, 0.04))
			bar.call(Vector2(0.24, 0.045), Vector2(0, -0.14))
		"coin":
			for k in 10:
				var a := TAU * k / 10.0
				bar.call(Vector2(0.04, 0.115), Vector2(cos(a), sin(a)) * 0.17, a)
			bar.call(Vector2(0.09, 0.09), Vector2.ZERO, PI * 0.25)
		"drum":
			for y in [-0.17, 0.17]:
				bar.call(Vector2(0.34, 0.045), Vector2(0, y))
			for e in [[-0.13, 0.35], [-0.045, -0.35], [0.045, 0.35], [0.13, -0.35]]:
				bar.call(Vector2(0.03, 0.34), Vector2(e[0], 0), e[1] * 0.6)
		"wave":
			for r in 3:
				for k in 5:
					bar.call(Vector2(0.1, 0.035), Vector2(-0.16 + k * 0.08, -0.13 + r * 0.13 + 0.025 * (1 if k % 2 == 0 else -1)), 0.5 if k % 2 == 0 else -0.5)


## Five figures with raised hands round a small light, painted on the chamber's west wall.
func _mural() -> void:
	var paint := [Color(0.45, 0.16, 0.12), Color(0.2, 0.26, 0.36), Color(0.62, 0.46, 0.16), Color(0.34, 0.26, 0.14), Color(0.16, 0.34, 0.36)]
	var x := -5.18
	_in(Structures.box(_inside, Vector3(0.04, 2.1, 4.6), Vector3(x, 1.75, -30.4), Structures.plain(Color(0.5, 0.46, 0.38), 0.95)))
	for k in 5:
		var m := Structures.plain(paint[k], 0.95)
		var z := -28.8 - k * 0.8
		_in(Structures.box(_inside, Vector3(0.02, 0.85, 0.3), Vector3(x + 0.03, 1.45, z), m))
		_in(Structures.sphere(_inside, 0.12, Vector3(x + 0.03, 2.0, z), m, Vector3(0.2, 1.1, 1)))
		_in(Structures.box(_inside, Vector3(0.02, 0.55, 0.07), Vector3(x + 0.03, 2.05, z - 0.2), m, Vector3(-0.35, 0, 0)))
	var light := Structures.glow_mat(GOLD, 0.7)
	_in(Structures.sphere(_inside, 0.13, Vector3(x + 0.03, 2.55, -30.4), light, Vector3(0.2, 1, 1)))
	var it := Interactable.new("Look at the painted wall", 2.4, func(_i: Interactable) -> void:
		world.story.open({"speaker": "", "lore": "The five who swore", "lines": [
			"Five figures, hands raised round a small light. Under each, a line in the old script. Elara has the words.",
			"\"The crown spoke first, for someone had to. The blade bowed, and answered.\"",
			"\"Gold came late, and loud. The drum remembered every name. The sea said nothing at all, and closed the ring.\""]}))
	_inside.add_child(it)
	it.position = Vector3(x + 0.9, 0.4, -30.4)


func _build_chest() -> void:
	var c := Node3D.new()
	_inside.add_child(c)
	c.position = Vector3(4.6, 0, -16.0)
	c.rotation.y = -PI * 0.5
	_in(Structures.box(c, Vector3(0.95, 0.55, 0.6), Vector3(0, 0.28, 0), Structures.wood(Color(0.42, 0.3, 0.2)), Vector3.ZERO, true))
	_in(Structures.box(c, Vector3(1.0, 0.12, 0.66), Vector3(0, 0.6, 0), Structures.wood(Color(0.36, 0.25, 0.16))))
	for x in [-0.32, 0.32]:
		_in(Structures.box(c, Vector3(0.07, 0.68, 0.68), Vector3(x, 0.33, 0), Structures.plain(Color(0.2, 0.18, 0.16), 0.5, 0.7)))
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
	probe.ambient_color = Color(0.075, 0.07, 0.1)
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
	if _inside == null:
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
	var c := GOLD if cleansed() else VIOLET
	for m in _violet_mats:
		m.albedo_color = c if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else m.albedo_color
		m.emission = c
	for l in _lights:
		l.light_color = c.lerp(Color.WHITE, 0.25)
	if _seal_mat:
		_seal_mat.emission = c


func _show_stones() -> void:
	for id in _stone_nodes:
		_stone_nodes[id].mat.emission_energy_multiplier = 2.2 if id in _lit else 0.0
		_stone_nodes[id].use.enabled = not id in _lit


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
		_seal_mat.emission_energy_multiplier = 2.4 * beat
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
		(v.mat as StandardMaterial3D).emission_energy_multiplier = 5.0 if on else (2.4 if warn else (0.0 if quiet else 0.4))
		(v.puff as CPUParticles3D).emitting = on and here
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
	_seal_mat.emission_energy_multiplier = 3.0
	player.body.set_mark(true)
	player.shake = maxf(player.shake, 0.2)
	if player.fx:
		player.fx.parry(player.global_position + Vector3.UP * 1.2, Vector3.UP)
	if world.audio:
		world.audio.sfx("oath", 0.0)
	if BricktonFarm.instance:
		BricktonFarm.instance.refresh()
