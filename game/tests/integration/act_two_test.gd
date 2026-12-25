extends "res://tests/integration/act_base.gd"
## Act 2, "Honour", from Captain Rhen's bag of letters to whose name is in the book, in the real world, as you would play
## it: every conversation is tapped through, every scene is played out, and every fight is won.
## (What can go wrong, and the other endings: act_two_ends_test.gd.)
## Run: godot --headless --path game -s res://tests/integration/act_two_test.gd [-- from=night]

const ONE := ["the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt", "the_iron_crown", "who_wears_it"]
const TWO := ["no_such_person", "straw_hat", "off_the_map", "first_and_last", "nightfall", "one_line"]

var two: ActTwo


func _init() -> void:
	await begin("act two")
	two = ActTwo.instance
	check(two != null, "the second act is there")
	_the_west_is_settled()
	var parts := _parts()
	var from := ""
	var to := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			from = a.trim_prefix("from=")
		if a.begins_with("to="):
			to = a.trim_prefix("to=")
		if a.begins_with("only="):
			from = a.trim_prefix("only=")
			to = from
	if from != "":
		skip_two(parts.keys().find(from))
	else:
		q._starters()
	var on := from == ""
	for k: String in parts:
		on = on or k == from
		if on:
			await parts[k].call()
		if k == to:
			break
	finish()


func _parts() -> Dictionary:
	return {"letters": _letters, "ronin": _straw_hat, "road": _off_the_map, "lions": _first_and_last, "night": _nightfall, "line": _one_line}


## Act 1 is behind you.
func _the_west_is_settled() -> void:
	for id: String in ONE:
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	for f in ["companion_ready", "roll_called", "the_word", "odran_beaten", "law_taken", "crown_settled", "act1_done"]:
		st.set_flag(f)
	st.flags["crown"] = "maelis"
	Companion.instance.join(true)
	for s in ["o_guard", "o_binding"]:
		Skills.grant(st, s)
	st.oath_power = "oathguard"
	while st.level < 10:
		st.add_xp(st.xp_for_next() - st.xp)
	st.changed.emit()


## Everything before part n of this act is behind you too.
func skip_two(n: int) -> void:
	for id: String in TWO.slice(0, n):
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	if n > 0:
		st.set_flag("isolde_found")
	if n > 1:
		for f in ["ronin_met", "ronin_fought", "ume_taken", "pass_open"]:
			st.set_flag(f)
		st.flags["kaizen_asked"] = "together"
		st.flags["ronin"] = "with"
		Ronin.ronin._sync()
	if n > 2:
		for f in ["pass_clear", "tsukimi_seen", "natsu_met", "scrap_1", "scrap_2", "scrap_3", "scrap_4", "scraps_all", "scraps_told", "name_read"]:
			st.set_flag(f)
	if n > 3:
		for f in ["lions_greeted", "lions_free", "phantom_learned"]:
			st.set_flag(f)
		RegionStore.put("eastern_isles", "gate.free", true)
		Skills.grant(st, "h_step")
	if n > 4:
		for f in ["hisato_heard", "nightfall_begun", "kage_beaten"]:
			st.set_flag(f)
	st.changed.emit()
	q._starters()


func hk(x: float, z: float) -> Vector3:
	return two.out(x, z)


func ts(x: float, z: float) -> Vector3:
	return two.on_plan("ts", x, z)


func thing(label: String, r := 6.0) -> Interactable:
	for n in get_nodes_in_group("interactables"):
		if n is Interactable and n.label == label and n.enabled and n.global_position.distance_to(p.global_position) < r:
			return n
	return null


# ---------- 1 ----------

