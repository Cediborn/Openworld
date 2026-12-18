class_name Birds
extends Node3D
## Birds in the sky and the trees (data/game_config.json "birds"; models from
## tools/blender/birds.py, sounds from tools/audio/synth_birds.py).
##
## Songbirds: small flocks near you by day in the meadows, woods and towns
## (none in the Ember Wastes or the snow, none at night). A flock lands
## together (on a roof, a wall or a tree if there is one under it, else the
## ground), hops and pecks, and takes off as one when you come within a few
## metres or something loud happens near (a fight), with a flutter of wings;
## then it flies a loose, bobbing line to somewhere 25-50 m off and lands
## again. Wings flap in bursts and the birds glide between (finch flight).
##
## Eagles: one soars in wide, slow circles high over the mountains, the snow
## and the high ground, and now and then (a minute or two apart, never at
## night) its scream carries down. Over fresh remains (Corpses) carrion birds
## gather and circle low.
##
## Song: by day in the green, a bird sings somewhere in the trees around you
## every few seconds (four kinds of song, quiet and far off), and sparrows
## chatter round the roofs in town.
##
## Cheap: a few dozen nodes at most, three meshes a bird, no physics; flocks
## are dropped when you leave them behind.

var cfg := {"flocks": 3, "flocks_mobile": 2, "flock_size": [3, 6], "near": 70.0, "far": 140.0, "spook": 6.0,
	"eagle_every": [70.0, 160.0], "song_every": [4.0, 11.0], "song_db": -14.0}
var data: WorldData
var player: Player
var sky: SkyCycle
var mobile := false
var rng := RandomNumberGenerator.new()
## [{"birds": [Node3D], "state": "perched"/"flying", "from", "to", "t", "dur", "home": Vector3}]
var flocks: Array = []
var eagle: Node3D
var _eagle_c := Vector3.ZERO
var _eagle_a := 0.0
var _eagle_r := 60.0
var _eagle_call := 60.0
var _eagle_voice: AudioStreamPlayer3D
var carrion: Array = []    ## [{"birds": [Node3D], "corpse": Dictionary}]
var _song_t := 3.0
var _spawn_t := 1.0
var _voice: AudioStreamPlayer3D
var _songs: Array = []
var _scenes := {}


func setup(config: Dictionary, world_data: WorldData, p: Player, s: SkyCycle, is_mobile: bool) -> void:
	cfg.merge(config.get("birds", {}), true)
	data = world_data
	player = p
	sky = s
	mobile = is_mobile
	rng.randomize()
	for k in 4:
		_songs.append(_stream("bird_song_%d" % k))
	_voice = _new_voice(-1.0)
	_eagle_voice = _new_voice(1.0)


func _stream(n: String) -> AudioStream:
	var path := "res://assets/audio/sfx/%s.ogg" % n
	return load(path) if ResourceLoader.exists(path) else null


func _new_voice(unit: float) -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.bus = "Effects"
	v.unit_size = 12.0 if unit < 0.0 else 60.0
	v.max_distance = 70.0 if unit < 0.0 else 400.0
	add_child(v)
	return v


func _model(kind: String) -> Node3D:
	if not _scenes.has(kind):
		var path := "res://assets/creatures/birds/%s.glb" % kind
		_scenes[kind] = load(path) if ResourceLoader.exists(path) else null
	var n := Node3D.new()
	if _scenes[kind]:
		var m: Node3D = (_scenes[kind] as PackedScene).instantiate()
		n.add_child(m)
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func _wings(b: Node3D) -> Array:
	if not b.has_meta("wings"):
		var w := [b.find_child("WingL", true, false), b.find_child("WingR", true, false)]
		b.set_meta("wings", w)
	return b.get_meta("wings")


## Wing pose: `beat` 0..1 through a stroke, spread 1 = gliding flat, folded 0 = perched.
func _pose(b: Node3D, beat: float, spread: float) -> void:
	var w := _wings(b)
	var a := sin(beat * TAU) * 0.9 * spread + (1.0 - spread) * 1.25
	if w[0]:
		(w[0] as Node3D).rotation.z = -a
	if w[1]:
		(w[1] as Node3D).rotation.z = a


func day() -> bool:
	return sky == null or sky.night < 0.5


## Songbirds belong here: green ground (not lava, snow or the glow), by day.
func songbird_ground(p: Vector3) -> bool:
	var w := data.zone(p.x, p.z)
	return day() and float(w[1]) < 0.4 and float(w[2]) < 0.1 and float(w[3]) < 0.5 and not data.is_water(p.x, p.z)


func _process(delta: float) -> void:
	if player == null:
		return
	var p := player.global_position
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 2.0
		_manage(p)
	for f in flocks:
		_update_flock(f, p, delta)
	_update_eagle(p, delta)
	_update_carrion(delta)
	_song(p, delta)


