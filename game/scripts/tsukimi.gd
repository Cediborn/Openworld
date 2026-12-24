class_name Tsukimi
extends Node3D
## Tsukimi, the village that isn't on the map (act 2): a high valley in the mountains
## south-west of Hanakawa, with a lake, and the snow pass up to it.
##
## data/tsukimi.json describes it, in the valley's own frame (x to the right, z back towards the
## pass, as you look over the lake at the temple); tools/bake_world.gd carves the land from it and
## tools/world_generation/plant_tsukimi.py sets its trees. This node stands at the middle of the
## lake, at the height of the sea, turned like that frame, so its places are the file's own.

const FILE := "res://data/tsukimi.json"

static var _cfg: Dictionary = {}

## The village and the temple, modelled in Blender (tools/blender/tsukimi_village.py), and what is
## solid in them, where their floors, lights and named spots are.
const NEAR_MODEL := "res://assets/sites/tsukimi.glb"
const FAR_MODEL := "res://assets/sites/tsukimi_far.glb"
const SITE := "res://data/sites/tsukimi.json"
const WALL := "res://assets/sites/tsukimi_wall.jpg"
const STREAM_RADIUS := 345.0      ## metres from the lake: the models come in
const LIGHT_RANGE := 45.0         ## metres: lamps this near to you are lit at night
## Houses of which hardly more than posts are left: what they were would throw the wrong shadow.
## Whose windows are lit at night.
const LIVED_IN := ["Hearth", "Porch"]
const BURNT := ["Gate", "RuinWest", "RuinEast", "Store"]

var data: WorldData
var lite := false
var player: Node3D
var site := {}
var lights: Array[OmniLight3D] = []
## How many of the lights in the willows burn (0 to 1): one for everyone who had a name here.
var remembered := 0.0:
	set(v):
		remembered = v
		Trees.willow_lights().set_shader_parameter("lit", v)
## How many paper lanterns are on the lake (they burn at night): one for every house that was here.
var floating := 14:
	set(v):
		floating = v
		for m in _lanterns:
			m.multimesh.visible_instance_count = mini(v, m.multimesh.instance_count)
const LANTERNS := 48
var _lanterns: Array[MultiMeshInstance3D] = []
var _steam: Array[MeshInstance3D] = []
var _hearth: OmniLight3D
var _models: Array[Node3D] = []
var _plain: Array[MeshInstance3D] = []      # the houses as they are from afar
var _night := 0.0
var _check := 0.0
var _time := 0.0

static var _mats := {}


func setup(world_data: WorldData, small: bool) -> void:
	data = world_data
	lite = small
	var c := config()
	name = "Tsukimi"
	position = Vector3(c.center[0], 0.0, c.center[1])
	rotation.y = float(c.yaw)
	for w: Array in c.willows:
		Trees.willow(self, w[0], Vector3(w[1], ground(w[1], w[2]) - 0.1, w[2]), w[4], w[3], lite)
	remembered = 0.62
	site = JSON.parse_string(FileAccess.get_file_as_string(SITE))
	var parts := []
	for b: Dictionary in site.colliders:
		parts.append([Vector3(b.s[0], b.s[1], b.s[2]), Transform3D(Basis.from_euler(Vector3(b.r[0], b.r[1], 0.0)), Vector3(b.c[0], b.c[1], b.c[2]))])
	site.erase("colliders")
	var body := SolidParts.boxes(parts)
	body.name = "Colliders"
	add_child(body)
	for f: Dictionary in site.floors:
		data.add_floor(out_there(f.c[0], f.c[1]), rotation.y + float(f.yaw), Vector2(f.s[0], f.s[1]), float(f.y))
	for l: Array in site.lights:
		var o := Structures.flame_light(self, Vector3(l[0], l[1], l[2]), Color(1.0, 0.62, 0.32), 0.0, float(l[3]))
		o.visible = false
		lights.append(o)
	_float_lanterns()
	_steam_layer()
	var up: Array = site.spots.hearth_smoke
	Structures.chimney_smoke(self, Vector3(up[0], up[1], up[2]))
	# The fire in the floor of the house where they all eat never goes out.
	var fire: Array = site.spots.hearth
	for k: Array in [[-0.10, 0.05, 0.42], [0.09, -0.06, 0.36], [0.02, 0.12, 0.30]]:
		Structures.flame(self, Vector3(fire[0] + k[0], fire[1] + 0.08, fire[2] + k[1]), k[2])
	_hearth = Structures.flame_light(self, Vector3(fire[0], fire[1] + 0.7, fire[2]), Color(1.0, 0.56, 0.24), 1.5, 8.0)
	add_to_group(RegionStreamer.GROUP)