func _letters() -> void:
	print("--- No Such Person")
	check(await until(func() -> bool: return q.is_active("no_such_person"), 6.0), "she went east: the second act begins")
	await go(story.by_id["keep_captain"].global_position + Vector3(2, 0, 2), 9.5)
	await talk_to("keep_captain")
	check(step("no_such_person") == "sato" and st.count("returned_letters") == 1, "a bag of letters that came back (%s)" % step("no_such_person"))
	await go(hk(1.0, -60.0), 9.8)
	await talk_to("hk_guard")
	check(said("no such people") and said("It's a good sign"), "the watchman never heard of any of them")
	await go(hk(-12.0, 14.6), 10.0)
	check(await until(func() -> bool: return thing("Touch the kettle") != null, 6.0), "Takeya Pottery has a kettle in it")
	for l in ["Touch the kettle", "Turn over a plate"]:
		var i := thing(l, 9.0)
		check(i != null, l)
		if i:
			p.global_position = Vector3(i.global_position.x + 0.7, p.global_position.y, i.global_position.z)
			await wait(0.2)
			i.use()
			await play_until(func() -> bool: return not story.in_dialogue(), 20.0)
	check(step("no_such_person") == "osen" and said("TATSUO"), "his name is on every plate")
	await talk_to("hk_osen")
	await talk_to("hk_kihei")
	check(step("no_such_person") == "isolde", "and there is a woman with a broom")
	check(await until(func() -> bool: return two.cast.has("isolde"), 6.0), "she is sweeping the front of the tea house")
	var her: Villager = two.who("isolde")
	await go(her.global_position + Vector3(9, 0, 9), 10.4)
	check(await until(func() -> bool: return her.body.held_kind == "broom" and her.body.current == "Sweep", 8.0), "with a broom (%s, %s)" % [her.body.held_kind, her.body.current])
	p.global_position = her.global_position + Vector3(2.4, 0.1, 2.4)
	check(await play_until(func() -> bool: return st.has_flag("isolde_found"), 60.0), "Elara finds her grandmother")
	check(said("You smell of thyme") and said("She doesn't know me"), "who doesn't know her")
	check(await until(func() -> bool: return two.done("no_such_person"), 4.0), "No Such Person is done")


# ---------- 2 ----------

func _straw_hat() -> void:
	print("--- The Man in the Straw Hat")
	check(await until(func() -> bool: return step("straw_hat") == "dusk", 6.0), "wait for the ronin")
	await go(hk(5.4, -4.4), 11.0)
	check(two.who("kaizen") == null, "there is nobody across the street by day")
	check(await until(func() -> bool: return two._waits.enabled and two._waits.label == "Wait for dusk", 8.0), "you can wait there (%s)" % [[two.scene, act.scene, p.in_conversation, story.in_dialogue(), p.controller, two._waits.label]])
	two._waits.use()
	check(await play_until(func() -> bool: return st.has_flag("ronin_met"), 60.0), "he comes at dusk (%.1f h)" % world.sky.time_of_day)
	check(await until(func() -> bool: return two.duel != null and is_instance_valid(two.duel) and two.duel.state != "still", 8.0), "and draws")
	check(two.bar().size() == 2, "how he is doing stands over it")
	var d := two.duel
	# The blow that would have killed you stops at your neck.
	hale = false
	p.health = 1.0
	p.take_damage(50.0, d.global_position)
	check(not p.dead, "nobody dies of it")
	check(await until(func() -> bool: return p.health > p.max_health * 0.6 and not p.in_conversation, 8.0), "he lets you up again")
	hale = true
	var winds := 0
	var t0 := Time.get_ticks_msec()
	Engine.time_scale = 2.0
	while is_instance_valid(d) and d.state != "spent" and Time.get_ticks_msec() - t0 < 60000:
		if d.strike == "wind" and d._live_done:
			winds += 1
		if Time.get_ticks_msec() - t0 > 15000:
			d.take_hit(30.0, p.global_position)
		await physics_frame
	Engine.time_scale = 1.0
	check(winds > 0, "he sent the wind after you (%d)" % winds)
	check(await play_until(func() -> bool: return two.cast.has("kage"), 30.0), "his shadow gets up")
	check(await play_until(func() -> bool: return st.has_flag("ronin_fought"), 70.0), "and takes a name")
	check(not two.cast.has("kage") and story.by_id["hk_ume"].hiding, "nobody has ever sold cloth here")
	check(said("It hardly weighs anything"), "'Ume.' It hardly weighs anything")
	await talk_to("kaizen", ["don't go alone"])
	check(await until(func() -> bool: return Ronin.with_us(), 4.0), "Kaizen comes with you")
	check(step("straw_hat") == "shiori", "to the keep (%s)" % step("straw_hat"))
	await go(hk(2.0, 47.0), 10.0)
	await wait(1.5)
	check(Ronin.ronin.v.global_position.distance_to(p.global_position) < 9.0 and Companion.instance.v.global_position.distance_to(p.global_position) < 9.0, "both of them keep up with you (%.1f, %.1f)" % [Ronin.ronin.v.global_position.distance_to(p.global_position), Companion.instance.v.global_position.distance_to(p.global_position)])
	await talk_to("shiori")
	check(two.done("straw_hat") and st.has_flag("pass_open") and st.count("kasumi_seal") == 1, "Shiori gives you the seal")


