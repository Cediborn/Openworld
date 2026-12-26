class_name CrowRoosts
extends Node3D
## The crow-men's four nests round the lake where Tsukimi was, and in each of them a piece of a name (act 2). A nest is
## minded by those who built it (CrowMan); when they are down you can put your hand in it. They are back a few days later,
## unless people live here again. Numbers: data/act_two.json, "roosts". Models: tools/blender/act2_props.py.
##
## What has happened is kept in RegionStore, realm eastern_isles, under "roost.<id>", and in the story flags scrap_1 .. scrap_4.

const REALM := "eastern_isles"
const NEST := "res://assets/sites/east/crow_nest"
const BOARD := "res://assets/sites/east/name_board"

static var instance: CrowRoosts

## A piece has been taken.
signal taken(id: String)

var act: ActTwo
var cfg: Dictionary = {}
var nests: Array[Dictionary] = []      # {def, node (or null), birds, ask, shiny}
var _epoch := -1
var _check := 0.0


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(a: ActTwo) -> void:
	act = a
	cfg = a.cfg.roosts
	for d: Dictionary in cfg.list:
		var at := Tsukimi.out_there(float(d.at[0]), float(d.at[1]))
		var n := {"def": d, "at": Vector3(at.x, act.data.height(at.x, at.y), at.y), "node": null, "birds": [], "ask": null}
		nests.append(n)
		act.quests.moved["scrap_" + d.id] = n.at + Vector3.UP * 0.6
	_epoch = RegionStore.epoch


func _kept(id: String, key: String, fallback: Variant) -> Variant:
	return RegionStore.fetch(REALM, "roost.%s.%s" % [id, key], fallback)


## Is anybody at home there now?
func _manned(id: String) -> bool:
	var day := int(_kept(id, "day", -1))
	if act.state.flags.get("honour", "") == "tsukimi":
		return false
	return day < 0 or int(act.world.sky.day) >= day + int(cfg.back)


func _process(delta: float) -> void:
	if act == null or not act.world.booted:
		return
	if _epoch != RegionStore.epoch:
		_epoch = RegionStore.epoch
		for n in nests:
			_clear(n)
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	for n in nests:
		var d: float = act.player.global_position.distance_to(n.at)
		if n.node == null and d < 75.0:
			_build(n)
		elif n.node != null and d > 100.0 and not n.birds.any(func(b: Variant) -> bool: return is_instance_valid(b) and b.alive() and b.state != "still"):
			_clear(n)
		if n.node != null:
			_mind(n)


func _clear(n: Dictionary) -> void:
	if n.node != null and is_instance_valid(n.node):
		n.node.queue_free()
	n.node = null
	n.birds = []
	n.ask = null


static var _mats := {}

static func paint(path: String, dull := 0.9) -> StandardMaterial3D:
	if not _mats.has(path):
		var m := StandardMaterial3D.new()
		m.albedo_texture = LightPictures.half(path + "_albedo.png")
		m.normal_enabled = true
		m.normal_texture = LightPictures.half(path + "_normal.png")
		m.roughness = dull
		_mats[path] = m
	return _mats[path]


## A piece of one of those models: its mesh with its own paint.
static func model(path: String, part: String) -> MeshInstance3D:
	var from: Node3D = (load(path + ".glb") as PackedScene).instantiate()
	var mi := MeshInstance3D.new()
	mi.mesh = (from.find_child(part, true, false) as MeshInstance3D).mesh
	from.free()
	mi.material_override = paint(path)
	return mi


