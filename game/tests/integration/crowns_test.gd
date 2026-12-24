extends SceneTree
## Phase 3 in the real world, from the broken seal to the freed guardian: the sick ground
## and its beasts, the camp of empty armour, the watch by the roads at night, the Hart's
## Ring from the first step on its floor to the hand laid on it, the three quests that
## lead there, and all of it surviving a save, a load and a new game.
## Run: godot --headless --path game -s res://tests/integration/crowns_test.gd

var world: Node
var q: Quests
var p: Player
var ring: HartRing
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	fails += 0 if ok else 1


func wait(secs: float) -> void:
	await create_timer(secs).timeout


func until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000):
		if cond.call():
			return true
		await process_frame
	return cond.call()


func go(x: float, z: float) -> void:
	p.respawn(Vector3(x, world.data.height(x, z) + 0.2, z))
	await wait(0.3)
	await world.streamer.load_around(p.global_position)
	await wait(0.4)
	await talk_through()      # (a place found for the first time says what it looks like)


func talk_through(pick := 0) -> void:
	for i in 60:
		var st: Story = world.story
		if not st.in_dialogue():
			return
		if world.hud.has_choices():
			st._choose(pick)
		else:
			st._advance()
		await process_frame


func talk_to(id: String, pick := 0) -> void:
	var v: Villager = world.story.by_id[id]
	v.body.wake()
	var c := q.handle_talk(v)
	if c.is_empty():
		c = {"lines": v.lines_for("done")}
	world.story.open(c, v)
	await process_frame
	await talk_through(pick)
	await wait(0.4)


func have(id: String) -> int:
	return world.state.count(id)


