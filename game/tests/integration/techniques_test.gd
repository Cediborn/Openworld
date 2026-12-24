extends SceneTree
## Every technique on the button, the bow and the snare, against real foes on flat ground:
## what it hits, what it does to them, what it leaves alone, and how long you wait for it.
## Run: godot --headless --path game -s res://tests/integration/techniques_test.gd

var fails := 0
var p: Player
var state: GameState
var bow: Bow
var species: Dictionary
var said := ""


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	fails += 0 if ok else 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## A foe that stands where it is put and only takes what it is given.
func foe(sp: String, at: Vector3, over := {}) -> Creature:
	var c := Creature.new()
	root.add_child(c)
	var sc: Dictionary = species[sp].duplicate(true)
	sc.merge({"aggro_radius": 0.0, "health": 100000}, true)
	sc.merge(over, true)
	c.setup(sc, 3)
	c.global_position = at
	c.home = at
	c.set_meta("full", c.health)
	return c


func stand(style := "normal", model := "hero_sword") -> void:
	p.weapon_style = style
	p.body.set_sword_model(model)
	p.since_dodge = 99.0
	p.combo_reset = 0.0
	p.riposte_t = 0.0
	p.tech_cd = 0.0
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0, 0.05, 0)
	p.body.rotation.y = 0.0
	p.yaw = PI
	p.pitch = 0.0


func hurt(c: Creature) -> float:
	return float(c.get_meta("full")) - c.health


## Presses the technique button and lets it run out. How long the hero was at it, in frames.
func use(id: String) -> int:
	p.technique = id
	p.technique_pressed = true
	await frames(2)
	var n := 2
	while (p.swing >= 0 or p.move_id != "") and n < 240:
		await physics_frame
		n += 1
	await frames(6)
	return n


func clear(all: Array) -> void:
	for c in all:
		if is_instance_valid(c):
			c.queue_free()
	await frames(4)


