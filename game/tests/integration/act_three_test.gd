extends "res://tests/integration/act_base.gd"
## Act 3, "Pride", from the golden caravan to who pays, in the real world, as you would play it: every conversation is
## tapped through, every scene is played out, and every fight is won.
## (What can go wrong, and the other endings: act_three_ends_test.gd.)
## Run: godot --headless --path game -s res://tests/integration/act_three_test.gd [-- from=court]

const ONE := ["the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt", "the_iron_crown", "who_wears_it"]
const TWO := ["no_such_person", "straw_hat", "off_the_map", "first_and_last", "nightfall", "one_line"]
const THREE := ["eleven_silver", "dont_mention", "barefoot_boy", "drivers_seat", "the_auction", "who_pays"]

var three: ActThree


func _init() -> void:
	await begin("act three")
	three = ActThree.instance
	check(three != null, "the third act is there")
	_east_and_west_are_settled()
	await play_parts()
	finish()


func play_parts() -> void:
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
		skip_three(parts.keys().find(from))
	else:
		q._starters()
	var on := from == ""
	for k: String in parts:
		on = on or k == from
		if on:
			await parts[k].call()
		if k == to:
			break


func _parts() -> Dictionary:
	return {"silver": _eleven_silver, "court": _dont_mention, "boy": _barefoot_boy, "bearer": _drivers_seat, "auction": _the_auction, "pays": _who_pays}


## Acts 1 and 2 are behind you, and Elara and Kaizen are with you.
func _east_and_west_are_settled() -> void:
	for id: String in ONE + TWO:
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	for f in ["companion_ready", "roll_called", "the_word", "odran_beaten", "law_taken", "crown_settled", "act1_done", "isolde_found", "ronin_met", "ronin_fought", "ume_taken",
			"pass_open", "pass_clear", "tsukimi_seen", "natsu_met", "scraps_all", "scraps_told", "name_read", "lions_greeted", "lions_free", "phantom_learned", "hisato_heard", "nightfall_begun", "kage_beaten", "kage_heard", "act2_done"]:
		st.set_flag(f)
	st.flags["crown"] = "maelis"
	st.flags["honour"] = "terukage"
	st.flags["kaizen_asked"] = "together"
	RegionStore.put("eastern_isles", "gate.free", true)
	Companion.instance.join(true)
	st.flags["ronin"] = "with"
	Ronin.ronin._sync()
	for s in ["o_guard", "o_binding", "h_step", "h_counter"]:
		Skills.grant(st, s)
	st.oath_power = "oathguard"
	while st.level < 13:
		st.add_xp(st.xp_for_next() - st.xp)
	st.changed.emit()


## Everything before part n of this act is behind you too.
func skip_three(n: int) -> void:
	for id: String in THREE.slice(0, n):
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	if n > 0:
		for f in ["caravan_seen", "twins_met", "camp_sat", "camp"]:
			st.set_flag(f)
		st.flags["osei"] = "with"
		st.flags["asare"] = "with"
		st.flags["ronin"] = "camp"
		st.flags["companion"] = "camp"
		Camp.instance._build(true)
		for id: String in Companion.all:
			Companion.of(id)._sync()
	if n > 1:
		for f in ["court_seen", "tea_had", "ila_met", "sparrow_free"]:
			st.set_flag(f)
	if n > 2:
		for f in ["twins_come", "rim_seen", "boy_struck", "boy_met", "scar_told"]:
			st.set_flag(f)
	if n > 3:
		for f in ["bearer_top", "bearer_down", "touch_learned", "paid_beaten"]:
			st.set_flag(f)
		Skills.grant(st, "p_touch", true)
	if n > 4:
		for f in ["auction_begun", "soneri_beaten"]:
			st.set_flag(f)
	st.changed.emit()
	q._starters()


func on(plan: String, x: float, y: float) -> Vector3:
	return three.on_plan(plan, x, y)


func thing(label: String, r := 6.0) -> Interactable:
	for n in get_nodes_in_group("interactables"):
		if n is Interactable and n.label == label and n.enabled and n.global_position.distance_to(p.global_position) < r:
			return n
	return null


