class_name Vegetation
extends Node3D
## Scatters trees, plants, rocks, mushrooms and crystals over the island using
## the rules in data/vegetation.json. What can be seen from afar is grouped per 128 m tile and
## drawn with MultiMesh, each tile hiding itself beyond its view distance. What is only seen from
## near by (plants, pebbles, the trees round you as they are modelled) is drawn by a NearField.
## Rocks and plants are light versions of the scanned ones (tools/make_scatter_models.gd).

const TILE := 128.0
const PH_MODELS := "res://assets/vendor/polyhaven/models/"
const LIGHT := "res://assets/vegetation/scatter/"
## Rocks and plants seen no further than this (m) are drawn by the field, the rest in tiles.
const FIELD_REACH := 110.0
## Beyond this (and half a tile) a big rock is the light one on a PC too.
const ROCK_NEAR := 60.0

var data: WorldData
var mobile := false
var rng := RandomNumberGenerator.new()
var bodies := {}     # tile key -> StaticBody3D for trunks and rocks
## The outer lands (past the island's mountain wall) are drawn from the start,
## but their trunks and rocks only become solid near the camera, a tile at a
## time (memory on phones).
const RING_SOLID := 200.0
var ring_rng := RandomNumberGenerator.new()
var ring_cols := {}  # tile key -> [[list, item], ...] waiting to become solid
var ring_bodies := {}  # tile key -> StaticBody3D while near
var _ring_tick := 0.0
var _rounds := {}      # (radius, height) -> the shape of all trunks and rocks like that
var _seen_from := Vector3.INF
var field: NearField


var cfg: Dictionary = {}
var _before: WorldData
var _by_hand := {}


func begin() -> void:
	rng.seed = 4242
	ring_rng.seed = 4343
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/vegetation.json"))
	field = NearField.new()
	field.name = "NearField"
	add_child(field)


## Adds one group of items. Groups: oak, pine, mushroom, crystal,
## model_rock (rocks, stumps, dead trees) and model_plant (ferns, shrubs, flowers).
func add_kinds(groups: Array) -> void:
	var scale_mul: float = cfg.mobile_scale if mobile else 1.0
	for item in cfg["items"]:
		if not _group_of(item) in groups:
			continue
		if mobile and not item.get("mobile", true):
			continue
		var parts := _parts_for(item)
		if parts.is_empty():
			continue
		var xforms := _cleared(_scatter(item, scale_mul))
		xforms.append_array(_grove(item, scale_mul))
		_emit(item, parts, xforms)
		_emit(item, parts, _scatter_ring(item, scale_mul) + _planted(item), true)
	field.again()


static func _group_of(item: Dictionary) -> String:
	if item.kind != "model":
		return item.kind
	return "model_plant" if item.id in ["fern", "shrub_a", "shrub_b", "nettle", "dandelion", "wildflower_a", "wildflower_b", "periwinkle"] else "model_rock"


# ---------- What each item looks like ----------

## Returns {"near": [[mesh, material], ...], "far": [...]}, {"woods": first of its trees in
## Trees.NAMES}, or {} if unavailable.
func _parts_for(item: Dictionary) -> Dictionary:
	var vrng := RandomNumberGenerator.new()
	vrng.seed = hash(item.id)
	match item.kind:
		"oak":
			return {"woods": Trees.OAK}
		"pine":
			return {"woods": Trees.SPRUCE}
		"red_pine":
			return {"woods": Trees.RED_PINE}
		"bamboo":
			return {"woods": Trees.BAMBOO}
		"bare_tree":
			return {"woods": Trees.BARE}
		"acacia":
			return {"woods": Trees.ACACIA}
		"thorn":
			return {"woods": Trees.THORN}
		"palm":
			return {"woods": Trees.PALM}
		"baobab":
			return {"woods": Trees.BAOBAB}
		"kapok":
			return {"woods": Trees.KAPOK}
		"broad":
			return {"woods": Trees.BROAD}
		"model":
			var like: String = LIGHT + str(item.get("like", item.id))
			var light: String = like + "_lite.tres"
			if not ResourceLoader.exists(light):
				return {}
			var full: Mesh = load(light if mobile else like + "_near.tres")
			LightPictures.lighten(full)
			if item.has("dye"):
				var dye := Color(item.dye[0], item.dye[1], item.dye[2])
				return {"near": [[_dyed(full, dye), null]], "far": [] if mobile else [[_dyed(load(light), dye), null]]}
			if item.has("snow"):
				return {"near": [[_snowed(full, float(item.snow)), null]], "far": [] if mobile else [[_snowed(load(light), float(item.snow)), null]]}
			return {"near": [[full, null]], "far": [] if mobile else [[load(light), null]]}
		"mushroom":
			var near := Glow.mushroom(vrng)
			vrng.seed = hash(item.id)
			return {"near": near, "far": Glow.mushroom(vrng, 0.0)}
		"crystal":
			return {"near": Glow.crystals(vrng), "far": []}
	return {}


