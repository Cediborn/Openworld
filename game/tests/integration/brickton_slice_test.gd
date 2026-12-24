extends SceneTree
## The Brickton slice, played through in the real world, both ways the choice
## can go: the farm's life and the raid, the trail and the den, hunting the pack
## or sparing it, the Old Barrow from door to seal, the fence mended, the farm
## recovering, and all of it surviving a save and a load.
## Run: godot --headless --path game -s res://tests/integration/brickton_slice_test.gd

var world: Node
var farm: BricktonFarm
var barrow: OldBarrow
var q: Quests
var p: Player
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


## Clicks through whatever is being said; picks choice `pick` when asked.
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


## Uses the quest's own thing to examine at this step (the nth unfinished goal).
func use_goal(id: String, gi := 0) -> void:
	var key := "%s/%d/%d" % [id, q.q[id].step, gi]
	var nodes: Array = q.entities.get(key, [])
	check(not nodes.is_empty(), "%s: there is something to use at step '%s'" % [id, Quests.goals_of(q.current_step(id))[gi].text])
	if nodes.is_empty():
		return
	(nodes[0] as Interactable).use()
	await process_frame
	await talk_through()
	await wait(0.4)


func start_game(hero: Dictionary) -> void:
	world._new_game("slice", hero)
	await wait(0.6)
	if world.weather:
		world.weather.set_weather("clear")
	world.sky.time_of_day = 9.0
	await wait(0.6)


