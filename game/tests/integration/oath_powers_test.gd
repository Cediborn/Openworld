extends SceneTree
## The powers of the First Oath on their own button, against real foes on flat ground: the dome
## stops blows, breaks what holds you and keeps foes out; the ring holds what it reaches and lets
## it go again; the field slows and weakens foes and closes wounds; and the waits between them.
## Then those of Honour: the step through a foe, the blow that is answered, the lightning on whoever is marked.
## Run: godot --headless --path game -s res://tests/integration/oath_powers_test.gd

var fails := 0
var p: Player
var state: GameState
var species: Dictionary
var said := ""


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	fails += 0 if ok else 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func foe(sp: String, at: Vector3, over := {}) -> Creature:
	var c := Creature.new()
	root.add_child(c)
	var sc: Dictionary = species[sp].duplicate(true)
	sc.merge({"aggro_radius": 0.0, "health": 100000, "fights_back": true}, true)
	sc.merge(over, true)
	c.setup(sc, 3)
	c.global_position = at
	c.home = at
	return c


func use(id: String) -> void:
	p.oath.current = id
	p.oath.cd.clear()
	p.oath_pressed = true
	await frames(2)
	for i in 90:
		if p.oath._done:
			break
		await physics_frame


func _init() -> void:
	await process_frame
	var config = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	species = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json")).species
	var g := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(300, 1, 300)
	col.shape = b
	col.position.y = -0.5
	g.add_child(col)
	root.add_child(g)
	state = GameState.new()
	root.add_child(state)
	state.load_state({})
	p = Player.new()
	p.setup(config)
	root.add_child(p)
	p.said.connect(func(t: String) -> void: said = t)
	p.position = Vector3(0, 0.05, 0)
	p.yaw = PI
	await frames(20)

	# --- Nothing woken yet ---
	p.oath_pressed = true
	await frames(3)
	check(said.contains("warm") and p.swing < 0, "with nothing woken the button only tells you so: %s" % said)
	check(not Skills.awake(state) and Skills.why_not(state, "o_guard") != "" and Skills.why_not(state, "o_roof") != "", "the fourth branch sleeps")
	state.level = 4
	Skills.grant(state, "o_guard")
	check(Skills.awake(state) and state.oath_power == "oathguard" and Skills.left(state) == 3, "what the story teaches costs no point (%d left of 3)" % Skills.left(state))
	check(Skills.learn(state, "o_roof") and Skills.left(state) == 2, "the next skill of the branch costs one")
	check(Skills.why_not(state, "o_edict") != "", "the Edict waits for the Law")
	Skills.grant(state, "o_binding")
	check(Skills.learn(state, "o_edict") and Skills.powers(state) == ["oathguard", "binding_law", "edict"], "and then can be learned")
	Skills.forget_all(state)
	check(state.skills == ["o_guard", "o_binding"] and state.oath_power == "oathguard", "giving the points back keeps what the story taught %s" % [state.skills])
	var again := GameState.new()
	root.add_child(again)
	again.load_state(JSON.parse_string(JSON.stringify(state.save_state())))
	check(again.oath_power == "oathguard" and again.skills == state.skills, "and it is all in the save")

	# --- Oathguard ---
	p.oath.known = ["oathguard", "binding_law", "edict"]
	var wolf := foe("wolf", Vector3(0, 0, 2.2))
	p.bound_t = 6.0
	p.move_input = Vector2(0, -1)
	var from := p.global_position
	await frames(30)
	check(p.global_position.distance_to(from) < 0.2, "held by somebody's order you go nowhere (%.2f m)" % p.global_position.distance_to(from))
	p.move_input = Vector2.ZERO
	var free := [false]
	p.oath.broke_free.connect(func() -> void: free[0] = true)
	await use("oathguard")
	check(free[0] and p.bound_t == 0.0, "Oathguard breaks it")
	check(p.oath.guard_t > 3.0, "the dome stands (%.1f s)" % p.oath.guard_t)
	var hp := p.health
	p.take_damage(40.0, wolf.global_position)
	p.break_guard(wolf.global_position)
	check(is_equal_approx(p.health, hp) and p.stagger_t == 0.0, "nothing comes through it")
	p.take_damage(5.0, Vector3.INF, true)
	check(p.health < hp, "lava is no blow: it still burns")
	await frames(40)
	check(wolf.global_position.distance_to(p.global_position) > 2.8, "the wolf is outside (%.1f m)" % wolf.global_position.distance_to(p.global_position))
	check(p.oath.shelters(p.global_position + Vector3(1.5, 0, 0)) and not p.oath.shelters(p.global_position + Vector3(4, 0, 0)), "whoever stands by you is under it")
	said = ""
	await frames(30)
	p.oath_pressed = true
	await frames(3)
	check(said.contains("Oathguard:"), "it has to be waited for: %s" % said)
	for i in 400:
		if p.oath.guard_t <= 0.0:
			break
		await physics_frame
	hp = p.health
	p.take_damage(10.0, wolf.global_position)
	check(p.health < hp, "when it has gone, blows land again")
	p.health = p.max_health

	# --- Binding Law ---
	wolf.global_position = Vector3(3, 0, 3)
	var far := foe("wolf", Vector3(0, 0, 14))
	var troll := foe("ice_troll", Vector3(-4, 0, 3))
	var full := wolf.health
	await use("binding_law")
	await frames(45)
	check(p.oath.is_bound(wolf) and wolf.is_staggered() and wolf.health < full, "Binding Law holds the wolf")
	check(not p.oath.is_bound(far), "and not the one fourteen metres off")
	await frames(90)
	check(wolf.is_staggered() and not p.oath.is_bound(troll), "the wolf is still held when the troll has torn loose")
	await frames(150)
	check(not p.oath.is_bound(wolf) and not wolf.is_staggered(), "then it lets go")

	# --- The Edict ---
	p.health = p.max_health * 0.4
	p.since_damage = 0.0
	await use("edict")
	await frames(30)
	check(p.oath.in_field(p.global_position) and wolf.slow < 0.7 and far.slow == 1.0, "in the Edict's field the wolf is slow (%.2f), outside it is not" % wolf.slow)
	hp = p.health
	p.take_damage(20.0, wolf.global_position)
	var soft := hp - p.health
	hp = p.health
	p.take_damage(20.0, far.global_position)
	check(soft < (hp - p.health) * 0.6, "a blow from inside it is half a blow (%.1f, else %.1f)" % [soft, hp - p.health])
	p.since_damage = 0.0
	hp = p.health
	await frames(60)
	check(p.health > hp + 2.0, "and your wounds close (%.1f in a second)" % (p.health - hp))
	for i in 700:
		if p.oath.field_t <= 0.0:
			break
		await physics_frame
	await frames(3)
	check(wolf.slow == 1.0 and p.oath._field == null, "when it is over the wolf is itself again")

	# --- Phantom Step (Honour) ---
	p.oath.known = ["phantom_step", "perfect_counter", "heavens_judgement"]
	state.skills.append("h_trace")
	p.perks = Skills.perks(state)
	troll.global_position = Vector3(-30, 0, 30)
	far.global_position = Vector3(30, 0, 30)
	p.global_position = Vector3(0, 0.05, 0)
	p.health = p.max_health
	wolf.global_position = Vector3(0, 0, 3.0)
	wolf.threat = p
	full = wolf.health
	await frames(2)
	p.move_input = Vector2(0, -1)
	from = p.global_position
	p.oath.current = "phantom_step"
	p.oath.cd.clear()
	p.oath_pressed = true
	await frames(2)
	p.take_damage(30.0, wolf.global_position)
	check(is_equal_approx(p.health, p.max_health), "no blow finds you while you step")
	check(is_instance_valid(p.oath._decoy) and wolf.threat == p.oath._decoy, "with True Trace the wolf goes for what you left behind")
	for i in 120:
		if p.swing < 0:
			break
		await physics_frame
	p.move_input = Vector2.ZERO
	var gone := (p.global_position - from).length()
	check(gone > 5.0 and gone < 8.5 and p.global_position.z > wolf.global_position.z, "six metres in a breath, through whoever stands there (%.1f m)" % gone)
	check(wolf.health < full, "who feels it (%.0f)" % (full - wolf.health))
	check(p.oath.marked(wolf), "and is marked")
	check(p.oath.step_t > 0.0 and is_equal_approx(p.oath.after_step(), 1.5) and is_equal_approx(p.oath.after_step(), 1.0), "your next blow hits half as hard again, once")
	for i in 240:
		if not is_instance_valid(p.oath._decoy):
			break
		await physics_frame
	check(wolf.threat == p, "and when it fades he remembers you")

	# --- Perfect Counter ---
	p.oath._unmark(wolf)
	p.global_position = Vector3(0, 0.05, 0)
	wolf.global_position = Vector3(0, 0, 1.7)
	p.health = p.max_health
	full = wolf.health
	var who := [null]
	p.oath.answered.connect(func(f: Node3D) -> void: who[0] = f)
	await use("perfect_counter")
	check(p.oath.counter_t > 0.3, "said (%.2f s to be hit in)" % p.oath.counter_t)
	p.take_damage(40.0, wolf.global_position)
	check(is_equal_approx(p.health, p.max_health) and who[0] == wolf, "his blow doesn't land")
	check(full - wolf.health > 60.0 and wolf.is_staggered(), "yours does (%.0f)" % (full - wolf.health))
	check(p.oath.marked(wolf), "and he is marked for it")
	check(p.oath.wait("perfect_counter") < 10.0, "well said comes back sooner (%.1f s)" % p.oath.wait("perfect_counter"))
	for i in 90:
		if p.swing < 0:
			break
		await physics_frame
	await use("perfect_counter")
	await frames(60)
	p.take_damage(10.0, wolf.global_position)
	check(p.health < p.max_health, "too early, and it lands")

	# --- Heaven's Judgement ---
	p.health = p.max_health
	troll.global_position = Vector3(-6, 0, 6)
	p.oath.mark(troll)
	p.oath.mark(wolf)
	var was := [wolf.health, troll.health, far.health]
	await use("heavens_judgement")
	await frames(50)
	check(wolf.health < was[0] and troll.health < was[1] and far.health == was[2], "lightning on everybody who is marked, and nobody else (%.0f, %.0f, %.0f)" % [was[0] - wolf.health, was[1] - troll.health, was[2] - far.health])
	check(not p.oath.marked(wolf) and not p.oath.marked(troll), "and the marks are gone")
	wolf.global_position = Vector3(40, 0, 40)
	troll.global_position = Vector3(-40, 0, 40)
	p.oath.cd.clear()
	p.oath.current = "heavens_judgement"
	said = ""
	for i in 120:
		if p.swing < 0:
			break
		await physics_frame
	p.oath_pressed = true
	await frames(3)
	check(said == "Nobody is marked.", "with nobody marked and nobody near it says so: %s" % said)
	for k in 3:
		p.oath.count_blow(far)
	check(p.oath.marked(far), "three blows of your own mark a foe, too")
	p.oath.known = ["oathguard", "binding_law", "edict"]
	far.global_position = Vector3(0, 0, 14)

	# --- The button's own power ---
	p.oath.current = "oathguard"
	p.oath_next_pressed = true
	await frames(2)
	check(p.oath.current == "binding_law", "the small button changes the power")

	# --- Blight in a wound ---
	p.sick_t = 0.0
	p.take_damage(5.0, far.global_position, false, "blight")
	p.since_damage = 99.0
	hp = p.health
	await frames(40)
	check(p.sick_t > 5.0 and is_equal_approx(p.health, hp), "a blighted wound does not close by itself")
	p.sick_t = 0.0
	await frames(30)
	check(p.health > hp, "cleaned, it does")
	p.saver = func() -> bool: return true
	p.health = 5.0
	p.take_damage(50.0, far.global_position)
	check(not p.dead and p.health > 5.0, "somebody beside you can hold off the blow that would have been the last")
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