## Waits until somebody of the act stands where the quests want them, and goes there.
func meet(id: String, hour := -1.0) -> void:
	check(await until(func() -> bool: return story.by_id.has(id), 10.0), "%s is there" % id)
	if story.by_id.has(id):
		await go(story.by_id[id].global_position + Vector3(1.4, 0, 1.4), hour)
		await talk_to(id)


func where() -> String:
	return "scene '%s', step %s" % [three.scene, THREE.map(func(id: String) -> String: return step(id))]


# ---------- 1 ----------

func _eleven_silver() -> void:
	print("--- Eleven Silver")
	check(await until(func() -> bool: return q.is_active("eleven_silver"), 6.0), "the act begins of itself")
	await go(ground(752.0, 330.0), 16.4)
	check(await until(func() -> bool: return three.caravan != null, 5.0), "something shines on the road")
	p.respawn(ground(730.0, 297.0) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return st.has_flag("caravan_seen"), 40.0), "a caravan, in gold (%s)" % where())
	for g: Dictionary in q.goals_of(q.current_step("eleven_silver")):
		p.global_position = Vector3(g.pos[0] + 0.8, world.data.height(g.pos[0] + 0.8, g.pos[1]) + 0.1, g.pos[1])
		await wait(0.3)
		var i := thing("Read the tag", 3.0)
		check(i != null, g.text)
		if i:
			i.use()
			await play_until(func() -> bool: return not story.in_dialogue(), 20.0)
	check(await play_until(func() -> bool: return st.has_flag("twins_met"), 60.0, ["dog"]), "two men with a gun, and a question (%s)" % where())
	check(said("That's a good question"), "you asked about the dog")
	check(await until(func() -> bool: return Companion.of("osei").on and Companion.of("asare").on, 3.0), "and they come along")
	check(is_instance_valid(Companion.of("osei").v) and is_instance_valid(Companion.of("asare").v), "both of them")
	await go(on("camp", 0.4, -5.0), 17.5)
	check(await play_until(func() -> bool: return st.has_flag("camp_sat"), 60.0), "the fire by the dry river (%s)" % where())
	check(await play_until(func() -> bool: return Camp.instance.panel != null, 20.0), "who comes along? you are asked")
	await wait(0.6)
	if Camp.instance.panel:
		Camp.instance.panel.chosen = ["osei", "asare"]
		Camp.instance.panel._finish()
	await wait(0.5)
	check(Companion.of("elara").at_camp and Companion.of("osei").on, "the twins come, Elara stays by the fire")
	check(three.done("eleven_silver"), "Eleven Silver is done")


# ---------- 2 ----------

func _dont_mention() -> void:
	print("--- Don't Mention the King")
	check(await until(func() -> bool: return step("dont_mention") == "gate", 6.0), "ask at the gate")
	await go(on("fort", 2.0, 92.0), 9.0)
	await meet("kg_havildar")
	check(step("dont_mention") == "court", "he slept very well (%s)" % step("dont_mention"))
	await go(on("fort", 0.0, -16.6))
	check(await play_until(func() -> bool: return st.has_flag("court_seen"), 60.0), "a king in gold, and a court that bows (%s)" % where())
	check(three.who("veer") != null and Gilded.is_gold(three.who("veer").body), "he is gold")
	await go(on("fort", -39.0, 36.0), 10.5)
	check(await play_until(func() -> bool: return st.has_flag("tea_had"), 60.0), "tea with the treasurer (%s)" % where())
	await talk_to("ila")
	check(step("dont_mention") == "zeenat", "somebody has got hold of your sleeve")
	await go(on("foundry", 0.0, 4.0))
	await meet("zeenat")
	check(step("dont_mention") == "sparrow", "Zeenat has a sparrow")
	check(await until(func() -> bool: return three._sparrow.enabled, 3.0), "there is a fire")
	p.respawn(on("foundry", 1.6, 0.4) + Vector3.UP * 0.2)
	await wait(0.3)
	three._sparrow.use()
	check(await play_until(func() -> bool: return st.has_flag("sparrow_free"), 40.0), "it flies (%s)" % where())
	check(await until(func() -> bool: return three.done("dont_mention"), 3.0), "Don't Mention the King is done")


