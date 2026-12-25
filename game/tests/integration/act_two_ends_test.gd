extends "res://tests/integration/act_two_test.gd"
## What can go wrong in Act 2, and the endings that act_two_test.gd does not take: falling on the pass, at a nest, in front
## of the lions and on the square, striking the lion who waits, walking off in the middle of things, a save loaded at
## midnight, Kaizen sent to the tea house and called back, and the other two names in the book.
## Run: godot --headless --path game -s res://tests/integration/act_two_ends_test.gd [-- only=night]

const FLAGS := ["isolde_found", "ronin_met", "ronin_fought", "ume_taken", "pass_open", "pass_clear", "tsukimi_seen", "natsu_met", "scrap_1", "scrap_2", "scrap_3", "scrap_4", "scraps_all", "scraps_told",
	"name_read", "lions_greeted", "lions_free", "phantom_learned", "hisato_heard", "nightfall_begun", "kage_beaten", "honour", "isolde_home", "act2_done", "boss:lions"]


func _parts() -> Dictionary:
	return {"pass": _on_the_pass, "nest": _at_a_nest, "lions": _before_the_lions, "night": _on_the_square, "waits": _he_waits, "cut": _another_adventure, "ends": _other_names}


## The story at this step of this quest, with everything before it done.
func at(quest: String, step_id: String) -> void:
	act.cut()
	two.cut()
	for f: String in FLAGS:
		st.flags.erase(f)
	for id: String in TWO:
		if q.is_active(id):
			q._leave_step(id)
		q.q.erase(id)
	for k in ["gate.free", "gate.due"]:
		RegionStore.put("eastern_isles", k, false)
	skip_two(TWO.find(quest))
	var i := 0
	for s: Dictionary in q.defs[quest].steps:
		if s.get("id", "") == step_id:
			break
		i += 1
	if q.is_active(quest):
		q._leave_step(quest)
	q.q[quest] = {"state": "active", "step": i, "prog": {}, "rewarded": false, "rev": 1}
	q.tracked = quest
	q._enter_step(quest)
	st.changed.emit()
	await wait(0.6)


## You fall here and now, and wake up at home.
func _fall(where: String) -> void:
	hale = false
	p.saver = Callable()
	p.health = 1.0
	p.dodge_t = -1.0
	p.take_damage(1e5, p.global_position + Vector3(1, 0, 0))
	check(p.dead, "%s: you fall" % where)
	await wait(0.5)
	check(two.scene == "" and two.bar().is_empty(), "%s: and it is over" % where)
	check(await until(func() -> bool: return not p.dead, 12.0), "%s: you wake up at home" % where)
	hale = true
	await wait(0.6)
	check(not p.in_conversation and p.controller == null and world.sky.hold_at == INF, "%s: you can move, and so does the clock" % where)


func _on_the_pass() -> void:
	print("--- Falling on the pass")
	await at("off_the_map", "monkeys")
	await go(ts(0.0, 262.0), 10.5)
	check(await until(func() -> bool: return two._apes.size() >= 5, 8.0), "monkeys on the rocks")
	await _fall("on the pass")
	check(await until(func() -> bool: return two._apes.is_empty(), 6.0), "they have gone back up")
	check(step("off_the_map") == "monkeys", "the pass is still to be crossed")
	await go(ts(0.0, 262.0), 10.5)
	check(await until(func() -> bool: return two._apes.size() >= 5, 8.0), "and there they are again")
	# Whoever would rather run than fight gets by.
	p.global_position = ts(0.0, 141.0) + Vector3.UP * 0.3
	check(await until(func() -> bool: return st.has_flag("pass_clear"), 6.0), "run past them, and that will do")


func _at_a_nest() -> void:
	print("--- Falling at a nest")
	await at("off_the_map", "scraps")
	var n: Variant = two.roosts.nests[2]
	await go(n.at + Vector3(0, 0, 9), 12.5)
	check(await until(func() -> bool: return n.birds.size() == (n.def.who as Array).size(), 8.0), "%d of them" % n.birds.size())
	await _fall("at the nest")
	await go(n.at + Vector3(0, 0, 9), 12.5)
	check(await until(func() -> bool: return n.birds.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.alive()).size() == (n.def.who as Array).size(), 10.0), "all of them again, and no more than that (%d)" % n.birds.size())
	check(not st.has_flag("scrap_3") and st.count("name_scrap") == 0, "and the piece is still in there")