# ---------- 3 ----------

func _off_the_map() -> void:
	print("--- The Road Off the Map")
	check(await until(func() -> bool: return step("off_the_map") == "guard", 6.0), "a road that is on no map")
	await go(ts(1.0, 441.0), 10.0)
	check(await until(func() -> bool: return two.cast.has("pass_guard") and two.cast.has("scholar"), 6.0), "a guard on it, and Aldric by the side")
	await talk_to("scholar")
	check(said("It's my knees"), "his knees")
	await talk_to("pass_guard")
	check(step("off_the_map") == "monkeys", "the seal opens the road")
	await go(ts(0.0, 262.0), 10.5)
	check(await until(func() -> bool: return two._apes.size() >= 5, 8.0), "something is wrong with the monkeys (%d)" % two._apes.size())
	check(two._apes.all(func(a: Creature) -> bool: return a.blighted), "crystal grows out of them")
	for k in 12:
		for a: Variant in two._apes:
			if is_instance_valid(a) and a.alive():
				a.take_hit(60.0, p.global_position)
		await wait(0.1)
	check(await until(func() -> bool: return st.has_flag("pass_clear"), 5.0), "the pass is clear")
	await go(ts(-3.0, 135.0), 11.0)
	p.global_position = ts(-3.0, 126.0) + Vector3.UP * 0.2
	check(await play_until(func() -> bool: return st.has_flag("tsukimi_seen"), 60.0), "and there it is")
	check(said("Who takes a thing like that off a map"), "a lake, and willows")
	await go(ts(-41.0, 42.5), 12.0)
	check(await until(func() -> bool: return ["natsu", "goro", "hana", "riku", "sayo"].all(func(i: String) -> bool: return two.cast.has(i)), 8.0), "five people live here")
	await talk_to("natsu")
	check(step("off_the_map") == "scraps" and said("I know you know"), "she knows Kaizen")
	for n in two.roosts.nests:
		await go(n.at + Vector3(0, 0, 16), 12.5)
		p.global_position = n.at + Vector3(0, 0.3, 9)
		p.global_position.y = world.data.height(p.global_position.x, p.global_position.z) + 0.3
		check(await until(func() -> bool: return n.birds.size() == (n.def.who as Array).size(), 8.0), "nest %s: %d of them mind it" % [n.def.id, n.birds.size()])
		check(await until(func() -> bool: return n.birds.any(func(b: Variant) -> bool: return is_instance_valid(b) and b.state in ["waking", "fight", "strike"]), 8.0), "and they are up")
		await wait(1.0)
		await beat(n.birds)
		check(await until(func() -> bool: return n.ask != null and n.ask.enabled, 4.0), "when they are down, your hand goes in")
		if n.ask:
			p.global_position = n.at + Vector3(1.4, 0.4, 0)
			n.ask.use()
		check(st.has_flag("scrap_" + n.def.id), "a piece with %s on it" % n.def.letter)
		await play_until(func() -> bool: return not story.in_dialogue(), 10.0)
	check(st.count("name_scrap") == 4, "four pieces")
	check(await play_until(func() -> bool: return st.has_flag("scraps_told") and two.scene == "" and step("off_the_map") == "read", 25.0), "T, E, R, U")
	await go(ts(-41.0, 42.5), 14.0)
	await talk_to("natsu")
	check(two.done("off_the_map") and said("It means a light"), "it means a light")