func _build(n: Dictionary) -> void:
	var d: Dictionary = n.def
	var here := Node3D.new()
	add_child(here)
	here.global_position = n.at
	here.rotation.y = float(d.id.to_int()) * 1.7
	n.node = here
	var nest := model(NEST, "Nest")
	here.add_child(nest)
	var up: Vector3 = act.data.normal(n.at.x, n.at.z)
	nest.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, here.rotation.y), n.at - Vector3.UP * 0.05)
	var body := StaticBody3D.new()
	here.add_child(body)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.92
	c.height = 0.5
	cs.shape = c
	cs.position.y = 0.2
	body.add_child(cs)
	if not act.state.has_flag("scrap_" + d.id):
		var s := model(BOARD, "Scrap" + str(d.letter))
		nest.add_child(s)
		s.position = Vector3(-0.05, 0.36, 0.02)
		s.rotation = Vector3(-1.05, 0.5, 0.12)
		n["scrap"] = s
		n.ask = Interactable.new("Take the piece of wood", 2.6, func(_i: Interactable) -> void: _take(n))
		here.add_child(n.ask)
		n.ask.position.y = 0.7
		n.ask.enabled = false
	elif not bool(_kept(d.id, "coins", false)):
		_shiny(n)
	if _manned(d.id):
		var i := 0
		for e: Array in d.who:
			var b := CrowMan.new()
			var w: Vector3 = n.at + Vector3(e[1], 0, e[2]).rotated(Vector3.UP, Tsukimi.config().yaw)
			w.y = act.data.height(w.x, w.z) + float(e[3])
			var out: Vector3 = (w - n.at) * Vector3(1, 0, 1)
			b.setup(e[0], act.player, w, atan2(out.x, out.z) + 0.5 * sin(i * 2.3), 7400 + d.id.to_int() * 10 + i)
			here.add_child(b)
			b.noise.connect(_on_noise.bind(b))
			b.died.connect(_down.bind(n))
			n.birds.append(b)
			i += 1


func left(n: Dictionary) -> int:
	return n.birds.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.alive()).size()


## The hand goes in when nobody minds any more (and only once you know what you are looking for).
func _mind(n: Dictionary) -> void:
	if n.ask and is_instance_valid(n.ask) and n.has("scrap"):
		n.ask.enabled = left(n) == 0 and act.at_step("off_the_map", ["scraps"])


func _down(b: Oathless, n: Dictionary) -> void:
	_pay(b)
	if left(n) == 0:
		RegionStore.put(REALM, "roost.%s.day" % n.def.id, int(act.world.sky.day))
		if act.at_step("off_the_map", ["scraps"]) and not act.state.has_flag("scrap_" + n.def.id):
			act.hud.toast("Something with a letter on it is stuck in the middle of the nest.", "quest")


## What a crow-man leaves behind.
func _pay(b: Oathless) -> void:
	var state := act.state
	state.add_xp(int(b.cfg.xp))
	state.add_coins(randi_range(int(b.cfg.coins[0]), int(b.cfg.coins[1])))
	for id in b.cfg.drops:
		var k := randi_range(int(b.cfg.drops[id][0]), int(b.cfg.drops[id][1]))
		if k > 0:
			state.add_item(id, k + int(act.player.perk("loot", 0.0)))


func _take(n: Dictionary) -> void:
	if left(n) > 0:
		act.hud.toast("Not while they are minding it.", "warn")
		return
	var id: String = n.def.id
	act.player.body.play_once("PickUp_Table", 0.1, 1.2)
	n.ask.queue_free()
	n.ask = null
	(n.scrap as Node).queue_free()
	n.erase("scrap")
	act.state.add_item("name_scrap", 1)
	act.state.set_flag("scrap_" + id)
	if act.world.audio:
		act.world.audio.sfx("chest", -6.0)
	taken.emit(id)
	_shiny(n)


## The rest of what shone.
func _shiny(n: Dictionary) -> void:
	var ask := Interactable.new("Take what shines", 2.6, func(i: Interactable) -> void:
		if left(n) > 0:
			act.hud.toast("Not while they are minding it.", "warn")
			return
		RegionStore.put(REALM, "roost.%s.coins" % n.def.id, true)
		act.player.body.play_once("PickUp_Table", 0.1, 1.2)
		act.state.add_coins(int(n.def.coins))
		if act.world.audio:
			act.world.audio.sfx("chest", -4.0)
		i.queue_free())
	(n.node as Node3D).add_child(ask)
	ask.position.y = 0.7


const VOICES := {"caw": ["crow_caw", 3.0], "wake": ["crow_wings", -6.0], "step": ["oathless_step", -20.0], "wings": ["crow_wings", -2.0], "rake": ["sword_swing_1", -9.0], "open": ["crow_hurt", 0.0], "fall": ["crow_fall", 2.0], "tell": ["crow_tell", 0.0], "slam": ["crow_land", 0.0]}

func _on_noise(kind: String, b: Node3D) -> void:
	if VOICES.has(kind) and is_instance_valid(b):
		act.sound(VOICES[kind][0], b.global_position + Vector3.UP * 1.3, VOICES[kind][1], 60.0, randf_range(0.9, 1.1))