func _before_the_lions() -> void:
	print("--- Striking the one who waits")
	await at("first_and_last", "stair")
	var g := LionGate.instance
	g.stream_out()
	await go(ts(22.0, -80.0), 10.0)
	await until(func() -> bool: return g.is_streamed_in(), 20.0)
	p.global_position = Vector3(ts(22.0, -97.0).x, g.middle.y + 0.3, ts(22.0, -97.0).z)
	await play_until(func() -> bool: return st.has_flag("lions_greeted"), 60.0)
	check(await until(func() -> bool: return g.phase == "duel", 20.0), "First bows, and it begins (%s)" % g.phase)
	g.last.take_hit(40.0, p.global_position)
	check(await until(func() -> bool: return g.phase == "both", 4.0), "strike Last while he waits, and they both come (%s)" % g.phase)
	await _fall("before the lions")
	check(not st.has_flag("lions_free"), "nothing is won")
	await go(ts(22.0, -80.0), 10.0)
	check(await until(func() -> bool: return g.is_streamed_in() and g.phase == "still", 20.0), "they stand on their stones as if nothing had been (%s)" % g.phase)
	check(is_equal_approx(g.first.health, g.first.max_health) and is_equal_approx(g.last.health, g.last.max_health), "whole again")
	p.global_position = Vector3(ts(22.0, -97.0).x, g.middle.y + 0.3, ts(22.0, -97.0).z)
	check(await until(func() -> bool: return g.phase in ["greet", "duel"], 14.0), "and First comes down again (%s)" % g.phase)
	await until(func() -> bool: return g.phase == "duel", 10.0)
	await go(ts(22.0, 20.0), 10.0)
	check(await until(func() -> bool: return g.phase == "still" or not g.is_streamed_in(), 14.0), "walk away, and he goes back to his stone (%s)" % g.phase)


## To where Kage comes for the names, and the fight under way.
func _midnight() -> bool:
	await go(hk(0.0, -57.0), 23.8)
	return await play_until(func() -> bool: return two.night.stage == "dark", 90.0)


func _on_the_square() -> void:
	print("--- Falling on the square")
	await at("nightfall", "midnight")
	st.set_flag("hisato_heard")
	check(await _midnight(), "he has come")
	var n := two.night
	n.light(1)
	await wait(0.4)
	check(n.burning() == 1 and story.by_id["hk_guard"].hiding, "one lantern burns, and nobody is in the street")
	await _fall("on the square")
	check(n.burning() == 0 and n.kage == null and n.stage == "", "the lanterns are dark, and he is gone")
	check(not story.by_id["hk_guard"].hiding and is_equal_approx(world.sky.moon_left, 1.0), "people come out again, and there is a moon")
	check(step("nightfall") in ["midnight", "kage"] and story.by_id["hk_ume"].hiding, "Ume isn't back")
	print("--- And again, as far as the shadows")
	heard.clear()
	check(await _midnight(), "he comes again")
	check(not said("I told them all to stay indoors"), "without all he said the first time")
	for i in 4:
		n.light(i)
	await wait(0.5)
	while n.stage == "dark":
		if n.kage.is_hostile_to_player():
			n.kage.take_hit(200.0, p.global_position)
		await physics_frame
	check(await play_until(func() -> bool: return n._up().size() >= 1 and world.sky.moon_left < 0.05, 40.0), "the moon is out")
	await _fall("among the shadows")
	check(n._up().is_empty() and is_equal_approx(world.sky.moon_left, 1.0), "not one of them is left, and the moon is back")
	check(get_nodes_in_group("foes").filter(func(f: Node) -> bool: return f is Kage and not f.is_queued_for_deletion()).is_empty(), "nowhere")
	print("--- And a save loaded in the middle of it")
	check(await _midnight(), "a third time")
	world.save_game()
	world._load_slot(SaveGame.latest_slot())
	await wait(1.2)
	p = world.player
	q = world.quests
	st = world.state
	check(get_nodes_in_group("foes").filter(func(f: Node) -> bool: return f is Kage and not f.is_queued_for_deletion()).size() <= 1, "there is at most one of him")
	check(await play_until(func() -> bool: return n.stage == "dark", 90.0), "and it begins again")
	await go(hk(0.0, 140.0), 12.0)
	check(await until(func() -> bool: return two.scene == "" and n.kage == null, 8.0) and not p.in_conversation, "walk away, and he will be there tomorrow night, too")
	check(world.sky.hold_at == INF, "the clock runs on")


