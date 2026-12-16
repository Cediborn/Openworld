class_name EventSetPieces
extends Node3D
## The World Director's set pieces: events with their own staging that the
## generic kinds (talk, flee, brawl...) can't express: a runaway cart, a
## sentence read in the square, falling stars, whispering lights, an altar
## waking, giant footprints, a haunted camp, a tree coming down, a spirit
## that follows you, the Black Stag and its shrine, Lantern Bay's bottles,
## sinking boats, wreck, gulls, fishing contest, beacon and empty boat, a
## battlefield, the Wandering Knight, the Blood Moon, the Sky Shadow, the
## Forgotten Village and the Ghost Ship. One instance per running event.

var ev: WorldEvent
var name_ := ""
var s := {}                 # set piece state
var _nodes: Array[Node] = []


func d() -> WorldDirector:
	return ev.director


func _add(n: Node) -> Node:
	ev.add_child(n)
	_nodes.append(n)
	return n


## A thing to pick up or use, with a little visual.
func pickup(at: Vector3, label: String, visual: Node3D, cb: Callable, reach := 2.2) -> Interactable:
	var it := Interactable.new(label, reach, func(n: Interactable) -> void: cb.call(n))
	_add(it)
	it.global_position = at
	if visual:
		it.add_child(visual)
		it.visual = visual
	return it


func narrate(lines: Array, lore := "") -> void:
	var c := {"speaker": "", "lines": lines}
	if lore != "":
		c["lore"] = lore
	d().story.open(c)


## Water near the anchor (a spot on the bay at the given depth range) or INF.
func bay_spot(min_depth: float, max_depth: float, near := Vector3.INF) -> Vector3:
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return Vector3.INF
	var c := near if near != Vector3.INF else d().player.global_position
	for k in 200:
		var a := d().rng.randf() * TAU
		var r := d().rng.randf_range(8.0, 60.0)
		var p := c + Vector3(cos(a), 0, sin(a)) * r
		var dep := lake.depth(p.x, p.z)
		if dep >= min_depth and dep <= max_depth:
			return Vector3(p.x, lake.level, p.z)
	return Vector3.INF


func begin(n: String) -> bool:
	name_ = n
	if has_method("_b_" + n):
		var ok = call("_b_" + n)
		return ok != false
	return true


func update(delta: float) -> void:
	if has_method("_u_" + name_):
		call("_u_" + name_, delta)


## True while the set piece must keep the event going past its duration.
func holds() -> bool:
	return s.get("hold", false)


func talk_override(aid: String) -> Dictionary:
	return s.get("talk_" + aid, {})


func end() -> void:
	if has_method("_e_" + name_):
		call("_e_" + name_)
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()


# ---------------------------------------------------------------- town

func _b_runaway_cart() -> bool:
	var root := Node3D.new()
	_add(root)
	root.global_position = ev.spot([-18, 6])
	Structures.wagon(root, Vector3(0, 0, -2.4), 0.0, false)
	var horse := WorldEvent.EventCritter.new()
	root.add_child(horse)
	horse.build("horse")
	horse.still = true
	horse.ev = ev
	horse.position = Vector3(0, 0, 0.6)
	s.cart = root
	s.dir = (ev.spot([18, 6]) - root.global_position).normalized()
	s.speed = 5.5
	root.rotation.y = atan2(s.dir.x, s.dir.z)
	return true


func _u_runaway_cart(delta: float) -> void:
	var cart: Node3D = s.get("cart")
	if cart == null or s.get("stopped", false):
		return
	var p := d().player.global_position
	# Grab the bridle: walk or run up alongside the horse.
	if cart.global_position.distance_to(p) < 2.2:
		s.stopped = true
		var res: Dictionary = ev.def.get("stopped", {})
		var owner: Villager = ev.actors.get("owner")
		d().story.open({"speaker": owner.display_name if owner else "", "lines": res.get("lines", [])}, owner)
		ev.apply(res, owner)
		ev.finish("stopped")
		return
	var nxt: Vector3 = cart.global_position + s.dir * float(s.speed) * delta
	nxt.y = d().data.height(nxt.x, nxt.z)
	# Turn along the street if something's in the way.
	var q := PhysicsRayQueryParameters3D.create(cart.global_position + Vector3(0, 1, 0), nxt + Vector3(0, 1, 0) + s.dir * 2.0)
	if not d().player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		s.dir = (s.dir as Vector3).rotated(Vector3.UP, 0.9)
		cart.rotation.y = atan2(s.dir.x, s.dir.z)
		return
	cart.global_position = nxt
	if ev.t > 40.0:
		s.stopped = true
		d().hud.toast("The cart crashes into a hay pile at the edge of town. Nobody's hurt; the horse looks pleased.", "")
		ev.finish("crashed")


func _b_execution() -> bool:
	s.line = 0
	s.next = 6.0
	return true


func _u_execution(_delta: float) -> void:
	var speech: Array = ev.def.get("speech", [])
	if ev.t >= float(s.next) and int(s.line) < speech.size():
		ev.say("herald", speech[s.line])
		s.line = int(s.line) + 1
		s.next = float(s.next) + 7.0
	elif int(s.line) >= speech.size() and not s.has("done") and ev.t > float(s.next):
		s.done = true
		d().sfx("war_drum", -8.0)
		d().hud.fade(true, 1.2)
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if is_instance_valid(ev):
				var cv: Villager = ev.actors.get("convict")
				if cv:
					d().story.remove_villager(cv.id)
					ev.actors.erase("convict")
				d().hud.fade(false, 1.2)
				d().hud.toast(str(ev.def.get("after", "")), "")
				ev.finish("witnessed"))


func _b_children() -> bool:
	# They copy your fighting style: thrusts for a quick blade, big sweeps for a longsword.
	var style: String = d().player.weapon_style
	s.moves = {"quick": ["Sword_Thrust", "Sword_Slash1"], "long": ["Sword_Heavy", "Sword_Slash4"]}.get(style, ["Sword_Slash1", "Sword_Slash2"])
	s.next = 1.0
	if d().memory.title() != "" or (d().rep and d().rep.has("brickton", 25)):
		var ttl := d().memory.title() if d().memory.title() != "" else "the hero of Brickton"
		ev.say("k1", "Look! It's %s! Do the spinny one! Do it!" % ttl)
		d().memory.add("recognised", 1)
	return true


func _u_children(_delta: float) -> void:
	if ev.t < float(s.next):
		return
	s.next = ev.t + d().rng.randf_range(1.0, 2.0)
	for k in ["k1", "k2"]:
		var v: Villager = ev.actors.get(k)
		if v and not v.talking:
			v.body.set_sword_drawn(true)
			v.body.play_once(s.moves[d().rng.randi() % s.moves.size()], 0.1)


func imitate() -> void:
	var v: Villager = ev.actors.get("fan")
	if v == null:
		return
	v.body.set_sword_drawn(true)
	var moves: String = {"quick": "Sword_Thrust", "long": "Sword_Heavy"}.get(d().player.weapon_style, "Sword_Slash1")
	v.body.play_once(moves, 0.1)
	get_tree().create_timer(0.8).timeout.connect(func() -> void:
		if is_instance_valid(v):
			v.body.play_once("Knockdown", 0.1)
			get_tree().create_timer(1.8).timeout.connect(func() -> void:
				if is_instance_valid(v):
					v.body.play_once("Get_Up", 0.1)))


func _b_imitator() -> bool:
	return true


func wrestle(cfg: Dictionary, v: Villager) -> void:
	var g := TapContest.new()
	g.pieces = self
	g.strength = float(cfg.get("strength", 0.5))
	g.prize = int(cfg.get("prize", 10))
	g.foe = v
	add_child(g)
	g.begin()


## Arm-wrestling at a street table: tap (attack) faster than they push.
class TapContest:
	extends Node
	var pieces: EventSetPieces
	var foe: Villager
	var strength := 0.5
	var prize := 10
	var balance := 0.5
	var t := 0.0
	var bar: ProgressBar
	var ui: CanvasLayer

	func begin() -> void:
		var p := pieces.d().player
		p.controller = self
		p.touch_labels = {"attack": "PUSH", "dodge": "GIVE UP"}
		p.body.play("Arm_Wrestle", 0.2)
		if foe:
			foe.body.play("Arm_Wrestle", 0.2)
		ui = CanvasLayer.new()
		ui.layer = 6
		add_child(ui)
		bar = ProgressBar.new()
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		bar.position = Vector2(-240, -200)
		bar.custom_minimum_size = Vector2(480, 22)
		ui.add_child(bar)
		pieces.d().hud.show_banner("Arm-wrestling", "tap as fast as you can!")

	func control(p: Player, _stick: Vector2, delta: float) -> void:
		t += delta
		p.velocity = Vector3.ZERO
		p.body.play("Arm_Wrestle", 0.2)
		p.follow_camera(p.global_position + Vector3(0, 1.3, 0), delta)
		if p.attack_pressed:
			p.attack_pressed = false
			balance += 0.045
		balance -= strength * 0.11 * delta * (1.0 + 0.6 * sin(t * 2.3))
		bar.value = balance
		if p.dodge_pressed:
			p.dodge_pressed = false
			balance = 0.0
		if balance >= 1.0 or balance <= 0.0 or t > 20.0:
			_end(balance >= 1.0)

	func _end(won: bool) -> void:
		var p := pieces.d().player
		p.controller = null
		p.touch_labels = {}
		p.body.play("Idle", 0.2)
		if won:
			pieces.d().state.add_coins(prize)
			pieces.d().memory.add("contest_wins", 1)
			pieces.d().hud.show_banner("You win!", "+%d coins" % prize)
			pieces.ev.finish("won")
		else:
			pieces.d().memory.add("contests_lost", 1)
			pieces.d().hud.show_banner("You lose", "Your arm hits the table.")
			pieces.ev.finish("lost")
		queue_free()