# ---------- 3 ----------

func _barefoot_boy() -> void:
	print("--- The Barefoot Boy")
	Companion.of("asare").settle(true)
	Companion.of("elara").join(true)
	check(await until(func() -> bool: return step("barefoot_boy") == "prints", 6.0), "footprints")
	# As it was played on 28 Dec: Elara and Asare chosen, Osei left asleep by the fire, far away.
	Camp.instance.take(["elara", "asare"])
	await go(ground(735.0, -118.0), 10.0)
	var four := ["elara", "kaizen", "osei", "asare"]
	check(await until(func() -> bool: return four.all(func(id: String) -> bool: return Companion.of(id).on), 6.0), "all of them come for this one")
	check(await until(func() -> bool: return four.all(func(id: String) -> bool: return Companion.of(id).v.global_position.distance_to(p.global_position) < 20.0 and not Companion.of(id).v.body.is_asleep()), 15.0), "and they are here, on their feet %s" % [four.map(func(id: String) -> int: return int(Companion.of(id).v.global_position.distance_to(p.global_position)))])
	Camp.instance.choose()
	check(Camp.instance.panel == null and Companion.party().size() == 4, "nobody can be left behind")
	check(await until(func() -> bool: return three._tracks != null, 5.0), "bare feet, in dead sand")
	var g: Dictionary = q.goals_of(q.current_step("barefoot_boy"))[0]
	print("   ", g)
	await go(ground(g.pos[0] + 0.8, g.pos[1]))
	for n in get_nodes_in_group("interactables"):
		if n is Interactable and n.enabled and n.global_position.distance_to(p.global_position) < 4.0:
			n.use()
			break
	await play_until(func() -> bool: return step("barefoot_boy") == "rim", 20.0)
	check(step("barefoot_boy") == "rim", "Asare knows them")
	await go(on("jharna", -22.5, -1.2))
	check(await play_until(func() -> bool: return said("on the last step, sits"), 40.0), "the rim")
	var boy: Villager = three.who("boy")
	check(boy != null and boy.body.is_visible_in_tree() and not boy.body.is_asleep() and boy.global_position.distance_to(three._spot_named("last_step").at) < 1.0, "there he sits (%s)" % str([boy.body.is_visible_in_tree(), boy.body.is_asleep(), boy.global_position - three._spot_named("last_step").at, boy.hiding, boy.process_mode] if boy else ["nobody"]))
	check(await play_until(func() -> bool: return st.has_flag("rim_seen"), 50.0), "somebody is sitting at the bottom of the well (%s)" % where())
	await go(on("jharna", -1.0, 0.5))
	check(await play_until(func() -> bool: return three.scene == "boy", 25.0), "down there")
	await wait(0.3)
	check(four.all(func(id: String) -> bool: return Companion.of(id).v.global_position.distance_to(p.global_position) < 6.0 and Companion.of(id).v.body.is_visible_in_tree()), "everybody is there for it")
	check(await play_until(func() -> bool: return three.who("boy") != null and three.who("boy").body.outfit.get("marked", "") == "vaelith_child_shot", 90.0), "the shot hits him")
	check(three.who("boy") != null and three.who("boy").body.is_visible_in_tree(), "and you see it")
	check(await play_until(func() -> bool: return said("That was rude"), 40.0) and three.who("boy").body.outfit.get("marked", "") == "vaelith_child_shot", "he is behind you, with the hole in his forehead")
	check(await play_until(func() -> bool: return st.has_flag("boy_met"), 120.0), "the boy (%s)" % where())
	check(said("light") or said("standing"), "he says what he says")
	check(three.who("boy") == null, "and he is gone")
	check(str(Companion.of("osei").v.body.outfit.get("marked", "")) == "osei_scar", "Osei has it across the face")
	var gunner: ExplorerBody = Companion.of("osei").v.body
	gunner.set_gun_drawn(true)
	check(is_instance_valid(gunner.gun_hip) and gunner.gun_hand.visible and not gunner.gun_hip.visible, "and one gun: in his hands, not on his back as well")
	gunner.set_gun_drawn(false)
	check(gunner.gun_hip.visible and not gunner.gun_hand.visible, "and slung again")
	await go(on("camp", 0.4, -5.0))
	check(await play_until(func() -> bool: return st.has_flag("scar_told"), 60.0), "by the fire, Aldric has opinions (%s)" % where())
	check(await until(func() -> bool: return three.done("barefoot_boy"), 3.0), "The Barefoot Boy is done")
	check(await play_until(func() -> bool: return Camp.instance.panel != null, 12.0), "and now it is two again: who comes along?")
	if Camp.instance.panel:
		Camp.instance.panel.chosen = ["osei", "asare"]
		Camp.instance.panel._finish()
	await wait(0.4)
	check(Companion.party().size() == 2 and not p.in_conversation, "off you go")


