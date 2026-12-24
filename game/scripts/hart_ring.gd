class_name HartRing
extends Node3D
## The Hart's Ring: nine carved stones in a meadow under the western wall, at the end of an
## avenue of small ones, and in the middle of it the floor where the First Oath was sworn.
## The Stone Hart (StoneHart) lies there asleep, sick with violet crystal.
##
## Lead it into one of the standing stones and both pay for it: the Hart lies stunned, and the
## stone goes to pieces and stays that way. When the Hart is itself again it puts its ring
## back together. Numbers: data/stone_hart.json, "ring". Models: tools/blender/hart_ring.py.
##
## What has happened here is kept in RegionStore, realm western_crowns, under "ring."; all of
## it is built only while you are near (group "streamed", see RegionStreamer).

static var instance: HartRing

const REALM := "western_crowns"
const MODEL := "res://assets/sites/crowns/hart_ring.glb"
const ALBEDO := "res://assets/sites/crowns/hart_ring_albedo.png"
const NORMAL := "res://assets/sites/crowns/hart_ring_normal.png"
const HART := ["res://assets/sites/crowns/blight.glb", "res://assets/creatures/StoneHart.glb", "res://assets/creatures/StoneHart_glow.png", "res://assets/creatures/StoneHart_parts.glb", "res://assets/creatures/StoneHart_runes.png"]
const GOLD := Color(1.0, 0.72, 0.3)
## Metres of the floor's rim that lie under the grass.
const SUNK := 0.10
## How far from the root of the last shard you stand to pull it.
const PULL_STAND := 0.5

var cfg: Dictionary = {}
var world: Node
var data: WorldData
var player: Player
var state: GameState
var hud: Hud
var hart: StoneHart
var middle := Vector3.ZERO
## One for each standing stone: {root, kind, whole, body (its collider), bits (what it broke into), broken}.
var stones: Array[Dictionary] = []
var _here: Node3D
var _mat: ShaderMaterial
var _kinds := {}              # "StoneA" .. -> Mesh
var _loose: Array = []        # pieces still falling: [RigidBody3D, seconds]
var _glow := 0.0
var _prompt: Interactable     # what the Hart asks of you: the shard, or a hand laid on it
var _scene := false
var _take := 0                # which time the scene with the shard is played (an old one knows it is over)
var _walk: Tween              # the steps to its brow
var _cam: Camera3D            # what watches the scene
var _gold: Tween              # the ring's light when it is free
var _epoch := -1
var _motes: CPUParticles3D


func _enter_tree() -> void:
	instance = self
	add_to_group("streamed")


func _exit_tree() -> void:
	if instance == self:
		instance = null


func get_v(key: String, fallback: Variant) -> Variant:
	return RegionStore.fetch(REALM, "ring." + key, fallback)


func set_v(key: String, value: Variant) -> void:
	RegionStore.put(REALM, "ring." + key, value)


## Has the Hart been set free in this save?
static func is_free() -> bool:
	return bool(RegionStore.fetch(REALM, "ring.free", false))


func setup(w: Node) -> void:
	world = w
	data = w.data
	player = w.player
	state = w.state
	hud = w.hud
	cfg = StoneHart.data().ring
	middle = Vector3(cfg.at[0], data.terrain_height(cfg.at[0], cfg.at[1]), cfg.at[1])
	# Hooves and feet stand on the floor's top, not in it.
	data.add_floor(Vector2(middle.x, middle.z), _way_in(), Vector2(5.0, 5.0), middle.y + 0.34 - SUNK)
	player.died.connect(_fallen)
	_epoch = RegionStore.epoch


## The angle (x, z) at which the avenue comes in.
func _way_in() -> float:
	return Vector2(cfg.road[0] - cfg.at[0], cfg.road[1] - cfg.at[1]).angle()


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, data.terrain_height(x, z), z)


# ---------- Streaming (RegionStreamer) ----------

func stream_center() -> Vector3:
	return middle


func stream_radius() -> float:
	return float(cfg.stream)


func is_streamed_in() -> bool:
	return _here != null


