class_name BlightScar
extends Node3D
## A place where the sickness of the Breach has come up through the meadow: black ground,
## violet light in its cracks, dead trees, and beasts that have drunk from it. In the middle
## stands its heart, the crystal that feeds it. Kill what it has made and break it, and the
## ground heals; while the Stone Hart itself is sick the wound opens again some days later.
##
## Data: data/blight.json. Kept in RegionStore, realm western_crowns, under "scar.<id>.".
## Built only while you are near (group "streamed", see RegionStreamer).

signal healed(id: String)

const REALM := "western_crowns"
const MODEL := "res://assets/sites/crowns/blight.glb"
const VIOLET := Color(0.52, 0.2, 1.0)

static var all: Array[BlightScar] = []
static var _cfg: Dictionary = {}

var def: Dictionary = {}
var id := ""
var world: Node
var data: WorldData
var player: Player
var state: GameState
var middle := Vector3.ZERO
var heart: Heart
var foes: Array[Creature] = []
## 1 = as bad as it gets, 0 = healed.
var amount := 1.0
var _here: Node3D
var _ground_mat: ShaderMaterial
var _crystal_mat: ShaderMaterial
var _vein_mat: StandardMaterial3D
var _growths: Array[Node3D] = []
var _light: OmniLight3D
var _motes: CPUParticles3D
var _hum: AudioStreamPlayer3D
var _told := false
var _healing := false
var _epoch := -1


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/blight.json"))
	return _cfg


## Has the seal's breaking reached the open country yet?
static func loose(st: GameState) -> bool:
	return st != null and st.has_flag("oath_mark")


## Is something that was put right `day_done` days into the game wrong again by now?
static func is_back(day_done: int, today: int) -> bool:
	return day_done < 0 or (not HartRing.is_free() and today >= day_done + int(config().again))


func _enter_tree() -> void:
	all.append(self)
	add_to_group("streamed")


func _exit_tree() -> void:
	all.erase(self)
	GrassField.mark_scar(id, Vector4.ZERO)


func setup(w: Node, d: Dictionary) -> void:
	world = w
	def = d
	id = d.id
	name = "Scar_" + id
	data = w.data
	player = w.player
	state = w.state
	middle = Vector3(d.at[0], data.terrain_height(d.at[0], d.at[1]), d.at[1])
	_epoch = RegionStore.epoch


## Is the ground sick here now?
func is_open() -> bool:
	return loose(state) and is_back(int(RegionStore.fetch(REALM, "scar.%s.healed" % id, -1)), world.sky.day)


# ---------- Streaming (RegionStreamer) ----------

func stream_center() -> Vector3:
	return middle


func stream_radius() -> float:
	return 130.0 if world and is_open() else 0.0


func is_streamed_in() -> bool:
	return _here != null


func stream_in() -> void:
	if _here or not is_open():
		return
	Preloader.request(MODEL)
	await Preloader.wait_for(get_tree(), MODEL)
	if not is_inside_tree() or not is_open():
		return
	var scene: PackedScene = Preloader.fetch(MODEL)
	_here = Node3D.new()
	add_child(_here)
	amount = 1.0
	_healing = false
	_told = false
	_materials()
	_lay_ground()
	var from: Node3D = scene.instantiate()
	_plant(from)
	from.free()
	_light_it()
	_bring_beasts()
	GrassField.mark_scar(id, Vector4(middle.x, middle.z, float(def.radius), 1.0))


func stream_out() -> void:
	if _here == null:
		return
	for c in foes:
		if is_instance_valid(c):
			c.queue_free()
	foes.clear()
	_growths.clear()
	_here.queue_free()
	_here = null
	heart = null
	GrassField.mark_scar(id, Vector4.ZERO)