func _manage(p: Vector3) -> void:
	for f in flocks.duplicate():
		if f.home.distance_to(p) > float(cfg.far) or not day():
			for b in f.birds:
				b.queue_free()
			flocks.erase(f)
	var limit := int(cfg.flocks_mobile if mobile else cfg.flocks)
	if flocks.size() < limit:
		for k in 5:
			var a := rng.randf() * TAU
			var at := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(30.0, float(cfg.near))
			if songbird_ground(at):
				spawn_flock(at)
				break
	# The eagle lives over high, wild ground; it leaves when you go down into the towns.
	var high := data.height(p.x, p.z) > 40.0 or float(data.zone(p.x, p.z)[1]) > 0.3
	if eagle == null and high and day():
		_eagle_c = p + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
		eagle = _model("eagle")
		_eagle_r = rng.randf_range(45.0, 80.0)
		_eagle_call = rng.randf_range(10.0, 30.0)
	elif eagle and (not day() or eagle.global_position.distance_to(p) > 400.0):
		eagle.queue_free()
		eagle = null
	_carrion_birds()


## A flock lands somewhere near `at` (returns it).
func spawn_flock(at: Vector3) -> Dictionary:
	var f := {"birds": [], "state": "perched", "t": 0.0, "dur": 0.0, "home": at, "from": [], "to": []}
	var n := rng.randi_range(int(cfg.flock_size[0]), int(cfg.flock_size[1])) - (1 if mobile else 0)
	for k in n:
		var b := _model("songbird")
		b.set_meta("phase", rng.randf())
		b.set_meta("peck", rng.randf() * 3.0)
		f.birds.append(b)
	_land(f, at)
	flocks.append(f)
	return f


## Where a bird can sit at a spot: the top of a roof, wall or tree if there is one, else the ground.
func perch_at(p: Vector3) -> Vector3:
	var g := data.height(p.x, p.z)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, g + 25.0, p.z), Vector3(p.x, g - 0.5, p.z))
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.3:
		return hit.position
	return Vector3(p.x, g, p.z)


func _land(f: Dictionary, at: Vector3) -> void:
	f.state = "perched"
	f.home = at
	for b: Node3D in f.birds:
		var spot := perch_at(at + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0)))
		b.global_position = spot
		b.rotation = Vector3(0, rng.randf() * TAU, 0)
		_pose(b, 0.0, 0.0)


## Up they go, all together, to land 25-50 m off.
func take_off(f: Dictionary) -> void:
	if f.state == "flying":
		return
	var p: Vector3 = player.global_position if player else f.home
	var away: Vector3 = (f.home - p) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	var to: Vector3 = f.home + away.rotated(Vector3.UP, rng.randf_range(-1.0, 1.0)) * rng.randf_range(25.0, 50.0)
	if not songbird_ground(to):
		to = f.home - away * 30.0
	f.state = "flying"
	f.t = 0.0
	f.from = f.birds.map(func(b: Node3D) -> Vector3: return b.global_position)
	f.to = to
	f.dur = f.home.distance_to(to) / 7.0 + 1.0
	var s := _stream("birds_takeoff")
	if s:
		var v := _new_voice(-1.0)
		v.global_position = f.home
		v.stream = s
		v.volume_db = -6.0
		v.play()
		v.finished.connect(v.queue_free)


func _update_flock(f: Dictionary, p: Vector3, delta: float) -> void:
	if f.state == "perched":
		var near := p.distance_to(f.home) < float(cfg.spook) or _loud_near(f.home)
		for b: Node3D in f.birds:
			# A hop and a peck now and then.
			var pk: float = b.get_meta("peck") - delta
			if pk <= 0.0:
				pk = rng.randf_range(0.8, 3.5)
				b.rotation.y += rng.randf_range(-1.2, 1.2)
				b.rotation.x = 0.5
			else:
				b.rotation.x = lerpf(b.rotation.x, 0.0, delta * 6.0)
			b.set_meta("peck", pk)
		if near:
			take_off(f)
		return
	f.t += delta
	var u := clampf(f.t / f.dur, 0.0, 1.0)
	for i in f.birds.size():
		var b: Node3D = f.birds[i]
		var a: Vector3 = f.from[i]
		var spread := Vector3(sin(i * 2.1) * 2.5, 0, cos(i * 1.7) * 2.5)
		var to: Vector3 = f.to + spread
		var pos := a.lerp(to, u)
		# Up over the trees and down again, bobbing: bursts of beats, then a glide.
		pos.y += sin(u * PI) * 9.0 + sin(f.t * 5.0 + i) * 0.35
		var dir := pos - b.global_position
		if dir.length() > 0.01:
			b.rotation.y = atan2(dir.x, dir.z)
			b.rotation.x = clampf(-dir.y * 3.0, -0.5, 0.5)
		b.global_position = pos
		var ph: float = b.get_meta("phase")
		var burst := fmod(f.t + ph * 2.0, 1.2) < 0.7
		_pose(b, f.t * 9.0 + ph if burst else 0.25, 1.0)
	if u >= 1.0:
		_land(f, f.to)