func stream_in() -> void:
	if _here:
		return
	var held := []
	for p: String in [MODEL] + ([] if LightPictures.on else [ALBEDO, NORMAL]) + HART:
		Preloader.request(p)
		await Preloader.wait_for(get_tree(), p)
		held.append(Preloader.fetch(p))
		if not is_inside_tree():
			return
	_here = Node3D.new()
	add_child(_here)
	_paint()
	var model: Node3D = (held[0] as PackedScene).instantiate()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_kinds[String(mi.name)] = [mi.mesh, mi.position]
	model.free()
	_lay_floor()
	_raise_stones()
	await get_tree().process_frame
	if _here == null:
		return
	_lay_avenue()
	_bring_hart()


func stream_out() -> void:
	if _here == null or _scene:
		return
	if _gold:
		_gold.kill()
	_here.queue_free()
	_here = null
	hart = null
	_prompt = null
	_motes = null
	stones.clear()
	_loose.clear()
	_kinds.clear()


func _paint() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/spatial_rune_stone.gdshader")
	_mat.set_shader_parameter("runes", LightPictures.half(ALBEDO))
	_mat.set_shader_parameter("normal_tex", LightPictures.half(NORMAL))
	_mat.set_shader_parameter("normal_depth", 1.0)
	_mat.set_shader_parameter("grain", Props.noise())
	_mat.set_shader_parameter("detail", 22.0)
	_glow = 0.62 if get_v("free", false) else 0.0
	_mat.set_shader_parameter("glow", _glow)


