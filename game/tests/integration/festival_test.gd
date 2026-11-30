extends SceneTree
## Lantern Festival test (run: godot --headless --path game -s res://tests/integration/festival_test.gd).
## Off on ordinary days; on festival days it starts at four in the afternoon
## with the clock (also after sleeping), puts up lanterns, stalls, dancers and
## its people, talks festival talk, launches fireworks over the bay after
## dark, pays triple on Pit exhibition bets, and its three games pay tokens
## the trader takes: archery (aim at the bullseye), arm-wrestling (tap
## faster than they push) and the lantern hunt. At midnight it all comes down.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func talk(fe: Festival, id: String) -> Dictionary:
	var v: Villager = world.story.by_id.get(id)
	return fe.menu_for(v) if v else {}


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	var p: Player = world.player
	var st: GameState = world.state
	var sky: SkyCycle = world.sky
	var fe: Festival = world.expansion.festival
	check(fe != null, "the festival exists")
	var fday := fe.days_until(sky.day) + sky.day
	check(fe.is_on(fday, 18.0) and not fe.is_on(fday, 12.0) and not fe.is_on(fday + 1, 18.0) and fe.is_on(fday + int(fe.cfg.period), 18.0),
		"it runs every %d days, from 16:00 to midnight" % int(fe.cfg.period))

	# An ordinary afternoon: nothing.
	sky.day = fday + 1
	sky.time_of_day = 18.0
	await wait(1.3)
	check(not Festival.active, "not on an ordinary day")
	# Festival day, sleeping until evening brings it on.
	sky.day = fday
	sky.time_of_day = 13.0
	sky.skip_to(18.0)
	await wait(1.3)
	check(Festival.active and fe._root != null, "on the festival day it starts with the clock")
	p.global_position = fe.at(0, 24, 0.5)
	await wait(1.0)
	var mm := fe._root.find_children("*", "MultiMeshInstance3D", true, false)
	check(mm.size() == 1 and (mm[0] as MultiMeshInstance3D).multimesh.instance_count > 40, "strings of lanterns across the court (%d)" % ((mm[0] as MultiMeshInstance3D).multimesh.instance_count if mm.size() else 0))
	for id in ["festival_cook", "festival_trader", "festival_dancer_0", "festival_archer", "festival_wrestle", "festival_lantern_keeper"]:
		check(world.story.by_id.has(id), "the festival has " + id)
	var dancer: Villager = world.story.by_id["festival_dancer_0"]
	await wait(1.5)
	check(dancer.body.current == "Dance", "villagers dance (%s)" % dancer.body.current)
	var rhen: Villager = world.story.by_id["keep_captain"]
	check(str(rhen.lines_for("default")).contains("Festival"), "people talk about the festival")
	check(world.services.for_villager(world.story.by_id["festival_cook"]).choices[0] == "Let's trade", "the food stall sells")

	# Fireworks after dark.
	sky.time_of_day = 21.0
	var t1 := Time.get_ticks_msec()
	var saw := false
	while Time.get_ticks_msec() - t1 < 9000 and not saw:
		await wait(0.2)
		saw = fe.find_children("*", "CPUParticles3D", true, false).size() > 0
	check(saw, "fireworks burst over the bay")

	# Archery: perfect aim scores.
	var tok0 := st.count("festival_token")
	fe.start_archery()
	await wait(0.3)
	var arch := p.controller as Festival.Archery
	check(arch != null and p.body.held_kind == "bow", "take up the bow at the range")
	for k in 5:
		arch.aim_override = Vector2(0.02, -0.01)
		p.attack_pressed = true
		await wait(0.25)
	check(p.controller == null and st.count("festival_token") == tok0 + 2, "five bullseyes win two tokens (%d)" % (st.count("festival_token") - tok0))
	# And wild shots score nothing.
	fe.start_archery()
	await wait(0.3)
	arch = p.controller as Festival.Archery
	for k in 5:
		arch.aim_override = Vector2(0.9, 0.5)
		p.attack_pressed = true
		await wait(0.25)
	check(st.count("festival_token") == tok0 + 2, "five misses win nothing")

	# Arm-wrestling: tap fast and win; do nothing and lose.
	var tok1 := st.count("festival_token")
	fe.start_wrestle(fe._next_wrestler())
	await wait(1.4)
	var wr := p.controller as Festival.Wrestle
	check(wr != null and p.body.current == "Arm_Wrestle", "sit down and lock hands")
	var t2 := Time.get_ticks_msec()
	while p.controller == wr and Time.get_ticks_msec() - t2 < 8000:
		p.attack_pressed = true
		await wait(0.05)
	check(st.count("festival_token") == tok1 + 1, "tapping fast wins a token")
	fe.start_wrestle(fe._next_wrestler())
	await wait(1.4)
	t2 = Time.get_ticks_msec()
	while p.controller != null and Time.get_ticks_msec() - t2 < 12000:
		await wait(0.1)
	check(p.controller == null and st.count("festival_token") == tok1 + 1, "not tapping loses")

	# The lantern hunt.
	check(fe.hunt.size() == int(fe.cfg.hunt_lanterns), "lanterns drift round the keep (%d)" % fe.hunt.size())
	for it in fe.hunt.duplicate():
		it.action.call(it)
	var tok2 := st.count("festival_token")
	talk(fe, "festival_lantern_keeper")
	check(st.count("festival_token") == tok2 + int(fe.cfg.hunt_tokens), "bring them back for tokens")

	# The trader.
	var trade := talk(fe, "festival_trader")
	var have := st.count("festival_token")
	trade.on_choice.call(2)   # the golden koi charm, 4 tokens
	check(st.count("golden_koi_charm") == 1 and st.count("festival_token") == have - 4, "tokens buy rare things (%d left)" % st.count("festival_token"))

	# The Pit pays triple on festival bets.
	var club: FightClub = FightClub.instance
	st.add_coins(100)
	var pair := club.exhibition_pair()
	var coins := st.coins
	club.start_exhibition(pair[0], pair[1], 0, 25)
	await wait(3.6)
	club._show[1].take_strike(1000.0, club._show[0].global_position, club.rules.moves.uppercut, true)
	await wait(4.2)
	check(st.coins == coins - 25 + 75, "festival bets pay triple (%d)" % (st.coins - coins))

	# Midnight: all of it comes down.
	sky.time_of_day = 23.99
	await wait(1.4)
	check(not Festival.active and fe._root == null and not world.story.by_id.has("festival_cook"), "at midnight the festival is over and packed away")
	check(not str(rhen.lines_for("default")).contains("Festival"), "and people talk about other things")

	print("festival_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
