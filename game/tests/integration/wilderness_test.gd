extends SceneTree
## Out beyond the towns (run: godot --headless --path game -s res://tests/integration/wilderness_test.gd).
## Road folk fit where they are (pilgrims on the road to the church, hunters
## off it in the meadows, nobody ordinary in the lava fields); a merchant on
## the road becomes real near you and walks on; Red Wolves fall on him, his
## hired swords fight back; a merchant who dies lies there with his load,
## which never arrives, and both towns grow dearer; a bandit cut down stays
## down; wolves smell the dead, come and feed; remains go from fresh to
## flies to bones to nothing, and never more than a few at once; a bandit
## camp is lived in as you come near, wakes when you come close and is
## remembered as cleared; and a Red Wolf asks for your purse before drawing.

var world: Node
var fails := 0
var p: Player
var tr: Travellers
var e: Economy


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func put(at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(at.x, world.data.height(at.x, at.z) + 0.3, at.z)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.data.height(x, z), z)


func _init() -> void:
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/skip_steps.json")
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	p = world.player
	tr = world.travellers
	e = world.economy
	if world.weather:
		world.weather.set_weather("clear")
	world.sky.time_of_day = 11.0
	check(tr != null and Corpses.instance != null, "the world has road folk and keeps its dead")
	tr._spawn_t = 9999.0   # the test places everyone itself
	tr.cfg.ambush_chance = 0.0   # and sets off every ambush itself
	tr.cfg.ambush_near_camp = 0.0
	tr.rng.seed = 11
	e.journeys.clear()

	# A stretch of open road between Brickton and Hanakawa.
	var road := e.road_path(Vector2(-380, 200), Vector2(-380, 200))[1]
	var on_road := ground(road.x, road.y)
	put(on_road)
	await wait(0.5)
	check(e.settlement_at(on_road) == "", "the spot is out of town")

	# Road folk.
	var g := tr.spawn_kind("pilgrim", on_road)
	check(not g.is_empty() and g.people[0].walking, "a pilgrim sets out along the road")
	if not g.is_empty():
		var last: Vector3 = g.people[0].path[-1]
		check(last.distance_to(Villager.places.church * Vector3(1, 0, 1) + Vector3(0, last.y, 0)) < 30.0, "bound for the church")
		check(world.data.on_path(g.people[0].global_position.x, g.people[0].global_position.z) > 0.0 or tr._road_near(g.people[0].global_position, 8.0) != Vector3.INF, "starting on the road")
	var meadow := ground(-150, -150)
	var h := tr.spawn_kind("hunter", meadow)
	check(not h.is_empty() and world.data.dominant_zone(h.people[0].global_position.x, h.people[0].global_position.z) == 0, "a hunter out in the meadows")
	var lava := Vector3(360, 0, 0)
	var kinds := {}
	for k in 60:
		kinds[tr._pick_kind(lava)] = true
	check(not kinds.has("pilgrim") and not kinds.has("campers"), "no pilgrims or campers in the lava fields (%s)" % [kinds.keys()])
	for x in tr.groups.duplicate():
		tr._dissolve(x)

	# A merchant on the road.
	var j := e.start_journey("brickton", "hanakawa", "grain", 10.0)
	j.d = 500.0
	var jp: Vector2 = e.journey_pos(j)[0]
	put(Vector3(jp.x + 30.0, 0, jp.y))
	await wait(1.5)
	var mg: Dictionary = {}
	for x in tr.groups:
		if x.get("journey", {}) == j:
			mg = x
	check(not mg.is_empty() and j.physical, "the merchant is there on the road when you come near")
	if not mg.is_empty():
		mg.ambush_ready = false   # the test sets the ambush off itself
	var d0 := float(j.d)
	await wait(4.0)
	check(float(j.d) > d0 + 2.0, "and walks on towards Hanakawa (%.0f -> %.0f m)" % [d0, float(j.d)])

	# Red Wolves fall on him; nobody helps.
	var hk_before := e.price_factor("hanakawa", "grain")
	var bandit_hits := 0.0
	if not mg.is_empty():
		var m: Villager = mg.people[0]
		put(m.global_position + Vector3(25, 0, 0))
		tr._ambush(mg)
		check(mg.bandits.size() >= 2 and mg.bandits.all(func(b) -> bool: return b.victim == m), "Red Wolves fall on the merchant (%d)" % mg.bandits.size())
		var t := 0.0
		while t < 40.0 and not m.wounded:
			put(m.global_position + Vector3(25, 0, 0))
			await wait(1.0)
			t += 1.0
		check(m.wounded, "with nobody to help, the merchant is cut down (%.0f s)" % t)
		await wait(4.0)
		var ce: Dictionary = {}
		for c in Corpses.instance.list:
			if c.node == m:
				ce = c
		check(not ce.is_empty() and is_instance_valid(m) and m.process_mode == Node.PROCESS_MODE_DISABLED, "his body lies there, still")
		check(not world.story.villagers.has(m), "he is no longer one of the living")
		check(j.state == "lost" and e.price_factor("hanakawa", "grain") > hk_before, "the grain never reaches Hanakawa, which grows dearer (%.2f -> %.2f)" % [hk_before, e.price_factor("hanakawa", "grain")])
		var coins: int = world.state.coins
		var search: Interactable = null
		for c in m.get_children():
			if c is Interactable:
				search = c
		check(search != null, "the body can be searched")
		if search:
			search.action.call(search)
			check(world.state.coins > coins, "and you find what he carried (%d coins)" % (world.state.coins - coins))
		# A bandit cut down stays down.
		var b: Encounters.Bandit = mg.bandits[0]
		put(b.global_position + Vector3(2, 0, 0))
		b.take_hit(500.0, p.global_position)
		await wait(2.0)
		check(b.dead and is_instance_valid(b) and not b.is_in_group("foes") and b.collision_layer == 0, "a bandit killed lies where he fell (not whisked away)")
		for x in mg.bandits:
			if is_instance_valid(x) and not x.dead:
				x.take_hit(500.0, p.global_position)
		await wait(1.0)

		# Scavengers.
		var wolf: Creature = world.features.spawn_creature("wolf", m.global_position + Vector3(30, 0.3, 8), "test:wolf")
		wolf.temper = "flee"   # a wild wolf, not one sent to hunt you
		put(m.global_position + Vector3(-45, 0, 0))
		var fed := false
		t = 0.0
		while t < 40.0 and not fed:
			await wait(1.0)
			t += 1.0
			put(m.global_position + Vector3(-45, 0, 0))
			fed = is_instance_valid(wolf) and wolf.state == Creature.State.GRAZE and not wolf._carrion.is_empty() and wolf.global_position.distance_to(wolf._carrion.pos) < 3.0
		check(fed, "a wolf smells the dead, comes in and feeds (%.0f s)" % t)
		var eating: Dictionary = wolf._carrion if is_instance_valid(wolf) else {}
		check(float(eating.get("eaten", 0.0)) > 0.0, "and the remains go faster for it")
		put(m.global_position + Vector3(4, 0, 0))
		await wait(3.0)
		check(not is_instance_valid(wolf) or wolf.state == Creature.State.FLEE or wolf.global_position.distance_to(m.global_position) > 4.0, "and slinks off when you walk up")

		# Fresh, flies, bones, gone.
		ce.age = float(Corpses.instance.cfg.fresh) + 1.0
		await wait(0.3)
		check(ce.stage == "decomposing" and ce.extra.any(func(x) -> bool: return x is CPUParticles3D), "after a while flies gather")
		ce.age = float(Corpses.instance.cfg.fresh) + float(Corpses.instance.cfg.decompose) + 1.0
		await wait(0.3)
		check(ce.stage == "bones" and not m.body.visible, "later only bones are left")
		ce.age = 99999.0
		await wait(0.3)
		check(not Corpses.instance.list.has(ce), "and at last nothing")

	# Guards fight back.
	var j2 := e.start_journey("brickton", "keep", "tools", 8.0)
	j2.guards = true
	for x in tr.groups.duplicate():
		tr._dissolve(x)
	j2.d = 150.0
	var jp2: Vector2 = e.journey_pos(j2)[0]
	put(Vector3(jp2.x + 20.0, 0, jp2.y))
	await wait(1.5)
	var g2: Dictionary = {}
	for x in tr.groups:
		if x.get("journey", {}) == j2:
			g2 = x
	if not g2.is_empty():
		g2.ambush_ready = false
		tr._ambush(g2)
		var hp0: float = g2.bandits.map(func(b) -> float: return b.hp).reduce(func(a, c): return a + c)
		await wait(10.0)
		var hp1: float = g2.bandits.map(func(b) -> float: return b.hp if is_instance_valid(b) and not b.dead else 0.0).reduce(func(a, c): return a + c)
		check(g2.people.size() >= 2 and hp1 < hp0, "the merchant's hired swords fight the bandits (%.0f -> %.0f)" % [hp0, hp1])
	else:
		check(false, "a guarded merchant comes along the keep road")

	# Never too many dead.
	for k in 12:
		var dummy := Encounters.Bandit.new()
		world.add_child(dummy)
		dummy.setup_bandit(world.expansion.encounters.cfg.bandit, p, 100 + k)
		dummy.global_position = p.global_position + Vector3(k * 1.5, 0, 6)
		dummy._die(p.global_position)
	await wait(1.0)
	var limit := int(Corpses.instance.cfg.max)
	check(Corpses.instance.list.size() <= limit, "never more than %d bodies at once (%d)" % [limit, Corpses.instance.list.size()])

	# A Red Wolves camp.
	var camp: Dictionary = tr.fcfg.camps[0]
	var cat := ground(camp.at[0], camp.at[1])
	put(cat + Vector3(90, 0, 0))
	await wait(1.5)
	var live: Dictionary = tr.camps.get(camp.id, {})
	check(not live.is_empty() and live.bandits.size() >= 3 and live.bandits.any(func(b) -> bool: return b.leader), "%s is lived in as you come near (a leader and %d men)" % [camp.name, live.get("bandits", []).size() - 1])
	check(not live.is_empty() and live.bandits.all(func(b) -> bool: return not b.alerted), "nobody has noticed you yet")
	if not live.is_empty():
		var robber: Encounters.Bandit = null
		for b in live.bandits:
			if b.robs:
				robber = b
		put(robber.global_position + Vector3(4.5, 0, 0))
		await wait(1.5)
		check(live.bandits.all(func(b) -> bool: return b.alerted), "come close and the whole camp is roused")
		check(world.story.convo.get("choices", []).size() == 2 and str(world.story.convo.choices[0]).begins_with("Pay the toll"), "a Red Wolf asks for your purse first")
		for b in live.bandits:
			if is_instance_valid(b):
				b.take_hit(900.0, p.global_position)
		await wait(1.0)
		check(world.state.has_flag("camp_cleared_" + camp.id), "the cleared camp is remembered")

	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