func _mesh(kind: String, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _kinds[kind][0]
	mi.material_override = _mat
	parent.add_child(mi)
	return mi


func _lay_floor() -> void:
	var f := _mesh("Floor", _here)
	f.global_transform = Transform3D(Basis(Vector3.UP, -_way_in() - PI * 0.5), middle - Vector3.UP * SUNK)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := StaticBody3D.new()
	b.set_meta("walkable", true)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 3.22
	c.height = 0.34
	cs.shape = c
	b.add_child(cs)
	_here.add_child(b)
	b.global_position = middle + Vector3.UP * (0.17 - SUNK)


## Where stone i stands, and how: a little out of true, as after two thousand winters.
func _stand(i: int) -> Transform3D:
	var n := str(cfg.stones).length()
	var a := _way_in() + TAU * (i + 0.5) / n
	var r := float(cfg.radius) + 0.5 * sin(i * 2.7)
	var at := _ground(middle.x + cos(a) * r, middle.z + sin(a) * r)
	var face := Basis(Vector3.UP, atan2(-cos(a), -sin(a)) + 0.10 * sin(i * 4.1))
	return Transform3D(face * Basis.from_euler(Vector3(0.045 * sin(i * 1.9 + 0.6), 0, 0.055 * sin(i * 3.3))), at - Vector3.UP * (0.05 + 0.12 * absf(sin(i * 5.0))))


func _raise_stones() -> void:
	stones.clear()
	var gone: Array = get_v("broken", [int(cfg.broken)])
	for i in str(cfg.stones).length():
		var kind := "Stone" + str(cfg.stones)[i]
		var root := Node3D.new()
		_here.add_child(root)
		root.global_transform = _stand(i)
		var body := StaticBody3D.new()
		root.add_child(body)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var size: Vector3 = (_kinds[kind][0] as Mesh).get_aabb().size
		box.size = Vector3(size.x * 0.82, size.y, size.z * 0.8)
		cs.shape = box
		body.add_child(cs)
		stones.append({"root": root, "kind": kind, "whole": _mesh(kind, root), "body": cs, "bits": [], "broken": false})
		_stand_collider(i, false)
		if float(i) in gone or i in gone:
			_go_to_pieces(i, Vector3.ZERO)


func _stand_collider(i: int, stump: bool) -> void:
	var s: Dictionary = stones[i]
	var box: BoxShape3D = s.body.shape
	var h: float = (_kinds[s.kind][0] as Mesh).get_aabb().size.y if not stump else 1.6
	box.size.y = h
	s.body.position = Vector3(0, h * 0.5 - 0.3, 0)


# ---------- Breaking and mending ----------

## The standing stone a charge from `from` to `to` runs into first, if any; it breaks.
func meet_stone(from: Vector3, to: Vector3) -> Node3D:
	var a := Vector2(from.x, from.z)
	var way := Vector2(to.x, to.z) - a
	var best := -1
	var near := INF
	for i in stones.size():
		if stones[i].broken:
			continue
		var c := Vector2(stones[i].root.global_position.x, stones[i].root.global_position.z) - a
		var along := c.dot(way.normalized())
		if along < 0.5 or along > way.length() + 0.4 or absf(c.cross(way.normalized())) > float(cfg.stone_radius):
			continue
		if along < near:
			near = along
			best = i
	if best < 0:
		return null
	break_stone(best, Vector3(way.x, 0, way.y).normalized())
	return stones[best].root


## How many can still stop it.
func standing() -> int:
	return stones.filter(func(s: Dictionary) -> bool: return not s.broken).size()


func break_stone(i: int, way: Vector3) -> void:
	if stones[i].broken:
		return
	_go_to_pieces(i, way)
	var gone := []
	for k in stones.size():
		if stones[k].broken:
			gone.append(k)
	set_v("broken", gone)


## Stump, pieces and rubble in place of the stone. way: the blow that did it, or none if it
## happened long ago (then the pieces already lie where they fell).
func _go_to_pieces(i: int, way: Vector3) -> void:
	var s: Dictionary = stones[i]
	s.broken = true
	s.whole.visible = false
	_stand_collider(i, true)
	_mesh_bit(s, s.kind + "_0", s.root)
	var rb := _mesh_bit(s, "Rubble", s.root)
	rb.rotation.y = i * 1.3
	var r := RandomNumberGenerator.new()
	r.seed = 40 + i
	var k := 1
	while _kinds.has("%s_%d" % [s.kind, k]):
		var id := "%s_%d" % [s.kind, k]
		var b := RigidBody3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _kinds[id][0]
		mi.material_override = _mat
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_convex_shape(true, true)
		b.add_child(cs)
		b.mass = 900.0
		b.collision_layer = 0
		b.collision_mask = 1
		b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		_here.add_child(b)
		b.set_meta("rest", _kinds[id][1])
		s.bits.append(b)
		if way == Vector3.ZERO:
			b.freeze = true
			b.collision_layer = 1
			b.global_transform = _lying(s.root, i, k, mi.mesh.get_aabb(), r)
		else:
			b.global_transform = s.root.global_transform * Transform3D(Basis(), _kinds[id][1])
			b.linear_velocity = way * r.randf_range(4.0, 6.5) * (0.5 + 0.25 * k) + Vector3(r.randf_range(-1.6, 1.6), r.randf_range(1.0, 3.0), r.randf_range(-1.6, 1.6))
			b.angular_velocity = Vector3.UP.cross(way) * r.randf_range(1.2, 2.6) + Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))
			_loose.append([b, float(cfg.fragments)])
		k += 1
	if way == Vector3.ZERO:
		return
	var at: Vector3 = s.root.global_position
	if player.fx:
		player.fx.slam(at + Vector3.UP * 0.2, 5.5)
		player.fx.hit(at + Vector3.UP * 1.6, way, "stone", 1.0)
	_dust(at + Vector3.UP * 1.2, 26, 2.6)
	_say("stone_break", at, 3.0)


func _mesh_bit(s: Dictionary, kind: String, parent: Node3D) -> MeshInstance3D:
	var mi := _mesh(kind, parent)
	s.bits.append(mi)
	return mi


## Where a piece ends up when nobody watched it fall: flat on its back in the grass beyond the stump.
func _lying(root: Node3D, i: int, k: int, box: AABB, r: RandomNumberGenerator) -> Transform3D:
	var out := (root.global_position - middle) * Vector3(1, 0, 1)
	var at := root.global_position + out.normalized() * (0.9 + 1.55 * k) + out.normalized().cross(Vector3.UP) * r.randf_range(-0.9, 0.9)
	at = _ground(at.x, at.z)
	var up := data.normal(at.x, at.z)
	var lie := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5 + r.randf_range(-0.12, 0.12))
	return Transform3D(lie, at + up * (box.size.z * 0.5 - 0.10))


