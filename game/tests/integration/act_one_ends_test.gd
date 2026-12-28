extends "res://tests/integration/act_base.gd"
## What can go wrong in the second half of Act 1, and the endings that act_one_test.gd does not
## take: a word said too late, walking off in the middle of a scene, dying and loading in the
## fight, a soldier struck down on his knees, Elara sent home, the knights who still stand by
## the roads, somebody left behind on the way, and the crown for Lord Odran, for nobody, and for Maelis without asking her.
## Run: godot --headless --path game -s res://tests/integration/act_one_ends_test.gd [-- only=fight]


func _init() -> void:
	await begin("ends")
	var parts := {"behind": _left_behind, "lesson": _too_late, "roll": _walked_off, "soldier": _on_his_knees, "road": _by_the_road, "fight": _died_and_loaded, "ends": _other_endings}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			for k: String in parts.keys():
				if k != a.trim_prefix("only="):
					parts.erase(k)
	for k: String in parts:
		await parts[k].call()
	finish()


## The story at this step of this quest, with everything before it done.
func at(quest: String, step_id: String) -> void:
	var ids := ["the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt", "the_iron_crown", "who_wears_it"]
	for f in ["valcourt_book", "tax_pay", "marr_turned", "roll_begun", "roll_called", "the_word", "court_entered", "odran_beaten", "law_taken", "crown", "crown_how", "crown_settled", "odran_heard", "act1_done"]:
		st.flags.erase(f)
	for id in ids:
		q.q.erase(id)
	_skip_to(ids.find(quest))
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
	await wait(0.6)


## After a load everything is a new object.
func again() -> void:
	p = world.player
	q = world.quests
	st = world.state


## You promise Maelis what she asks and are gone over the map before she can take a step: far from
## you people have no body, and she used to stay behind on her hill for good.
func _left_behind() -> void:
	print("--- Left behind")
	await at("the_falconer", "maelis")
	await go(act.mews.spot(3.6, 7.4), 10.0)
	check(await until(func() -> bool: return act.cast.has("maelis") and act.who("maelis").global_position.distance_to(act.mews.middle) < 12.0 and not act.who("maelis").body.is_asleep(), 12.0), "she is at the mews")
	var her := act.who("maelis")
	turn_to(her.global_position)
	await wait(0.6)
	at("word_from_the_crown", "night")
	p.respawn(LastMuster.instance.spot(4.0, 9.0) + Vector3.UP * 0.2)
	story._cull_villagers()      # (whichever comes first, this or her own next step, is chance)
	check(her.body.is_asleep(), "you are gone before she has set out")
	check(await until(func() -> bool: return act.cast.has("maelis") and act.who("maelis").global_position.distance_to(LastMuster.instance.middle) < 14.0, 15.0), "and still she is at the Last Muster when you get there (%.0f m from it)" % act.who("maelis").global_position.distance_to(LastMuster.instance.middle))
	check(await until(func() -> bool: return not act.who("maelis").body.is_asleep() and act.who("maelis").visible, 5.0), "in the flesh")


func _too_late() -> void:
	print("--- A word said too late")
	await at("the_mark", "lesson")
	await go(HartRing.instance.middle, 9.8)
	check(await play_until(func() -> bool: return st.has_flag("oath_lesson_begun") and not act._wave.is_empty(), 25.0), "the light comes, and you say nothing")
	hale = false
	var hp := p.health
	check(await play_until(func() -> bool: return act._wave.is_empty(), 12.0) and p.health < hp and not p.dead, "it hurts a little (%.0f, then %.0f)" % [hp, p.health])
	hale = true
	await wait(0.5)
	check(world.hud.subtitle.text.begins_with("Aldric"), "he tells you what you did: %s" % world.hud.subtitle.text)
	check(act.scene == "lesson" and not st.has_flag("oathguard_learned"), "and you try again")
	await go(ground(-650.0, -300.0), 9.8)
	check(await until(func() -> bool: return act.scene == "", 12.0) and not p.in_conversation and act._wave.is_empty(), "walk off, and it is over for now")
	heard.clear()
	await go(HartRing.instance.middle, 9.8)
	check(await play_until(func() -> bool: return act.scene == "lesson" and not act._wave.is_empty(), 20.0) and not said("It isn't a weapon"), "come back, and he goes on where he was")
	act.cut()


func _walked_off() -> void:
	print("--- Walking off while she reads")
	await at("word_from_the_crown", "night")
	await go(LastMuster.instance.spot(3.0, 8.0), 21.5)
	check(await play_until(func() -> bool: return st.has_flag("roll_begun") and act.roll.read >= 4, 60.0), "she has read four names")
	var n := act.roll.read
	await go(ground(-615.0, -230.0), 21.5)
	check(await until(func() -> bool: return act.scene == "" and not act.roll.reading, 6.0), "you go away, and she stops")
	check(act.roll.live().is_empty() and not p.in_conversation, "they go back to their places")
	check(step("word_from_the_crown") == "roll" and q.objective_position() != Vector3.INF, "it is still to be done")
	await go(LastMuster.instance.spot(3.0, 8.0), 21.5)
	check(await play_until(func() -> bool: return act.roll.reading, 20.0), "come back, and she begins again")
	check(act.roll.read >= n - 5 and act.roll.read <= n + 1, "a little higher up (%d, she had got to %d)" % [act.roll.read, n])
	await go(ground(-615.0, -230.0), 21.5)
	Companion.instance.leave(true)
	await wait(1.0)
	check(not Companion.with_you(), "Elara is sent home")
	await go(LastMuster.instance.spot(3.0, 32.0), 21.5)
	check(await until(func() -> bool: return Companion.with_you(), 6.0), "and is there all the same when something is about to happen")
	await go(ground(-615.0, -230.0), 21.5)


