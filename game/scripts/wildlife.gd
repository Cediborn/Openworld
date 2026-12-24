class_name Wildlife
extends Node3D
## Spawns the island's creatures listed in data/creatures.json (each in its own biome) and keeps only
## the ones near the player awake, so phones don't animate the whole island. Only those have a body
## as well: a kind of animal comes off storage as you walk towards where it lives (AHEAD) and is let
## go once you have left (LET_GO). All twenty-five at once were sixty megabytes of a phone.

var data: WorldData
var player: Node3D
var mobile := false
var active_distance := 140.0
var max_active := 999
var animals: Array[Creature] = []
var _check := 0.0
## How much further off than an animal is shown its model is fetched, and how much further again it is kept (m).
const AHEAD := 60.0
const LET_GO := 40.0
## Nearer than this a new body is shown at once; further off the graphics card gets half a second with it first.
const AT_ONCE := 40.0
var _kinds := {}                       # model file -> its scene, for the kinds that live round here


## Reads the spawn list and places every group inside its biome.
func setup(world_data: WorldData, p: Node3D, is_mobile: bool) -> void:
	data = world_data
	player = p
	mobile = is_mobile
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json"))
	active_distance = cfg.get("active_distance", 140.0)
	if mobile:
		max_active = int(cfg.get("max_active_mobile", 10))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for sp: Dictionary in cfg.spawns:
		var species: Dictionary = cfg.species[sp.species]
		var center := Vector3(sp.center[0], 0, sp.center[1])
		for i in int(sp.count):
			var pos := Vector3.INF
			for attempt in 12:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * float(sp.radius)
				var q := center + Vector3(cos(a) * r, 0, sin(a) * r)
				var zone := int(species.get("zone", 0))
				var zone_ok := not data.is_lava(q.x, q.z) if zone < 0 else data.dominant_zone(q.x, q.z) == zone
				if zone_ok and data.on_path(q.x, q.z) < 0.5 \
						and data.height(q.x, q.z) > float(species.get("min_height", -INF)):
					pos = q
					break
			if pos == Vector3.INF:
				continue
			var c := Creature.new()
			add_child(c)
			c.setup(species, rng.randi(), false)
			c.home = center
			c.threat = player
			c.height_at = func(x: float, z: float) -> float: return data.height(x, z)
			c.global_position = Vector3(pos.x, data.height(pos.x, pos.z), pos.z)
			c.rotation.y = rng.randf() * TAU
			animals.append(c)


## While the world loads: what lives round you is fetched there and then, so that nothing is still
## coming off storage during the steps after this one.
func settle() -> void:
	set_process(false)
	for n: Array in _nearest():
		var file: String = n[1].cfg.model
		if sqrt(n[0]) < active_distance + AHEAD and not _kinds.has(file):
			Preloader.request(file)
			await Preloader.wait_for(get_tree(), file)
			_kinds[file] = Preloader.fetch(file)
	set_process(true)


## [metres squared, animal] for all of them, the nearest first.
func _nearest() -> Array:
	var p := player.global_position
	var near: Array = []
	for c in animals:
		near.append([c.global_position.distance_squared_to(p), c])
	near.sort_custom(func(a, b): return a[0] < b[0])
	return near


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or player == null:
		return
	_check = 0.5
	var near := _nearest()
	_fetch(near)
	for i in near.size():
		var c: Creature = near[i][1]
		var d := sqrt(near[i][0])
		var awake: bool = i < max_active and d < active_distance
		if awake and c.model == null:
			if _kinds.has(c.cfg.model):
				c.embody()
			awake = c.model != null and d < AT_ONCE
		elif not awake and c.alive() and (i > max_active + 3 or d > active_distance + 20.0):
			c.disembody()
		c.visible = awake
		c.process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED


## The models of the kinds that live near here, in the background; the others are let go.
func _fetch(near: Array) -> void:
	var nearest := {}                  # model file -> metres to the nearest one of its kind
	for n: Array in near:
		if not nearest.has(n[1].cfg.model):
			nearest[n[1].cfg.model] = sqrt(n[0])
	for file: String in nearest:
		if nearest[file] > active_distance + AHEAD + LET_GO:
			_kinds.erase(file)
		elif nearest[file] < active_distance + AHEAD and not _kinds.has(file):
			Preloader.request(file)
			if not Preloader.loading(file):
				_kinds[file] = Preloader.fetch(file)
