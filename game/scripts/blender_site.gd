class_name BlenderSite
extends Node3D
## A walk-in place modelled whole in Blender: Kesargarh, the red fort
## (tools/blender/red_fort.py) and Whitecrest Castle (tools/blender/white_castle.py).
## The model is assets/sites/<site>.glb; its colliders, floors, night lights and
## named rooms come from data/sites/<site>.json, written by the same Blender
## script in the site's own (game) coordinates, so they always match the model.
## Interior chunks (mesh names ending "_inside") draw only when you are near.
##
## Streamed (RegionStreamer): the full model loads only within STREAM_RADIUS and is
## freed again when you ride away; until then a cheap far form stands in
## (assets/sites/<site>_far.res, made by tools/make_far_site.gd). The colliders,
## floors and named spots are always there, so horses, creatures and teleports
## behave the same whether the model is loaded or not.

const INSIDE_RANGE := 75.0   ## metres: furniture and interiors draw within this
const LIGHT_RANGE := 55.0    ## metres: night lights this close to the player are lit
const STREAM_RADIUS := 340.0 ## metres: the full model loads within this

var data: WorldData
var info := {}
## The site's JSON: floors, lights, spots, rooms (its colliders are in the body of that name).
var site := {}
var model: Node3D
## The cheap stand-in shown while the full model is not loaded (null if none was made).
var far: MeshInstance3D
var player: Node3D
var _model_path := ""
var lights: Array[OmniLight3D] = []
var _night := 0.0
var _check := 0.0


func setup(world_data: WorldData, entry: Dictionary) -> void:
	data = world_data
	info = entry
	name = str(entry.site)
	# (ground: a place whose middle is a pit says how high it stands)
	position = Vector3(entry.x, float(entry.ground) if entry.has("ground") else data.terrain_height(entry.x, entry.z), entry.z)
	rotation.y = float(entry.rot)
	site = JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s.json" % entry.site))
	_model_path = "res://assets/sites/%s.glb" % entry.site
	var far_path := "res://assets/sites/%s_far.res" % entry.site
	if ResourceLoader.exists(far_path):
		far = MeshInstance3D.new()
		far.name = "Far"
		far.mesh = load(far_path)
		add_child(far)
		add_to_group(RegionStreamer.GROUP)
	else:
		_add_model(Preloader.fetch(_model_path))   # no far form made yet: always loaded, as before
	# One static body for the whole site, a box shape per collider (no nodes: SolidParts).
	# The body joins the world only once all its shapes are in: adding thousands of
	# shapes to a body already in the world rebuilt it every time (2 s per castle).
	var parts := []
	for c: Dictionary in site.colliders:
		parts.append([Vector3(c.s[0], c.s[1], c.s[2]), Transform3D(Basis.from_euler(Vector3(c.r[0], c.r[1], 0.0)), Vector3(c.c[0], c.c[1], c.c[2]))])
	site.erase("colliders")      # (megabytes of numbers nobody asks for again)
	var body := SolidParts.boxes(parts)
	body.name = "Colliders"
	add_child(body)
	var turn := Basis(Vector3.UP, rotation.y)
	for f: Dictionary in site.floors:
		var g := position + turn * Vector3(f.c[0], 0.0, f.c[1])
		data.add_floor(Vector2(g.x, g.z), rotation.y + float(f.yaw), Vector2(f.s[0], f.s[1]), position.y + float(f.y), true)
	for l: Array in site.lights:
		var o := Structures.flame_light(self, Vector3(l[0], l[1], l[2]), Color(str(l[4])) if l.size() > 4 else Color(1.0, 0.62, 0.32), 0.0, float(l[3]))
		o.visible = false
		lights.append(o)


func _add_model(scene: PackedScene) -> void:
	model = scene.instantiate()
	if site.get("dress", "") == "sandstone":
		Sandstone.dress(model)
	add_child(model)
	for f: Array in site.get("flames", []):      # [x, y, z, how high]
		Structures.flame(model, Vector3(f[0], f[1], f[2]), float(f[3]))
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.name.ends_with("_inside"):
			mi.visibility_range_end = INSIDE_RANGE
			mi.visibility_range_end_margin = 10.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if far:
		far.visible = false


# --- Streaming (RegionStreamer) ---

func stream_center() -> Vector3:
	return global_position


func stream_radius() -> float:
	return STREAM_RADIUS


func is_streamed_in() -> bool:
	return model != null


## Loads the full model on a worker thread (the game keeps running), then shows it.
func stream_in() -> void:
	if model:
		return
	Preloader.request(_model_path)
	await Preloader.wait_for(get_tree(), _model_path)
	if model == null and is_inside_tree():
		_add_model(Preloader.fetch(_model_path))


## Frees the full model; the far form stands in again.
func stream_out() -> void:
	if model == null or far == null:
		return
	model.queue_free()
	model = null
	far.visible = true


## World position of a named spot in the site's JSON (gate, throne, roofs...).
func spot(n: String) -> Vector3:
	var s: Array = site.spots[n]
	return to_global(Vector3(s[0], s[1], s[2]))


func set_night(amount: float) -> void:
	_night = amount
	_check = 0.0


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	var near := player != null and _night > 0.3
	var p := player.global_position if player else Vector3.ZERO
	for l in lights:
		l.visible = near and l.global_position.distance_squared_to(p) < LIGHT_RANGE * LIGHT_RANGE
		l.light_energy = float(site.get("lamp", 1.4)) * _night
