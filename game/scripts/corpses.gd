class_name Corpses
extends Node3D
## The dead stay where they fell (data/game_config.json "corpses"). A person
## killed in a fight plays their death, lies still on the ground (tilted to
## the slope, never through it) over a dark stain, and can be searched once
## for what they carried. After a while flies gather (decomposing), later
## only bones are left, and at last the remains are gone. Animals killed lie
## where they dropped the same way before the island takes them back (and
## their kind comes back to the wild as before). Scavengers (Creature:
## wolves, hyenas, dogs; Birds: vultures) find remains by smell within their
## range, feed, and hurry the end along. Only the newest few are kept, the
## furthest from you going first, so they never pile up.

static var instance: Corpses

var cfg := {"fresh": 180.0, "decompose": 300.0, "bones": 300.0, "max": 8, "max_mobile": 5, "loot_radius": 2.0}
var mobile := false
var player: Node3D
var height_at: Callable
var normal_at: Callable
## [{"node", "kind": "human"/"animal", "pos", "age", "stage": "fresh"/"decomposing"/"bones", "eaten", "loot", "extra": [nodes]}]
var list: Array = []
var _blood_tex: Texture2D
## The world's people, your progress and the HUD (set by the world).
var story: Story
var state: GameState
var hud: Hud
## Emitted when someone's body is found and searched (loot taken): (entry).
signal searched(entry: Dictionary)


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(config: Dictionary, is_mobile: bool, hero: Node3D, ground: Callable, ground_normal: Callable) -> void:
	cfg.merge(config.get("corpses", {}), true)
	mobile = is_mobile
	player = hero
	height_at = ground
	normal_at = ground_normal


## A person has died: `owner` is their node (a bandit, a townsperson), `body` their ExplorerBody. `loot`: {"coins": n, "items": {id: n}}.
func add_human(owner: Node3D, body: ExplorerBody, loot := {}, from_pos := Vector3.INF) -> Dictionary:
	var e := {"node": owner, "kind": "human", "pos": owner.global_position, "age": 0.0, "stage": "fresh", "eaten": 0.0, "loot": loot, "extra": [], "body": body}
	list.append(e)
	owner.remove_from_group("foes")
	owner.remove_from_group("villagers")
	if owner is Villager:
		# No longer one of the living: the people system lets go of them (Corpses frees the body).
		if story:
			story.villagers.erase(owner)
			story.by_id.erase((owner as Villager).id)
	if owner is CollisionObject3D:
		(owner as CollisionObject3D).collision_layer = 0
		(owner as CollisionObject3D).collision_mask = 0
	for c in owner.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", true)
	if from_pos != Vector3.INF:
		var away := (owner.global_position - from_pos) * Vector3(1, 0, 1)
		if away.length() > 0.01:
			owner.rotation.y = atan2(-away.x, -away.z)   # falls back, away from the blow
	body.wake()   # (if they died out of sight, their body was asleep)
	body.foot_plant = false
	body.cancel_action()
	var t := body.play_once("Death01", 0.08)
	# Lie still once down: the node stops, the pose holds.
	get_tree().create_timer(maxf(t, 0.8) * 0.97).timeout.connect(func() -> void:
		if is_instance_valid(owner):
			_settle(e))
	_blood(e, 1.0)
	_spurt(owner.global_position + Vector3(0, 1.0, 0))
	if not loot.is_empty():
		var it := Interactable.new("Search the body", float(cfg.loot_radius), func(n: Interactable) -> void: _search(e, n))
		it.position = Vector3(0, 0.4, 0)
		owner.add_child(it)
		e.extra.append(it)
	_prune()
	return e


## An animal has died: it stays down (Creature.corpse_hold) until its remains are gone.
func add_animal(c: Creature) -> Dictionary:
	for e in list:
		if e.node == c:
			return e
	var e := {"node": c, "kind": "animal", "pos": c.global_position, "age": 0.0, "stage": "fresh", "eaten": 0.0, "loot": {}, "extra": []}
	c.corpse_hold = true
	list.append(e)
	_blood(e, 0.6 * c.size_scale)
	_prune()
	return e


