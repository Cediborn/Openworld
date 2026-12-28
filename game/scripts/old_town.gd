class_name OldTown
extends Node3D
## The first Kwaeso, in the forest beyond the river (act 4). Its house and walls are a BlenderSite (tools/blender/
## old_town.py); this puts up what goes with them: the great silk-cotton tree with the green on the walls (tools/blender/
## old_tree.py), the golden webs high in its boughs, the light that falls through the door, and the eleven stools.
##
## place(x, y) is the site's own ground: the tree at (0, 14), the stool house before it with its door towards -y, the open
## ground round (0, -8), and the path from the river coming in from -y.

const NEAR := 80.0                ## metres: the tree in full; beyond it the light one, as far as you can see
const REACH := 1400.0
const STOOLS := 11
const RING := Vector2(0.0, 6.15)  ## the middle of the ring of stools, in the house
const RING_R := 2.35
## Webs: [bough, from, to (0..1 along it), the other bough, from, to, strands across, along, how deep it hangs]
const WEBS := [[6, 0.30, 0.80, 8, 0.22, 0.86, 22, 13, 1.5], [7, 0.30, 0.95, 6, 0.42, 0.86, 22, 13, 1.7], [0, 0.45, 0.95, 8, 0.40, 1.0, 18, 11, 1.4], [5, 0.40, 0.9, 7, 0.22, 0.8, 16, 11, 1.2]]

static var instance: OldTown

var site: BlenderSite
var data: WorldData
var few := false
## What old_tree.py wrote down: "walk" (the low bough), "boughs", "ends", "top".
var tree := {}
var stools: Array[Node3D] = []
var webs: MeshInstance3D
var beam: MeshInstance3D
var _web_mat: ShaderMaterial
var _beam_mat: ShaderMaterial
var _lamps: Array[OmniLight3D] = []


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(world_data: WorldData, s: BlenderSite, mobile: bool) -> void:
	data = world_data
	site = s
	few = mobile
	name = "OldTown"
	transform = s.transform
	tree = JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/old_tree.json"))
	_plant()
	_webs()
	_stools()
	_light()


## A place in the old town, in the world.
func place(x: float, y: float, h := 0.0) -> Vector3:
	return to_global(Vector3(x, h, -y))


## Which way it is there: 0 looks at the tree, 180 at the river.
func facing(degrees: float) -> float:
	return rotation.y + PI + deg_to_rad(degrees)


# ---------- The tree ----------

func _plant() -> void:
	var scene: Node = (Preloader.fetch("res://assets/vegetation/old_tree.glb") as PackedScene).instantiate()
	var parts := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		parts[str(mi.name)] = mi.mesh
	scene.free()
	var kind := Trees.KAPOK / Trees.KINDS
	for light: bool in [false, true]:
		var mi := MeshInstance3D.new()
		mi.name = "Tree" + ("Lite" if light else "")
		mi.mesh = parts["OldTree_lite" if light else "OldTree_near"]
		mi.set_surface_override_material(0, Trees.bark_material(kind))
		mi.set_surface_override_material(1, Trees.leaf_material(kind))
		var swap := NEAR * (0.55 if few else 1.0)
		mi.visibility_range_begin = swap if light else 0.0
		mi.visibility_range_end = REACH if light else swap
		add_child(mi)
	for green: String in ["Ferns", "Creepers"]:
		var mi := MeshInstance3D.new()
		mi.name = green
		mi.mesh = parts[green]
		mi.set_surface_override_material(0, Trees.leaf_material(Trees.BROAD / Trees.KINDS if green == "Ferns" else kind))
		mi.visibility_range_end = 90.0 if few else 150.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if few else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
	var boxes := []
	for c: Dictionary in tree.colliders:
		boxes.append([Vector3(c.s[0], c.s[1], c.s[2]), Transform3D(Basis.from_euler(Vector3(c.r[0], c.r[1], 0.0)), Vector3(c.c[0], c.c[1], c.c[2]))])
	var body := SolidParts.boxes(boxes)
	body.name = "Wood"
	add_child(body)