## The same rock with snow lying on it.
static func _snowed(mesh: Mesh, deep: float) -> Mesh:
	var out: Mesh = mesh.duplicate()
	for s in out.get_surface_count():
		var bare := mesh.surface_get_material(s) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_snowy_rock.gdshader")
		if bare:
			m.set_shader_parameter("photo", bare.albedo_texture)
			m.set_shader_parameter("relief", bare.normal_texture)
			m.set_shader_parameter("tint", bare.albedo_color)
		m.set_shader_parameter("deep", deep)
		out.surface_set_material(s, m)
	return out


## The same rock in another colour.
static func _dyed(mesh: Mesh, dye: Color) -> Mesh:
	var out: Mesh = mesh.duplicate()
	for s in out.get_surface_count():
		var m := mesh.surface_get_material(s) as BaseMaterial3D
		if m:
			m = m.duplicate()
			m.albedo_color *= dye
			out.surface_set_material(s, m)
	return out


# ---------- Where it goes ----------

func _scatter(item: Dictionary, scale_mul: float) -> Array:
	var zones: Array = item.zones
	# The island keeps exactly the trees it always had (same area, same seed).
	var area_ha := WorldData.ISLAND_SIZE * WorldData.ISLAND_SIZE / 10000.0
	var tries := int(item.per_ha * area_ha * scale_mul)
	var out := []
	var half := WorldData.ISLAND_SIZE * 0.5 - 40.0
	for t in tries:
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var w := data.zone(x, z)
		var p := 0.0
		for i in 5:
			p += w[i] * zones[i]
		if rng.randf() > p:
			continue
		if 1.0 - data.normal(x, z).y > item.max_slope:
			continue
		if _near_path(x, z, item.path_clear) or data.in_floor(x, z):
			continue
		var y := data.height(x, z)
		if w[2] > 0.3 and y < WorldData.LAVA_LEVEL + 0.5:
			continue    # nothing grows in the lava
		if Vector2(x, z).length() > 470.0:
			continue
		if _near_house(x, z):
			continue
		var s := rng.randf_range(item.scale[0], item.scale[1])
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		out.append(Transform3D(basis, Vector3(x, y - 0.1 * s, z)))
	return out


## Without what would stand in a clearing (farms, dens: data/vegetation.json
## "clearings", [x0, z0, x1, z1] or [x, z, radius]). Taken out afterwards, so
## every other tree keeps its place.
func _cleared(list: Array) -> Array:
	return list.filter(func(xf: Transform3D) -> bool: return not _in_clearing(xf.origin.x, xf.origin.z))


func _in_clearing(x: float, z: float) -> bool:
	for c: Array in cfg.get("clearings", []):
		if c.size() == 4:
			if x > c[0] and x < c[2] and z > c[1] and z < c[3]:
				return true
		elif Vector2(x - c[0], z - c[1]).length() < c[2]:
			return true
	return false


## Woods: extra trees and undergrowth in round patches ("groves": centre,
## radius, items: id -> how many per hectare), thinning towards the edge.
func _grove(item: Dictionary, scale_mul: float) -> Array:
	var out := []
	for g: Dictionary in cfg.get("groves", []):
		if not g.items.has(item.id):
			continue
		var r2 := RandomNumberGenerator.new()
		r2.seed = hash(str(g.id) + item.id)
		var rad := float(g.radius)
		var gap := float(item.get("gap", 0.0 if not item.kind in ["oak", "pine"] else 3.2))
		for t in int(float(g.items[item.id]) * PI * rad * rad / 10000.0 * lerpf(1.0, scale_mul, 0.6)):
			var a := r2.randf() * TAU
			var d := sqrt(r2.randf())
			var s := r2.randf_range(item.scale[0], item.scale[1])
			var turn := r2.randf() * TAU
			if r2.randf() < (d - 0.75) * 2.5:
				continue
			var x := float(g.center[0]) + cos(a) * d * rad
			var z := float(g.center[1]) + sin(a) * d * rad
			if _in_clearing(x, z) or 1.0 - data.normal(x, z).y > float(item.max_slope) + 0.1 or data.is_water(x, z) or data.in_floor(x, z) or _near_house(x, z) or _near_path(x, z, 3.0):
				continue
			if gap > 0.0 and out.any(func(o: Transform3D) -> bool: return Vector2(o.origin.x - x, o.origin.z - z).length() < gap):
				continue
			out.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * s), Vector3(x, data.height(x, z) - 0.1 * s, z)))
	return out