func _settle(e: Dictionary) -> void:
	var owner: Node3D = e.node
	var g: float = height_at.call(owner.global_position.x, owner.global_position.z)
	owner.global_position.y = maxf(g, owner.global_position.y - 0.4) if owner.global_position.y - g < 0.6 else owner.global_position.y
	if normal_at.is_valid():
		# Lie along the slope, not into it.
		var n: Vector3 = normal_at.call(owner.global_position.x, owner.global_position.z)
		var yaw := owner.rotation.y
		var b := Basis.looking_at(Vector3(sin(yaw), 0, cos(yaw)).slide(n).normalized() * -1.0, n)
		owner.global_basis = b
	e.pos = owner.global_position
	owner.process_mode = Node.PROCESS_MODE_DISABLED
	for it in e.extra:
		if it is Interactable:
			(it as Node).process_mode = Node.PROCESS_MODE_ALWAYS


func _search(e: Dictionary, n: Interactable) -> void:
	var loot: Dictionary = e.loot
	var got := []
	if state:
		if int(loot.get("coins", 0)) > 0:
			state.add_coins(int(loot.coins))
			got.append("%d coins" % int(loot.coins))
		for id in loot.get("items", {}):
			state.add_item(id, int(loot.items[id]))
			got.append("%s ×%d" % [state.item_name(id), int(loot.items[id])])
	if hud:
		hud.toast("You search the body: %s." % (", ".join(got) if not got.is_empty() else "nothing of use"), "")
	e.loot = {}
	n.queue_free()
	e.extra.erase(n)
	searched.emit(e)


func _process(delta: float) -> void:
	for e: Dictionary in list.duplicate():
		if not is_instance_valid(e.node):
			_remove(e)
			continue
		e.age = float(e.age) + delta * (1.0 + float(e.eaten) * 2.0)
		var stage := "fresh"
		if float(e.age) > float(cfg.fresh) + float(cfg.decompose) + float(cfg.bones):
			_remove(e)
			continue
		elif float(e.age) > float(cfg.fresh) + float(cfg.decompose):
			stage = "bones"
		elif float(e.age) > float(cfg.fresh):
			stage = "decomposing"
		if stage != e.stage:
			e.stage = stage
			_enter_stage(e)


func _enter_stage(e: Dictionary) -> void:
	var owner: Node3D = e.node
	match str(e.stage):
		"decomposing":
			e.extra.append(_flies(owner))
		"bones":
			if e.kind == "human":
				var b: ExplorerBody = e.body
				if is_instance_valid(b):
					b.visible = false
				e.extra.append(_bones(owner))
			else:
				(owner as Creature).corpse_hold = false   # sinks away; its kind returns to the wild later
				_remove(e, false)


## Someone (a scavenger) is eating: the remains go faster.
func feed(e: Dictionary, amount: float) -> void:
	e.eaten = minf(float(e.eaten) + amount, 3.0)


## The nearest remains within `radius` of a point that are not yet only bones (for scavengers), or {}.
func nearest(p: Vector3, radius: float) -> Dictionary:
	var best := {}
	var bd := radius
	for e in list:
		if e.stage != "bones" and is_instance_valid(e.node):
			var d := p.distance_to(e.pos)
			if d < bd:
				bd = d
				best = e
	return best


func _remove(e: Dictionary, free_node := true) -> void:
	list.erase(e)
	for x in e.get("extra", []):
		if is_instance_valid(x):
			x.queue_free()
	if not free_node or not is_instance_valid(e.node):
		return
	var owner: Node = e.node
	if owner is Creature:
		(owner as Creature).corpse_hold = false
		return
	owner.queue_free()