# ---------------------------------------------------------------- road

func _b_broken_bridge() -> bool:
	# A footbridge over a brook near you: broken in the middle.
	var near := Vector3.INF
	var best := 160.0
	for r in d().data.water.get("rivers", []):
		for pt in r.points:
			var p := Vector3(pt[0], pt[2], pt[1])
			var dd := p.distance_to(d().player.global_position)
			if dd < best and d().data.on_path(p.x, p.z) > 0.2:
				best = dd
				near = p
	if near == Vector3.INF:
		return false
	ev.anchor = Vector3(near.x, d().data.height(near.x, near.z), near.z)
	for k in ev.actors:
		var v: Villager = ev.actors[k]
		v.global_position = ev.spot([3.5, 0])
		v.home = v.global_position
	var root := Node3D.new()
	_add(root)
	root.global_position = ev.anchor + Vector3(0, 0.6, 0)
	var wood := Structures.wood(Color(0.42, 0.3, 0.2))
	for k in 5:
		if k == 2:
			continue   # the gap
		Structures.box(root, Vector3(1.8, 0.12, 0.7), Vector3(0, 0, -1.6 + k * 0.8), wood)
	Structures.box(root, Vector3(1.6, 0.12, 0.7), Vector3(0.2, -0.5, 0.1), wood, Vector3(0.5, 0, 0.6))   # broken plank in the water
	s.root = root
	return true


func repair() -> void:
	if s.has("root"):
		Structures.box(s.root, Vector3(1.8, 0.12, 0.7), Vector3(0, 0, 0), Structures.wood(Color(0.6, 0.45, 0.28)))
	d().hud.fade(true, 0.6)
	get_tree().create_timer(1.2).timeout.connect(func() -> void: d().hud.fade(false, 0.8))


func _b_abandoned_camp() -> bool:
	var at := ev.spot([0, 4])
	Structures.tent(self, at, 0.6, Color(0.55, 0.5, 0.4), true)
	Structures.campfire(self, at + Vector3(2.2, 0, 1.0), false)
	Structures.bedroll(self, at + Vector3(-1.5, 0, 1.2), 0.3, Color(0.4, 0.3, 0.25))
	_nodes.append_array(get_children())
	var note := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(0.3, 0.02, 0.4)
	note.mesh = q
	note.material_override = Structures.plain(Color(0.9, 0.85, 0.7))
	pickup(at + Vector3(1.4, 0.1, 1.6), "Read the note", note, func(n: Interactable) -> void:
		n.enabled = false
		narrate(["'Day 3. The tracks go east, towards the big rocks. Hob thinks it's a bear. It isn't a bear. Leaving the rest of the coin buried by the split stone in case we don't come back.'"], "The Hunters' Note")
		var cache := ev.spot([-14, 16])
		var stone := Node3D.new()
		Structures.standing_stone(stone, Vector3.ZERO, 1.6, 0.3)
		Structures.standing_stone(stone, Vector3(0.8, 0, 0), 1.3, -0.2)
		pickup(cache, "Dig by the split stone", stone, func(n2: Interactable) -> void:
			n2.enabled = false
			d().state.add_coins(45)
			d().state.add_xp(50)
			narrate(["Under the split stone, wrapped in a hide: the hunters' coin. They never came back for it."])
			ev.finish("found_cache")))
	s.hold = true
	return true


func _b_falling_tree() -> bool:
	var at := ev.spot([4, 8])
	var arr := Props.make_tree(d().rng, 10.0)
	var tree := Node3D.new()
	_add(tree)
	tree.global_position = at
	for m in arr:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Props.bark_material() if m == arr[0] else Props.leaf_material(Color(0.2, 0.35, 0.12), Color(0.4, 0.55, 0.2))
		tree.add_child(mi)
	tree.rotation.y = ev.facing.get_euler().y + PI * 0.5
	var tw := tree.create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(tree, "rotation:x", PI * 0.5 - 0.08, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		d().sfx("rubble", -2.0)
		d().player.shake = maxf(d().player.shake, 0.2)
		var col := Structures.collider(tree, Vector3(1.0, 1.0, 9.0), Vector3(0, 4.5, 0.6), Vector3(0, 0, 0))
		col.set_meta("walkable", true))
	s.talked = false
	s["talk_cutter"] = {"lines": ["That one's been leaning for years! Give me a hand and we'll have it off the road in no time."], "choices": ["Help clear the road", "Climb over it"],
		"on_choice": func(i: int) -> Dictionary:
			if i == 0:
				d().hud.fade(true, 0.6)
				get_tree().create_timer(1.4).timeout.connect(func() -> void:
					if is_instance_valid(tree):
						tree.queue_free()
					d().hud.fade(false, 0.8))
				ev.apply({"reward": {"coins": 15, "xp": 25}, "tally": {"helped": 1}, "rep": {"brickton": 1}}, null)
				ev.finish.call_deferred("cleared")
				return {"lines": ["Many hands! Here, a few coins for the sweat."]}
			return {}}
	return true


func _b_battlefield() -> bool:
	var red := Structures.plain(Color(0.55, 0.1, 0.08), 0.9)
	for k in 6:
		var p := ev.spot([d().rng.randf_range(-6, 6), d().rng.randf_range(-2, 8)])
		Structures.cyl(self, 0.03, 0.03, 2.2, p + Vector3(0, 0.3, 0), Structures.wood(), Vector3(d().rng.randf_range(1.0, 1.4), d().rng.randf() * TAU, 0))
	var banner := ev.spot([-2, 5])
	Structures.cyl(self, 0.04, 0.04, 2.6, banner + Vector3(0, 1.3, 0), Structures.wood(), Vector3(0.3, 0, 0))
	Structures.box(self, Vector3(0.9, 0.7, 0.03), banner + Vector3(0.45, 2.1, 0), red, Vector3(0.3, 0, 0.1))
	_nodes.append_array(get_children())
	for k in ["w1", "w2"]:
		s["talk_" + k] = {"lines": ["Bandits... a whole band of them. We held, but... have you anything for the pain?"], "choices": ["Give a healing potion", "Help them up and point the way to the keep"],
			"on_choice": func(i: int) -> Dictionary:
				var who: Villager = ev.actors.get(k)
				if i == 0:
					if d().state.count("potion") <= 0:
						return {"lines": ["You haven't a potion."]}
					d().state.remove_item("potion")
					ev.apply({"reward": {"coins": 20, "xp": 40}, "rep": {"keep": 2}, "tally": {"helped": 1, "guards_helped": 1}}, who)
				else:
					ev.apply({"reward": {"xp": 20}, "tally": {"helped": 1}}, who)
				s.erase("talk_" + k)
				s["helped"] = int(s.get("helped", 0)) + 1
				ev.leave([k])
				if int(s.helped) >= 2:
					ev.finish.call_deferred("tended")
				return {"lines": ["Bless you. I'll make it now."]}}
	return true


# ---------------------------------------------------------------- wild / supernatural

func _b_meteor() -> bool:
	var sky := CPUParticles3D.new()
	sky.amount = 18
	sky.lifetime = 1.2
	sky.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sky.emission_box_extents = Vector3(160, 5, 160)
	sky.direction = Vector3(0.6, -0.4, 0.2)
	sky.spread = 8.0
	sky.gravity = Vector3.ZERO
	sky.initial_velocity_min = 120.0
	sky.initial_velocity_max = 180.0
	sky.scale_amount_min = 1.0
	sky.scale_amount_max = 2.0
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 6.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1.0, 0.95, 0.8)
	q.material = m
	sky.mesh = q
	_add(sky)
	sky.global_position = d().player.global_position + Vector3(0, 140, 0)
	s.impact = ev.spot([d().rng.randf_range(-20, 20), d().rng.randf_range(25, 45)])
	s.fall = 0.0
	s.hold = true
	return true