func _process(delta: float) -> void:
	if _epoch != RegionStore.epoch:
		# Another save, or a new game: whatever stands here belongs to the last one.
		_epoch = RegionStore.epoch
		_end_scene()
		stream_out()
		return
	if _here == null:
		return
	for e in _loose.duplicate():
		e[1] -= delta
		var b: RigidBody3D = e[0]
		if e[1] <= 0.0 and (b.linear_velocity.length() < 0.4 or e[1] < -4.0):
			b.freeze = true
			if player.global_position.distance_to(b.global_position) > 2.6:
				b.collision_layer = 1
				_loose.erase(e)
	if hart and not _scene:
		var want: float = [0.0, 0.07, 0.15, 0.22][clampi(hart.stage, 0, 3)] if hart.mode != "peace" else 0.62
		_glow = move_toward(_glow, want, delta * 0.12)
		_mat.set_shader_parameter("glow", _glow)


## The gold goes round the ring and the stones get up again.
func mend() -> void:
	set_v("broken", [])
	_loose.clear()
	var order := range(stones.size())
	for n in order.size():
		var s: Dictionary = stones[order[n]]
		if not s.broken:
			continue
		s.broken = false
		var bits: Array = s.bits
		s.bits = []
		var tw := create_tween().set_parallel(true)
		var wait := 0.35 * n
		var k := 0
		for b in bits:
			if not b is RigidBody3D:
				continue
			var rb: RigidBody3D = b
			rb.freeze = true
			rb.collision_layer = 0
			var from := rb.global_transform
			var to: Transform3D = s.root.global_transform * Transform3D(Basis(), rb.get_meta("rest"))
			var lift := 1.1 + 0.8 * k
			tw.tween_method(func(f: float) -> void:
				if is_instance_valid(rb):
					var g := smoothstep(0.0, 1.0, f)
					rb.global_transform = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.1, 0.95, f))), from.origin.lerp(to.origin, g) + Vector3.UP * lift * sin(PI * minf(f * 1.05, 1.0)) * (1.0 - f)),
				0.0, 1.0, 3.6 + 0.35 * k).set_delay(wait + 0.25 * k)
			k += 1
		tw.chain().tween_callback(func() -> void:
			for b in bits:
				if is_instance_valid(b):
					b.queue_free()
			if not is_instance_valid(s.root):
				return
			s.whole.visible = true
			_stand_collider(stones.find(s), false)
			_say("stone_set", s.root.global_position, 0.0, 0.92 + 0.03 * n)
			if player.fx:
				player.fx.ring(s.root.global_position + Vector3.UP * 1.5, 1.6, Color(GOLD, 0.7)))


# ---------- The avenue ----------