## The lake at night: paper lanterns on little floats, and the light they lay on the water.
func _float_lanterns() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in [[Vector3(0, 0.02, 0), Vector3(0.40, 0.05, 0.40), Color.BLACK], [Vector3(0, 0.225, 0), Vector3(0.25, 0.36, 0.25), Color.WHITE]]:
		var c := BoxMesh.new()
		c.size = b[1]
		var a := c.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]:
			st.set_normal(a[Mesh.ARRAY_NORMAL][i])
			st.set_color(b[2])
			st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + b[0])
	var pool := PlaneMesh.new()
	pool.size = Vector2(3.4, 3.4)
	var level := float(config().level)
	var spots: Array[Vector3] = []
	var i := 0
	while spots.size() < LANTERNS:
		i += 1
		var r := sqrt(fmod(i * 0.754877666, 1.0)) * 46.0
		var p := Vector2(cos(i * 2.399963) * r, sin(i * 2.399963) * r * 0.62)
		var free := ground(p.x, p.y) < level - 0.7
		for isle: Array in config().isles:
			free = free and p.distance_to(Vector2(isle[0], isle[1])) > isle[2] + 1.6
		for q in spots:
			free = free and Vector2(q.x, q.z).distance_to(p) > 3.0
		if free:
			spots.append(Vector3(p.x, level, p.y))
	# The first of them are the ones nearest to the village's jetties.
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x + 6.0, a.z - 24.0).length() < Vector2(b.x + 6.0, b.z - 24.0).length())
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true      # (without them the phone's renderer takes every vertex colour for black)
		mm.mesh = st.commit() if k == 0 else pool
		mm.instance_count = LANTERNS
		for n in LANTERNS:
			mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, n * 1.7), spots[n] + Vector3(0, 0.035 * k, 0)))
			mm.set_instance_custom_data(n, Color(fmod(n * 0.618034, 1.0), 0, 0))
			mm.set_instance_color(n, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = ShaderMaterial.new()
		mi.material_override.shader = load("res://shaders/spatial_float_lantern.gdshader" if k == 0 else "res://shaders/spatial_lantern_pool.gdshader")
		mi.visibility_range_end = 150.0
		add_child(mi)
		_lanterns.append(mi)
	floating = floating


## Steam that stands on the water while the air is colder than it.
func _steam_layer() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.billboard_keep_scale = true
	mat.albedo_texture = Water._puff()
	mat.proximity_fade_enabled = not lite
	mat.proximity_fade_distance = 2.0
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 4.0
	mat.distance_fade_max_distance = 16.0
	var n := 6 if lite else 12
	for i in n:
		var q := QuadMesh.new()
		q.size = Vector2(26.0, 5.5)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(cos(i * 2.4) * 30.0 * sqrt((i + 0.5) / n), float(config().level) + 1.5, sin(i * 2.4) * 21.0 * sqrt((i + 0.5) / n))
		mi.set_meta("at", mi.position)
		add_child(mi)
		_steam.append(mi)


## The height of the ground at a place in the valley's own frame.
func ground(x: float, z: float) -> float:
	var at := out_there(x, z)
	return data.height(at.x, at.y)


## A named spot of the village, in the world.
func spot(n: String) -> Vector3:
	var s: Array = site.spots[n]
	return to_global(Vector3(s[0], s[1], s[2]))


# --- Streaming (RegionStreamer) ---

func stream_center() -> Vector3:
	return global_position


func stream_radius() -> float:
	return STREAM_RADIUS


func is_streamed_in() -> bool:
	return not _models.is_empty()


func stream_in() -> void:
	for path in [FAR_MODEL, NEAR_MODEL]:
		Preloader.request(path)
		await Preloader.wait_for(get_tree(), path)
		if not is_inside_tree():
			return
		_dress((Preloader.fetch(path) as PackedScene).instantiate())
	# (only now may the plain houses go where the others are)
	for mi in _plain:
		mi.visibility_range_begin = StoneModel.near_range() - 3.0
		mi.visibility_range_begin_margin = 3.0


func stream_out() -> void:
	for m in _models:
		m.queue_free()
	_models.clear()
	_plain.clear()


## Each object is <chunk>_<near|far>_<what it is made of>. The whole of a house draws while you are
## near it, a plain one beyond; the plain one also throws the shadow on phones.
func _dress(model: Node3D) -> void:
	_models.append(model)
	add_child(model)
	var reach := StoneModel.near_range()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := str(mi.name).split("_")
		mi.material_override = _material("window" if part[2] == "paper" and part[0] in LIVED_IN else part[2])
		mi.set_meta("model", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part[1] == "near":
			mi.visibility_range_end = reach + 4.0
			mi.visibility_range_end_margin = 3.0
			if part[2] in ["wall", "fresh", "thatch", "tile"] and (not lite or (part[0] in BURNT and part[2] == "wall")):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			_plain.append(mi)
			if lite and not part[0] in BURNT:
				var shade: MeshInstance3D = mi.duplicate()
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				model.add_child(shade)


static func _material(slot: String) -> Material:
	if _mats.has(slot):
		return _mats[slot]
	var m: StandardMaterial3D
	match slot:
		"wall":
			m = StandardMaterial3D.new()
			m.albedo_texture = load(WALL)
			m.albedo_color = Color(1.24, 1.23, 1.215)      # (the picture was taken under a grey sky)
			m.normal_enabled = true
			m.normal_texture = LightPictures.half(WALL.replace(".jpg", "_n.png"))
			m.normal_scale = 0.8
			m.roughness = 0.92
		"stone":
			m = Structures.tex_mat("plastered_stone_wall", Color(2.2, 2.28, 2.5), 0.55, 0.95).duplicate()
		"snow":
			m = Structures.tex_mat("snow_02", Color(0.80, 0.83, 0.885), 0.4, 0.85).duplicate()
			m.albedo_texture = load(Terrain.SNOW)
		"ice":
			m = Structures.plain(Color.WHITE, 0.12).duplicate()
		"paper":
			m = Structures.plain(Color.WHITE, 0.95).duplicate()
		"window":
			m = _material("paper").duplicate()
			m.emission_enabled = true
			m.emission = Color(1.0, 0.58, 0.26)
			m.emission_energy_multiplier = 0.0
		"tile":
			m = Structures.plain(Color.WHITE, 0.55).duplicate()
		"lantern":
			m = Structures.plain(Color.WHITE, 0.9).duplicate()
			m.emission_enabled = true
			m.emission = Color(1.0, 0.60, 0.26)
			m.emission_energy_multiplier = 0.0
		"fresh":
			m = Structures.tex_mat_any(["wood_planks_grey"], Color(2.5, 2.05, 1.6), 1.0, 0.9).duplicate()
			m.uv1_triplanar = false
			m.uv1_world_triplanar = false
			m.uv1_scale = Vector3.ONE
		_:
			m = HouseKit._material(slot).duplicate()
	m.vertex_color_use_as_albedo = true
	_mats[slot] = m
	return m


func set_night(amount: float) -> void:
	_night = amount
	_check = 0.0
	Trees.willow_lights().set_shader_parameter("night", amount)
	(_material("lantern") as StandardMaterial3D).emission_energy_multiplier = 2.6 * amount
	(_material("window") as StandardMaterial3D).emission_energy_multiplier = 0.55 * amount
	for m in _lanterns:
		m.visible = amount > 0.02 or m == _lanterns[0]
		(m.material_override as ShaderMaterial).set_shader_parameter("night", amount)


func _process(delta: float) -> void:
	_time += delta
	if not _models.is_empty():
		# Thick at dawn, thin by day, hardly there in the dark.
		var h := Villager.hour
		var a := 0.055 + 0.17 * smoothstep(4.5, 6.0, h) * (1.0 - smoothstep(8.0, 10.5, h))
		for i in _steam.size():
			_steam[i].position = _steam[i].get_meta("at") + Vector3(sin(_time * 0.021 + i) * 5.0, 0.0, cos(_time * 0.017 + i * 2.0) * 3.0)
		if not _steam.is_empty():
			var c := Color(0.88, 0.91, 0.95).lerp(Color(0.16, 0.20, 0.30), _night)
			c.a = a
			(_steam[0].material_override as StandardMaterial3D).albedo_color = c
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	var dark := player != null and _night > 0.3
	var p := player.global_position if player else Vector3.ZERO
	_hearth.visible = _hearth.global_position.distance_squared_to(p) < LIGHT_RANGE * LIGHT_RANGE
	for l in lights:
		l.visible = dark and l.global_position.distance_squared_to(p) < LIGHT_RANGE * LIGHT_RANGE
		l.light_energy = 1.5 * _night


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _cfg


## A place in the valley's own frame (x, z), in the world.
static func out_there(x: float, z: float) -> Vector2:
	var c := config()
	var yaw := float(c.yaw)
	return Vector2(float(c.center[0]) + x * cos(yaw) + z * sin(yaw), float(c.center[1]) - x * sin(yaw) + z * cos(yaw))


## A place in the world, in the valley's own frame.
static func in_here(x: float, z: float) -> Vector2:
	var c := config()
	var yaw := float(c.yaw)
	var d := Vector2(x - float(c.center[0]), z - float(c.center[1]))
	return Vector2(d.x * cos(yaw) - d.y * sin(yaw), d.x * sin(yaw) + d.y * cos(yaw))


## The lake, as Water and WorldData know lakes. Its bed is in the baked land already.
static func lake() -> Dictionary:
	var c := config()
	var basins := []
	for l: Array in c.lake:
		var at := out_there(l[0], l[1])
		basins.append({"center": [at.x, at.y], "radius": float(l[2])})
	return {"name": "Tsukimi Lake", "center": basins[0].center, "radius": basins[0].radius, "level": float(c.level),
		"lobes": basins.slice(1), "glow": 0.0, "clarity": 2.6, "calm": 0.72,
		"shallow_color": Color(0.24, 0.33, 0.32), "deep_color": Color(0.045, 0.085, 0.105)}


## On the road up from the ring road, or in the bamboo it goes through: the outer lands' own trees
## make room there.
static func on_its_road(x: float, z: float) -> bool:
	var p := in_here(x, z)
	return absf(p.x - 3.0) < (46.0 if p.y < 300.0 else 27.0) and p.y > 100.0 and p.y < 434.0


# ---------- The village that isn't on the map ----------

## True once the road is back on the maps (the choice at the end of act 2).
static var on_the_map := false
## True once somebody has told you what the place is called.
static var named := false

static var _hills: FastNoiseLite
static var _ridge: FastNoiseLite


## Inside what the maps leave out: the valley, the pass, and the road from the ring road to it.
static func covers(x: float, z: float) -> bool:
	if x > -470.0 or z < 470.0:
		return false
	var p := in_here(x, z)
	return p.y < 408.0 and absf(p.x) < (292.0 if p.y < 300.0 else 30.0)


## How high the land is there according to the maps: unbroken mountains, as they stood before
## tools/bake_world.gd cut the valley into them (its own sums, _height).
static func on_paper(x: float, z: float) -> float:
	if _hills == null:
		_hills = FastNoiseLite.new()
		_hills.seed = 11
		_hills.frequency = 0.004
		_hills.fractal_octaves = 4
		_ridge = FastNoiseLite.new()
		_ridge.seed = 13
		_ridge.frequency = 0.0055
		_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		_ridge.fractal_octaves = 5
	var wall := smoothstep(WorldData.RING_OUTER, WorldData.RING_OUTER + 140.0, Vector2(x, z).length())
	return _hills.get_noise_2d(x, z) * 8.0 + 6.0 + _hills.get_noise_2d(x * 0.45, z * 0.45) * 22.0 + wall * wall * (110.0 + (_ridge.get_noise_2d(x, z) * 0.5 + 0.5) * 180.0)


## What people call the country here ("" if it is not Tsukimi's).
static func called(x: float, z: float) -> String:
	if x > -540.0 or z < 540.0 or Vector2(x, z).length() < 905.0:
		return ""
	var p := in_here(x, z)
	if absf(p.x) > 292.0:
		return ""
	if p.y > 128.0:
		return "The Old Pass"
	return "Tsukimi" if named else "A Valley on No Map"