func _on_his_knees() -> void:
	print("--- A man on his knees")
	await go(ground(-640.0, 60.0), 10.0)
	var was: int = int(st.flags.get("oath", {}).get("score", 0))
	var s := act.recruit("soldier", 0, p.global_position + Vector3(0, 0.1, 3.0), PI, 3)
	var t := act.recruit("soldier", 2, p.global_position + Vector3(2.0, 0.1, 3.0), PI, 4)
	await wait(0.3)
	check(t.woman and t.called == "Agnes Rook", "some of them are women (%s)" % t.called)
	for k in 12:
		s.take_hit(45.0, p.global_position)
	check(s.state == "yield" and s.health > 0.0, "he has had enough")
	s.take_hit(45.0, p.global_position)
	check(s.state == "yield", "a blow already on its way does him no harm")
	await wait(1.8)
	s.take_hit(45.0, p.global_position)
	check(s.state == "dead" and int(st.flags.oath.choices.get("soldiers_killed", 0)) == -1, "strike him now, and you have killed a man on his knees")
	t.release()
	check(t.state == "free" and not t.is_hostile_to_player() and not t.body.sword_hand.visible, "say her name, and the hand opens")
	check(await until(func() -> bool: return not is_instance_valid(t) or t.state == "gone", 8.0), "and she goes home")
	check(int(st.flags.oath.choices.get("soldiers_spared", 0)) == 1 and int(st.flags.oath.score) == was, "both are remembered")
	s.queue_free()


func _by_the_road() -> void:
	print("--- Those who still stand by the roads")
	await at("house_of_valcourt", "plan")
	st.set_flag("blight_loose")
	var m := LastMuster.instance
	var post: Array = BlightScar.config().vigils.posts.north_road
	RegionStore.put("western_crowns", "vigil.north_road", -1)
	await go(ground(post[0] + 34.0, post[1] + 6.0), 22.0)
	check(await until(func() -> bool: return m._vigils.has("north_road"), 6.0), "one of the king's guard still stands by the north road")
	if not m._vigils.has("north_road"):
		return
	var g: Oathless = m._vigils["north_road"]
	p.respawn(g.global_position + Vector3(1.8, 0.1, 1.0))
	await wait(2.0)
	check(g.state == "still", "you have the word, and he lets you come near")
	var ask: Interactable = null
	for n in g.find_children("*", "Interactable", true, false):
		ask = n
	check(ask != null and ask.label == "Give him the word", "you can give it to him")
	if ask:
		ask.use()
	await wait(0.5)
	check(g.state == "released" and world.hud.subtitle.text.contains("nobody is there"), "and he goes")
	world.sky.day += 30
	check(not BlightScar.is_back(int(RegionStore.fetch("western_crowns", "vigil.north_road", -1)), world.sky.day), "for good")


func _died_and_loaded() -> void:
	print("--- Falling in front of him")
	var c := act.crown
	await at("the_iron_crown", "fight")
	st.set_flag("court_entered")
	st.flags["tax_pay"] = "farms"
	st.flags.erase("valcourt_book")
	st.flags.erase("marr_turned")
	st.flags["perrin"] = "home"
	check(c.guards() == 7, "with only the farms paid back, seven stand there (%d)" % c.guards())
	await go(act.ways.hall(2.0, -0.5, 22.5), 23.0)
	check(await until(func() -> bool: return act.scene == "fight", 5.0), "he has been waiting")
	check(await play_until(func() -> bool: return c.stage == "guard", 20.0) and world.sky.night < 0.5, "it is dusk (%.1f h)" % world.sky.time_of_day)
	check(c.men.size() == 7, "seven of them (%d)" % c.men.size())
	check(not Companion.with_you() or act.who("maelis") != null, "Maelis stands back by the fountain")
	await wait(1.0)
	hale = false
	p.saver = Callable()
	p.health = 1.0
	p.dodge_t = -1.0
	p.take_damage(1e5, p.global_position + Vector3(1, 0, 0))
	check(p.dead, "you fall")
	await wait(0.5)
	check(act.scene == "" and c.men.is_empty() and c.stage == "" and act.bar().is_empty(), "and everything on the steps is as it was")
	check(await until(func() -> bool: return not p.dead, 12.0), "you wake up at home")
	hale = true
	await wait(1.0)
	check(world.sky.hold_at == INF and not p.in_conversation, "the clock runs on")
	check(story.villagers.all(func(v: Villager) -> bool: return not v.id.begins_with("vc_") or not v.hiding), "his household goes about its work")
	check(step("the_iron_crown") == "fight", "he is still there")
	# A load in the middle of it.
	await go(act.ways.hall(2.0, -0.5, 22.5), 17.0)
	check(await play_until(func() -> bool: return c.stage == "guard", 20.0), "back again")
	world.save_game()
	world._load_slot(SaveGame.latest_slot())
	await wait(1.2)
	again()
	# (He may have come out again by now: then there are seven, not seven more.)
	var left := get_nodes_in_group("soldiers").filter(func(s: Node) -> bool: return not s.is_queued_for_deletion()).size()
	check(left <= 7, "a load clears the steps (%d soldiers)" % left)
	check(await play_until(func() -> bool: return c.stage == "guard" and c.men.size() == 7, 25.0), "and it begins again")
	var foes := get_nodes_in_group("soldiers").filter(func(s: Node) -> bool: return not s.is_queued_for_deletion())
	check(foes.size() == 7, "with as many as before (%d)" % foes.size())
	await go(ground(-520.0, 9.0), 12.0)
	check(await until(func() -> bool: return act.scene == "" and c.men.is_empty(), 8.0) and not p.in_conversation, "walk away, and there is nobody on the lawn")