func _u_meteor(delta: float) -> void:
	if s.has("landed") or ev.t < 6.0:
		return
	s.fall = float(s.fall) + delta
	if not s.has("rock"):
		var rock := Structures.sphere(self, 0.6, (s.impact as Vector3) + Vector3(-60, 120, -30), Structures.glow_mat(Color(1.0, 0.6, 0.25), 4.0))
		s.rock = rock
		_nodes.append(rock)
	var r: Node3D = s.rock
	var k := clampf(float(s.fall) / 2.5, 0.0, 1.0)
	r.global_position = ((s.impact as Vector3) + Vector3(-60, 120, -30)).lerp(s.impact, k)
	if k >= 1.0:
		s.landed = true
		d().sfx("thunder", 0.0)
		d().player.shake = maxf(d().player.shake, 0.4)
		Structures.burrow(self, s.impact, 2.0)
		var ore := Structures.crystal_cluster(Node3D.new(), Vector3.ZERO, Color(0.7, 0.85, 1.0), 4, 0.6, 7, 3.0)
		pickup((s.impact as Vector3) + Vector3(0, 0.3, 0), "Take the fallen star", ore, func(n: Interactable) -> void:
			n.enabled = false
			d().state.add_item("starsteel", 1)
			d().state.add_xp(60)
			narrate(["Still warm, and heavier than it looks: a lump of starsteel, fresh from the sky."])
			ev.finish("starsteel"))
		d().hud.toast("Something came down nearby, glowing.", "quest")


func _b_wisps() -> bool:
	# Lights that lead towards a hidden place you haven't found (never the secret ones).
	var feats: WorldFeatures = d().world.features
	var best: Dictionary = {}
	var bd := 400.0
	for dd in feats.cfg.discoveries:
		if dd.get("hidden", false) and not dd.get("secret", false) and not feats.discovered.get(dd.id, false):
			var dist := Vector2(dd.pos[0], dd.pos[1]).distance_to(Vector2(d().player.global_position.x, d().player.global_position.z))
			if dist < bd:
				bd = dist
				best = dd
	if best.is_empty():
		return false
	s.goal = Vector3(best.pos[0], 0, best.pos[1])
	s.goal_name = best.name
	s.wisps = []
	for k in 3:
		var w := Structures.sphere(self, 0.15, ev.spot([k - 1.0, 6.0]) + Vector3(0, 1.4, 0), Structures.glow_mat(Color(0.7, 1.0, 0.8), 4.0))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.wisps.append(w)
		_nodes.append(w)
	s.hold = true
	return true


func _u_wisps(delta: float) -> void:
	var p := d().player.global_position
	var goal: Vector3 = s.goal
	for i in s.wisps.size():
		var w: Node3D = s.wisps[i]
		var to := (goal - w.global_position) * Vector3(1, 0, 1)
		# Drift ahead of you towards the place, waiting when you fall behind.
		var ahead := w.global_position.distance_to(p) < 14.0
		if ahead and to.length() > 3.0:
			w.global_position += to.normalized() * 3.2 * delta
		var g := d().data.height(w.global_position.x, w.global_position.z)
		w.global_position.y = g + 1.4 + sin(ev.t * 2.0 + i) * 0.3
	if Vector2(p.x - goal.x, p.z - goal.z).length() < 15.0:
		d().hud.toast("The lights scatter and go out. You've been led somewhere: %s." % s.goal_name, "quest")
		ev.finish("led")


func _b_altar() -> bool:
	var at := ev.spot([0, 7])
	var root := Node3D.new()
	_add(root)
	root.global_position = at
	Structures.box(root, Vector3(1.6, 1.0, 1.0), Vector3(0, 0.5, 0), Structures.old_stone(Color(0.55, 0.57, 0.55)), Vector3.ZERO, true)
	for k in 4:
		Structures.box(root, Vector3(0.25, 0.04, 0.02), Vector3(-0.5 + k * 0.33, 0.7, 0.51), Structures.glow_mat(Color(0.6, 0.85, 1.0), 3.0))
	Structures.flame_light(root, Vector3(0, 1.6, 0), Color(0.6, 0.85, 1.0), 1.4, 8.0)
	var answer := func(i: int) -> Dictionary:
		match i:
			0:
				if d().state.coins < 10:
					return {"lines": ["You have nothing to give."]}
				d().state.add_coins(-10)
				d().state.add_item("elixir", 1)
				ev.finish.call_deferred("offered_coin")
				return {"lines": ["The coin sinks into the stone like into water. Where it was, a small flask of something bright."]}
			1:
				d().player.take_damage(10.0, Vector3.INF, true)
				d().state.add_xp(120)
				ev.finish.call_deferred("offered_blood")
				return {"lines": ["A sting, a light behind your eyes. For a moment you see the island whole, before the Shattering. (+120 XP)"]}
		ev.finish.call_deferred("refused")
		return {"lines": ["The runes dim, one by one, until it is only a stone again."]}
	var it := Interactable.new("Lay a hand on the altar", 2.4, func(n: Interactable) -> void:
		n.enabled = false
		d().story.open({"speaker": "", "lines": ["The runes flare under your palm. Something asks you, without words, what you would give."],
			"choices": ["A coin (10)", "A drop of blood", "Nothing"], "on_choice": answer}))
	root.add_child(it)
	it.position = Vector3(0, 0.6, 1.0)
	return true


func _b_footprints() -> bool:
	var a := ev.spot([0, 3])
	var b := ev.spot([d().rng.randf_range(-25, 25), 70])
	var mat := Structures.plain(Color(0.22, 0.18, 0.14), 1.0)
	for k in 14:
		var p := a.lerp(b, k / 14.0) + (ev.facing * Vector3(0.9 if k % 2 else -0.9, 0, 0))
		p.y = d().data.height(p.x, p.z) + 0.03
		var fp := Structures.box(self, Vector3(1.1, 0.05, 2.0), p, mat, Vector3(0, atan2(b.x - a.x, b.z - a.z), 0))
		_nodes.append(fp)
	s.beast_at = b
	s.hold = true
	return true


func _u_footprints(_delta: float) -> void:
	if s.has("beast") or d().player.global_position.distance_to(s.beast_at) > 30.0:
		return
	var c: Creature = d().world.features.spawn_creature("ice_troll", s.beast_at, "event:footprints", {"name": "Old Mossback", "scale": 1.9, "health": 3.0, "tint": [0.4, 0.55, 0.35]})
	if c:
		c.cfg.aggro_radius = 0.0
		c.state = Creature.State.IDLE
		ev.creatures.append(c)
		s.beast = c
		d().hud.toast("At the end of the tracks: something huge, asleep. Best leave it be... or not.", "warn")
		c.killed.connect(func(_c) -> void:
			d().state.add_item("frost_shard", 3)
			d().memory.add("monsters", 1)
			ev.finish("slew_beast"))
	s.hold = false


func _b_haunted_camp() -> bool:
	var at := ev.spot([0, 6])
	Structures.tent(self, at, 0.2, Color(0.4, 0.42, 0.5), true)
	_nodes.append_array(get_children())
	var fire := Structures.flame_light(self, at + Vector3(2, 0.4, 1), Color(0.4, 0.6, 1.0), 1.8, 9.0)
	_nodes.append(fire)
	var spirit: Creature = d().world.features.spawn_creature("frost_spirit", at + Vector3(-2.5, 0.3, 2.0), "event:haunt", {"name": "The Weeping Shade", "tint": [0.5, 0.6, 1.0], "health": 1.4})
	if spirit:
		spirit.cfg.aggro_radius = 6.0
		ev.creatures.append(spirit)
		spirit.killed.connect(func(_c) -> void:
			narrate(["The shade comes apart like mist in sunlight. On the bedroll where it sat: a locket, and a name scratched inside it. 'For Edda, come home safe.'"], "The Weeping Shade")
			d().state.add_xp(90)
			d().state.add_coins(30)
			ev.finish("laid_to_rest"))
	d().sfx("spirit_whisper", -6.0)
	s.hold = true
	return true


func _b_spirit_follow() -> bool:
	var g := Structures.sphere(self, 0.35, ev.spot([0, -6]) + Vector3(0, 1.4, 0), Structures.glow_mat(Color(0.7, 0.85, 1.0), 3.0))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nodes.append(g)
	s.ghost = g
	return true


func _u_spirit_follow(delta: float) -> void:
	var g: Node3D = s.ghost
	var p := d().player.global_position + Vector3(0, 1.4, 0)
	var to := p - g.global_position
	if to.length() > 6.0:
		g.global_position += to.normalized() * minf(to.length() - 6.0, 4.0 * delta * 3.0)
	if ev.t > 70.0 and not s.has("spoke"):
		s.spoke = true
		narrate(["The light comes close at last, and for a moment there's a face in it: a girl, smiling. 'You walk like my brother did,' it says. 'He went to the keep and never came back. Tell them Lina waited.' Then there's only a cold spot in the air, and it's gone."], "The Following Light")
		d().state.add_xp(60)
		ev.finish("spoke")