## The same item over the outer lands (a ring between the two mountain walls).
func _scatter_ring(item: Dictionary, scale_mul: float) -> Array:
	if float(item.per_ha) <= 0.0:
		return []
	var was := _as_it_was()
	var r0 := WorldData.RING_INNER - 20.0
	var r1 := WorldData.RING_OUTER - 10.0
	var tries := int(item.per_ha * PI * (r1 * r1 - r0 * r0) / 10000.0 * scale_mul)
	var out := []
	for t in tries:
		var r := sqrt(ring_rng.randf_range(r0 * r0, r1 * r1))
		var a := ring_rng.randf() * TAU
		var x := cos(a) * r
		var z := sin(a) * r
		var w := was.zone(x, z)
		var p := 0.0
		for i in 5:
			p += w[i] * float(item.zones[i])
		if ring_rng.randf() > p or 1.0 - was.normal(x, z).y > item.max_slope:
			continue
		if _near_path(x, z, item.path_clear, was) or _near_house(x, z) or data.is_water(x, z) or data.in_floor(x, z):
			continue
		var s := ring_rng.randf_range(item.scale[0], item.scale[1])
		var turn := ring_rng.randf() * TAU
		if not Tsukimi.on_its_road(x, z) and not Terraces.on(x, z) and Desert.sand(x, z) < 0.35 and Savanna.here(x, z) < 0.35:
			out.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * s), Vector3(x, data.height(x, z) - 0.1 * s, z)))
	return out


## The land before the pass to Tsukimi was cut through it (tools/bake_world.gd): the outer trees are
## thrown over this one, so that each of them stands where it always stood.
func _as_it_was() -> WorldData:
	if _before == null:
		_before = data.as_before(FileAccess.get_file_as_bytes("res://data/before_tsukimi.bin").to_int32_array() + data.raised)
	return _before


## Trees, bushes and stones that somebody has set one by one: x, z, turn, size. Phones leave some of
## them out. (planted.json: tools/world_generation/plant_tsukimi.py; planted_desert.json: desert.py;
## planted_savanna.json: savanna.py)
func _planted(item: Dictionary) -> Array:
	if _by_hand.is_empty():
		for file: String in ["planted", "planted_desert", "planted_savanna"]:
			var page: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
			for kind: String in page.kinds:
				var all: Array = page.kinds[kind]
				(_by_hand.get_or_add(kind, []) as Array).append_array(all.slice(0, int(all.size() * (float(page.phones) if mobile else 1.0))))
	var out := []
	for r: Array in _by_hand.get(item.id, []):
		# (A small bare tree is a bush: its bole is under the snow.)
		var sunk := 0.12 if item.kind != "model" else 0.12 * float(r[3])
		if item.kind == "bare_tree" and float(r[3]) < 0.4:
			sunk = 4.6 * float(r[3])
		out.append(Transform3D(Basis(Vector3.UP, r[2]).scaled(Vector3.ONE * float(r[3])), Vector3(r[0], data.height(r[0], r[1]) - sunk, r[1])))
	return out


## Everything is planted: what was only needed for that can go.
func done() -> void:
	_before = null
	_by_hand = {}


func _process(delta: float) -> void:
	_ring_tick -= delta
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam and cam.global_position.distance_squared_to(_seen_from) > 1.0:
		_seen_from = cam.global_position
		Trees.look_from(_seen_from, _swap())
	if cam:
		field.look(cam.global_position)
	if _ring_tick > 0.0 or cam == null or ring_cols.is_empty():
		return
	_ring_tick = 0.5
	var at := cam.global_position * Vector3(1, 0, 1)
	for key in ring_cols:
		var d := at.distance_to(Vector3((key.x + 0.5) * TILE * 2.0, 0, (key.y + 0.5) * TILE * 2.0))
		if d < RING_SOLID and not ring_bodies.has(key):
			for e in ring_cols[key]:
				_add_colliders(key, e[0], e[1], ring_bodies)
		elif d > RING_SOLID + 100.0 and ring_bodies.has(key):
			ring_bodies[key].queue_free()
			ring_bodies.erase(key)