func _materials() -> void:
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = preload("res://shaders/spatial_blight_ground.gdshader")
	_ground_mat.set_shader_parameter("sick", load("res://assets/sites/crowns/blight_ground.png"))
	_ground_mat.set_shader_parameter("grain", Props.noise())
	_crystal_mat = ShaderMaterial.new()
	_crystal_mat.shader = preload("res://shaders/spatial_blight_crystal.gdshader")
	_crystal_mat.set_shader_parameter("energy", 1.5)
	_vein_mat = StandardMaterial3D.new()
	_vein_mat.albedo_color = Color(0.2, 0.08, 0.3)
	_vein_mat.emission_enabled = true
	_vein_mat.emission = VIOLET
	_vein_mat.emission_energy_multiplier = 2.6


static var _bark: StandardMaterial3D

## Bark gone grey and dry, for trees the Breach has killed.
static func bark() -> StandardMaterial3D:
	if _bark == null:
		_bark = StandardMaterial3D.new()
		_bark.vertex_color_use_as_albedo = true
		_bark.albedo_color = Color(0.86, 0.82, 0.88)
		_bark.roughness = 0.95
		var dir := "res://assets/vendor/polyhaven/textures/bark_brown_02"
		if ResourceLoader.exists(dir + "/albedo.jpg"):
			_bark.albedo_texture = load(dir + "/albedo.jpg")
			_bark.normal_enabled = true
			_bark.normal_texture = LightPictures.half(dir + "/normal.jpg")
			_bark.normal_scale = 1.4
	return _bark


## The sheet of sick ground, draped over the meadow.
func _lay_ground() -> void:
	var r := float(def.radius) * 1.12
	var n := 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n + 1:
		for i in n + 1:
			var x := middle.x + (float(i) / n * 2.0 - 1.0) * r
			var z := middle.z + (float(j) / n * 2.0 - 1.0) * r
			st.set_uv(Vector2(float(i) / n, float(j) / n))
			st.set_normal(data.normal(x, z))
			st.add_vertex(Vector3(x, data.terrain_height(x, z) + 0.045, z))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_here.add_child(mi)


func _plant(from: Node3D) -> void:
	for t: Array in def.trees:
		var n := _growth(from, t)
		_solid(n, 0.34 * float(t[4]), 4.0)
	for c: Array in def.clusters:
		var n := _growth(from, c)
		if c[0] != "ClusterS":
			_solid(n, 0.62 * float(c[4]), 1.4)
	heart = Heart.new()
	heart.scar = self
	heart.full = float(config().heart.health)
	heart.health = heart.full
	_here.add_child(heart)
	heart.global_position = middle
	heart.mesh = _dressed(from, "ClusterL")
	heart.add_child(heart.mesh)
	_solid(heart, 0.85, 2.2)


func _growth(from: Node3D, e: Array) -> Node3D:
	var x := middle.x + float(e[1])
	var z := middle.z + float(e[2])
	var n := _dressed(from, e[0])
	_here.add_child(n)
	var up := data.normal(x, z) if str(e[0]).begins_with("Cluster") else Vector3.UP
	n.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, deg_to_rad(float(e[3]))).scaled(Vector3.ONE * float(e[4])), Vector3(x, data.terrain_height(x, z), z))
	_growths.append(n)
	return n


## A copy of one of the models, wearing this scar's own materials.
func _dressed(from: Node3D, what: String) -> MeshInstance3D:
	var src := from.find_child(what, true, false) as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		var kind := String(m.resource_name) if m else ""
		mi.set_surface_override_material(s, bark() if kind.begins_with("Bark") else (_vein_mat if kind.begins_with("Vein") else _crystal_mat))
	return mi


func _solid(n: Node3D, r: float, h: float) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	b.add_child(cs)
	_here.add_child(b)
	b.global_position = n.global_position + Vector3.UP * (h * 0.5 - 0.2)
	n.set_meta("solid", b)