# ---------- 4 ----------

func _drivers_seat() -> void:
	print("--- The Driver's Seat")
	check(await until(func() -> bool: return step("drivers_seat") == "ila", 6.0), "Ila reads")
	await go(on("fort", 2.4, 6.0), 9.0)
	await meet("ila")
	check(step("drivers_seat") == "climb", "where would you sit?")
	var b := three.bearer()
	await go(b.global_position + Vector3(9, 0, 0))
	p.global_position = b.spot("terrace") + Vector3.UP * 0.3
	check(await until(func() -> bool: return st.has_flag("bearer_top"), 6.0), "up there, while it walks")
	p.global_position = b.spot("driver") + Vector3.UP * 0.4
	await wait(0.5)
	var s: Interactable = null
	for n in get_nodes_in_group("interactables"):
		if n is Interactable and n.enabled and n.global_position.distance_to(b.spot("driver")) < 2.2:
			s = n
	check(s != null, "there is a second seat")
	if s:
		s.use()
	check(await play_until(func() -> bool: return st.has_flag("touch_learned"), 60.0), "it kneels, and gives you Golden Touch (%s, low %.2f)" % [where(), b._low])
	check("p_touch" in st.skills and st.oath_power == "golden_touch", "the power is on your arm")
	p.stand_up()
	await go(ground(b.global_position.x + 16.0, b.global_position.z + 4.0))
	check(await until(func() -> bool: return three._men.size() > 0, 8.0), "Soneri has sent his men (%d)" % three._men.size())
	if three._men.is_empty():
		return
	var m: Paid = three._men[0]
	m.take_hit(60.0, p.global_position)
	check(m.alive() and m.health > m.max_health * 0.9, "a blade does nothing to them (%.0f of %.0f)" % [m.health, m.max_health])
	check(await until(func() -> bool: return three._men.any(func(e: Paid) -> bool: return e.global_position.distance_to(p.global_position) < 3.0), 25.0), "they come to you")
	await wait(0.1)
	var men: Array = three._men.duplicate()
	for e: Paid in men:
		p.oath.gild(e)
		check(p.oath.is_brittle(e), "Golden Touch makes him brittle")
		await wait(0.3 if e == men[0] else 0.01)
		for k in 12:
			if e.alive():
				e.take_hit(30.0, p.global_position)
			await physics_frame
		check(e.state == "free" and not Gilded.is_gold(e.body), "and the gold comes off him")
	check(await play_until(func() -> bool: return st.has_flag("paid_beaten") and three.scene == "", 20.0), "all of them have themselves back (%s)" % where())
	check(await until(func() -> bool: return three.done("drivers_seat"), 3.0), "The Driver's Seat is done")


# ---------- 5 ----------