func _he_waits() -> void:
	print("--- Kaizen waits at the tea house")
	await at("off_the_map", "natsu")
	await go(hk(0.0, -30.0), 11.0)
	check(await until(func() -> bool: return Ronin.with_us(), 6.0), "he is with you")
	await talk_to("kaizen", ["Wait"])
	check(await until(func() -> bool: return not Ronin.with_us() and two.cast.has("kaizen"), 8.0), "you ask him to wait (%s)" % [st.flags.get("ronin", "")])
	check(await until(func() -> bool: return two.who("kaizen") != null and two.who("kaizen").global_position.distance_to(hk(-7.2, -32.6)) < 2.0, 25.0), "in front of the Kikuya")
	await talk_to("kaizen", ["Come with me"])
	check(await until(func() -> bool: return Ronin.with_us() and not two.cast.has("kaizen"), 6.0), "and he comes along again")
	check(story.villagers.filter(func(v: Villager) -> bool: return v.id == "kaizen").size() == 1, "there is one of him")


## Another adventure loaded in the middle of each of the act's scenes: nothing of it goes on there.
func _another_adventure() -> void:
	print("--- Another adventure in the middle of a scene")
	var mine: String = world.current_slot
	world.save_game()
	world._new_game("other", {"origin": "western_crowns", "class": "hunter", "sex": "female", "name": "Wren"})
	await wait(0.6)
	var other: String = world.current_slot
	world.save_game()
	var scenes := {
		"isolde": ["no_such_person", "isolde", hk(-4.6, -26.0), 10.4, "isolde"],
		"ronin": ["straw_hat", "dusk", hk(5.4, -4.4), 18.6, "ronin"],
		"the duel": ["straw_hat", "duel", hk(1.0, -5.0), 18.8, "duel"],
		"the pass": ["off_the_map", "over", ts(-3.0, 126.0), 11.0, "pass"],
		"the lesson": ["first_and_last", "step", ts(22.0, -92.0), 10.0, "phantom"],
		"the line": ["one_line", "hear", hk(1.4, -53.5), 5.2, "write"]}
	for what: String in scenes:
		var e: Array = scenes[what]
		world._load_slot(mine)
		await wait(1.0)
		p = world.player
		q = world.quests
		st = world.state
		await at(e[0], e[1])
		if what == "the lesson":
			st.set_flag("lions_greeted")
			st.set_flag("lions_free")
			RegionStore.put("eastern_isles", "gate.free", true)
		await go(e[2], e[3])
		if what == "isolde":
			await until(func() -> bool: return two.cast.has("isolde"), 8.0)
			p.global_position = two.who("isolde").global_position + Vector3(2.4, 0.1, 2.4)
		if what == "the lesson":
			await until(func() -> bool: return LionGate.instance.is_streamed_in(), 20.0)
			p.global_position = LionGate.instance.middle + Vector3.UP * 0.3
		if what == "the line":
			await until(func() -> bool: return two._brush != null and two._brush.enabled, 12.0)
			two._brush.use()
		# (Elara may have something to say about the road first, if the act has only just begun: hear her out.)
		var began := await play_until(func() -> bool: return two.scene == e[4], 25.0)
		check(began, "%s: it is being played" % what)
		if not began:
			print("   scene '%s', step %s, ready %s, Elara %s, you at %s, %.1f h, cast %s" % [two.scene, two.at_step(e[0], [e[1]]), two.ready_for_scene(), Companion.with_you(), two.in_town(p.global_position), world.sky.time_of_day, two.cast.keys()])
			print("   act 1 '%s', dead %s, horse %s, in a talk %s, dialogue %s '%s', held by %s, brawl %s" % [act.scene, p.dead, p.horse, p.in_conversation, story.in_dialogue(), world.hud.dlg_text.text, p.controller, p.brawl])
		await play_until(func() -> bool: return false, 2.5)
		world._pause()
		await wait(0.2)
		world._load_slot(other)
		await wait(1.2)
		p = world.player
		q = world.quests
		st = world.state
		check(two.scene == "" and not story.in_dialogue() and not p.in_conversation and p.controller == null and p.camera.current, "%s: over, and you can move" % what)
		check(two.duel == null and two.bar().is_empty() and world.sky.hold_at == INF, "%s: nobody is left of it" % what)
		await wait(1.5)
		check(FLAGS.all(func(f: String) -> bool: return not st.has_flag(f)), "%s: and nothing of it has happened there %s" % [what, FLAGS.filter(func(f: String) -> bool: return st.has_flag(f))])
	world._load_slot(mine)
	await wait(1.0)
	p = world.player
	q = world.quests
	st = world.state