func _other_endings() -> void:
	var c := act.crown
	for how: String in ["plain", "broken", "odran", "council"]:
		print("--- The crown: ", how)
		await at("the_iron_crown", "stone")
		st.set_flag("odran_beaten")
		st.flags["maelis_promise"] = "refused" if how == "plain" else "given"
		await go(act.ways.hall(0.5, -0.5, 16.6), 17.0)
		check(await until(func() -> bool: return act.cast.has("odran") and act.cast.has("maelis") and act.cast.has("marr") and c._crown != null, 10.0), "they wait on the steps")
		c._stone_ask.use()
		await play_until(func() -> bool: return st.has_flag("law_taken") and act.scene == "", 25.0)
		check(await until(func() -> bool: return step("who_wears_it") == "hear", 5.0), "the stone is in your hand")
		await until(func() -> bool: return c._crown_ask.enabled, 3.0)
		c._crown_ask.use()
		var pick: String = {"plain": "Give it to Maelis", "broken": "Put it on Maelis", "odran": "Let Lord Odran swear", "council": "Nobody wears it"}[how]
		check(await play_until(func() -> bool: return st.has_flag("crown_settled") and act.scene == "", 40.0, [pick]), "it is settled")
		var who: String = how if how in ["odran", "council"] else "maelis"
		check(IronCrown.ruler(st) == who and str(st.flags.crown_how) == how, "%s has the west" % who)
		var home := act.ways.hall(0.0, 0.0, 20.0)
		check(IronCrown.price(st) == (0.9 if who == "maelis" else 1.0) and IronCrown.pays(st) == (1.12 if who == "council" else 1.0), "prices follow (%.2f, %.2f)" % [IronCrown.price(st), IronCrown.pays(st)])
		check(is_equal_approx(IronCrown.roads(st, home), {"maelis": 1.5, "odran": 0.25, "council": 1.0}[who]) and IronCrown.roads(st, Vector3(470, 0, 470)) == 1.0, "and the roads (%.2f), here and nowhere else" % IronCrown.roads(st, home))
		check(IronCrown.gossip(home).size() == 2, "people talk about it")
		check(c._whose == {"maelis": "caldor", "odran": "valcourt", "council": "council"}[who], "the banners: %s" % c._whose)
		check(int(st.flags.oath.choices.crown) == {"plain": 1, "broken": 0, "odran": -1, "council": 1}[how], "the oath weighs it (%d)" % int(st.flags.oath.choices.crown))
		await until(func() -> bool: return step("who_wears_it") == "nell", 5.0)
		await until(func() -> bool: return act.cast.has("vc_maid"), 5.0)
		await talk_to("vc_maid")
		check(st.has_flag("act1_done"), "and Nell has something to say")
		await go(act.ways.hall(25.0, 0.1, 0.4), 11.0)
		if how == "council":
			check(await until(func() -> bool: return c._seats.size() == 3, 8.0), "four chairs in the Audience Chamber, and three of them taken")
		else:
			check(await until(func() -> bool: return act.cast.has(who) and act.who(who).global_position.distance_to(act.ways.hall(30.4, 0.0, 0.0)) < 2.0, 40.0), "%s receives in the Audience Chamber" % who)
	# Whose men walk the roads.
	var tr: Travellers = world.travellers
	st.flags["crown"] = "odran"
	var on_road := ground(-520.0, 9.0)
	var kinds := {}
	for i in 400:
		kinds[tr._pick_kind(on_road)] = true
	check(kinds.has("valcourt_patrol"), "under Lord Odran his patrols walk the roads")
	st.flags["crown"] = "council"
	kinds.clear()
	for i in 400:
		kinds[tr._pick_kind(on_road)] = true
	check(not kinds.has("valcourt_patrol"), "under nobody else")