## Too many: the oldest go first, those far from you before those near.
func _prune() -> void:
	var limit := int(cfg.max_mobile if mobile else cfg.max)
	while list.size() > limit:
		var worst: Dictionary = list[0]
		var ws := -INF
		for e in list:
			var far: float = (e.pos as Vector3).distance_to(player.global_position) if player else 0.0
			var score: float = float(e.age) + far * 2.0
			if score > ws:
				ws = score
				worst = e
		_remove(worst)


# ---------- What's left behind ----------

func _blood(e: Dictionary, size: float) -> void:
	var d := Decal.new()
	if _blood_tex == null:
		_blood_tex = _make_blood()
	d.texture_albedo = _blood_tex
	d.size = Vector3(1.6, 1.2, 1.6) * size
	d.modulate = Color(0.42, 0.03, 0.03, 0.0)
	d.albedo_mix = 0.9
	d.cull_mask = 1
	add_child(d)
	d.global_position = (e.node as Node3D).global_position + Vector3(0, 0.3, 0)
	d.rotation.y = randf() * TAU
	# Spreads slowly from the body.
	var tw := d.create_tween()
	tw.tween_property(d, "modulate:a", 0.85, 6.0)
	tw.parallel().tween_property(d, "scale", Vector3.ONE * 1.25, 12.0).from(Vector3.ONE * 0.4)
	e.extra.append(d)


static func _make_blood() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.09
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf((1.0 - r) * 1.6 + n.get_noise_2d(x, y) * 0.9 - 0.15, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.2, 0.6, a)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A short, dark spurt as the blow lands (restrained: a few drops).
func _spurt(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.7
	p.explosiveness = 0.9
	p.direction = Vector3(0, 0.6, 0)
	p.spread = 60.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.02
	p.scale_amount_max = 0.05
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 4
	m.rings = 2
	m.material = Structures.plain(Color(0.3, 0.02, 0.02), 0.35)
	p.mesh = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func _flies(owner: Node3D) -> Node3D:
	var p := CPUParticles3D.new()
	p.amount = 10 if not mobile else 6
	p.lifetime = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.gravity = Vector3.ZERO
	p.orbit_velocity_min = 0.4
	p.orbit_velocity_max = 0.9
	p.scale_amount_min = 0.012
	p.scale_amount_max = 0.018
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 4
	m.rings = 2
	m.material = Structures.plain(Color(0.05, 0.05, 0.05))
	p.mesh = m
	add_child(p)
	p.global_position = owner.global_position + Vector3(0, 0.5, 0)
	return p


## What is left at the end: a skull, the ribs and the long bones (modelled in Blender: assets/sites/ancient/remains.glb).
func _bones(owner: Node3D) -> Node3D:
	var path := "res://assets/sites/ancient/remains.glb"
	var root: Node3D
	if ResourceLoader.exists(path):
		root = (load(path) as PackedScene).instantiate()
	else:
		root = Node3D.new()
		var bone := Structures.plain(Color(0.78, 0.74, 0.64), 0.8)
		Structures.sphere(root, 0.11, Vector3(0, 0.08, 0.75), bone, Vector3(1, 0.9, 1.2))
		for k in 5:
			Structures.cyl(root, 0.012, 0.012, 0.34, Vector3(0, 0.05, 0.35 - k * 0.07), bone, Vector3(0, 0, PI * 0.5))
		Structures.cyl(root, 0.022, 0.022, 0.45, Vector3(0.1, 0.03, -0.25), bone, Vector3(PI * 0.5, 0, 0))
		Structures.cyl(root, 0.022, 0.022, 0.45, Vector3(-0.1, 0.03, -0.3), bone, Vector3(PI * 0.5, 0.2, 0))
	add_child(root)
	root.global_position = Vector3(owner.global_position.x, height_at.call(owner.global_position.x, owner.global_position.z), owner.global_position.z)
	root.rotation.y = owner.global_rotation.y
	return root