func _b_black_stag() -> bool:
	# Deep in the woods at night: it watches from a distance.
	var at := ev.spot([d().rng.randf_range(-10, 10), 32])
	var c: Creature = d().world.features.spawn_creature("deer", at, "event:stag", {"name": "", "scale": 1.5, "health": 1.5, "tint": [0.9, 0.85, 0.6]})
	if c == null:
		return false
	c.temper = "flee"
	c.cfg.aggro_radius = 0.0
	c.cfg.flee_radius = 0.0
	c.state = Creature.State.IDLE
	c.mat.set_shader_parameter("tint", 0.1)   # black as the night
	c.mat.set_shader_parameter("glow_energy", 0.6)
	s.stag = c
	s.hp = c.health
	s.phase = "watch"
	s.hold = true
	d().hud.toast("Between the trees, perfectly still: a stag, black as the night, watching you.", "quest")
	return true


func _u_black_stag(_delta: float) -> void:
	var c: Creature = s.get("stag")
	if c == null or not is_instance_valid(c):
		return
	var p := d().player
	var d_ := c.global_position.distance_to(p.global_position)
	# Attacked: it is simply gone.
	if c.health < float(s.hp) or (p.gun and p.gun.drawn and d_ < 35.0):
		d().hud.toast("The stag is gone, as if it had never been there.", "")
		c.queue_free()
		ev.finish("vanished")
		return
	c.rotation.y = lerp_angle(c.rotation.y, atan2(p.global_position.x - c.global_position.x, p.global_position.z - c.global_position.z), 0.05)
	var calm := Vector2(p.velocity.x, p.velocity.z).length() < p.jog_speed and p.swing < 0
	if s.phase == "watch" and d_ < 10.0 and calm:
		s.phase = "lead"
		s.shrine = c.global_position + (c.global_position - p.global_position).normalized() * 70.0
		s.shrine.y = d().data.height(s.shrine.x, s.shrine.z)
		d().hud.toast("The stag turns and walks into the trees, slowly, looking back.", "quest")
	if s.phase == "lead":
		var to: Vector3 = (s.shrine as Vector3) - c.global_position
		to.y = 0
		if d_ < 14.0 and to.length() > 2.0:
			c.global_position += to.normalized() * 2.0 * get_process_delta_time()
			c.global_position.y = d().data.height(c.global_position.x, c.global_position.z)
			c.rotation.y = atan2(to.x, to.z)
		if to.length() < 3.0 and not s.has("shrine_built"):
			s.shrine_built = true
			_stag_shrine(s.shrine)


func _stag_shrine(at: Vector3) -> void:
	var root := Node3D.new()
	_add(root)
	root.global_position = at + Vector3(3, 0, 0)
	for k in 6:
		var a := k * TAU / 6.0
		Structures.standing_stone(root, Vector3(cos(a) * 3.0, 0, sin(a) * 3.0), 2.2, a)
	Structures.box(root, Vector3(1.0, 0.8, 0.7), Vector3(0, 0.4, 0), Structures.old_stone(Color(0.4, 0.42, 0.4)), Vector3.ZERO, true)
	Structures.flame_light(root, Vector3(0, 1.4, 0), Color(0.9, 0.85, 0.6), 1.2, 8.0)
	var it := Interactable.new("Touch the old shrine", 2.4, func(n: Interactable) -> void:
		n.enabled = false
		var rw: Dictionary = ev.def.get("shrine_reward", {})
		ev.apply({"reward": rw, "tally": {"stag_shrine": 1}}, null)
		narrate(["A ring of stones nobody has seen in a lifetime. On the altar, a charm of black antler. When you look up, the stag is gone, and the stones are just stones."], "The Black Stag's Shrine")
		if is_instance_valid(s.get("stag")):
			s.stag.queue_free()
		ev.finish("shrine"))
	root.add_child(it)
	it.position = Vector3(0, 0.5, 1.0)


# ---------------------------------------------------------------- Lantern Bay

func _b_bottle() -> bool:
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return false
	var at := bay_spot(0.05, 0.5)
	if at == Vector3.INF:
		return false
	var bottle := Node3D.new()
	Structures.cyl(bottle, 0.04, 0.07, 0.3, Vector3(0, 0.1, 0), Structures.plain(Color(0.3, 0.55, 0.4), 0.2), Vector3(PI * 0.4, 0, 0))
	pickup(Vector3(at.x, lake.level + 0.05, at.z), "Pick up the bottle", bottle, func(n: Interactable) -> void:
		n.enabled = false
		var letters := ["'To whoever finds this: I am alive. I am on the far shore. Tell Marta I am sorry about the boat.' (No name. The ink has run.)",
			"'Under the third willow from the bridge, a hand's depth down. Don't tell the boatman.' It's signed with a drawing of a heron.",
			"A child's drawing of the keep, with a lantern in every window, and 'FOR MAMA' in careful letters."]
		var i := d().rng.randi() % letters.size()
		narrate([letters[i]], "A Message in a Bottle")
		if i == 1:
			d().state.add_coins(25)
			d().hud.toast("You find the willow, and a little tin of coins, a hand's depth down.", "coins")
		d().state.add_xp(20)
		ev.finish("read"))
	d().hud.toast("Something is bobbing in the shallows: a bottle, corked tight.", "quest")
	return true


func _b_sinking_boat() -> bool:
	var at := bay_spot(2.0, 12.0)
	if at == Vector3.INF:
		return false
	var root := Node3D.new()
	_add(root)
	root.global_position = at
	var wood := Structures.wood(Color(0.45, 0.32, 0.2))
	Structures.box(root, Vector3(1.2, 0.4, 2.6), Vector3(0, 0.1, 0), wood, Vector3(0.2, 0.3, 0.15))
	var rower := ev.spawn_actor({"id": "rower", "name": "Jory", "outfit": "sailor", "at": [0, 0], "anim": "Wave"})
	if rower:
		rower.global_position = at
		rower.cfg.perch = 0.2
		rower.home = at
	s.boat = root
	s.hold = true
	return true


func _u_sinking_boat(delta: float) -> void:
	var b: Node3D = s.get("boat")
	if b == null:
		return
	b.global_position.y -= 0.02 * delta
	var p := d().player
	var rower: Villager = ev.actors.get("rower")
	if rower and not s.has("saved"):
		rower.global_position = b.global_position + Vector3(0, -0.2 - ev.t * 0.005, 0)
		if p.global_position.distance_to(b.global_position) < 4.5:
			s.saved = true
			var res: Dictionary = ev.def.get("rescued", {})
			d().story.open({"speaker": "Jory", "lines": res.get("lines", [])}, rower)
			ev.apply(res, rower)
			ev.finish("rescued")
			return
	if ev.t > 140.0 and not s.has("saved"):
		d().hud.toast("The boat goes under. Jory makes it to the shore, just, and doesn't look back at you.", "warn")
		ev.finish("ignored", {"tally": {"ignored": 1}})


func _b_wreck() -> bool:
	# The old wreck in the Deep Water, with a letter in its hold.
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return false
	var c := lake.grotto_center + Vector3(9, 0, -6)
	c.y = d().data.height(c.x, c.z)
	var root := Node3D.new()
	_add(root)
	root.global_position = c
	var wood := Structures.wood(Color(0.25, 0.2, 0.15))
	Structures.box(root, Vector3(2.6, 1.4, 7.0), Vector3(0, 0.6, 0), wood, Vector3(0.1, 0.4, 0.5))
	Structures.cyl(root, 0.12, 0.15, 5.0, Vector3(0.5, 2.5, 0.5), wood, Vector3(0.9, 0, 0.3))
	var letter := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.25, 0.04, 0.32)
	letter.mesh = bm
	letter.material_override = Structures.plain(Color(0.8, 0.75, 0.55))
	pickup(c + Vector3(0, 1.3, 0), "Take the oilskin packet", letter, func(n: Interactable) -> void:
		n.enabled = false
		d().memory.set_chain("wreck", 2)
		narrate(["Wrapped in oilskin, dry after who knows how long: a letter. 'Brother, if this reaches you, the strongbox is under the Moon Bridge, east pier, below the waterline. Take it and go. — H.'"], "The Wreck's Letter")
		_wreck_treasure()
		d().state.add_xp(60))
	s.hold = true
	return true


func _wreck_treasure() -> void:
	var lake: VermilionLake = d().world.expansion.lake
	var b := lake.shore_along(Vector2(-50, 118), Vector2(1, 0)) + Vector2(-2.5, 0)
	var at := Vector3(b.x, d().data.height(b.x, b.y) + 0.2, b.y)
	var box := Node3D.new()
	Structures.box(box, Vector3(0.7, 0.45, 0.45), Vector3(0, 0.22, 0), Structures.plain(Color(0.3, 0.32, 0.3), 0.5, 0.6))
	pickup(at, "Prise open the strongbox", box, func(n: Interactable) -> void:
		n.enabled = false
		d().memory.set_chain("wreck", 3)
		ev.apply({"reward": {"coins": 150, "xp": 120, "items": {"lake_pearl": 1}}, "tally": {"treasures": 1}}, null)
		narrate(["Rusted shut, then not: a smuggler's strongbox, heavy with coin, and a green pearl rolled in a scrap of velvet. Whoever H. was, their brother never came."], "The Strongbox")
		ev.finish("treasure"))
	d().hud.toast("Under the Moon Bridge, east pier, below the waterline...", "quest")