## Something loud near: a fight, a gunshot (anyone hostile within 15 m).
func _loud_near(at: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("foes"):
		if n is Node3D and (n as Node3D).global_position.distance_to(at) < 15.0:
			return true
	return false


func _update_eagle(p: Vector3, delta: float) -> void:
	if eagle == null:
		return
	_eagle_a += delta * 7.5 / _eagle_r       # ~7.5 m/s round a wide circle
	_eagle_c = _eagle_c.lerp(Vector3(p.x, 0, p.z), delta * 0.01)   # drifts after you, slowly
	var pos := _eagle_c + Vector3(cos(_eagle_a), 0, sin(_eagle_a)) * _eagle_r
	pos.y = maxf(data.height(pos.x, pos.z), data.height(p.x, p.z)) + 55.0 + sin(_eagle_a * 0.5) * 8.0
	var dir := pos - eagle.global_position
	if dir.length() > 0.01:
		eagle.rotation.y = atan2(dir.x, dir.z)
	eagle.rotation.z = -0.25     # banked into the turn
	eagle.global_position = pos
	# Soars: a few slow beats now and then, otherwise wings flat.
	var beating := fmod(_eagle_a * 3.0, TAU) < 0.6
	_pose(eagle, _eagle_a * 12.0 if beating else 0.25, 1.0)
	_eagle_call -= delta
	if _eagle_call <= 0.0:
		_eagle_call = rng.randf_range(float(cfg.eagle_every[0]), float(cfg.eagle_every[1]))
		call_eagle()


func call_eagle() -> void:
	if eagle == null or not day():
		return
	var s := _stream("eagle_call")
	if s:
		_eagle_voice.global_position = eagle.global_position
		_eagle_voice.stream = s
		_eagle_voice.volume_db = -4.0
		_eagle_voice.pitch_scale = rng.randf_range(0.92, 1.06)
		_eagle_voice.play()


## Carrion birds circle low over fresh remains in the open (three at most per body, two bodies).
func _carrion_birds() -> void:
	for c in carrion.duplicate():
		var e: Dictionary = c.corpse
		if Corpses.instance == null or not Corpses.instance.list.has(e) or e.stage == "bones":
			for b in c.birds:
				b.queue_free()
			carrion.erase(c)
	if Corpses.instance == null or carrion.size() >= 2 or not day():
		return
	for e: Dictionary in Corpses.instance.list:
		if carrion.any(func(c: Dictionary) -> bool: return c.corpse == e):
			continue
		if float(e.age) > 30.0 and e.stage != "bones" and (e.pos as Vector3).distance_to(player.global_position) < 200.0:
			var c := {"corpse": e, "birds": []}
			for k in 3:
				var b := _model("eagle")
				b.scale = Vector3.ONE * 0.8
				b.set_meta("a", k * TAU / 3.0)
				c.birds.append(b)
			carrion.append(c)
			return


func _update_carrion(delta: float) -> void:
	for c in carrion:
		var at: Vector3 = c.corpse.pos
		for i in c.birds.size():
			var b: Node3D = c.birds[i]
			var a: float = b.get_meta("a") + delta * 0.4
			b.set_meta("a", a)
			var r: float = 9.0 + i * 3.0
			var pos := at + Vector3(cos(a), 0, sin(a)) * r
			pos.y = at.y + 18.0 + i * 4.0
			b.rotation.y = atan2(-sin(a), cos(a))
			b.rotation.z = -0.3
			b.global_position = pos
			_pose(b, 0.25, 1.0)


## Somewhere in the trees around you a bird sings; in town, sparrows chatter.
func _song(p: Vector3, delta: float) -> void:
	_song_t -= delta
	if _song_t > 0.0:
		return
	_song_t = rng.randf_range(float(cfg.song_every[0]), float(cfg.song_every[1]))
	if not songbird_ground(p) or (player.get("indoors") == true):
		return
	var town := Economy.instance != null and Economy.instance.settlement_at(p) != ""
	var s: AudioStream = _stream("bird_chatter") if town and rng.randf() < 0.5 else _songs[rng.randi() % _songs.size()]
	if s == null:
		return
	var a := rng.randf() * TAU
	_voice.global_position = p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(12.0, 30.0) + Vector3(0, 6.0, 0)
	_voice.stream = s
	_voice.volume_db = float(cfg.song_db) + rng.randf_range(-4.0, 2.0)
	_voice.pitch_scale = rng.randf_range(0.9, 1.12)
	_voice.play()