## The road to the choice, the same whichever way you decide.
func to_the_choice() -> void:
	await go(-362, 96)
	check(farm.is_streamed_in(), "coming near lays the farm out")
	check(farm.goats.size() == 6 and farm.goat_count() == 6, "six goats in the pen (%d)" % farm.goats.size())
	check(farm.fields.size() == 3 and farm.fields[0].plants() > 500, "the wheat stands in its field (%d plants)" % farm.fields[0].plants())
	check(farm.stage() == "well" and q.status("empty_pen") == "locked", "nothing is wrong yet, and nobody says so")
	var maren: Villager = farm.people.maren
	check(q.is_active("last_quiet_day") and farm.place_of.maren == "yard", "Maren waits in the yard for you, that first day (%s)" % farm.place_of.maren)
	# (opening_test.gd plays that day.) With it behind you she goes about her own.
	q.overtaken("last_quiet_day")
	await wait(1.4)
	check(farm.place_of.maren == "pen" or farm.place_of.maren == "hens", "then she is with the animals in the morning (%s)" % farm.place_of.maren)
	world.sky.time_of_day = 14.0
	await wait(1.4)
	check(farm.place_of.maren == "cabbage2", "and in the cabbages after noon (%s)" % farm.place_of.maren)
	check(maren.cfg.lines["default"][0] != farm.cfg.people[0].lines.signs[0], "on a good day she talks about good things")
	# The first night: signs, then the raid, but not while you stand there.
	world.sky.time_of_day = 23.5
	await wait(1.4)
	check(farm.stage() == "well", "the wolves do not come while you are standing in the yard")
	world.sky.day += 1
	world.sky.time_of_day = 0.6
	await go(-260, -10)
	check(await until(func(): return farm.stage() == "raided", 6.0), "the night you are away, they break in")
	world.sky.time_of_day = 7.5
	await go(-392, 112)
	check(farm.goat_count() == 2 and farm.goats.size() == 2, "four goats are gone (%d left)" % farm.goats.size())
	check(farm._breach_col.disabled, "the fence is down where they came through")
	check(farm._signs != null, "there are tracks and torn wool")
	check(float(farm.get_v("trampled", 0.0)) > 0.0, "the wheat is trampled")
	check(farm.place_of.maren == "gap", "Maren stands at the gap (%s)" % farm.place_of.maren)
	check(q.marker_for(farm.people.maren) in ["!", "?"], "and has something to ask of you")
	if not q.is_active("empty_pen"):       # (word of it usually reaches you first, and the quest starts by itself)
		await talk_to("maren", 0)
	check(q.is_active("empty_pen"), "you take it on")
	check(q.at_step("empty_pen", ["hear"]), "she is the first to see")
	await talk_to("maren")
	check(q.at_step("empty_pen", ["fence"]), "she tells you what she heard")
	await use_goal("empty_pen", 0)
	await use_goal("empty_pen", 1)
	await go(-397, 143)
	await use_goal("empty_pen")
	await go(-392, 169)
	await use_goal("empty_pen")
	await go(-376, 206)
	check(await until(func(): return q.at_step("empty_pen", ["ask"]), 8.0), "Elara is at the den before you")
	check(farm.wolves.size() == 3 and farm.den_goats.size() == 2, "the pack and two living goats are there (%d, %d)" % [farm.wolves.size(), farm.den_goats.size()])
	check(farm.wolves.all(func(w): return w.temper != "threaten"), "the wolves watch, and do not attack")
	await talk_to("elara")
	check(world.state.has_flag("met_elara") and q.at_step("empty_pen", ["choose"]), "she tells you what she knows")


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	farm = world.expansion.farm
	barrow = world.expansion.barrow
	q = world.quests
	p = world.player
	await wait(0.5)

	print("== Sparing the pack ==")
	await start_game({"origin": "kwaeso", "class": "duelist", "sex": "female", "name": "Ama"})
	check(world.state.hero.name == "Ama" and p.body.outfit.model == "female" and world.state.weapon == "travellers_katana", "the hero you made is the hero you play")
	check(p.weapon_style == "katana" and is_equal_approx(p.perk("parry"), 0.32) and not p.has_shield, "a duelist fights like one")
	await to_the_choice()
	await talk_to("elara", 1)
	check(farm.verdict() == "spare" and world.state.flags.oath.score == 1, "you spare them, and it is remembered")
	check(q.is_active("under_the_hill"), "the way to the barrow opens")
	check(farm.wolves.all(func(w): return is_instance_valid(w) and w.temper != "threaten"), "nobody bleeds at the den")
	await go(-322, 240)
	check(barrow.is_streamed_in(), "the barrow's rooms are made as you come near")
	check(not barrow.get_v("open", false), "and its door is shut")
	await use_goal("under_the_hill")
	check(barrow.get_v("open", false), "together you push the slab aside")
	check(barrow.ally != null and not barrow.ally.is_hostile_to_player(), "the Grey Mother comes with you")
	# The hall.
	p.respawn(barrow.spot(0, -10.0) + Vector3(0, 0.1, 0))
	check(await until(func(): return barrow.foes.size() == 3, 3.0), "three shades rise in the hall")
	await wait(0.3)
	for c in barrow.foes:
		if is_instance_valid(c):
			check(absf(c.global_position.y - barrow.floor_y) < 0.8, "a shade floats over the barrow's floor, not the hill's")
			break
	for c in barrow.foes:
		if is_instance_valid(c):
			c.take_hit(9999.0, p.global_position)
	check(await until(func(): return q.at_step("under_the_hill", ["stones"]), 4.0), "with them gone the hall is behind you")
	# The breathing floor hurts, but only when it bursts.
	var hp := p.health
	p.respawn(barrow.spot(0, -21.6) + Vector3(0, 0.1, 0))
	check(await until(func(): return p.health < hp, 5.0), "standing on a vent hurts when it bursts")
	p.health = p.max_health
	# The stones: a wrong one silences them, the mural's order opens the gate.
	p.respawn(barrow.spot(0, -30.5) + Vector3(0, 0.1, 0))
	await wait(0.3)
	barrow.touch("crown")
	barrow.touch("drum")
	check(barrow._lit.is_empty() and not barrow.get_v("gate", false), "a wrong stone puts them all out")
	for id in OldBarrow.ORDER:
		barrow.touch(id)
	check(barrow.get_v("gate", false), "crown, blade, coin, drum, wave: the gate opens")
	for c in barrow.foes:
		if is_instance_valid(c) and c.alive():
			c.take_hit(9999.0, p.global_position)
	check(await until(func(): return q.at_step("under_the_hill", ["warden"]), 4.0), "the Warden's chamber is ahead")
	p.respawn(barrow.spot(0, -39.5) + Vector3(0, 0.1, 0))
	await wait(1.0)
	var boss: Boss = null
	for b in get_nodes_in_group("bosses"):
		if b.boss_id == "barrow_warden":
			boss = b
	check(boss != null and boss.alive(), "the Barrow Warden is waiting")
	if boss:
		check(barrow.inside(boss.global_position), "inside his chamber")
		p.max_health = 5000.0
		p.health = 5000.0
		for i in 40:
			if not is_instance_valid(boss) or not boss.alive():
				break
			boss.take_hit(60.0, p.global_position)
			await wait(0.05)
	check(await until(func(): return q.at_step("under_the_hill", ["seal"]), 5.0), "he falls")
	await use_goal("under_the_hill")
	check(world.state.has_flag("oath_mark") and barrow.cleansed(), "the seal goes quiet and marks you")
	check(p.body._mark != null, "the mark shows on your arm")
	await use_goal("under_the_hill")
	check(world.state.count("isolde_notebook") == 1, "Isolde's notebook is found")
	await go(-326, 238)
	await talk_to("elara")
	check(q.is_done("under_the_hill"), "Elara gets her grandmother's words")
	await go(-378, 210)
	check(q.at_step("empty_pen", ["goats"]) and farm.wolves.is_empty(), "the pack has gone home to the deep wood")
	await use_goal("empty_pen")
	check(farm.goat_count() == 4, "two goats go home (%d)" % farm.goat_count())
	await go(-399, 109)
	await use_goal("empty_pen")
	check(await until(func(): return farm.stage() == "mended", 9.0), "the fence goes back up")
	check(not farm._breach_col.disabled, "and is solid again")
	var coins: int = world.state.coins
	await talk_to("maren")
	check(q.is_done("empty_pen") and world.state.coins > coins, "Maren pays what she can")
	var wheat: float = farm._grow_of(farm.cfg.fields[0])
	for d in 4:
		world.sky.day += 1
		await wait(0.7)
	check(farm.goat_count() == 6, "days later the pen is full again (%d)" % farm.goat_count())
	check(farm._grow_of(farm.cfg.fields[0]) != wheat, "and the wheat has grown (or been cut)")
	check(farm.wood_life.size() == 2 and farm.wood_life.all(func(c): return "Wolf" in c.cfg.model), "wolves live in the wood again")
	# Save, wander off to a new life, come back.
	var slot: String = world.current_slot
	world.save_game()
	await start_game({"class": "knight"})
	check(farm.stage() == "well" and farm.goat_count() == 6 and not world.state.has_flag("oath_mark"), "a new adventure starts with an untouched farm")
	check(p.has_shield and p.body.off_hand != null, "a knight carries a shield")

	print("== Hunting it ==")
	await to_the_choice()
	await talk_to("elara", 0)
	check(farm.verdict() == "hunt" and world.state.flags.oath.score == -1, "you hunt them, and that is remembered too")
	check(farm.wolves.all(func(w): return w.is_hostile_to_player() and w.temper == "threaten"), "the pack turns on you")
	for w in farm.wolves.duplicate():
		if is_instance_valid(w):
			w.take_hit(9999.0, p.global_position)
	check(await until(func(): return q.at_step("empty_pen", ["goats"]), 5.0), "the den falls silent")
	await use_goal("empty_pen")
	await go(-399, 109)
	await use_goal("empty_pen")
	check(await until(func(): return farm.stage() == "mended", 9.0), "the fence goes back up")
	await talk_to("maren")
	check(q.is_done("empty_pen"), "Maren thanks you, in her way")
	for d in 3:
		world.sky.day += 1
		await wait(0.7)
	check(float(farm.get_v("trampled", 0.0)) > 0.5, "with no wolves about, boars get into the wheat")
	check(q.status("under_the_hill") == "available", "the barrow is still there, and Elara still means to go")

	world._load_slot(slot)
	await wait(1.0)
	check(farm.stage() == "mended" and farm.verdict() == "spare" and farm.goat_count() == 6, "loading brings the first farm back (%s)" % farm.report())
	check(barrow.get_v("gate", false) and barrow.cleansed() and world.state.hero.name == "Ama", "its barrow, and its hero")
	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