func _the_auction() -> void:
	print("--- The Auction")
	check(await until(func() -> bool: return step("the_auction") == "zeenat", 6.0), "tell Zeenat")
	await go(on("foundry", 0.0, 4.0), 9.0)
	await meet("zeenat")
	check(step("the_auction") == "guests", "eight fires that nobody needs (%s)" % step("the_auction"))
	await go(on("court", 1.0, 0.5), 9.6)
	check(await until(func() -> bool: return three.court != null and three._waits.enabled, 8.0), "you can wait for noon")
	three._waits.use()
	check(await play_until(func() -> bool: return three._noon(), 20.0, ["Wait"]), "noon (%.1f h)" % world.sky.time_of_day)
	await play_until(func() -> bool: return three.scene == "", 5.0)
	for id in ["bid_west", "bid_east", "bid_sea", "bid_south"]:
		check(await until(func() -> bool: return story.by_id.has(id), 6.0), "%s has come" % id)
	p.global_position = on("court", 0.4, 5.6) + Vector3.UP * 0.1
	check(await play_until(func() -> bool: return st.has_flag("auction_begun"), 120.0), "the auction (%s)" % where())
	check(said("ELEVEN") or said("Eleven"), "eleven silver")
	check(await play_until(func() -> bool: return three.fight.on, 40.0), "and he is in his gold (%s)" % where())
	await fight_him()
	check(await play_until(func() -> bool: return st.has_flag("soneri_beaten"), 60.0), "an old man with a receipt (%s)" % where())
	check(said("Boy, seven years, sound"), "he reads it to you")
	check(await until(func() -> bool: return three.done("the_auction"), 3.0), "The Auction is done")


func fight_him() -> void:
	var f := three.fight
	var m := f.man
	check(three.bar().size() == 2, "how he is doing stands over it")
	await wait(1.0)
	check(three.scene == "" and f.on, "and nobody interrupts it")
	var was := m.health
	m.take_hit(100.0, p.global_position)
	check(was - m.health < 8.0, "his gold turns the blade (%.1f)" % (was - m.health))
	m._grasp_t = 99.0
	m._prison_t = 99.0
	# He reaches: with nothing between you, you go to him.
	var c := three.court
	var mid := c.place(0.0, 9.0)
	m.global_position = mid
	p.global_position = c.place(0.0, 17.0)
	m._reach_out()
	var d0 := p.global_position.distance_to(m.global_position)
	await wait(1.9)
	check(m.state == "grasp", "he reaches")
	await until(func() -> bool: return m.state != "grasp", 6.0)
	check(p.global_position.distance_to(m.global_position) < d0 - 3.0, "loose things go to him, and so do you (%.1f to %.1f)" % [d0, p.global_position.distance_to(m.global_position)])
	# With a fire between you, that goes instead.
	for i in 4:
		m._grasp_t = 99.0
		m._prison_t = 99.0
		m.hot_t = 0.0
		m.state = "fight"
		var k := c.fires.find_custom(func(b: Dictionary) -> bool: return b.lit)
		if k < 0:
			check(false, "there is a fire left")
			break
		var at: Vector3 = c.fires[k].node.global_position
		var out := (at - c.place(0, 0)) * Vector3(1, 0, 1)
		m.global_position = at - out.normalized() * 6.0
		p.global_position = at + out.normalized() * 1.6
		m._reach_out()
		check(await until(func() -> bool: return m.off == i + 1, 6.0), "he pulls a fire onto himself (%d)" % (i + 1))
		check(m.hot(), "and he is hot")
		await wait(1.2)
		check(m._gold[Midas.PIECES[i]].visible == false and m._coat[Midas.PIECES[i]].visible, "a piece comes off: %s" % Midas.PIECES[i])
		if i == 1:
			await _the_floor(f, m)
		elif i == 2:
			await _the_cage(f, m)
			f._buy_in = -1.0
		if i < 3:
			m.take_hit(9999.0, p.global_position)
			check(m.health >= m.max_health * (0.74 - 0.25 * i), "no more than a quarter of him goes with it (%.2f)" % (m.health / m.max_health))
	m.take_hit(9999.0, p.global_position)
	check(await until(func() -> bool: return not f.on, 3.0), "and then there is nothing left of it")


