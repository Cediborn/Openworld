class_name LastMuster
extends Node3D
## The camp where the old king's guard was told to wait, and is still waiting: ragged tents
## round a fire that has been cold for two hundred years, and four suits of armour standing
## over their swords (Oathless), one of them a captain. The muster chest opens once nobody is
## left to watch it. It also posts single guards along the western roads at night ("vigils").
##
## Data: data/blight.json, "muster" and "vigils". Kept in RegionStore, realm western_crowns,
## under "muster." and "vigil.". They come back to their posts after some days, as long as
## the Stone Hart is sick. The camp is built only while you are near.

static var instance: LastMuster

const REALM := "western_crowns"
const MODEL := "res://assets/sites/crowns/muster.glb"

var cfg: Dictionary = {}
var world: Node
var data: WorldData
var player: Player
var state: GameState
var middle := Vector3.ZERO
var guards: Array[Oathless] = []
var _here: Node3D
var _chest: Interactable
var _turn := Basis()
var _vigils := {}             # post -> Oathless on watch there now
var _check := 0.0
var _told := false
var _epoch := -1


func _enter_tree() -> void:
	instance = self
	add_to_group("streamed")


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node) -> void:
	world = w
	cfg = BlightScar.config().muster
	data = w.data
	player = w.player
	state = w.state
	middle = Vector3(cfg.at[0], data.terrain_height(cfg.at[0], cfg.at[1]), cfg.at[1])
	_turn = Basis(Vector3.UP, deg_to_rad(float(cfg.turn)))
	_epoch = RegionStore.epoch


func get_v(key: String, fallback: Variant) -> Variant:
	return RegionStore.fetch(REALM, "muster." + key, fallback)


func set_v(key: String, value: Variant) -> void:
	RegionStore.put(REALM, "muster." + key, value)


## Are they standing at their posts? (Once the word has come, or is on its way, they are RollCall's.)
func manned() -> bool:
	return not called_for() and BlightScar.loose(state) and BlightScar.is_back(int(get_v("fallen", -1)), world.sky.day)


## Has somebody come to read them the roll?
func called_for() -> bool:
	return state.has_flag("roll_called") or world.quests != null and world.quests.is_active("word_from_the_crown")


## The watch that stood here goes to its place in the ranks.
func stand_down() -> void:
	for g in guards:
		if is_instance_valid(g):
			g.queue_free()
	guards.clear()
	_show_chest()


## Where a bird can sit: the top of the old banner's pole.
func pole_top() -> Vector3:
	return _pole


var _pole := Vector3.INF


## A spot in the camp (x, z from its middle) as a point on the ground.
func spot(x: float, z: float) -> Vector3:
	var p := middle + _turn * Vector3(x, 0, z)
	return Vector3(p.x, data.terrain_height(p.x, p.z), p.z)


# ---------- Streaming (RegionStreamer) ----------

func stream_center() -> Vector3:
	return middle


func stream_radius() -> float:
	return float(cfg.get("stream", 95.0))


func is_streamed_in() -> bool:
	return _here != null


func stream_in() -> void:
	if _here:
		return
	Preloader.request(MODEL)
	await Preloader.wait_for(get_tree(), MODEL)
	if not is_inside_tree():
		return
	var from: Node3D = (Preloader.fetch(MODEL) as PackedScene).instantiate()
	_here = Node3D.new()
	add_child(_here)
	# Eleven years of boots went over this ground, and the grass has only half forgotten it.
	var earth := Structures.earth(Color(0.52, 0.51, 0.47))
	for e: Array in cfg.worn:
		var o := spot(e[0], e[1])
		BricktonFarm.patch(_here, data, Vector2(o.x, o.z), Vector2(e[2], e[3]), _turn.get_euler().y, earth, float(e[4]))
	for e: Array in cfg.props:
		_place(from, e)
	from.free()
	_cold_fire()
	_told = false
	await get_tree().process_frame
	if manned() and _here:
		await _post_guards()
	_show_chest()


func stream_out() -> void:
	if _here == null:
		return
	for g in guards:
		if is_instance_valid(g):
			g.queue_free()
	guards.clear()
	_here.queue_free()
	_here = null
	_chest = null


func _place(from: Node3D, e: Array) -> void:
	var src := from.find_child(str(e[0]), true, false) as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		mi.set_surface_override_material(s, material(String(m.resource_name) if m else ""))
	_here.add_child(mi)
	var at := spot(float(e[1]), float(e[2]))
	var up := data.normal(at.x, at.z)
	mi.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * _turn * Basis(Vector3.UP, deg_to_rad(float(e[3]))).scaled(Vector3.ONE * float(e[4])), at)
	var box := mi.mesh.get_aabb()
	match str(e[0]):
		"TentA", "TentB":        # its two sides: you can crawl in at the end
			for s in [-1.0, 1.0]:
				_solid(mi, Vector3(0.2, 1.5, box.size.z * 0.86), Vector3(s * 0.82, 0.7, 0), s * 0.62)
		"BannerPole":
			_solid(mi, Vector3(0.25, 3.0, 0.25), Vector3(0.1, 1.4, 0.05))
			_pole = _peak(mi)
		_:
			_solid(mi, box.size * Vector3(0.96, 1.0, 0.9), box.get_center())
			if e[0] == "Chest":
				_chest = Interactable.new("Open the muster chest", 2.0, func(_i: Interactable) -> void: _open_chest())
				mi.add_child(_chest)
				_chest.position = Vector3(0, 0.3, 0.6)