func well_again() -> void:
	p.health = p.max_health
	p.dead = false


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	q = world.quests
	p = world.player
	ring = HartRing.instance
	world._new_game("crowns", {"origin": "western_crowns", "class": "knight"})
	await wait(0.6)
	if world.weather:
		world.weather.set_weather("clear")
	world.sky.time_of_day = 9.0
	for n in world.find_children("*", "Wildlife", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED     # nothing else may wander into this
	await before_the_seal()
	world.state.set_flag("met_elara")
	world.state.set_flag("oath_mark")
	await the_scars()
	await the_muster()
	await the_vigils()
	await the_ring()
	await saved_and_loaded()
	await the_quests()
	print("crowns_test: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(0 if fails == 0 else 1)


# ---------- Before the seal ----------

func before_the_seal() -> void:
	var scar: BlightScar = BlightScar.all[0]
	await go(scar.def.at[0] + 30.0, scar.def.at[1])
	check(not scar.is_open() and not scar.is_streamed_in(), "before the seal cracks the meadow is only a meadow")
	var m: LastMuster = LastMuster.instance
	await go(m.middle.x + 30.0, m.middle.z)
	check(m.is_streamed_in() and m.guards.is_empty(), "the old camp stands, and nobody keeps it")
	check(not m.manned(), "(its guard is not awake yet)")


# ---------- The sick ground ----------

func the_scars() -> void:
	check(BlightScar.all.size() == 2, "two places in the west have gone bad (%d)" % BlightScar.all.size())
	for scar: BlightScar in BlightScar.all:
		await go(scar.middle.x + 45.0, scar.middle.z)
		check(await until(scar.is_streamed_in, 6.0), "%s is there once the seal has cracked" % scar.def.name)
		var want := 0
		for e in scar.def.foes:
			want += int(e[1])
		check(scar.foes.size() == want and scar.beasts_left() == want, "  with its %d beasts (%d)" % [want, scar.foes.size()])
		check(scar.foes.all(func(c: Creature) -> bool: return c.is_in_group("creatures") and c.is_hostile_to_player()), "  that will fight you")
		await go(scar.middle.x + 2.4, scar.middle.z)
		for c in scar.foes:
			c.process_mode = Node.PROCESS_MODE_DISABLED
		var heart: BlightScar.Heart = scar.heart
		heart.take_damage(40.0, p.global_position)
		check(is_equal_approx(heart.full - heart.health, 40.0 * float(BlightScar.config().heart.bound)), "  its heart hardly feels a blow while they live (%.0f)" % (heart.full - heart.health))
		# The wave that runs out over the ground.
		well_again()
		heart._t = float(BlightScar.config().heart.pulse) - 0.05
		var hp := p.health
		check(await until(func(): return p.health < hp or p.dead, 4.0), "  the wave out of it hurts whoever stands on the ground")
		well_again()
		var xp: int = world.state.xp + world.state.level * 100000
		for c in scar.foes.duplicate():
			c.process_mode = Node.PROCESS_MODE_INHERIT
			c.take_damage(99999.0, p.global_position)
		await wait(0.3)
		check(scar.beasts_left() == 0 and world.state.xp + world.state.level * 100000 > xp, "  its beasts can be killed, and are worth something")
		var before := heart.health
		heart.take_damage(40.0, p.global_position)
		check(is_equal_approx(before - heart.health, 40.0), "  then it feels all of it")
		var crystals := have("blight_crystal")
		heart.take_damage(9999.0, p.global_position)
		check(world.state.has_flag("healed:" + scar.id) and have("blight_crystal") > crystals, "  broken, it heals the ground and pays you")
		await wait(7.6)
		check(scar.amount < 0.01 and not scar.is_open(), "  the light has gone out of it (%.2f)" % scar.amount)
		await go(scar.middle.x + 260.0, scar.middle.z)
		check(await until(func(): return not scar.is_streamed_in(), 8.0), "  and it is gone when you have left")
		await go(scar.middle.x + 30.0, scar.middle.z)
		check(not scar.is_streamed_in(), "  a healed meadow stays healed the next time you pass")
	var s0: BlightScar = BlightScar.all[0]
	world.sky.day += int(BlightScar.config().again)
	check(s0.is_open(), "some days later it has come up again, as long as the Hart is sick")
	RegionStore.put("western_crowns", "scar.%s.healed" % s0.id, world.sky.day)


# ---------- The Last Muster ----------

func the_muster() -> void:
	var m: LastMuster = LastMuster.instance
	await go(-560, -200)
	await until(func(): return not m.is_streamed_in(), 8.0)
	await go(m.middle.x + 60.0, m.middle.z)
	check(await until(func(): return m.is_streamed_in() and m.guards.size() == m.cfg.guards.size(), 8.0), "now the guard stands at its posts (%d)" % m.guards.size())
	check(m.left() == 4 and m.guards.all(func(g: Oathless) -> bool: return g.state == "still"), "four of them, and they do not move until you come close")
	m._open_chest()
	check(not world.state.has_flag("muster_roll"), "the chest stays shut while they are standing")
	var spot := m.spot(0, 9.0)
	await go(spot.x, spot.z)
	check(await until(func(): return m.guards.any(func(g: Oathless) -> bool: return g.state != "still"), 6.0), "come nearer and they wake")
	well_again()
	var steel := have("crown_steel")
	for g in m.guards.duplicate():
		g.state = "fight"
		for k in 12:
			if is_instance_valid(g) and g.alive():
				g.take_damage(400.0, g.global_position - g.global_transform.basis.z)
				g.take_damage(400.0, g.global_position + g.global_transform.basis.z)
		well_again()
	await wait(0.5)
	check(m.left() == 0 and world.state.has_flag("muster_broken"), "their watch can be ended (%d left)" % m.left())
	check(have("crown_steel") >= steel, "they leave crown steel (%d)" % (have("crown_steel") - steel))
	steel = have("crown_steel")
	m._open_chest()
	await process_frame
	check(world.state.has_flag("muster_roll") and have("crown_steel") == steel + 3 and have("oath_gold") >= 1, "the muster chest is yours now, with the roll of their names")
	await talk_through()
	m._open_chest()
	check(have("crown_steel") == steel + 3, "(once)")
	await go(-400, -150)
	await until(func(): return not m.is_streamed_in(), 8.0)
	await go(m.middle.x + 40.0, m.middle.z)
	check(m.is_streamed_in() and m.guards.is_empty(), "the camp is empty when you come back")
	world.sky.day += int(BlightScar.config().again)
	check(m.manned(), "some days later they stand there again")


# ---------- Alone at the roadside, by night ----------

func the_vigils() -> void:
	var m: LastMuster = LastMuster.instance
	var e: Array = BlightScar.config().vigils.posts.west_road
	world.sky.time_of_day = 12.0
	await go(float(e[0]) + 50.0, float(e[1]))
	await wait(1.2)
	check(m._vigils.is_empty(), "nobody stands by the road at noon")
	world.sky.time_of_day = 22.0
	check(await until(func(): return m._vigils.has("west_road"), 4.0), "after dark one of them does")
	var g: Oathless = m._vigils.west_road
	for k in 12:
		if is_instance_valid(g) and g.alive():
			g.state = "fight"
			g.take_damage(400.0, g.global_position - g.global_transform.basis.z)
			g.take_damage(400.0, g.global_position + g.global_transform.basis.z)
	await wait(0.4)
	check(not is_instance_valid(g) or not g.alive(), "and can be laid to rest")
	await go(float(e[0]) + 200.0, float(e[1]))
	await wait(6.0)
	await go(float(e[0]) + 50.0, float(e[1]))
	await wait(1.4)
	var g2: Oathless = m._vigils.get("west_road")
	check(g2 == null or not is_instance_valid(g2) or not g2.alive(), "it is not back the same night")
	world.sky.time_of_day = 9.0


# ---------- The Hart's Ring ----------

func the_ring() -> void:
	var f := Vector3(cos(ring._way_in()), 0, sin(ring._way_in()))
	var mid := ring.middle
	await go(mid.x + f.x * 90.0, mid.z + f.z * 90.0)
	check(await until(func(): return ring.is_streamed_in() and ring.hart != null, 12.0), "the ring stands at the end of its avenue")
	check(ring.stones.size() == 9 and ring.standing() == 8, "nine stones, one of them already broken (%d)" % ring.standing())
	var hart: StoneHart = ring.hart
	check(hart.mode == "asleep" and hart.crystals.size() == 3, "the Hart lies asleep, with three growths of crystal in it")
	check(absf(world.data.height(mid.x, mid.z) - mid.y - 0.24) < 0.03, "you stand on the floor of the ring, not in it")
	p.max_health = 100000.0
	well_again()
	await go(mid.x + f.x * 10.0, mid.z + f.z * 10.0)
	check(await until(func(): return hart.mode != "asleep", 4.0), "step up to it and it wakes")
	check(await until(func(): return hart.mode in ["stalk", "attack", "charge"], 9.0), "and gets to its feet")
	# The blade slides off rock; the crystal in the leg is what gives.
	var whole := hart.fraction()
	hart.take_hit(100.0, p.global_position)
	check(is_equal_approx(hart.fraction(), whole), "a blade does nothing to stone")
	hart.hit_crystal(hart.crystals.shoulder, 100.0)
	var soft: float = hart.crystals.shoulder.full - hart.crystals.shoulder.health
	check(soft < 40.0, "the high growths are out of reach while it stands (%.0f of 100)" % soft)
	hart.hit_crystal(hart.crystals.leg, 9999.0)
	check(hart.stage == 1 and hart.mode == "kneel", "break the one in its leg and it goes down on its knees")
	hart.hit_crystal(hart.crystals.shoulder, 9999.0)
	check(hart.stage == 2, "then the one in its shoulder")
	check(hart.crystals.size() == 1 and int(ring.get_v("stage", 0)) == 2, "(and the save knows)")
	await until(func(): return hart.mode == "stalk", 12.0)
	# It charges: a standing stone in the way stops it, and is gone.
	var i := 1
	var at: Vector3 = ring.stones[i].root.global_position
	var way := ((at - mid) * Vector3(1, 0, 1)).normalized()
	hart.global_position = at - way * 11.0
	hart.rotation.y = atan2(-way.x, -way.z)
	p.global_position = at + way * 4.0 + Vector3.UP * 0.3
	hart._begin("charge")
	check(await until(func(): return hart.mode == "stunned", 6.0), "lead its charge into a standing stone and it lies stunned (%s)" % hart.mode)
	check(ring.stones[i].broken and ring.standing() == 7, "the stone is in pieces (%d stand)" % ring.standing())
	check(ring.stones[i].bits.filter(func(b: Node) -> bool: return b is RigidBody3D).size() >= 2, "real ones, that fall")
	await wait(5.0)
	var low := true
	for b in ring.stones[i].bits:
		if b is RigidBody3D and (b.global_position.y - world.data.terrain_height(b.global_position.x, b.global_position.z) > 1.6 or b.global_position.y < world.data.terrain_height(b.global_position.x, b.global_position.z) - 1.0):
			low = false
	check(low, "and they come to lie on the ground")
	check(float(i) in ring.get_v("broken", []) or i in ring.get_v("broken", []), "(the save knows which)")
	# With every stone gone, pain alone brings its neck down.
	if hart.mode != "stunned":
		hart._go("stunned")
	hart._go("stalk")
	for k in ring.stones.size():
		ring.break_stone(k, way)
	hart._relief = 0.0
	hart._feel(float(StoneHart.data().relief) + 1.0)
	check(hart.mode == "stunned", "with no stone left to run into, its wounds bring it down (%s)" % hart.mode)
	hart.hit_crystal(hart.crystals.neck, 9999.0)
	check(hart.mode == "fallen" and hart.crystals.is_empty(), "the last growth breaks and it stops fighting")
	check(not hart.alive() and not world.state.has_flag("hart_free"), "it is not dead, and not free")
	# The shard.
	await wait(1.0)
	check(ring._prompt != null and is_instance_valid(ring._prompt), "there is something in its brow to take hold of")
	var sh := hart.shard_node().global_position
	check(sh.y - p.global_position.y < 2.2 and sh.y - world.data.height(sh.x, sh.z) > 0.8, "at a height you can reach (%.2f m)" % (sh.y - world.data.height(sh.x, sh.z)))
	p.global_position = Vector3(sh.x, world.data.height(sh.x, sh.z), sh.z) + (-hart.global_transform.basis.z * Vector3(1, 0, 1)).normalized() * 2.0
	var coins: int = world.state.coins
	ring.pull_shard()
	check(p.in_conversation, "you take hold of it")
	check(await until(func(): return world.state.has_flag("hart_free"), 8.0), "and it comes out")
	check(HartRing.is_free() and world.state.has_flag("boss:stone_hart"), "the Hart is free")
	check(await until(func(): return not p.in_conversation, 25.0), "you get your hands back")
	check(p.camera.current, "and your eyes")
	check(world.state.coins >= coins + int(ring.cfg.coins) and have("starsteel") >= 1 and have("hart_tine") >= 1, "it is worth a great deal")
	check(await until(func(): return ring.standing() == 9 and ring.stones.all(func(s: Dictionary) -> bool: return s.whole.visible), 14.0), "its stones get up again, all nine (%d)" % ring.standing())
	check((ring.get_v("broken", [7]) as Array).is_empty(), "(and stay up)")
	check(await until(func(): return hart.mode == "peace", 16.0), "it is at peace")
	# The hand laid on it.
	p.max_health = 100.0
	p.health = 20.0
	ring._prompt.use()
	await process_frame
	check(p.health >= 99.0, "a hand on its side mends you (%.0f)" % p.health)
	p.health = 20.0
	await wait(3.2)
	ring._prompt.use()
	await process_frame
	check(p.health < 60.0, "once a day (%.0f)" % p.health)
	well_again()
	check(not BlightScar.all[0].is_open(), "and what is healed out west now stays healed")
	await go(-380, -60)
	check(await until(func(): return not ring.is_streamed_in(), 20.0), "the ring is put away when you leave")


# ---------- Saves ----------

func saved_and_loaded() -> void:
	world.save_game()
	var slot: String = world.current_slot
	world._new_game("crowns_other", {"origin": "western_crowns", "class": "duelist"})
	await wait(0.8)
	check(not HartRing.is_free() and not world.state.has_flag("oath_mark"), "a new game knows nothing of it")
	var mid := ring.middle
	await go(mid.x + 60.0, mid.z)
	await until(func(): return ring.is_streamed_in() and ring.hart != null, 12.0)
	check(ring.hart.mode == "asleep" and ring.standing() == 8, "there the Hart sleeps, and one stone lies broken")
	await go(-380, -60)
	await until(func(): return not ring.is_streamed_in(), 20.0)
	world._load_slot(slot)
	await wait(1.0)
	check(HartRing.is_free() and world.state.has_flag("hart_free"), "loaded again, the Hart is still free")
	await go(mid.x + 60.0, mid.z)
	await until(func(): return ring.is_streamed_in() and ring.hart != null, 12.0)
	check(ring.hart.mode == "peace" and ring.standing() == 9, "awake, with its ring whole (%s, %d)" % [ring.hart.mode, ring.standing()])


# ---------- The three quests ----------

func the_quests() -> void:
	world._new_game("crowns_quests", {"origin": "western_crowns", "class": "hunter"})
	await wait(0.8)
	q.overtaken("last_quiet_day")
	for id in ["empty_pen", "under_the_hill"]:
		q.start(id, true)
		q.overtaken(id)
	for fl in ["met_elara", "oath_mark"]:
		world.state.set_flag(fl)
	await wait(1.0)
	check(q.is_active("empty_watch"), "after the barrow, word comes of armour standing by the road (%s)" % q.status("empty_watch"))
	await talk_through()
	await talk_to("smith")
	var m: LastMuster = LastMuster.instance
	await go(m.middle.x + 12.0, m.middle.z)
	check(await until(func(): return q.at_step("empty_watch", ["watch", "roll", "steel"]), 5.0), "Bram sends you to the camp, and you find it")
	await talk_through()
	p.max_health = 100000.0
	well_again()
	await until(func(): return m.guards.size() == 4, 8.0)
	for g in m.guards.duplicate():
		g.state = "fight"
		for k in 12:
			if is_instance_valid(g) and g.alive():
				g.take_damage(400.0, g.global_position - g.global_transform.basis.z)
				g.take_damage(400.0, g.global_position + g.global_transform.basis.z)
	await wait(0.6)
	check(q.at_step("empty_watch", ["roll"]), "the watch ended, there is the chest")
	m._open_chest()
	await process_frame
	await talk_through()
	await wait(0.5)
	check(q.at_step("empty_watch", ["steel"]), "and its steel to bring to Bram")
	await talk_to("smith")
	check(q.status("empty_watch") == "completed" and have("crown_gauntlets") == 1, "he learns to work it, and gives you the pair (%s)" % q.status("empty_watch"))
	# The Hart.
	check(q.status("stone_hart") == "available", "then Elara has a drawing to show you (%s)" % q.status("stone_hart"))
	await talk_to("elara")
	check(q.is_active("stone_hart"), "you go and look")
	await go(-768, -315)
	check(await until(func(): return q.at_step("stone_hart", ["hart"]), 5.0), "you find the ring at the end of the avenue")
	await talk_through()
	world.state.set_flag("hart_free")
	RegionStore.put("western_crowns", "ring.free", true)
	await wait(0.6)
	check(q.at_step("stone_hart", ["floor"]), "the Hart freed, there is the empty place in the floor")
	var nodes: Array = q.entities.get("stone_hart/%d/0" % q.q.stone_hart.step, [])
	check(not nodes.is_empty(), "(to look at)")
	if not nodes.is_empty():
		(nodes[0] as Interactable).use()
		await process_frame
		await talk_through()
		await wait(0.5)
	await talk_to("elara")
	check(q.status("stone_hart") == "completed" and world.state.has_flag("law_missing"), "and Elara knows the maker's mark (%s)" % q.status("stone_hart"))
	# The sick ground.
	check(q.status("where_it_comes_up") == "available", "Elara asks about the sick ground too (%s)" % q.status("where_it_comes_up"))
	await talk_to("elara")
	check(q.is_active("where_it_comes_up"), "you take that on")
	world.state.set_flag("healed:weeping_field")
	world.state.set_flag("healed:thornhollow")
	await wait(0.6)
	await talk_to("elara")
	check(q.status("where_it_comes_up") == "completed", "and it is done when both are healed (%s)" % q.status("where_it_comes_up"))