func _b_gull() -> bool:
	var fish := ev._item_of_kind("fish")
	if fish == "":
		return false
	d().state.remove_item(fish)
	var gull := Node3D.new()
	_add(gull)
	var white := Structures.plain(Color(0.95, 0.95, 0.95))
	Structures.box(gull, Vector3(0.2, 0.18, 0.45), Vector3.ZERO, white)
	for sd in [-1.0, 1.0]:
		Structures.box(gull, Vector3(0.6, 0.03, 0.2), Vector3(sd * 0.35, 0.05, 0), Structures.plain(Color(0.75, 0.75, 0.78)), Vector3(0, 0, sd * 0.3))
	gull.global_position = d().player.global_position + Vector3(0, 1.8, 0)
	d().sfx("gull", -4.0)
	d().hud.toast("A gull swoops down and makes off with your %s! Cheeky thing." % d().state.item_name(fish), "warn")
	var tw := gull.create_tween()
	tw.tween_property(gull, "global_position", d().player.global_position + Vector3(30, 25, 20), 5.0)
	tw.tween_callback(func() -> void: ev.finish("robbed"))
	return true


func fishing_contest() -> void:
	var fishing: Fishing = d().world.expansion.fishing if d().world.expansion else null
	if fishing == null:
		return
	s.best = 0
	s.hold = true
	s.end_t = ev.t + 300.0
	var rank := {"common": 1, "uncommon": 2, "rare": 3, "legendary": 4}
	s.rival = d().rng.randi_range(1, 3)
	fishing.caught.connect(func(id: String, _w: String) -> void:
		if id == "" or not is_instance_valid(ev) or ev.done:
			return
		var sp := {}
		for f in fishing.cfg.species:
			if f.id == id:
				sp = f
		s.best = maxi(int(s.best), int(rank.get(sp.get("rarity", "common"), 1)))
		d().hud.toast("Contest: that's a %s catch!" % sp.get("rarity", "common"), "quest"))
	d().hud.show_banner("Fishing contest", "five minutes: biggest catch wins")


func _u_fishing_contest(_delta: float) -> void:
	if not s.has("end_t") or ev.t < float(s.end_t):
		return
	s.erase("end_t")
	s.hold = false
	var won := int(s.best) > int(s.rival)
	d().sfx("alarm_bell", -8.0)
	if won:
		ev.apply({"reward": {"coins": 30, "xp": 50}, "rep": {"bay": 3}, "tally": {"contest_wins": 1}}, null)
		d().hud.show_banner("You win the fishing contest!", "+30 coins")
	else:
		d().memory.add("contests_lost", 1)
		d().hud.show_banner("Tobbe wins the contest", "His catch beats yours. Next time.")
	ev.finish("won" if won else "lost")


func _b_fishing_contest() -> bool:
	return true


func _b_debris() -> bool:
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return false
	var drops := [["rope", 2], ["hide", 1], ["iron_ore", 1]]
	for k in 3:
		var a := d().rng.randf() * TAU
		var c: Array = lake.lobes[k % lake.lobes.size()]
		var sh: Vector2 = lake.shore_along(c[0], Vector2(cos(a), sin(a)), c[1] * 1.3)
		var at := Vector3(sh.x, d().data.height(sh.x, sh.y), sh.y)
		var crate := Node3D.new()
		Structures.crate(crate, Vector3.ZERO, d().rng.randf() * TAU, 0.6, k == 1)
		var dr: Array = drops[k]
		pickup(at, "Search the crate", crate, func(n: Interactable) -> void:
			n.enabled = false
			var id: String = dr[0] if d().state.items_cfg.has(dr[0]) else "potion"
			d().state.add_item(id, int(dr[1]))
			s.found = int(s.get("found", 0)) + 1
			if int(s.found) >= 3:
				narrate(["In the last crate, a waterlogged log book: the 'Heron', out of the far shore. Its last entry: 'Fog. Something big under the boat. Turning back.'"], "The Heron's Log")
				ev.finish("searched"))
	s.hold = true
	return true


func _b_missing_sailor() -> bool:
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return false
	# Stranded on the rocks round the grotto chimney, or on Willow Isle.
	var spots := [lake.grotto_center + Vector3(lake.cfg.grotto.chimney[0], 0, lake.cfg.grotto.chimney[1] + 1.8), Vector3(-27, 0, 166)]
	var sp: Vector3 = spots[d().rng.randi() % spots.size()]
	sp.y = lake.level + 0.75
	var arlo := ev.spawn_actor({"id": "arlo", "name": "Arlo Fenn", "outfit": "sailor", "at": [0, 0], "anim": "Wave"})
	if arlo:
		arlo.global_position = sp
		arlo.home = sp
		arlo.cfg.perch = sp.y - d().data.height(sp.x, sp.z)
	s.arlo_at = sp
	s.hold = true
	return true


func _u_missing_sailor(_delta: float) -> void:
	var arlo: Villager = ev.actors.get("arlo")
	if arlo == null or s.has("found"):
		return
	if d().player.global_position.distance_to(arlo.global_position) < 5.0:
		s.found = true
		var res: Dictionary = ev.def.get("found", {})
		d().story.open({"speaker": "Arlo Fenn", "lines": res.get("lines", [])}, arlo)
		ev.apply(res, arlo)
		ev.finish("found")


func _b_singing() -> bool:
	var at := Vector3(-40, 0, 127)
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake:
		at.y = lake.level + 0.9
	var fig := ev.spawn_actor({"id": "singer", "name": "", "outfit": "ghost_f", "at": [0, 0], "anim": "Pray", "ghost": true})
	if fig:
		fig.global_position = at
		fig.home = at
		fig.cfg.perch = at.y - d().data.height(at.x, at.z)
	s.sing_t = 0.0
	s.hold = true
	return true


func _u_singing(delta: float) -> void:
	s.sing_t = float(s.sing_t) - delta
	if float(s.sing_t) <= 0.0:
		s.sing_t = 8.0
		d().sfx("spirit_whisper", -8.0)
	var fig: Villager = ev.actors.get("singer")
	if fig and d().player.global_position.distance_to(fig.global_position) < 15.0:
		d().story.remove_villager(fig.id)
		ev.actors.erase("singer")
		d().state.add_note("lore", "Singing on the Water", "A woman on Heron Rock, singing to the water, there and then not there. The fishers say she sings for the ones in the drowned hall.")
		d().hud.toast("The singing stops. There's nobody on the rock. There never was.", "quest")
		d().state.add_xp(40)
		ev.finish("vanished")


func _b_beacon() -> bool:
	var at := Vector3(-41.5, 0, 125.5)
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return false
	at.y = lake.level + 0.7
	var root := Node3D.new()
	_add(root)
	root.global_position = at
	Structures.cyl(root, 0.35, 0.45, 2.4, Vector3(0, 1.2, 0), Structures.old_stone(), Vector3.ZERO, true, 8)
	var lamp := Structures.sphere(root, 0.35, Vector3(0, 2.7, 0), Structures.plain(Color(0.2, 0.2, 0.2), 0.4))
	s.lamp = lamp
	pickup(at + Vector3(0.9, 0.3, 0), "Refill and light the beacon", null, func(n: Interactable) -> void:
		n.enabled = false
		lamp.material_override = Structures.glow_mat(Color(1.0, 0.75, 0.35), 5.0)
		Structures.flame_light(root, Vector3(0, 2.8, 0), Color(1.0, 0.75, 0.35), 2.0, 20.0)
		var res: Dictionary = ev.def.get("fixed", {})
		narrate(res.get("lines", []))
		ev.apply(res, null)
		ev.finish("relit"))
	s.hold = true
	return true


func _b_unmanned_boat() -> bool:
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return false
	var root := Node3D.new()
	_add(root)
	root.global_position = Vector3(-20, lake.level, 150)
	Structures.box(root, Vector3(1.2, 0.4, 2.6), Vector3(0, 0.1, 0), Structures.wood(Color(0.4, 0.3, 0.2)))
	Structures.flame_light(root, Vector3(0, 0.9, 1.1), Color(1.0, 0.6, 0.3), 1.6, 9.0)
	Structures.sphere(root, 0.1, Vector3(0, 0.8, 1.1), Structures.glow_mat(Color(1.0, 0.6, 0.3), 4.0))
	s.boat = root
	s.to = Vector3(-56.5, lake.level, 131.0)
	s.hold = true
	return true