# ---------- The webs ----------

func _webs() -> void:
	var st := GoldenThread.begin()
	for k in WEBS.size():
		var w: Array = WEBS[k]
		GoldenThread.web(st, _part(w[0], w[1], w[2]), _part(w[3], w[4], w[5]), w[6], w[7], w[8], 5 + k)
	webs = MeshInstance3D.new()
	webs.name = "Webs"
	webs.mesh = st.commit()
	_web_mat = GoldenThread.material(0.008, 0.7)
	webs.material_override = _web_mat
	webs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	webs.visibility_range_end = 160.0
	add_child(webs)


## Points along one of the great boughs, on its underside.
func _part(bough: int, from: float, to: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for p: Array in tree.boughs[bough]:
		pts.append(Vector3(p[0], p[1], p[2]))
	var out := PackedVector3Array()
	for i in 7:
		out.append(GoldenThread._on(pts, lerpf(from, to, i / 6.0)) - Vector3.UP * 0.12)
	return out


# ---------- The stools ----------

func _stools() -> void:
	var scene: Node = (Preloader.fetch("res://assets/sites/stools.glb") as PackedScene).instantiate()
	var kinds: Array[Mesh] = []
	for n in ["StoolA", "StoolB", "StoolC"]:
		kinds.append((scene.find_child(n, true, false) as MeshInstance3D).mesh)
	scene.free()
	var old: StandardMaterial3D = Sandstone.material("OldWood")
	for i in STOOLS:
		var holder := Node3D.new()
		holder.name = "Stool%d" % i
		var mi := MeshInstance3D.new()
		mi.name = "Wood"
		mi.mesh = kinds[[0, 2, 0, 1, 0, 2, 0, 1, 2, 0, 1][i]]
		var m: StandardMaterial3D = old.duplicate()
		m.albedo_color = Color(1.0, 0.98, 0.95) * [0.95, 0.62, 1.15, 0.80, 0.52, 1.05, 0.70, 1.25, 0.88, 0.60, 1.35][i]
		m.uv1_offset = Vector3(i * 0.31, i * 0.17, 0)
		mi.set_surface_override_material(0, m)
		mi.visibility_range_end = 60.0
		holder.add_child(mi)
		add_child(holder)
		stools.append(holder)
		var a := deg_to_rad(34.0 + 292.0 * i / (STOOLS - 1))
		stand_stool(i, Vector2(RING.x - sin(a) * RING_R, RING.y - cos(a) * RING_R), a)


## Puts stool i at a place of the site's ground, facing the middle of its ring (a: the way round, 0 = from the door).
func stand_stool(i: int, at: Vector2, a: float) -> void:
	stools[i].position = Vector3(at.x, _floor(at), -at.y)
	stools[i].rotation = Vector3(0, -a, 0)


## Lays stool i on its side (how far: 0 stands, 1 lies), the way you do when you get up. It goes over its own edge.
func lay_stool(i: int, how_far: float) -> void:
	var wood: Node3D = stools[i].get_node("Wood")
	var edge := Vector3(0, 0, 0.164)
	wood.transform = Transform3D(Basis(), edge) * Transform3D(Basis(Vector3.RIGHT, how_far * PI * 0.5), Vector3.ZERO) * Transform3D(Basis(), -edge)


## The way every one of them stands in the house: in their ring, upright or on their sides.
func stools_home(lying: float, out: Array = []) -> void:
	for i in STOOLS:
		var a := deg_to_rad(34.0 + 292.0 * i / (STOOLS - 1))
		stand_stool(i, Vector2(RING.x - sin(a) * RING_R, RING.y - cos(a) * RING_R), a)
		lay_stool(i, lying)
		stools[i].visible = not i in out


## How high the ground is there, in the site.
func _floor(at: Vector2) -> float:
	var g := place(at.x, at.y)
	return data.height(g.x, g.z) - global_position.y if is_inside_tree() else 0.18


# ---------- The light through the door ----------

func _light() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A beam: the doorway's four corners, and where they fall on the floor.
	var top := 2.2
	var from: Array[Vector3] = [Vector3(-0.62, 0.22, -2.75), Vector3(0.62, 0.22, -2.75), Vector3(0.62, top, -2.75), Vector3(-0.62, top, -2.75)]
	var to: Array[Vector3] = [Vector3(-0.25, 0.20, -3.1), Vector3(1.05, 0.20, -3.1), Vector3(1.75, 0.20, -6.9), Vector3(0.35, 0.20, -6.9)]
	for s in 7:            # sheets of lit dust, one behind the other
		var f := s / 6.0
		var a := from[0].lerp(from[1], f)
		var b := from[3].lerp(from[2], f)
		var c := to[3].lerp(to[2], f)
		var d := to[0].lerp(to[1], f)
		for q: Array in [[a, Vector2(0, 0)], [b, Vector2(0, 1)], [c, Vector2(1, 1)], [a, Vector2(0, 0)], [c, Vector2(1, 1)], [d, Vector2(1, 0)]]:
			st.set_uv(q[1])
			st.set_uv2(Vector2(f, 0))
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(q[0])
	beam = MeshInstance3D.new()
	beam.name = "Beam"
	beam.mesh = st.commit()
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = load("res://shaders/spatial_light_beam.gdshader")
	_beam_mat.set_shader_parameter("dust", Props.noise())
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visibility_range_end = 45.0
	add_child(beam)
	# Under so many leaves it would be night at noon: what comes through them, and what the red walls throw back.
	_lamps = [_lamp(Vector3(0, 6.5, 7.0), Color(1.0, 0.93, 0.74), 26.0), _lamp(Vector3(0, 2.0, -4.6), Color(1.0, 0.87, 0.70), 9.0)]


func _lamp(at: Vector3, colour: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = colour
	l.omni_range = reach
	l.omni_attenuation = 0.8
	l.light_specular = 0.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	add_child(l)
	return l


var _fires: Node3D
var _fire := 0.0

## Bowls of oil on poles, all round the open ground: for a night when people are out here (act 4). The light under the
## tree is theirs then.
func light_fires(on: bool) -> void:
	_fire = move_toward(_fire, 1.0 if on else 0.0, 0.2)
	if on and _fires == null:
		_fires = Node3D.new()
		add_child(_fires)
		for i in 7:
			var a := deg_to_rad(42.0 + 276.0 * i / 6.0)
			var pole := KinYard.thing("LampPole")
			_fires.add_child(pole)
			var at := place(-sin(a) * FIRES, -8.0 + cos(a) * FIRES)
			at.y = data.height(at.x, at.z)
			pole.global_position = at
			pole.rotation.y = i * 1.3
			Structures.flame(pole, Vector3(0.03, 1.84, 0), 0.34)
	elif not on and _fires and _fire <= 0.0:
		_fires.queue_free()
		_fires = null


## How far the bowls stand from the middle of the open ground, metres.
const FIRES := 11.6

## 0 day .. 1 night.
func set_night(amount: float) -> void:
	if _web_mat:
		_web_mat.set_shader_parameter("day", 1.0 - amount)
	if _beam_mat:
		_beam_mat.set_shader_parameter("bright", 1.0 - amount)
		beam.visible = amount < 0.95
	if _lamps.size() == 2:
		_lamps[0].light_energy = lerpf(1.9, 0.12 + 1.9 * _fire, amount)
		_lamps[0].light_color = Color(1.0, 0.93, 0.74).lerp(Color(1.0, 0.66, 0.36), _fire * amount)
		_lamps[1].light_energy = lerpf(1.8, 0.7, amount)