func _light_it() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color(0.6, 0.32, 1.0)
	_light.omni_range = 13.0
	_light.light_energy = 2.2
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 60.0
	_light.distance_fade_length = 20.0
	_here.add_child(_light)
	_light.global_position = middle + Vector3.UP * 2.6
	_motes = CPUParticles3D.new()
	_motes.amount = 26 if world.mobile else 60
	_motes.lifetime = 5.0
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(def.radius * 0.6, 0.1, def.radius * 0.6)
	_motes.direction = Vector3.UP
	_motes.spread = 20.0
	_motes.gravity = Vector3(0, 0.12, 0)
	_motes.initial_velocity_min = 0.15
	_motes.initial_velocity_max = 0.7
	_motes.scale_amount_min = 0.4
	_motes.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = ImpactFx._puff()
	m.albedo_color = Color(0.66, 0.36, 1.0, 0.9)
	q.material = m
	_motes.mesh = q
	_here.add_child(_motes)
	_motes.global_position = middle + Vector3.UP * 0.2
	if ResourceLoader.exists("res://assets/audio/sfx/blight_hum.ogg"):
		_hum = AudioStreamPlayer3D.new()
		var s: AudioStreamOggVorbis = load("res://assets/audio/sfx/blight_hum.ogg")
		s.loop = true
		_hum.stream = s
		_hum.bus = "Effects"
		_hum.unit_size = 7.0
		_hum.max_distance = 45.0
		_hum.volume_db = -4.0
		_here.add_child(_hum)
		_hum.global_position = middle + Vector3.UP
		_hum.play()


func _bring_beasts() -> void:
	if world.features == null:
		return
	var i := 0
	for e: Array in def.foes:
		for k in int(e[1]):
			var a := i * 2.399 + 0.6
			var at := middle + Vector3(cos(a), 0, sin(a)) * float(e[2])
			var c: Creature = world.features.spawn_creature(e[0], at, "scar:" + id)
			if c:
				c.cfg["wander_radius"] = 5.0
				c.cfg["leash"] = 45.0
				foes.append(c)
			i += 1


func beasts_left() -> int:
	return foes.filter(func(c: Creature) -> bool: return is_instance_valid(c) and c.alive()).size()


# ---------- Healing ----------

## The heart is broken: the light goes out of the ground and what it made falls quiet.
func heal() -> void:
	if _healing:
		return
	_healing = true
	RegionStore.put(REALM, "scar.%s.healed" % id, world.sky.day)
	state.set_flag("healed:" + id)
	for c in foes:
		if is_instance_valid(c) and c.alive():
			c.stagger()
			c.take_damage(c.health * 0.5, middle)
	StoneHart.Shatter.burst(_here, middle + Vector3.UP * 0.9, player, 34, 1.5)
	_say("crystal_break", middle, 5.0, 0.85)
	if _hum:
		create_tween().tween_property(_hum, "volume_db", -50.0, 3.0)
	_motes.emitting = false
	var tw := create_tween()
	tw.tween_method(_set_amount, 1.0, 0.0, 7.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		for g in _growths:
			if is_instance_valid(g) and not g.has_meta("tree"):
				g.visible = false)
	var r: Dictionary = def.reward
	state.add_xp(int(r.xp))
	state.add_coins(int(r.coins))
	for it in r.items:
		state.add_item(it, int(r.items[it]))
	world.hud.show_banner(def.name, "The ground lets go of its breath")
	healed.emit(id)


func _set_amount(a: float) -> void:
	amount = a
	_ground_mat.set_shader_parameter("amount", a)
	_crystal_mat.set_shader_parameter("fade", a)
	_vein_mat.emission_energy_multiplier = 2.6 * a
	_light.light_energy = 2.2 * a
	GrassField.mark_scar(id, Vector4(middle.x, middle.z, float(def.radius), a))
	# The small growths crumble where they stand; the dead trees stay dead.
	for g in _growths:
		if is_instance_valid(g) and g.get_surface_override_material(0) == _crystal_mat:
			g.scale.y = maxf(0.02, g.scale.x * smoothstep(0.0, 0.7, a)) if a < 0.7 else g.scale.y
			if a < 0.3 and g.has_meta("solid"):
				(g.get_meta("solid") as Node).queue_free()
				g.remove_meta("solid")