func _u_unmanned_boat(delta: float) -> void:
	var b: Node3D = s.get("boat")
	if b == null:
		return
	var to: Vector3 = s.to
	if b.global_position.distance_to(to) > 1.0:
		b.global_position = b.global_position.move_toward(to, 0.8 * delta)
		b.rotation.y = atan2(to.x - b.global_position.x, to.z - b.global_position.z)
	elif not s.has("docked"):
		s.docked = true
		var note := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.2, 0.02, 0.28)
		note.mesh = bm
		note.material_override = Structures.plain(Color(0.85, 0.8, 0.65))
		pickup(b.global_position + Vector3(0, 0.4, 0), "Look in the boat", note, func(n: Interactable) -> void:
			n.enabled = false
			narrate(["No oars. The lantern's oil is fresh. Under the seat: a page torn from a ledger. 'Third stone under the heron. For the keeper of the lanterns, with thanks.' And a drawing of the eye in a broken circle."], "The Empty Boat")
			var heron := Vector3(-40.0, 0, 127.0)
			var lake: VermilionLake = d().world.expansion.lake
			var cache := Node3D.new()
			Structures.sphere(cache, 0.3, Vector3.ZERO, Structures.old_stone(Color(0.6, 0.6, 0.58)), Vector3(1.2, 0.6, 1.0))
			pickup(heron + Vector3(1.6, lake.level + 0.7, -0.6), "Lift the third stone", cache, func(n2: Interactable) -> void:
				n2.enabled = false
				ev.apply({"reward": {"coins": 60, "xp": 80, "items": {"elixir": 1}}}, null)
				narrate(["Under the stone: a pouch of old coin, a flask, and a scrap of red glass. Whoever keeps the lanterns knows you now."], "The Keeper's Thanks")
				ev.finish("solved")))


# ---------------------------------------------------------------- legendary

func _b_wandering_knight() -> bool:
	# He comes back in different armour each time he's beaten.
	var v: Villager = ev.actors.get("knight")
	if v:
		v.body.set_outfit(d().outfit(d().knight_look(), 0))
	return true


func _b_blood_moon() -> bool:
	s.hold = true
	s.overlay = CanvasLayer.new()
	s.overlay.layer = 2
	_add(s.overlay)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color(0.6, 0.0, 0.0, 0.0)
	s.overlay.add_child(r)
	s.tint = r
	s.spawn_t = 10.0
	# Wildlife hides; monsters grow bolder.
	for c in get_tree().get_nodes_in_group("creatures"):
		if c is Creature and not c is Horse and c.alive():
			if c.temper == "flee":
				c.visible = false
				s.get_or_add("hidden", []).append(c)
			else:
				c.cfg.aggro_radius = float(c.cfg.get("aggro_radius", 10.0)) * 1.7
	for v in d().story.villagers:
		if v.visible and not v.hiding and v.role not in ["guard", "soldier", "event"] and v.global_position.distance_to(d().player.global_position) < 60.0:
			v.set_hiding(true)
	d().sfx("heartbeat", -4.0)
	d().hud.show_banner("The Blood Moon", "Stay alive until dawn.")
	return true


func _u_blood_moon(delta: float) -> void:
	var hour := Villager.hour
	(s.tint as ColorRect).color.a = 0.24 * clampf(ev.t / 4.0, 0.0, 1.0)
	s.spawn_t = float(s.spawn_t) - delta
	if float(s.spawn_t) <= 0.0:
		s.spawn_t = 45.0
		# Unusual creatures: wolves with blood in their eyes.
		var at := d().player.global_position + Vector3(d().rng.randf_range(-1, 1), 0, d().rng.randf_range(-1, 1)).normalized() * 22.0
		if not d().data.is_water(at.x, at.z):
			var c: Creature = d().world.features.spawn_creature("wolf", at, "event:blood", {"name": "Blood-eyed Wolf", "tint": [1.0, 0.1, 0.05], "health": 1.4, "damage": 1.3})
			if c:
				ev.creatures.append(c)
		d().sfx("heartbeat", -8.0)
	# Survive until sunrise.
	if hour >= 5.8 and hour < 12.0 and ev.t > 5.0:
		s.hold = false
		ev.apply({"reward": ev.def.get("reward", {}), "tally": {"blood_moons": 1}}, null)
		d().hud.show_banner("The Blood Moon sets", "You saw it through to dawn.")
		ev.finish("survived")


func _e_blood_moon() -> void:
	for c in s.get("hidden", []):
		if is_instance_valid(c):
			c.visible = true
	for c in get_tree().get_nodes_in_group("creatures"):
		if c is Creature and c.temper != "flee" and c.cfg.has("aggro_radius"):
			c.cfg.aggro_radius = float(c.cfg.aggro_radius) / 1.7


func _b_sky_shadow() -> bool:
	var beast := Node3D.new()
	_add(beast)
	var dark := Structures.plain(Color(0.08, 0.07, 0.08), 0.9)
	Structures.sphere(beast, 6.0, Vector3.ZERO, dark, Vector3(1.0, 0.6, 3.2))
	Structures.sphere(beast, 2.5, Vector3(0, 0.5, 18.0), dark, Vector3(0.8, 0.7, 1.6))
	Structures.box(beast, Vector3(2.0, 1.0, 16.0), Vector3(0, 0, -22.0), dark)
	var wings: Array = []
	for sd in [-1.0, 1.0]:
		var w := Node3D.new()
		beast.add_child(w)
		w.position = Vector3(sd * 5.0, 1.0, 2.0)
		Structures.box(w, Vector3(36.0, 0.6, 14.0), Vector3(sd * 18.0, 0, 0), dark)
		wings.append(w)
	for mi in beast.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var p := d().player.global_position
	var dir := (ev.facing * Vector3(1, 0, 0)).rotated(Vector3.UP, 0.4)
	s.from = p - dir * 600.0 + Vector3(0, 130, 0)
	s.to = p + dir * 600.0 + Vector3(0, 150, 0)
	beast.global_position = s.from
	beast.look_at(s.to, Vector3.UP)
	beast.rotate_object_local(Vector3.UP, PI)
	s.beast = beast
	s.wings = wings
	d().sfx("wingbeat", 0.0)
	return true


func _u_sky_shadow(_delta: float) -> void:
	var b: Node3D = s.get("beast")
	if b == null:
		return
	var k := clampf(ev.t / 40.0, 0.0, 1.0)
	b.global_position = (s.from as Vector3).lerp(s.to, k)
	for i in s.wings.size():
		(s.wings[i] as Node3D).rotation.z = sin(ev.t * 1.6) * 0.35 * (1.0 if i == 0 else -1.0)
	if ev.t > 8.0 and not s.has("alarm"):
		s.alarm = true
		d().sfx("alarm_bell", -2.0)
		# Animals flee; townsfolk hide.
		for c in get_tree().get_nodes_in_group("creatures"):
			if c is Creature and c.alive() and c.global_position.distance_to(d().player.global_position) < 120.0:
				c.hear_gunshot(c.global_position + Vector3(1, 0, 0), true, false)
		for v in d().story.villagers:
			if v.visible and v.role not in ["guard", "soldier", "event"] and v.global_position.distance_to(d().player.global_position) < 90.0:
				v.set_hiding(true)
		d().hud.toast("Bells ring out. Everyone runs for cover.", "warn")
	if k >= 1.0:
		d().state.add_note("lore", "The Sky Shadow", "A shape bigger than the keep passed over the island today, slowly, and didn't stop. Nobody agrees what it was. Everybody agrees it was looking for something.")
		d().state.add_xp(100)
		ev.finish("passed")


func _b_forgotten_village() -> bool:
	var c := Vector3(-235, 0, 192)
	var names := ["A woman at a well", "A baker", "Two children", "An old man on a step", "A watchman", "A girl with a lantern"]
	var lines := [["We draw water at night now. In the day the well is dry. Why is that?"], ["Bread for the king's feast! The king is coming, they say. Any day."],
		["We're not allowed past the wall. Mother says there's nothing out there any more."], ["I remember the crown on every stone. Do you see crowns? I see crowns."],
		["Halt. Who... no. No, you're not from here. Nobody's from here any more."], ["The lantern keeps them away. The ones from the lake. Keep yours lit, traveller."]]
	for i in names.size():
		var a := i * TAU / names.size()
		var p := c + Vector3(cos(a), 0, sin(a)) * d().rng.randf_range(6.0, 16.0)
		var v := ev.spawn_actor({"id": "fv%d" % i, "name": names[i], "outfit": "ghost", "at": [0, 0], "anim": ["Interact", "Interact", "Idle", "Sitting_Idle", "Idle_Talking", "Idle"][i], "ghost": true})
		if v:
			v.global_position = Vector3(p.x, d().data.height(p.x, p.z), p.z)
			v.home = v.global_position
			s["talk_fv%d" % i] = {"lines": lines[i], "lore": "The Forgotten Village"}
	s.hold = true
	return true