func _near_path(x: float, z: float, clear: float, land := data) -> bool:
	for o in [Vector2.ZERO, Vector2(clear, 0), Vector2(-clear, 0), Vector2(0, clear), Vector2(0, -clear)]:
		if land.on_path(x + o.x, z + o.y) > 0.2:
			return true
	return false


func _near_house(x: float, z: float) -> bool:
	for h in data.houses:
		if Vector2(h.x - x, h.z - z).length() < maxf(h.w, h.d) * 0.85 + 2.0:
			return true
	return false


# ---------- Drawing ----------

func _emit(item: Dictionary, parts: Dictionary, xforms: Array, ring := false) -> void:
	if parts.has("woods"):
		_emit_woods(item, parts.woods, xforms, ring)
		return
	if item.kind == "model" and float(item.near) <= FIELD_REACH:
		_emit_near(item, parts.near[0][0], xforms, ring)
		return
	var tile := TILE * (2.0 if ring else 1.0)   # the outer lands in bigger tiles: a quarter of the nodes
	var tiles := {}
	for xf in xforms:
		var key := Vector2i(floori(xf.origin.x / tile), floori(xf.origin.z / tile))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(xf)
	var near_d: float = item.near * (0.7 if mobile else 1.0)
	var far_d: float = item.far * (0.6 if mobile else 1.0)
	if item.kind == "model" and not mobile:
		far_d = near_d
		near_d = ROCK_NEAR
	var collide := _solid(item)
	for key in tiles:
		var list: Array = tiles[key]
		var centre := Vector3((key.x + 0.5) * tile, 0, (key.y + 0.5) * tile)
		var has_far: bool = far_d > 0.0 and not parts.far.is_empty()
		for part in parts.near:
			_tile_multimesh(part, list, centre, 0.0, near_d + tile * 0.5, item.kind != "model" or item.id.begins_with("rock") or item.id.begins_with("basalt") or item.id == "boulder")
		if has_far:
			for part in parts.far:
				_tile_multimesh(part, list, centre, near_d + tile * 0.5, far_d, false)
		if collide and ring:
			if not ring_cols.has(key):
				ring_cols[key] = []
			ring_cols[key].append([list, item])
		elif collide:
			_add_colliders(key, list, item)


static func _solid(item: Dictionary) -> bool:
	return item.kind == "mushroom" or item.id in ["dead_tree", "quiver_tree", "rock_mid", "boulder", "basalt_a", "basalt_b", "crystal", "snow_rock", "snow_boulder", "desert_rock", "desert_boulder", "way_stone", "termite_a", "termite_b"]


## Plants and pebbles: only those round you are drawn. They thin out towards the edge of what you
## can make out instead of stopping there.
func _emit_near(item: Dictionary, mesh: Mesh, xforms: Array, ring: bool) -> void:
	var reach: float = float(item.near) * (0.7 if mobile else 1.0)
	if not field.has_kind(item.id):
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as BaseMaterial3D
			if m:
				m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				m.distance_fade_min_distance = reach
				m.distance_fade_max_distance = reach * 0.75
		var tall := mesh.get_aabb().size.length() * float(item.scale[1])
		field.add_kind(item.id, mesh, reach, tall, not mobile and _group_of(item) == "model_rock")
	var tiles := {}
	for xf: Transform3D in xforms:
		field.plant(item.id, xf)
		if _solid(item):
			var tile := TILE * (2.0 if ring else 1.0)
			(tiles.get_or_add(Vector2i(floori(xf.origin.x / tile), floori(xf.origin.z / tile)), []) as Array).append(xf)
	for key: Vector2i in tiles:
		if ring:
			(ring_cols.get_or_add(key, []) as Array).append([tiles[key], item])
		else:
			_add_colliders(key, tiles[key], item)