func _lay_avenue() -> void:
	var a: Dictionary = cfg.avenue
	var from := Vector2(cfg.at[0], cfg.at[1])
	var way := (Vector2(cfg.road[0], cfg.road[1]) - from).normalized()
	var side := Vector2(-way.y, way.x)
	var spots := {"StoneB": [], "StoneC": []}
	for k in int(a.pairs):
		for s in [-1.0, 1.0]:
			var p: Vector2 = from + way * (float(a.from) + float(a.step) * k + 0.8 * sin(k * 2.0 + s)) + side * s * (float(a.half) + 0.35 * sin(k * 3.0 + s * 2.0))
			var size := lerpf(a.scale[0], a.scale[1], 0.5 + 0.5 * sin(k * 5.3 + s * 1.7))
			var tilt := Basis.from_euler(Vector3(0.08 * sin(k * 2.2 + s), atan2(-side.x * s, -side.y * s) + 0.2 * sin(k * 7.0), 0.10 * sin(k * 3.7 + s * 3.0)))
			spots["StoneB" if (k + int(s > 0.0)) % 2 == 0 else "StoneC"].append(Transform3D(tilt.scaled(Vector3.ONE * size), _ground(p.x, p.y) - Vector3.UP * 0.06))
	for kind in spots:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _kinds[kind][0]
		mm.instance_count = spots[kind].size()
		for i in spots[kind].size():
			mm.set_instance_transform(i, spots[kind][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat
		_here.add_child(mi)
	var pts := []
	var end := from + way * 1.4      # (it thins out at its end: under the floor)
	var start := Vector2(cfg.road[0], cfg.road[1])
	for k in 6:
		var p := start.lerp(end, k / 5.0) + side * (1.1 * sin(k * 1.9) if k > 0 and k < 5 else 0.0)
		pts.append([p.x, p.y])
	BricktonFarm.lane(_here, data, pts, 1.25, Structures.earth(Color(0.57, 0.555, 0.52)))


# ---------- The Hart ----------

func _bring_hart() -> void:
	hart = StoneHart.new()
	_here.add_child(hart)
	hart.height_at = func(x: float, z: float) -> float: return data.height(x, z)
	hart.setup_hart(player, Vector3(middle.x, data.height(middle.x, middle.z), middle.z))
	hart.global_position = hart.centre
	hart.rotation.y = -_way_in() - PI * 0.5
	hart.stone_hit = meet_stone
	hart.stones_left = standing
	hart.noise.connect(_on_noise)
	hart.hoof.connect(_on_hoof)
	hart.broke.connect(func(_part: String) -> void: set_v("stage", hart.stage))
	hart.fell.connect(_ask_shard)
	hart.restore(int(get_v("stage", 0)), bool(get_v("free", false)))
	if hart.mode == "fallen":
		_ask_shard()
	elif hart.mode == "peace":
		_ask_hand()
		if get_v("due", false):
			_reward()


## It has nothing left to fight you with, and lies there looking at you.
func _ask_shard() -> void:
	_clear_prompt()
	_prompt = Interactable.new("Take hold of the last shard", float(StoneHart.data().pull.radius), func(_i: Interactable) -> void: pull_shard())
	hart.shard_node().add_child(_prompt)
	hud.toast("It has stopped fighting. The last of it is in its brow.", "quest")


## Free, it lets you lay a hand on it: whatever ails you is gone (once a day).
func _ask_hand() -> void:
	_clear_prompt()
	_prompt = Interactable.new("Lay a hand on the Hart", 3.6, func(i: Interactable) -> void:
		var today: int = world.sky.day
		if int(get_v("hand", -1)) == today:
			hud.toast("It is warm under your hand, like a wall in the evening sun.", "info")
			return
		set_v("hand", today)
		i.enabled = false
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if is_instance_valid(i):
				i.enabled = true)
		player.body.play_once("PickUp_Table", 0.2, 0.8)
		player.health = minf(player.max_health, player.health + player.max_health * float(cfg.rest))
		player.health_changed.emit(player.health, player.max_health)
		_say("hart_hum", hart.global_position + Vector3.UP * 2.0, 0.0)
		if player.fx:
			player.fx.ring(player.global_position + Vector3.UP * 1.1, 1.3, Color(GOLD, 0.7))
		hud.toast("Something old and patient looks you over, and mends you.", "quest"))
	hart.add_child(_prompt)
	_prompt.position = Vector3(0, 1.0, -1.2)


func _clear_prompt() -> void:
	if _prompt and is_instance_valid(_prompt):
		_prompt.queue_free()
	_prompt = null


## Both hands on it, and out: the Hart gets up again, and its ring with it.
func pull_shard() -> void:
	if _scene or hart == null or hart.mode != "fallen":
		return
	_scene = true
	var t := _take
	_clear_prompt()
	var shard := hart.shard_node()
	var at := shard.global_position
	# In front of it, wherever you came from: round its head, not through it.
	var from := (player.global_position - at) * Vector3(1, 0, 1)
	var front := -hart.global_transform.basis.z * Vector3(1, 0, 1)
	var a0 := atan2(from.x, from.z) if from.length() > 0.3 else atan2(front.x, front.z)
	var turn := angle_difference(a0, atan2(front.x, front.z))
	var r0 := maxf(from.length(), PULL_STAND)
	player.velocity = Vector3.ZERO
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var walk := 0.45 + 0.9 * absf(turn) / PI
	_walk = create_tween()
	_walk.tween_method(func(f: float) -> void:
		var a := a0 + turn * f
		var p := at + Vector3(sin(a), 0, cos(a)) * lerpf(maxf(r0, 1.6 * sin(PI * f) * absf(turn)), PULL_STAND, f * f)
		player.global_position = Vector3(p.x, data.height(p.x, p.z), p.z)
		player.body.rotation.y = a + PI - player.rotation.y, 0.0, 1.0, walk).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(walk - 0.45, false).timeout
	if t != _take:
		return
	var cam := _Watch.new()
	cam.ring = self
	_cam = cam
	_here.add_child(cam)
	cam.begin(player, at, front.normalized())
	await get_tree().create_timer(0.35, false).timeout
	if t != _take:
		return
	player.body.play_once("Pull_Free", 0.2)
	_say("shard_strain", at, -2.0)
	await get_tree().create_timer(2.62, false).timeout
	if t != _take:
		return
	hart.lose_shard()
	player.shake = maxf(player.shake, 0.5)
	if player.fx:
		player.fx.hit(at, Vector3.UP, "corrupt", 1.0)
		player.fx.ring(at, 2.4, Color(0.65, 0.35, 1.0, 0.8))
	_say("shard_out", at, 2.0)
	set_v("stage", 3)
	set_v("free", true)
	set_v("broken", [])     # (they get up again in a moment: see mend)
	set_v("due", true)      # (what you get for it comes when the scene is over, or next time you are here)
	state.set_flag("hart_free")
	state.set_flag("boss:stone_hart")
	hud.hide_boss()
	hart.set_free()
	cam.step_back(hart)
	await get_tree().create_timer(1.6, false).timeout
	if t != _take:
		return
	_say("hart_free", middle, 0.0)
	_gold = create_tween()
	_gold.tween_method(func(g: float) -> void:
		_glow = g
		_mat.set_shader_parameter("glow", g), _glow, 1.25, 4.5)
	_gold.tween_method(func(g: float) -> void:
		_glow = g
		_mat.set_shader_parameter("glow", g), 1.25, 0.62, 5.0)
	_rise_of_gold()
	mend()
	await cam.done
	if t != _take:
		return
	_end_scene()
	_ask_hand()
	_reward()


## The scene with the shard is over, or goes no further from here.
func _end_scene() -> void:
	if not _scene:
		return
	_scene = false
	_take += 1
	if _walk:
		_walk.kill()
	if is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	player.in_conversation = false
	player.camera.current = true


## You fell with your hand on it. It all stands here again as the save knows it when you come back.
func _fallen() -> void:
	if _scene:
		_end_scene()
		stream_out()


func _reward() -> void:
	set_v("due", false)
	if world.features:
		hud.show_banner("The Stone Hart is free", "")
	state.add_xp(int(cfg.xp))
	state.add_coins(int(cfg.coins))
	for id in cfg.items:
		state.add_item(id, int(cfg.items[id]))


## Motes of gold out of the grass, all over the ring.
func _rise_of_gold() -> void:
	_motes = CPUParticles3D.new()
	_motes.amount = 70 if world.mobile else 160
	_motes.lifetime = 4.5
	_motes.one_shot = false
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(20, 0.2, 20)
	_motes.direction = Vector3.UP
	_motes.spread = 12.0
	_motes.gravity = Vector3(0, 0.25, 0)
	_motes.initial_velocity_min = 0.4
	_motes.initial_velocity_max = 1.5
	_motes.scale_amount_min = 0.4
	_motes.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = ImpactFx._puff()
	m.albedo_color = Color(GOLD, 0.9)
	q.material = m
	_motes.mesh = q
	_here.add_child(_motes)
	_motes.global_position = middle + Vector3.UP * 0.2
	var p := _motes
	get_tree().create_timer(9.0).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.emitting = false)
	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())