## The highest point of a piece, where it stands.
func _peak(mi: MeshInstance3D) -> Vector3:
	var best := Vector3(0, -INF, 0)
	for s in mi.mesh.get_surface_count():
		for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if v.y > best.y:
				best = v
	return mi.global_transform * best


func _solid(n: Node3D, size: Vector3, at: Vector3, tilt := 0.0) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	n.add_child(b)
	b.position = at
	b.rotation.z = tilt


static var _mats := {}

## Canvas, wood, iron and the rest of what the camp is made of (by the names the models use).
static func material(kind: String) -> Material:
	var k := kind.get_slice(".", 0)
	if _mats.has(k):
		return _mats[k]
	var out: Material
	match k:
		"Canvas", "Banner":
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/spatial_torn_cloth.gdshader")
			m.set_shader_parameter("weave", load("res://assets/sites/crowns/canvas.png"))
			m.set_shader_parameter("threads", Vector2(5, 5) if k == "Canvas" else Vector2(8, 15))
			m.set_shader_parameter("sway", 0.018 if k == "Canvas" else 0.16)
			if k == "Banner":
				m.set_shader_parameter("picture", load("res://assets/sites/crowns/crown_banner.png"))
				m.set_shader_parameter("has_picture", true)
			out = m
		_:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.9
			match k:
				"Wood":
					m.albedo_color = Color(1.15, 1.08, 1.0)
					var dir := "res://assets/vendor/polyhaven/textures/dark_wooden_planks"
					if ResourceLoader.exists(dir + "/albedo.jpg"):
						m.albedo_texture = load(dir + "/albedo.jpg")
						m.albedo_color = Color(1.9, 1.75, 1.6)
				"Iron":
					m.metallic = 0.7
					m.roughness = 0.62
				"Rope":
					m.roughness = 1.0
			out = m
	_mats[k] = out
	return out


## A ring of stones and black sticks: nobody has lit it since.
func _cold_fire() -> void:
	var c := spot(float(cfg.fire[0]), float(cfg.fire[1]))
	var stone := Structures.old_stone(Color(0.62, 0.61, 0.57))
	for i in 9:
		var a := TAU * i / 9.0 + 0.1 * sin(i * 3.0)
		var p := c + Vector3(cos(a), 0, sin(a)) * 0.72
		p.y = data.terrain_height(p.x, p.z) + 0.05
		Structures.box(_here, Vector3(0.34, 0.24, 0.26), p, stone, Vector3(0.2 * sin(i * 5.0), -a, 0.15 * cos(i * 2.0)))
	var ash := Structures.plain(Color(0.10, 0.095, 0.09), 1.0)
	Structures.cyl(_here, 0.62, 0.62, 0.05, c + Vector3.UP * 0.02, ash, Vector3.ZERO, false, 16)
	for i in 5:
		Structures.cyl(_here, 0.03, 0.045, 0.7, c + Vector3(0.12 * sin(i * 2.0), 0.12, 0.12 * cos(i * 2.0)), Structures.plain(Color(0.06, 0.05, 0.05), 1.0), Vector3(1.35, i * 1.3, 0), false, 6)


# ---------- The guard ----------

func _post_guards() -> void:
	var i := 0
	for e: Array in cfg.guards:
		if _here == null:
			return
		var g := _raise(e[0], spot(float(e[1]), float(e[2])), deg_to_rad(float(cfg.turn) + float(e[3])), 300 + i, _here)
		g.died.connect(_guard_down)
		guards.append(g)
		i += 1
		await get_tree().process_frame     # one suit of armour a frame


func _raise(kind: String, at: Vector3, yaw: float, seed_value: int, under: Node3D) -> Oathless:
	var g := Oathless.new()
	g.setup(kind, player, at + Vector3.UP * 0.05, yaw, seed_value)
	under.add_child(g)
	g.noise.connect(_on_noise.bind(g))
	g.died.connect(_pay)
	return g


func left() -> int:
	return guards.filter(func(g: Oathless) -> bool: return is_instance_valid(g) and g.alive()).size()


func _guard_down(_g: Oathless) -> void:
	if left() > 0:
		return
	set_v("fallen", world.sky.day)
	set_v("chest", false)
	state.set_flag("muster_broken")
	_show_chest()
	world.hud.show_banner(cfg.name, "The watch is over")