func _the_floor(f: MidasFight, m: Midas) -> void:
	f._buy_in = 0.05
	m.state = "fight"
	check(await until(func() -> bool: return m.state == "buy", 4.0), "he buys the floor")
	check(await until(func() -> bool: return not f._patches.is_empty(), 4.0), "a patch at a time")
	hale = false
	p.health = p.max_health
	check(await until(func() -> bool: return p.health < p.max_health, 6.0), "and it costs you to stand on it")
	hale = true
	f._buy_t = 0.1
	check(await until(func() -> bool: return m.state != "buy", 3.0), "until he has had enough")
	m.hot_t = 5.0


func _the_cage(f: MidasFight, m: Midas) -> void:
	f._lay_ring()
	check(await until(func() -> bool: return is_instance_valid(f._cage), 4.0), "a cage round you")
	await wait(0.6)
	p.oath.free_from_gold.emit()
	check(not is_instance_valid(f._cage), "Golden Touch breaks it")
	await wait(0.2)
	f._lay_ring()
	await wait(0.2)
	p.global_position += Vector3(0, 0, 0.1)
	var t0 := Time.get_ticks_msec()
	while f._ring_t >= 0.0 and Time.get_ticks_msec() - t0 < 4000:
		if f._ring_t > float(f.cfg.prison.follow):
			p.global_position = f._ring_at + Vector3(4.0, 0.1, 0)
		await physics_frame
	check(not is_instance_valid(f._cage), "out of the ring in time, and there is none")
	m.hot_t = 5.0


# ---------- 6 ----------

func answer() -> String:
	return "I do."


func _who_pays() -> void:
	print("--- Who Pays?")
	check(await until(func() -> bool: return step("who_pays") == "hall", 6.0), "the treasury")
	await go(on("court", 0.0, 14.0), 12.8)
	check(await until(func() -> bool: return three.court != null and three.court.hoard != null, 8.0), "three hundred of them")
	p.global_position = on("court", 0.4, 21.0) + Vector3.UP * 0.1
	check(await play_until(func() -> bool: return st.has_flag("hall_seen"), 60.0), "in rows, like people at a play (%s)" % where())
	await go(on("court", 0.0, 6.0))
	await meet("soneri")
	check(said("Eleven silver. There was a drought."), "you hear him")
	st.coins = 1000
	p.global_position = on("court", 0.4, 4.4) + Vector3.UP * 0.1
	check(await until(func() -> bool: return three._step_up.enabled, 5.0), "say who pays")
	three._step_up.use()
	check(await play_until(func() -> bool: return st.has_flag("pride_done"), 90.0, [answer()]), "it is said (%s)" % where())
	await after_it()
	await go(on("fort", 1.0, -9.0), 9.0)
	await meet("veer")
	check(not Gilded.is_gold(story.by_id["veer"].body), "the king is a man again")
	check(step("who_pays") == "letter", "and he has talked to you (%s)" % step("who_pays"))
	await go(on("camp", 0.4, -5.0))
	check(await play_until(func() -> bool: return st.has_flag("act3_letter"), 60.0), "a letter from Kwaeso (%s)" % where())
	check(await until(func() -> bool: return three.done("who_pays") and st.has_flag("act3_done"), 5.0), "the end of Act Three")


func after_it() -> void:
	check(str(st.flags.pride) == "you", "you pay")
	check(await until(func() -> bool: return three.scene == "", 12.0), "and it is morning (%s)" % where())
	check(st.coins >= 500 and st.coins < 1000, "half of what you have (%d)" % st.coins)
	check(p.body.gold_hand and p.body.has_meta("golden_hand"), "a hand of gold")
	check(is_equal_approx(ActThree.price(st, "kesargarh"), 1.0) and ActThree.roads(st, ground(700, 200)) < 1.0, "the shops are as they were, the roads are quieter")
	check("p_avarice" in st.skills, "what was in the stone is on your arm")