# ---------- 4 ----------

func _first_and_last() -> void:
	print("--- First and Last")
	check(await until(func() -> bool: return step("first_and_last") == "stair", 6.0), "up the stair")
	var g := LionGate.instance
	await go(ts(22.0, -80.0), 10.0)
	check(await until(func() -> bool: return g.is_streamed_in(), 20.0), "two lions of old stone")
	p.global_position = ts(22.0, -97.0) + Vector3.UP * 0.3
	p.global_position.y = g.middle.y + 0.3
	check(await play_until(func() -> bool: return st.has_flag("lions_greeted"), 60.0), "one at a time, face to face")
	check(await until(func() -> bool: return g.phase == "duel", 15.0), "First comes down and bows (%s)" % g.phase)
	await wait(1.0)
	for k in 200:
		if g.phase not in ["duel"]:
			break
		var f := g.first.global_position - g.first.global_transform.basis.z * 3.0
		g.first.take_hit(60.0, f)
		await physics_frame
	check(await until(func() -> bool: return g.last.mode in ["stalk", "attack", "leap"], 12.0), "and Last doesn't wait to be asked")
	check(await until(func() -> bool: return g.phase == "side", 25.0), "First gets up, and not against you (%s)" % g.phase)
	for k in 900:
		if st.has_flag("lions_free"):
			break
		g.last.take_hit(60.0, p.global_position)
		await physics_frame
	check(await until(func() -> bool: return st.has_flag("lions_free") and step("first_and_last") == "hollow", 5.0), "it has gone out of him (%s)" % step("first_and_last"))
	check(await play_until(func() -> bool: return g.phase == "peace" and two.scene == "" and said("helping his brother home"), 40.0), "somebody helped his brother home")
	var hall := thing("Look into the hollow", 30.0)
	check(hall != null, "there is a hollow behind the altar")
	if hall:
		p.global_position = hall.global_position + Vector3(0.6, 0.3, 0.6)
		hall.use()
		await play_until(func() -> bool: return not story.in_dialogue() and step("first_and_last") == "step", 30.0)
	p.global_position = g.middle + Vector3.UP * 0.3
	check(await play_until(func() -> bool: return "h_step" in st.skills, 40.0), "First has something to show you")
	var t0 := Time.get_ticks_msec()
	var steps := 0
	while not st.has_flag("phantom_learned") and Time.get_ticks_msec() - t0 < 90000:
		if p.oath.wanted and g.first.mode == "leap" and g.first.mt > 0.5 and p.swing < 0:
			p.oath_pressed = true
			steps += 1
			await until(func() -> bool: return p.swing >= 0, 0.5)
			await wait(1.0)
		await process_frame      # (whatever is so, time has to go by)
		await play_until(func() -> bool: return p.oath.wanted or st.has_flag("phantom_learned"), 0.3)
	check(st.has_flag("phantom_learned"), "you stop being where they think you are (%d steps)" % steps)
	check(two.done("first_and_last"), "First and Last is done")


# ---------- 5 ----------

