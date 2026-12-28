class_name KinYard
extends Node3D
## Auntie Yaa's yard at Kwaeso (act 4): a long low table, a fire with the soup on it, and more stools than there ought to
## be. It lies between the ring path and the twins' house, beside the path to their door. Model: tools/blender/kin_yard.py;
## the stools are those of the old town (stools.glb). ActFour puts it up once the act has begun, and it stays.
##
## place(x, y) is the yard's own ground: the table at (4.4, 0), the fire at (-4, 0.4), -y towards the round hall.

const BEARING := 180.0          ## of the round village
const OUT := 34.0
const TABLE := Vector2(4.4, 0.0)
const HEARTH := Vector2(-4.0, 0.4)
## Round the table: x, y from its middle, and which way (0: at the hall). The last but one is Nana Asare's.
const SEATS := [[-0.86, -0.98, 180.0], [0.0, -0.98, 180.0], [0.86, -0.98, 180.0], [-0.86, 0.98, 0.0], [0.0, 0.98, 0.0], [0.86, 0.98, 0.0], [1.78, 0.0, -90.0], [-1.78, 0.0, 90.0]]
const HIS := 6
const SEAT_H := 0.49

static var instance: KinYard

var village: Kwaeso
var stools: Array[Node3D] = []
var hearth: Interactable
var _light: OmniLight3D
var _lamp: OmniLight3D
## Bowls of oil on poles, round the table (kin_yard.py).
const LAMPS := [Vector2(2.1, 1.9), Vector2(7.0, 1.75), Vector2(4.6, -2.45)]


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


static func make(under: Node3D, k: Kwaeso, few: bool) -> KinYard:
	var y := KinYard.new()
	y.name = "KinYard"
	y.village = k
	k.add_child(y)
	y.transform = k.frame(BEARING, OUT)
	y._build(few)
	return y


func _build(few: bool) -> void:
	var m: Node3D = (load("res://assets/sites/kin_yard.glb") as PackedScene).instantiate()
	Sandstone.dress(m)
	add_child(m)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 70.0 if few else 130.0
	var parts := []
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/kin_yard.json")).colliders:
		parts.append([Vector3(c.s[0], c.s[1], c.s[2]), Transform3D(Basis.from_euler(Vector3(c.r[0], c.r[1], 0.0)), Vector3(c.c[0], c.c[1], c.c[2]))])
	add_child(SolidParts.boxes(parts))
	Structures.flame(self, Vector3(HEARTH.x, 0.07, -HEARTH.y), 0.46)
	Structures.flame(self, Vector3(HEARTH.x + 0.16, 0.05, -HEARTH.y + 0.14), 0.34)
	_light = Structures.flame_light(self, Vector3(HEARTH.x, 1.2, -HEARTH.y), Color(1.0, 0.62, 0.28), 2.0, 11.0)
	for q: Vector2 in LAMPS:
		Structures.flame(self, Vector3(q.x + 0.03, 1.94, -q.y), 0.24)
	_lamp = Structures.flame_light(self, Vector3(TABLE.x + 0.2, 2.5, -TABLE.y + 0.5), Color(1.0, 0.70, 0.38), 2.6, 12.0)
	for i in SEATS.size():
		var s := KinYard.stool(i)
		add_child(s)
		var q: Array = SEATS[i]
		s.position = Vector3(TABLE.x + q[0], 0.0, -(TABLE.y + q[1]))
		s.rotation.y = deg_to_rad(q[2])
		s.set_meta("seat_h", SEAT_H)
		stools.append(s)


## One of the three stools of stools.glb, dressed.
static func stool(i: int) -> Node3D:
	var scene: Node = (Preloader.fetch("res://assets/sites/stools.glb") as PackedScene).instantiate()
	var holder := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Wood"
	mi.mesh = (scene.find_child(["StoolA", "StoolC", "StoolB"][i % 3], true, false) as MeshInstance3D).mesh
	scene.free()
	var m: StandardMaterial3D = Sandstone.material("OldWood").duplicate()
	m.albedo_color = Color(1.0, 0.95, 0.88) * [1.25, 1.05, 1.4, 0.95, 1.3, 1.15, 0.72, 1.1][i % 8]
	m.uv1_offset = Vector3(i * 0.23, i * 0.41, 0)
	mi.set_surface_override_material(0, m)
	mi.visibility_range_end = 60.0
	holder.add_child(mi)
	return holder


## One of the small things (kin_things.glb): "Pipe", "Comb", "Net", "Snare", "Hat", "Ladle", "Stick", "Goat", "Stone",
## "DrumTall", "DrumPair", "DrumSmall", "LampPole", "NetPoles", "Grave", "SupperMat", "Shell".
static func thing(what: String) -> MeshInstance3D:
	var scene: Node = (Preloader.fetch("res://assets/sites/kin_things.glb") as PackedScene).instantiate()
	var mi := MeshInstance3D.new()
	mi.name = what
	mi.mesh = (scene.find_child(what, true, false) as MeshInstance3D).mesh
	scene.free()
	for s in mi.mesh.get_surface_count():
		var was := mi.mesh.surface_get_material(s)
		if was:
			mi.set_surface_override_material(s, Sandstone.material(was.resource_name))
	if what == "Stone":
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.24
		m.metallic_specular = 0.7
		m.emission_enabled = true
		m.emission = Color(0.10, 0.75, 0.35)
		m.emission_energy_multiplier = 0.5
		mi.set_surface_override_material(0, m)
		var l := OmniLight3D.new()
		l.light_color = Color(0.42, 1.0, 0.60)
		l.omni_range = 1.5
		l.shadow_enabled = false
		l.position = Vector3(0, 0.12, 0)
		mi.add_child(l)
		mi.ready.connect(func() -> void: _beat(mi, m, l), CONNECT_ONE_SHOT)
	return mi


## It beats like a heart, twice and a rest.
static func _beat(on: Node, m: StandardMaterial3D, l: OmniLight3D) -> void:
	var glow := func(v: float) -> void:
		m.emission_energy_multiplier = 0.45 + 1.1 * v
		l.light_energy = 0.55 + 0.9 * v
	glow.call(0.0)
	var t := on.create_tween().set_loops()
	for b: Array in [[0.0, 1.0, 0.09], [1.0, 0.25, 0.20], [0.25, 0.75, 0.09], [0.75, 0.0, 0.42]]:
		t.tween_method(glow, b[0], b[1], b[2])
	t.tween_interval(0.35)


## The ground (or floor) of a place in the yard, in the world.
static func at(k: Kwaeso, x: float, y: float) -> Vector3:
	var p := k.to_global(Vector3(x, 0.0, -OUT - y))
	return Vector3(p.x, k.data.height(p.x, p.z), p.z)


## Where somebody sits who has this stool: {"at", "yaw", "anim"}.
static func seat(k: Kwaeso, i: int) -> Dictionary:
	var q: Array = SEATS[i]
	var yaw := k.rotation.y + deg_to_rad(q[2])
	var p := KinYard.at(k, TABLE.x + q[0], TABLE.y + q[1])
	p += Vector3(sin(yaw), 0, cos(yaw)) * 0.09
	p.y += SEAT_H + Furniture.THIGH_R - float(Furniture.SIT_POSE.Sit_Rest.hip_y)
	return {"at": p, "yaw": yaw, "anim": "Sit_Rest", "floor": true}


func _process(_delta: float) -> void:
	if _light:
		_light.light_energy = 2.0 * (0.88 + 0.12 * sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0047))