func _u_forgotten_village(_delta: float) -> void:
	if Villager.hour >= 5.5 and Villager.hour < 12.0 and ev.t > 5.0:
		s.hold = false
		d().hud.toast("Dawn. The streets of Caldor are empty, as they have been for a hundred years.", "quest")
		d().state.add_xp(150)
		ev.finish("dawn")


func _b_ghost_ship() -> bool:
	var lake: VermilionLake = d().world.expansion.lake if d().world.expansion else null
	if lake == null:
		return false
	var at := lake.grotto_center
	at = Vector3(at.x + 2.0, lake.level, at.z - 10.0)
	var ship := Node3D.new()
	_add(ship)
	ship.global_position = at
	var wood := Structures.wood(Color(0.22, 0.24, 0.26))
	var sail := Structures.plain(Color(0.75, 0.78, 0.8), 0.9)
	Structures.box(ship, Vector3(5.0, 2.4, 16.0), Vector3(0, 0.0, 0), wood)
	var deck := Structures.collider(ship, Vector3(4.6, 0.3, 15.0), Vector3(0, 1.15, 0))
	deck.set_meta("walkable", true)
	for z in [-4.0, 3.0]:
		Structures.cyl(ship, 0.18, 0.22, 11.0, Vector3(0, 6.5, z), wood, Vector3.ZERO, true)
		Structures.box(ship, Vector3(5.0, 5.0, 0.05), Vector3(0, 7.0, z + 0.3), sail, Vector3(0, 0, 0.05))
	for sd in [-1.0, 1.0]:
		Structures.box(ship, Vector3(0.2, 0.8, 16.0), Vector3(sd * 2.4, 1.6, 0), wood)
		Structures.collider(ship, Vector3(0.2, 1.2, 16.0), Vector3(sd * 2.4, 1.8, 0))
	for mi in ship.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m:
			m = m.duplicate()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = 0.8
			m.emission_enabled = true
			m.emission = Color(0.2, 0.3, 0.4)
			(mi as MeshInstance3D).material_override = m
	var clues := [["Read the captain's log", ["'The lake is wrong. The fog is wrong. We sailed into it off the far shore and the shore never came. Day 40. Day 41. Day...'"]],
		["Look at the figurehead", ["A carved woman holding a lantern up. The same face as the singer on Heron Rock."]],
		["Open the captain's chest", []]]
	for i in clues.size():
		var c: Array = clues[i]
		var at2 := ship.to_global(Vector3(0, 1.4, -5.0 + i * 5.0))
		pickup(at2, c[0], null, func(n: Interactable) -> void:
			n.enabled = false
			if i == 2:
				ev.apply({"reward": {"coins": 200, "xp": 200, "items": {"lake_pearl": 1}}, "tally": {"ghost_ship": 1}}, null)
				narrate(["Gold coin from no kingdom on the island, and a pearl. When you straighten up, the planks under your boots are going soft as fog."], "The Ghost Ship")
				get_tree().create_timer(4.0).timeout.connect(func() -> void:
					if is_instance_valid(ev):
						ev.finish("plundered"))
			else:
				narrate(c[1], "The Ghost Ship"))
	s.ship = ship
	s.hold = true
	return true


func _u_ghost_ship(_delta: float) -> void:
	var fog := 0.0
	if d().world.weather:
		fog = float(d().world.weather.current().get("fog", 0.0))
	var night := Villager.hour < 5.5 or Villager.hour > 20.5
	if fog < 0.004 and not night and ev.t > 30.0:
		s.hold = false
		d().hud.toast("The fog lifts, and the ship goes with it.", "quest")
		ev.finish("faded")


# ---------------------------------------------------------------- farm and market disputes

## A post-and-rail fence 6 m long (three bays) centred on `at`, turned by
## `yaw`. Broken: the middle post snapped and leaning, its rails down in the
## grass, splinters about. Whole: every rail in place, the new wood paler.
## Posts are solid (box colliders); `data` gives the ground height.
static func fence_run(parent: Node3D, at: Vector3, yaw: float, broken: bool, data: WorldData) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at
	root.rotation.y = yaw
	var old := Structures.wood(Color(0.5, 0.4, 0.3))
	var fresh := Structures.wood(Color(0.72, 0.58, 0.4))
	var gy := func(lx: float) -> float:
		var w := root.to_global(Vector3(lx, 0, 0))
		return data.height(w.x, w.z) - at.y
	for i in 4:
		var x := -3.0 + i * 2.0
		var snapped := broken and i == 2
		if snapped:
			# The post snapped at knee height; the top half leans into the next bay.
			Structures.cyl(root, 0.07, 0.08, 0.45, Vector3(x, gy.call(x) + 0.22, 0), old, Vector3.ZERO, false, 7)
			Structures.cyl(root, 0.06, 0.07, 0.7, Vector3(x - 0.25, gy.call(x) + 0.55, 0.1), old, Vector3(0.2, 0, 0.75), false, 7)
		else:
			Structures.cyl(root, 0.07, 0.08, 1.15, Vector3(x, gy.call(x) + 0.57, 0), fresh if (not broken and i == 2) else old, Vector3.ZERO, false, 7)
		Structures.collider(root, Vector3(0.16, 1.1, 0.16), Vector3(x, gy.call(x) + 0.55, 0))
	for b in 3:
		var cx := -2.0 + b * 2.0
		for hy in [0.45, 0.88]:
			if broken and b >= 1 and b <= 2 and not (b == 2 and hy < 0.5):
				continue
			Structures.box(root, Vector3(2.05, 0.09, 0.06), Vector3(cx, gy.call(cx) + hy, 0.07), fresh if (not broken and b >= 1) else old)
	if broken:
		# Rails down in the grass and splinters where the bull went through.
		Structures.box(root, Vector3(2.05, 0.09, 0.06), Vector3(-0.1, gy.call(0.0) + 0.06, 0.55), old, Vector3(0, 0.35, 0.05))
		Structures.box(root, Vector3(2.05, 0.09, 0.06), Vector3(0.5, gy.call(0.5) + 0.06, 0.95), old, Vector3(0, -0.2, 0))
		Structures.box(root, Vector3(1.1, 0.09, 0.06), Vector3(1.6, gy.call(1.6) + 0.42, 0.25), old, Vector3(0, 0.5, -0.45))
		for k in 5:
			Structures.box(root, Vector3(0.25, 0.03, 0.04), Vector3(0.6 + k * 0.17, gy.call(0.6) + 0.02, 0.4 + (k % 2) * 0.2), old, Vector3(0, k * 0.9, 0))
	root.set_meta("broken", broken)
	return root


func _b_fence() -> bool:
	var at := ev.spot([0, 1.9])
	var yaw := ev.facing.get_euler().y
	s.yaw = yaw
	s.fence = fence_run(self, at, yaw, true, d().data)
	_nodes.append(s.fence)
	s.focus = s.fence
	# The two farmers stand either side of the gap, facing each other.
	var gap: Vector3 = (s.fence as Node3D).to_global(Vector3(1.0, 0, 0.9))
	for k in ["a", "b"]:
		var v: Villager = ev.actors.get(k)
		if v:
			var p := gap + ev.facing * Vector3(-1.0 if k == "a" else 1.0, 0, 0)
			v.global_position = Vector3(p.x, d().data.height(p.x, p.z), p.z)
			v.home = v.global_position
	var it := pickup((s.fence as Node3D).to_global(Vector3(1.0, 0.6, 0.4)), "Inspect the broken fence", null, func(_n: Interactable) -> void:
		narrate(ev.def.get("inspect", ["The middle post has snapped clean off at the knee, and two rails lie in the grass. Hoofprints go straight through the gap."])))
	s.inspect = it
	return true