## What an empty suit leaves behind.
func _pay(g: Oathless) -> void:
	state.add_xp(int(g.cfg.xp))
	state.add_coins(randi_range(int(g.cfg.coins[0]), int(g.cfg.coins[1])))
	for id in g.cfg.drops:
		var n := randi_range(int(g.cfg.drops[id][0]), int(g.cfg.drops[id][1]))
		if n > 0:
			state.add_item(id, n + int(player.perk("loot", 0.0)))
	state.set_flag("oathless_felled", int(state.flags.get("oathless_felled", 0)) + 1)


func _show_chest() -> void:
	if _chest and is_instance_valid(_chest):
		_chest.enabled = (get_v("fallen", -1) != -1 or called_for()) and not get_v("chest", false) or manned() and left() > 0


func _open_chest() -> void:
	if left() > 0:
		world.hud.toast("Not while they are standing over it.", "warn")
		return
	if get_v("chest", false) or int(get_v("fallen", -1)) < 0 and not called_for():
		return
	set_v("chest", true)
	_show_chest()
	player.body.play_once("PickUp_Table", 0.1, 1.3)
	if world.audio:
		world.audio.sfx("chest", -4.0)
	state.add_coins(int(cfg.chest.coins))
	for id in cfg.chest.items:
		state.add_item(id, int(cfg.chest.items[id]))
	if not state.has_flag("muster_roll"):
		state.set_flag("muster_roll")
		world.story.open({"speaker": "", "lore": "The muster roll", "lines": [
			"Under the coin there is a roll of names, forty of them, in a careful clerk's hand. Every name has been ticked, on every day, for eleven years.",
			"\"By order of the Crown, the guard will hold here until word comes.\"",
			"No word came. After the eleventh year the ticks are only scratches, and they go on to the bottom of the page."]})


# ---------- Alone at the roadside, by night ----------

func _vigil_hour() -> bool:
	var h: Array = BlightScar.config().vigils.hours
	var now: float = world.sky.time_of_day
	return now >= float(h[0]) or now < float(h[1])


func _keep_vigils() -> void:
	var v: Dictionary = BlightScar.config().vigils
	var on := BlightScar.loose(state) and _vigil_hour()
	for id: String in v.posts:
		var e: Array = v.posts[id]
		var at := Vector3(e[0], data.terrain_height(e[0], e[1]), e[1])
		var d := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
		if _vigils.has(id) and not is_instance_valid(_vigils[id]):
			_vigils.erase(id)
		var g: Oathless = _vigils.get(id)
		if g == null:
			if on and d < float(v.near) and d > 24.0 and BlightScar.is_back(int(RegionStore.fetch(REALM, "vigil." + id, -1)), world.sky.day):
				g = _raise("guard", at, deg_to_rad(float(e[2])), hash(id), self)
				g.died.connect(func(_o: Oathless) -> void: RegionStore.put(REALM, "vigil." + id, world.sky.day))
				_vigils[id] = g
				if RollCall.has_word(state):
					_can_be_told(g, id)
		elif g.alive() and g.state == "still" and (d > float(v.near) + 25.0 or not on and d > 40.0):
			g.queue_free()
			_vigils.erase(id)


## You have the word that he is waiting for ("the_word", Maelis's): he lets you come near and say it.
func _can_be_told(g: Oathless, id: String) -> void:
	g.steadfast = true
	var ask := Interactable.new("Give him the word", 3.0, func(i: Interactable) -> void:
		i.queue_free()
		RegionStore.put(REALM, "vigil." + id, NEVER)
		g.let_go()
		world.hud.say("", str(cfg.word), 4.5)
		if world.audio:
			world.audio.play_at("named", g.global_position + Vector3.UP, 0.0, 1.0, 60.0)
		state.add_xp(int(cfg.word_xp)))
	g.add_child(ask)
	ask.position.y = 1.0


const NEVER := 1000000      # a day that doesn't come


func _process(delta: float) -> void:
	if world == null or not world.booted:
		return
	if _epoch != RegionStore.epoch:
		_epoch = RegionStore.epoch
		stream_out()
		for id in _vigils:
			if is_instance_valid(_vigils[id]):
				_vigils[id].queue_free()
		_vigils.clear()
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	_keep_vigils()
	if _here and not _told and left() > 0 and player.global_position.distance_to(middle) < 26.0:
		_told = true
		world.hud.show_banner(cfg.name, "")


const VOICES := {"wake": ["oathless_wake", 0.0], "step": ["oathless_step", -9.0], "swing": ["sword_swing_1", -4.0], "guard": ["block", -4.0], "open": ["oathless_open", 0.0], "fall": ["oathless_fall", 2.0], "tell": ["oathless_tell", 0.0], "slam": ["quake", 0.0]}

func _on_noise(kind: String, g: Oathless) -> void:
	if world.audio and VOICES.has(kind) and is_instance_valid(g):
		world.audio.play_at(VOICES[kind][0], g.global_position + Vector3.UP * 1.3, VOICES[kind][1], randf_range(0.92, 1.08), 45.0)