func _nightfall() -> void:
	print("--- Nightfall")
	check(await until(func() -> bool: return step("nightfall") == "shiori", 6.0), "the bell of the keep")
	await go(hk(1.0, 47.0), 15.0)
	await talk_to("shiori")
	check(step("nightfall") == "hisato" and said("Four pieces of a name"), "four pieces of a name, and four lanterns")
	await wait(0.6)
	var top: Dictionary = two._spot_named("keep_top")
	await go(hk(0.0, 62.0), 16.0)
	check(await until(func() -> bool: return two.cast.has("hisato"), 6.0), "the old lord is up there")
	p.global_position = top.at + Vector3(0.9, 0.2, 0.9)
	await wait(1.0)
	var him: Villager = two.who("hisato")
	check(absf(him.global_position.y - top.at.y) < 0.3, "at the top of his keep (%.1f, %.1f)" % [him.global_position.y, top.at.y])
	check(two._hundred != null, "with a hundred lamps")
	check(Ronin.with_us() and absf(Ronin.ronin.v.global_position.y - top.at.y) < 0.5 and Ronin.ronin.v.global_position.distance_to(top.at) < 4.0, "Kaizen has come up too")
	await talk_to("hisato")
	check(st.has_flag("hisato_heard") and said("You had a storehouse"), "he sold the rice in the spring, at sixty")
	await go(hk(0.0, -57.0), 17.0)
	check(await until(func() -> bool: return two._waits.enabled and two._waits.label == "Wait for midnight", 4.0), "wait for midnight")
	two._waits.use()
	check(await play_until(func() -> bool: return two.scene == "nightfall", 25.0), "midnight (%.1f h)" % world.sky.time_of_day)
	check(await play_until(func() -> bool: return two.night.stage == "dark", 80.0), "he comes down the street, and the lamps go out")
	var n := two.night
	check(two.in_town(n.kage.global_position).z < -44.0, "as far as the square (%.0f)" % two.in_town(n.kage.global_position).z)
	var k: Kage = n.kage
	check(n.title() == "_ _ _ _ KAGE", "the name over the fight: %s" % n.title())
	var was := k.health
	k.take_hit(100.0, p.global_position)
	if k.state in ["sink", "under", "rise"]:
		await until(func() -> bool: return k.state == "fight", 5.0)
		k.take_hit(100.0, p.global_position)
	check(k.health > was - 45.0, "a blade goes through him like smoke (%.0f of %.0f)" % [k.health, was])
	var under := [0]
	k.went_under.connect(func() -> void: under[0] += 1)
	for i in 4:
		p.global_position = n.lanterns[i].at + (hk(0, -56) - n.lanterns[i].at).normalized() * 1.4 + Vector3.UP * 0.2
		await wait(0.2)
		var t0 := Time.get_ticks_msec()
		while not n.lanterns[i].lit and Time.get_ticks_msec() - t0 < 20000:
			if n._hand < 0:
				(n.lanterns[i].ask as Interactable).use()
			await wait(0.1)
		check(n.lanterns[i].lit, "%s burns: %s" % ["TERU"[i], n.title()])
	check(k.solid > 0.4, "and he is solid (%.2f)" % k.solid)
	Engine.time_scale = 2.0
	await wait(12.0)
	check(under[0] > 0 or n.burning() < 4, "he steps through the dark while there is any (%d), and puts lanterns out (%d burn)" % [under[0], n.burning()])
	Engine.time_scale = 1.0
	var t1 := Time.get_ticks_msec()
	while n.stage == "dark" and Time.get_ticks_msec() - t1 < 30000:
		if k.is_hostile_to_player():
			k.take_hit(120.0, p.global_position)
		await physics_frame
	check(await play_until(func() -> bool: return n.stage == "thousand", 10.0), "One Thousand Shadows")
	check(await play_until(func() -> bool: return n._up().size() >= 2, 30.0), "he puts the moon out (%.2f), and there are a good many of him" % world.sky.moon_left)
	check(n._up().all(func(c: Kage) -> bool: return c.copy), "shadows")
	n.light(0)
	await wait(0.3)
	var left := n.left + n._up().size()
	check(left < 6, "a lantern burns one of them away (%d left)" % left)
	var t2 := Time.get_ticks_msec()
	while n.stage == "thousand" and Time.get_ticks_msec() - t2 < 60000 and (n.left > 0 or not n._up().is_empty()):
		for c: Kage in n._up():
			if c.is_hostile_to_player():
				c.take_hit(80.0, p.global_position)
		await wait(0.1)
	check(await play_until(func() -> bool: return n.stage == "whole", 60.0), "Kaizen calls him by his whole name")
	check(said("TERUKAGE!") and n.title() == "TERUKAGE", "TERUKAGE")
	check(k.whole and is_equal_approx(k.solid, 1.0), "one shadow, like anybody else")
	while is_instance_valid(k) and n.stage == "whole" and k.state != "spent":
		if k.is_hostile_to_player():
			k.take_hit(90.0, p.global_position)
		await physics_frame
	var off := [INF]
	check(await play_until(func() -> bool:
		if said("I've got a shadow") and off[0] == INF and two.cast.has("kage"):
			off[0] = two.who("kage").global_position.distance_to(hk(2.6, -57.6))
		return st.has_flag("kage_beaten"), 60.0), "it is over, and he isn't dead")
	check(said("I've got a shadow"), "just the one")
	check(off[0] < 1.0, "he sits by it (%.1f)" % off[0])
	check(await until(func() -> bool: return two.scene == "" and not p.in_conversation, 8.0), "first light (%.1f h)" % world.sky.time_of_day)