## The woods: which of its three shapes a tree has, its tone and the snow on it go by where it
## stands. Near you they are modelled; further off each is one painted square, a tile of them
## drawn at once. The shaders decide tree by tree (Trees.look_from).
func _emit_woods(item: Dictionary, first: int, xforms: Array, ring: bool) -> void:
	var tile := TILE * (2.0 if ring else 1.0)
	var tiles := {}
	for xf: Transform3D in xforms:
		(tiles.get_or_add(Vector2i(floori(xf.origin.x / tile), floori(xf.origin.z / tile)), []) as Array).append(xf)
	for k in Trees.KINDS:
		var id: String = Trees.NAMES[first + k]
		if not field.has_kind(id):
			# (The shaders put up to seven metres on or off for each tree.)
			field.add_kind(id, Trees.wood_mesh(first + k, mobile), _swap() + 9.0, 26.0, true, true)
	var kit := Trees.kit_of(first)
	for key: Vector2i in tiles:
		var list: Array = tiles[key]
		var centre := Vector3((key.x + 0.5) * tile, 0, (key.y + 0.5) * tile)
		var all := []
		for xf: Transform3D in list:
			var h := hash(Vector2(snappedf(xf.origin.x, 0.1), snappedf(xf.origin.z, 0.1)))
			var k: int = [0, 0, 0, 0, 1, 1, 1, 2, 2, 2][posmod(h, 10)]
			var look := Color(smoothstep(0.35, 0.8, float(data.zone(xf.origin.x, xf.origin.z)[1])), posmod(h / 10, 100) / 99.0, first + k - int(Trees.KITS[kit].first), 1.0)
			field.plant(Trees.NAMES[first + k], xf, look)
			all.append([xf, look])
		_painted_tile(Trees.far_mesh(kit), all, centre, float(item.far) * (0.6 if mobile else 1.0))
		if ring:
			(ring_cols.get_or_add(key, []) as Array).append([list, item])
		else:
			_add_colliders(key, list, item)


## How far off (m) a modelled tree gives way to its painting.
func _swap() -> float:
	return 85.0 if mobile else 115.0


func _painted_tile(mesh: Mesh, list: Array, centre: Vector3, end: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	var box := AABB()
	for i in list.size():
		var xf: Transform3D = list[i][0]
		var at := xf.origin - centre
		mm.set_instance_transform(i, Transform3D(xf.basis, at))
		mm.set_instance_custom_data(i, list[i][1])
		var here := AABB(at - Vector3(9, 1, 9), Vector3(18, 26, 18))      # (the shader turns and sizes the painted ones)
		box = here if i == 0 else box.merge(here)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = box
	mmi.position = centre
	mmi.visibility_range_end = end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _tile_multimesh(part: Array, list: Array, centre: Vector3, begin: float, end: float, shadows: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = part[0]
	mm.instance_count = list.size()
	for i in list.size():
		var xf: Transform3D = list[i]
		mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - centre))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = part[1]
	mmi.position = centre
	mmi.visibility_range_begin = begin
	mmi.visibility_range_end = end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows or begin == 0.0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _add_colliders(key: Vector2i, list: Array, item: Dictionary, store := bodies) -> void:
	if not store.has(key):
		var b := StaticBody3D.new()
		add_child.call_deferred(b)      # (once its shapes are in)
		store[key] = b
	var body: StaticBody3D = store[key]
	for xf: Transform3D in list:
		var s := xf.basis.get_scale().x
		if item.kind in ["bamboo", "thorn", "broad"] or (item.kind == "bare_tree" and s < 0.4):
			continue      # (you push through between the culms, and through a bush)
		if item.kind in ["oak", "pine", "red_pine", "bare_tree", "acacia", "palm", "baobab", "kapok", "mushroom"] or item.id in ["dead_tree", "quiver_tree", "termite_a", "termite_b"]:
			var r := float({"mushroom": 0.95, "oak": 0.48, "pine": 0.26, "red_pine": 0.26, "bare_tree": 0.18, "acacia": 0.36, "palm": 0.24, "baobab": 1.6, "kapok": 0.75}.get(item.kind, 0.4)) * s
			SolidParts.add(body, _round(r, 4.0), Transform3D(Basis(), xf.origin + Vector3(0, 2.0, 0)))
		else:
			SolidParts.add(body, _round(0.55 * s), Transform3D(Basis(), xf.origin + Vector3(0, 0.2 * s, 0)))


## A trunk of about this thickness, or (with no height) a ball: one shape for all that are alike.
func _round(r: float, tall := 0.0) -> Shape3D:
	var key := Vector2(snappedf(r, 0.02), tall)
	if not _rounds.has(key):
		var shape: Shape3D = CylinderShape3D.new() if tall > 0.0 else SphereShape3D.new()
		shape.set("radius", key.x)
		if tall > 0.0:
			shape.set("height", tall)
		_rounds[key] = shape
	return _rounds[key]