func _init() -> void:
	await process_frame
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	species = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json")).species
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	col.shape = box
	col.position.y = -0.5
	ground.add_child(col)
	root.add_child(ground)
	state = GameState.new()
	root.add_child(state)
	state.load_state({})
	p = Player.new()
	p.setup(config)
	root.add_child(p)
	p.position = Vector3(0, 0.05, 0)
	p.said.connect(func(t: String) -> void: said = t)
	bow = Bow.new()
	p.add_child(bow)
	bow.setup(p, state, config.get("bow", {}))
	p.bow = bow
	p.gun = bow
	p.guns = [bow]
	await frames(20)

	await blocked()
	await in_front()
	await all_round()
	await flash()
	await the_snare()
	await arrows()
	await power()
	print("techniques_test: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(0 if fails == 0 else 1)


# ---------- When it can't be used ----------

func blocked() -> void:
	stand()
	p.technique = ""
	check(p.technique_block() != "" and not p.use_technique(), "no technique learned, nothing happens")
	p.technique = "shield_bash"
	p.has_shield = false
	check(p.technique_block().contains("shield"), "a shield bash needs a shield (%s)" % p.technique_block())
	p.technique = "power_shot"
	check(p.technique_block().contains("bow"), "a power shot needs a bow (%s)" % p.technique_block())


# ---------- Shield Bash, Rising Fist: what is in front ----------

func in_front() -> void:
	for e in [["shield_bash", "normal", "hero_sword"], ["rising_fist", "fists", "gauntlets"]]:
		stand(e[1], e[2])
		p.has_shield = true
		var front := foe("ice_troll", Vector3(0, 0, 1.9), {"mass": 1000.0})
		var back := foe("ice_troll", Vector3(0, 0, -2.6), {"mass": 1000.0})
		await frames(4)
		p.damage_mult = 1.0
		await use(e[0])
		check(hurt(front) > 0.0 and hurt(back) == 0.0, "%s hits what is in front and nothing behind (%.0f, %.0f)" % [e[0], hurt(front), hurt(back)])
		check(front.stagger_t > 0.0, "  and it reels (%.1f s)" % front.stagger_t)
		check(p.tech_cd > 4.0, "  then you wait for it (%.1f s)" % p.tech_cd)
		var was := hurt(front)
		said = ""
		p.technique_pressed = true
		await frames(30)
		check(hurt(front) == was and said.contains(" s"), "  and pressing again too soon only says how long (%s)" % said)
		await clear([front, back])


# ---------- Earthsplitter, Crescent, Groundbreaker: everything round ----------

func all_round() -> void:
	for e in [["earthsplitter", "normal", "hero_sword"], ["crescent", "katana", "katana"], ["groundbreaker", "fists", "gauntlets"]]:
		stand(e[1], e[2])
		var ring := []
		for i in 4:
			ring.append(foe("ice_troll", Vector3(0, 0, 2.6).rotated(Vector3.UP, TAU * i / 4.0), {"mass": 1000.0}))
		var far := foe("ice_troll", Vector3(0, 0, -16), {"mass": 1000.0})
		await frames(4)
		# Whoever is near where the blow comes down (Earthsplitter leaps) is hit, nobody else.
		var down := [Vector3.INF]
		var first := func(_c: Node3D, _at: Vector3) -> void: down[0] = p.global_position if down[0] == Vector3.INF else down[0]
		p.struck.connect(first)
		await use(e[0])
		p.struck.disconnect(first)
		var reach := float(Skills.technique(e[0]).move.wave[0])
		var near := ring.filter(func(c: Creature) -> bool: return Vector2(c.global_position.x - down[0].x, c.global_position.z - down[0].z).length() - c.hit_radius() < reach - 0.2)
		var got := ring.map(func(c: Creature) -> int: return roundi(hurt(c)))
		check(near.size() >= 3 and near.all(func(c: Creature) -> bool: return hurt(c) > 0.0), "%s hits all %d near where it comes down, %.1f m on %s" % [e[0], near.size(), down[0].z, got])
		check(hurt(far) == 0.0, "  and nothing sixteen metres off")
		check(ring.any(func(c: Creature) -> bool: return c.stagger_t > 0.0), "  they reel")
		await clear(ring + [far])


# ---------- Flash Cut: through them ----------

func flash() -> void:
	stand("katana", "katana")
	var one := foe("ice_troll", Vector3(0, 0, 2.6), {"mass": 1000.0})
	var two := foe("ice_troll", Vector3(0.3, 0, 4.8), {"mass": 1000.0})
	await frames(4)
	var hp := p.health
	await use("flash_cut")
	check(hurt(one) > 0.0 and hurt(two) > 0.0, "flash cut goes through both (%.0f, %.0f)" % [hurt(one), hurt(two)])
	check(p.global_position.z > 5.0, "  and you are behind them (%.1f m on)" % p.global_position.z)
	check(p.health == hp, "  unhurt")
	await clear([one, two])


# ---------- The Hunter's snare ----------

func the_snare() -> void:
	stand()
	p.technique = "snare_trap"
	await frames(10)
	p.technique_pressed = true
	await frames(3)
	var sn: Snare = get_first_node_in_group("snares")
	check(sn != null, "a snare lies on the ground")
	if sn == null:
		return
	check(sn.global_position.distance_to(Vector3(0, 0, 0.9)) < 0.3, "  a step in front of you %s" % sn.global_position)
	await frames(60)
	p.global_position = Vector3(0, 0.05, -12)
	var w := foe("wolf", sn.global_position + Vector3(0, 0, 5.0), {"temper": "threaten", "aggro_radius": 30.0, "chase_time": 60.0, "leash": 80.0})
	w.threat = p
	var at := sn.global_position
	var caught := false
	for i in 600:
		await physics_frame
		if is_instance_valid(sn) and sn.caught:
			caught = true
			break
	check(caught and hurt(w) > 0.0, "a wolf that comes for you treads in it (%.0f)" % hurt(w))
	await frames(90)
	check(is_instance_valid(w) and Vector2(w.global_position.x - at.x, w.global_position.z - at.z).length() < 0.8, "  and stays there")
	await frames(60 * 5)
	check(not is_instance_valid(sn), "  until the snare gives")
	w.cfg.aggro_radius = 0.0
	await clear([w])
	# Only one at a time.
	stand()
	await frames(10)
	Snare.lay(p, Vector3(4, 0, 0))
	Snare.lay(p, Vector3(-4, 0, 0))
	await frames(3)
	check(get_nodes_in_group("snares").size() == 1, "a new snare takes the place of the old one")
	await clear(get_nodes_in_group("snares"))


# ---------- The bow ----------

## Draws for this long and lets go. The arrow.
func shoot(secs: float) -> void:
	p.attack_pressed = true
	p.attack_held = true
	await frames(maxi(2, int(secs * 60)))
	p.attack_held = false
	await frames(75)


## Turns the hero and the view so that the arrow goes to `at`.
func aim_at(at: Vector3) -> void:
	for i in 12:
		var want := at - p.camera.global_position
		p.yaw = atan2(-want.x, -want.z)
		p.pitch = clampf(atan2(want.y, Vector2(want.x, want.z).length()), -1.2, 0.6)
		await physics_frame


func arrows() -> void:
	stand()
	check(not bow.owned(), "no bow to begin with")
	state.add_item("hunting_bow", 1, true)
	state.add_item("arrow", 30, true)
	if state.ranged == "":
		state.equip("hunting_bow")
	check(bow.owned() and bow.ammo() == 30, "a hunting bow and thirty arrows")
	p.next_gun()
	await frames(30)
	check(p.gun == bow and bow.drawn, "the bow is in your hands")
	var dummy := foe("ice_troll", Vector3(0, 0, 14), {"mass": 1000.0, "sight": 0.0})
	await frames(6)
	await aim_at(dummy.global_position + Vector3.UP * dummy.model_size.y * 0.5)
	await shoot(1.2)
	var full := hurt(dummy)
	check(full > 0.0, "a full draw hits at fourteen metres (%.0f)" % full)
	check(bow.ammo() == 29, "  and costs an arrow (%d left)" % bow.ammo())
	dummy.health = dummy.get_meta("full")
	dummy.state = Creature.State.CHASE        # it has seen you: no more surprise
	await aim_at(dummy.global_position + Vector3.UP * dummy.model_size.y * 0.75)
	await shoot(0.1)
	var tap := hurt(dummy)
	check(tap > 0.0 and tap < full * 0.75, "a tap is a weak shot (%.0f)" % tap)
	await clear([dummy])


func power() -> void:
	stand()
	p.technique = "power_shot"
	# One of the empty guard in front: a body that the world, but no arrow, bumps into.
	var o := Oathless.new()
	o.setup("guard", p, Vector3(0, 0.05, 6.0), PI, 5)
	root.add_child(o)
	o.process_mode = Node.PROCESS_MODE_DISABLED
	var line := []
	for z in [8.5, 11.0, 13.5]:
		line.append(foe("ice_troll", Vector3(0, 0, z), {"mass": 1000.0}))
	await frames(6)
	await aim_at(Vector3(0, 1.3, 6.0))
	var n := bow.ammo()
	p.technique_pressed = true
	await frames(80)
	var got := line.map(func(c: Creature) -> int: return roundi(hurt(c)))
	check(o.health < o.max_health, "a power shot goes through the empty armour (%.0f)" % (o.max_health - o.health))
	check(got.all(func(h: int) -> bool: return h > 0), "  and all three behind it %s" % [got])
	check(bow.ammo() == n - 1, "  for one arrow")
	await clear(line + [o])