# ---------- What is heard and felt ----------

const VOICES := {"clang": ["block", -6.0], "chip": ["crystal_chip", -2.0], "break": ["crystal_break", 4.0], "fall": ["hart_fall", 2.0], "crash": ["hart_fall", 4.0],
	"wake": ["hart_wake", 2.0], "bellow": ["hart_bellow", 6.0], "paw": ["hart_paw", 0.0], "swing": ["hart_swing", 0.0], "rain": ["crystal_rain", 0.0], "rise": ["hart_wake", 2.0],
	"tell_charge": ["hart_snort", 2.0], "tell_stomp": ["hart_creak", 0.0], "tell_rain": ["hart_bellow", 2.0]}

func _on_noise(kind: String, at: Vector3) -> void:
	if VOICES.has(kind):
		_say(VOICES[kind][0], at + Vector3.UP * 1.5, VOICES[kind][1], randf_range(0.94, 1.06))
	if kind == "fall" or kind == "crash":
		_dust(at, 20, 2.4)
		player.shake = maxf(player.shake, 0.35 * clampf(1.0 - player.global_position.distance_to(at) / 30.0, 0.0, 1.0))


func _on_hoof(at: Vector3, hard: float) -> void:
	_say("hart_step", at, lerpf(-8.0, 3.0, hard), randf_range(0.9, 1.08))
	if hard > 0.4:
		_dust(at, 7, 1.0)
	var d := player.global_position.distance_to(at)
	player.shake = maxf(player.shake, 0.16 * hard * clampf(1.0 - d / 22.0, 0.0, 1.0))