# ---------- 6 ----------

func _one_line() -> void:
	print("--- One Line")
	check(await until(func() -> bool: return step("one_line") == "hear", 6.0), "whose name goes in the book")
	await go(hk(1.4, -53.5))
	check(await until(func() -> bool: return two._brush != null and two._brush.enabled, 6.0), "the brush is ready")
	check(await until(func() -> bool: return two.cast.has("kage") and two.cast.has("natsu") and two.cast.has("shiori"), 6.0), "Kage, and Natsu, who walked")
	check(await until(func() -> bool: return two.who("natsu").global_position.distance_to(hk(0, -56)) < 40.0, 8.0), "she is really there (%.0f m, %s, asleep %s)" % [two.who("natsu").global_position.distance_to(hk(0, -56)), two.cast["natsu"].post, two._asleep(two.who("natsu"))])
	await talk_to("kage")
	check(said("He hadn't got one"), "the man with the lantern had no shadow")
	await talk_to("kaizen")
	check(said("I'd choose wrong"), "Kaizen won't help you with it")
	await talk_to("natsu")
	check(st.flags.get("honour", "") == "", "nothing is written yet")
	two._brush.use()
	check(await play_until(func() -> bool: return st.flags.get("honour", "") != "", 60.0, ["TSUKIMI"]), "you write")
	check(st.flags.get("honour", "") == "tsukimi", "TSUKIMI (%s)" % st.flags.get("honour", ""))
	check(await until(func() -> bool: return step("one_line") == "isolde" and two.scene == "", 12.0), "and it is so")
	check(not story.by_id["hk_ume"].hiding, "Ume sells cloth")
	check(is_equal_approx(ActTwo.roads(st, hk(0, 0)), 1.7) and is_equal_approx(ActTwo.price(st, "hanakawa"), 1.0), "more robbers on the eastern roads, and the shops as always")
	check("h_counter" in st.skills, "what was in the stone is on your arm")
	check(await until(func() -> bool: return two.cast.has("isolde"), 8.0), "she is still sweeping")
	var her: Villager = two.who("isolde")
	await go(her.global_position + Vector3(2.2, 0, 2.2), 9.0)
	check(await play_until(func() -> bool: return st.has_flag("isolde_home"), 80.0), "Elara Fenn. What have you done to your hair?")
	await talk_to("hk_genta")
	check(two.done("one_line") and st.has_flag("act2_done"), "a boy with no shoes on, nine bowls")
	check(await until(func() -> bool: return two.cast.has("tatsuo"), 10.0), "and Tatsuo's kettle is still on")
	check(Reputation.instance.value("hanakawa") > 0 and st.reputation == 0, "it is in Hanakawa that they talk about you (%s, %d)" % [Reputation.instance.tier("hanakawa"), Reputation.instance.value("hanakawa")])