func _other_names() -> void:
	for what: String in ["terukage", "kaizen"]:
		print("--- The line: ", what)
		await at("one_line", "hear")
		await go(hk(1.4, -53.5), 5.2)
		check(await until(func() -> bool: return two._brush != null and two._brush.enabled and two.cast.has("kage"), 12.0), "the brush is ready")
		if two._brush == null:
			continue
		var score := int(st.flags.get("oath", {}).get("score", 0)) - int(st.flags.get("oath", {}).get("choices", {}).get("honour", 0))
		two._brush.use()
		check(await play_until(func() -> bool: return st.flags.get("honour", "") != "" and two.scene == "", 60.0, [what.to_upper() + "."]), "you write")
		check(ActTwo.written(st) == what, what.to_upper())
		check(int(st.flags.oath.choices.honour) == {"terukage": 1, "kaizen": -1}[what] and int(st.flags.oath.score) == score + int(st.flags.oath.choices.honour), "the oath weighs it (%d)" % int(st.flags.oath.choices.honour))
		check(is_equal_approx(ActTwo.price(st, "hanakawa"), {"terukage": 1.12, "kaizen": 0.88}[what]) and ActTwo.price(st, "brickton") == 1.0, "prices follow, here and nowhere else")
		check(is_equal_approx(ActTwo.roads(st, hk(0, 0)), {"terukage": 0.5, "kaizen": 0.35}[what]) and ActTwo.roads(st, Vector3(470, 0, 470)) == 1.0, "and the roads")
		check(ActTwo.gossip(hk(0, 0)).size() >= 1, "people talk about it")
		check(not story.by_id["hk_ume"].hiding, "Ume sells cloth")
		check(await until(func() -> bool: return step("one_line") == "isolde" and two.cast.has("isolde"), 10.0), "Isolde is still sweeping")
		await go(two.who("isolde").global_position + Vector3(2.2, 0, 2.2), 9.0)
		check(await play_until(func() -> bool: return st.has_flag("isolde_home"), 80.0), "and knows Elara")
		await talk_to("hk_genta")
		check(two.done("one_line") and st.has_flag("act2_done"), "it is done")
		if what == "terukage":
			await go(ts(-13.0, 58.0), 11.0)
			check(await until(func() -> bool: return two.cast.has("kage") and two.who("kage").global_position.distance_to(ts(-13.2, 66.4)) < 3.0, 25.0), "he sees to the graves at Tsukimi")
			await go(hk(0.0, 62.0), 11.0)
			check(await until(func() -> bool: return two.cast.has("shiori") and not two.cast.has("hisato"), 10.0), "Shiori has the keep, and the old lord is gone")
		else:
			await go(ts(-13.0, 58.0), 11.0)
			await wait(2.0)
			check(not two.cast.has("kage"), "nobody was ever called Kage")
			await go(hk(0.0, 62.0), 11.0)
			check(await until(func() -> bool: return two.cast.has("hisato"), 10.0), "the old lord keeps his keep")
			await go(hk(0.0, -20.0), 11.0)
			await talk_to("kaizen")
			check(true, "he says: %s" % (heard[-1] if heard else ""))