func _say(sound: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	if world.audio:
		world.audio.play_at(sound, at, db, pitch, 90.0)


func _dust(at: Vector3, n: int, r: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(4, n / 2 if world.mobile else n)
	p.lifetime = 1.5
	p.one_shot = true
	p.explosiveness = 0.94
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r * 0.4
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = r * 0.4
	p.initial_velocity_max = r * 1.2
	p.damping_min = 1.0
	p.damping_max = 2.4
	p.gravity = Vector3(0, -0.5, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.5))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2.ONE * r * 0.7
	if _dust_mat == null:
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_dust_mat.billboard_keep_scale = true
		_dust_mat.vertex_color_use_as_albedo = true
		_dust_mat.albedo_texture = ImpactFx._puff()
		_dust_mat.albedo_color = Color(0.56, 0.51, 0.42)
		_dust_mat.roughness = 1.0
	q.material = _dust_mat
	p.mesh = q
	_here.add_child(p)
	p.global_position = at + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(2.2).timeout.connect(p.queue_free)


static var _dust_mat: StandardMaterial3D


## The camera of the last scene: close by the hand on the shard, then back and low while
## the Hart gets to its feet. A press ends it once the Hart stands.
class _Watch extends Camera3D:
	signal done
	var ring: HartRing
	var hart: StoneHart
	var _t := 0.0
	var _eye := Vector3.ZERO
	var _look := Vector3.ZERO
	var _eye_to := Vector3.ZERO
	var _look_to := Vector3.ZERO
	var _rate := 1.0
	var _over := false

	func begin(hero: Player, at: Vector3, out: Vector3) -> void:
		top_level = true
		fov = 52.0
		far = 1200.0
		set_cull_mask_value(Villager.MARKER_LAYER, false)
		_eye = hero.camera.global_position
		_look = _eye - hero.camera.global_transform.basis.z * 5.0
		var side := out.cross(Vector3.UP)
		if side.dot(_eye - at) < 0.0:
			side = -side
		_eye_to = at + side * 2.7 + out * 1.5 + Vector3.UP * 0.35
		_look_to = at + out * 0.4 + Vector3.UP * 0.15
		_rate = 3.2
		global_position = _eye
		look_at(_look)
		current = true

	func step_back(h: StoneHart) -> void:
		hart = h
		_t = 0.0
		var f := -h.global_transform.basis.z
		var side := f.cross(Vector3.UP)
		if side.dot(_eye - h.global_position) < 0.0:
			side = -side
		_eye_to = h.global_position + f * 11.5 + side * 7.5
		_eye_to.y = maxf(ring.data.height(_eye_to.x, _eye_to.z) + 1.5, h.global_position.y + 1.3)
		_look_to = h.global_position + Vector3.UP * 3.6
		_rate = 0.55

	func _process(delta: float) -> void:
		_t += delta
		var k := 1.0 - exp(-_rate * delta)
		_eye = _eye.lerp(_eye_to, k)
		_look = _look.lerp(_look_to, k)
		global_position = _eye
		look_at(_look)
		if hart and not _over and (_t > 13.0 or (_t > 7.5 and Input.is_anything_pressed())):
			_over = true
			done.emit()