func _process(delta: float) -> void:
	if _here == null or player == null:
		return
	if _epoch != RegionStore.epoch:
		_epoch = RegionStore.epoch
		stream_out()        # another save: this wound may never have opened there
		return
	if _healing:
		return
	var d := Vector2(player.global_position.x - middle.x, player.global_position.z - middle.z).length()
	if not _told and d < float(def.radius) + 6.0:
		_told = true
		world.hud.show_banner(def.name, "The ground is sick here")
	if heart:
		heart.tick(delta, d)


func _say(sound: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	if world.audio:
		world.audio.play_at(sound, at, db, pitch, 70.0)


## The crystal in the middle. It drinks from the beasts round it, and every few seconds a
## ring of light runs out from it over the ground: jump it.
class Heart extends Node3D:
	var scar: BlightScar
	var mesh: MeshInstance3D
	var health := 240.0
	var full := 240.0
	var blighted := true
	var _t := 0.0
	var _wave := -1.0         # how far the ring has run, or -1
	var _struck := false
	var _shake := 0.0
	var _said := false

	func _ready() -> void:
		add_to_group("foes")

	func alive() -> bool:
		return health > 0.0

	func is_hostile_to_player() -> bool:
		return alive() and scar.beasts_left() == 0

	func is_staggered() -> bool:
		return false

	func hit_radius() -> float:
		return 0.75

	func body_axis() -> Array:
		return [global_position + Vector3.UP * 0.2, global_position + Vector3.UP * 2.2]

	func take_damage(amount_: float, from: Vector3, _burn := false, _element := "") -> void:
		take_hit(amount_, from)

	func take_hit(amount_: float, _from: Vector3) -> void:
		if not alive():
			return
		var fed := scar.beasts_left() > 0
		if fed and not _said:
			_said = true
			scar.world.hud.toast("It drinks from the beasts around it. Deal with them first.", "warn")
		health -= amount_ * (float(BlightScar.config().heart.bound) if fed else 1.0)
		_shake = 1.0
		scar._crystal_mat.set_shader_parameter("hit_flash", 0.7)
		scar._say("crystal_chip", global_position + Vector3.UP, 0.0, randf_range(0.8, 0.95))
		if health <= 0.0:
			remove_from_group("foes")
			visible = false
			(get_meta("solid") as Node).queue_free()
			scar.heal()

	func tick(delta: float, d: float) -> void:
		if not alive():
			return
		var c: Dictionary = BlightScar.config().heart
		_shake = maxf(0.0, _shake - delta * 4.0)
		mesh.rotation.z = 0.02 * _shake * sin(_t * 60.0)
		var f := float(scar._crystal_mat.get_shader_parameter("hit_flash")) if scar._crystal_mat.get_shader_parameter("hit_flash") != null else 0.0
		scar._crystal_mat.set_shader_parameter("hit_flash", maxf(0.0, f - delta * 4.0))
		if d > float(c.wake) and _wave < 0.0:
			_t = 0.0
			return
		_t += delta
		var warn := clampf((_t - float(c.pulse) + float(c.warn)) / float(c.warn), 0.0, 1.0)
		scar._ground_mat.set_shader_parameter("beat", warn * warn * (1.0 if _wave < 0.0 else maxf(0.0, 1.0 - _wave / 4.0)))
		scar._crystal_mat.set_shader_parameter("energy", 1.5 + 4.0 * warn * warn)
		if _wave < 0.0 and _t >= float(c.pulse):
			_wave = 0.0
			_struck = false
			scar._say("blight_pulse", global_position, 2.0)
			if scar.player.fx:
				scar.player.fx.wave(global_position + Vector3.UP * 0.12, float(c.reach), float(c.reach) / float(c.speed), Color(0.62, 0.3, 1.0, 0.9))
		if _wave >= 0.0:
			_wave += float(c.speed) * delta
			if not _struck and absf(d - _wave) < 0.55 and scar.player.is_on_floor():
				_struck = true
				scar.player.take_damage(float(c.damage), global_position, false, "blight")
			if _wave > float(c.reach):
				_wave = -1.0
				_t = 0.0