## The player and both farmers fix the fence (a few seconds of hammering),
## then it stands whole and stays whole (saved). `lines` are said after.
func mend(lines: Array, r: Dictionary) -> void:
	if not s.has("fence") or s.has("mending"):
		return
	s.mending = true
	s.hold = true
	ev.phase = "resolving"
	ev.data["brawl_over"] = true
	var p := d().player
	var gap: Vector3 = (s.fence as Node3D).to_global(Vector3(1.0, 0, 0.7))
	for k in ["a", "b"]:
		var v: Villager = ev.actors.get(k)
		if v:
			v.look_at_target = s.fence
			v.path = [gap + ev.facing * Vector3(-0.9 if k == "a" else 0.9, 0, 0)]
			v.walking = true
	for i in 7:
		get_tree().create_timer(0.8 + i * 0.6).timeout.connect(func() -> void:
			if not is_instance_valid(ev) or ev.done:
				return
			p.body.play_once("Interact", 0.1)
			for k in ["a", "b"]:
				var v: Villager = ev.actors.get(k)
				if v and is_instance_valid(v):
					v.body.play_once("Interact", 0.1)
			if p.global_position.distance_to(gap) < 30.0:
				d().sfx("hammer", -6.0))
	get_tree().create_timer(5.2).timeout.connect(func() -> void:
		if not is_instance_valid(ev) or ev.done:
			return
		var f: Node3D = s.fence
		var at := f.global_position
		f.queue_free()
		# The mended fence belongs to the world now, not to the event.
		var mended: Array = d().state.flags.get("mended_fences", [])
		mended.append([snappedf(at.x, 0.01), snappedf(at.z, 0.01), snappedf(float(s.yaw), 0.001)])
		d().state.flags["mended_fences"] = mended
		d().rebuild_mended()
		if s.has("inspect") and is_instance_valid(s.inspect):
			s.inspect.queue_free()
		var who: Villager = ev.actors.get("a")
		for k in ["a", "b"]:
			var v: Villager = ev.actors.get(k)
			if v and is_instance_valid(v):
				v.look_at_target = ev.actors.get("b" if k == "a" else "a")
				v.body.play_once("Cheer", 0.2)
		d().story.open({"speaker": who.display_name if who else "", "lines": lines}, who)
		ev.apply({"tally": r.get("tally", {}), "rep": r.get("rep", {}), "reward": r.get("reward", {})}, who)
		s.hold = false
		ev.finish("mended"))


## Bertram's stall, and his silver buckle: in the young woman's pocket (guilty)
## or fallen under his own stall (innocent). It is a real thing you can pick
## up (item "silver_buckle") and hand back.
func _b_buckle() -> bool:
	var m: Villager = ev.actors.get("merchant")
	if m == null:
		return false
	var root := Node3D.new()
	_add(root)
	root.global_position = m.global_position + ev.facing * Vector3(0, 0, 1.3)
	root.rotation.y = ev.facing.get_euler().y + PI
	Structures.market_stall(root, Vector3.ZERO, 0.0, Color(0.25, 0.35, 0.55), [Color(0.75, 0.75, 0.8), Color(0.6, 0.45, 0.25), Color(0.4, 0.3, 0.2)])
	s.stall = root
	s.focus = m
	if ev.variant == "innocent":
		_buckle_at(root.to_global(Vector3(0.6, 0.03, 0.2)), "Something glints under the stall")
	else:
		s.pocket = "customer"   # where the buckle really is
	return true


func _buckle_mesh() -> Node3D:
	var n := Node3D.new()
	var silver := Structures.plain(Color(0.85, 0.86, 0.9), 0.25, 0.9)
	Structures.box(n, Vector3(0.09, 0.015, 0.07), Vector3.ZERO, silver)
	Structures.box(n, Vector3(0.012, 0.02, 0.06), Vector3(0.0, 0.01, 0.0), silver)
	var glint := Structures.sphere(n, 0.02, Vector3(0.03, 0.02, 0.02), Structures.glow_mat(Color(1, 1, 0.9), 3.0))
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _buckle_at(at: Vector3, label: String) -> void:
	s.buckle = pickup(at, label, _buckle_mesh(), func(n: Interactable) -> void:
		d().state.add_item("silver_buckle", 1)
		d().hud.toast("Picked up: Silver Buckle", "item")
		s.erase("pocket")
		s.found = true
		n.queue_free()
		s["talk_merchant"] = _merchant_buckle_talk(), 1.8)
	s.focus = s.buckle


## The young woman turns out her pockets: the buckle (if she has it) drops at her feet.
func turn_out_pockets() -> void:
	var c: Villager = ev.actors.get("customer")
	if c == null:
		return
	c.body.play_once("Interact", 0.1)
	if s.get("pocket", "") == "customer":
		s.erase("pocket")
		var at := c.global_position + c.global_transform.basis.z * 0.45
		_buckle_at(Vector3(at.x, d().data.height(at.x, at.z) + 0.03, at.z), "Pick up the silver buckle")


func _merchant_buckle_talk() -> Dictionary:
	return {"lines": ["My buckle! You found it?"], "choices": ["Hand back the buckle", "Keep it"], "on_choice": func(i: int) -> Dictionary:
		s.erase("talk_merchant")
		if i != 0:
			ev.apply({"tally": {"stole": 1}, "outcome": "kept"}, null)
			return {"lines": ["Bertram: ...You what? THIEF!"]}
		d().state.remove_item("silver_buckle")
		var guilty := ev.variant == "guilty"
		var r := {"reward": {"coins": 10 if guilty else 4}, "rep": {"brickton": 1}, "tally": {"helped": 1}, "outcome": "caught" if guilty else "cleared"}
		var c: Villager = ev.actors.get("customer")
		if c:
			c.body.play_once("Taunt" if guilty else "Cheer", 0.2)
		ev.apply(r, ev.actors.get("merchant"))
		return {"lines": ["Bertram: Ha! Thank you, friend. Here, have a discount on me.", "*the young woman slinks off*"] if guilty
			else ["Bertram: Under my own stall. Of course it was.", "Bertram: Miss, I... I'm sorry. Have a ribbon, on the house."]}}


## The hen: picked up and carried by you, set down where you like; while the
## dispute waits for her ("hen_choose"), wherever you set her she walks to
## whichever of the two is nearer (a coin toss if it's close), and that
## settles it.
func _b_hen() -> bool:
	if ev.critters.is_empty():
		return false
	var hen: WorldEvent.EventCritter = ev.critters[0]
	hen.still = true   # pecks about where she is; walks only when she chooses
	hen.speed = 1.1
	s.hen = hen
	s.focus = hen
	var it := Interactable.new("Pick up the hen", 1.6)
	hen.add_child(it)
	it.position = Vector3(0, 0.3, 0)
	it.action = func(n: Interactable) -> void:
		if hen.carried:
			_set_hen_down(hen, n)
		else:
			hen.carried = true
			hen.goal = Vector3.INF
			n.label = "Set the hen down"
			d().player.body.play_once("Interact", 0.1)
			d().sfx("chicken", -8.0)
	s.hen_prompt = it
	return true


func _set_hen_down(hen: WorldEvent.EventCritter, n: Interactable) -> void:
	var p := d().player
	var at := p.global_position + p.body.global_transform.basis.z * 0.7
	hen.carried = false
	hen.global_position = Vector3(at.x, d().data.height(at.x, at.z), at.z)
	n.label = "Pick up the hen"
	p.body.play_once("Interact", 0.1)
	if s.get("choosing", false) and not s.has("chosen"):
		var a: Villager = ev.actors.get("a")
		var b: Villager = ev.actors.get("b")
		var mid := (a.global_position + b.global_position) * 0.5
		if hen.global_position.distance_to(mid) > 4.0:
			d().hud.toast("Set her down between Tull and Ames.", "")
			return
		var da := hen.global_position.distance_to(a.global_position)
		var db := hen.global_position.distance_to(b.global_position)
		var to: String = "a" if da < db - 0.4 else ("b" if db < da - 0.4 else ["a", "b"][d().rng.randi() % 2])
		s.chosen = to
		s.hold = true
		n.enabled = false
		# She scratches about for a moment, then goes.
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if is_instance_valid(hen):
				hen.goal_node = ev.actors.get(to))


func hen_choose() -> void:
	s.choosing = true
	if s.has("hen_prompt"):
		s.hen_prompt.enabled = true


## The hen goes to `who` (paid off: to Widow Ames) without being set down by you.
func hen_to(who: String) -> void:
	var hen: WorldEvent.EventCritter = s.get("hen")
	if hen and is_instance_valid(hen):
		hen.carried = false
		s.chosen = who
		s.hold = true
		hen.goal_node = ev.actors.get(who)


func _u_hen(_delta: float) -> void:
	var hen: WorldEvent.EventCritter = s.get("hen")
	if hen == null or not is_instance_valid(hen) or not s.has("chosen") or s.has("arrived"):
		return
	var who: Villager = ev.actors.get(s.chosen)
	if who and hen.global_position.distance_to(who.global_position) < 0.9:
		s.arrived = true
		var other: Villager = ev.actors.get("b" if s.chosen == "a" else "a")
		who.body.play_once("Cheer", 0.2)
		if other:
			other.body.play_once("Idle_Talking", 0.2)
		d().state.flags["hen_owner"] = who.display_name
		var lines: Array = ["*she pecks at %s's boot and settles there*" % who.display_name]
		lines.append("Ames: Ha! Told you." if s.chosen == "b" else "Tull: That's my girl! Ames, you owe me an apology.")
		lines.append("Tull: ...Traitor." if s.chosen == "b" else "Ames: ...Hmph. Keep the scrawny thing.")
		if not s.has("paid"):
			d().story.open({"speaker": "", "lines": lines}, who)
			ev.apply({"tally": {"helped": 1}}, who)
		s.hold = false
		ev.data["brawl_over"] = true
		ev.leave(["a", "b"])
		ev.finish("paid" if s.has("paid") else "hen_chose")
