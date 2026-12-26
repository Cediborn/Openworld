extends "res://tests/integration/act_three_test.gd"
## What can go wrong in Act 3, and the endings that act_three_test.gd does not take: falling among Soneri's men and in the
## Weighing Court, walking out of the fight, another adventure in the middle of it, who comes along and who stays by the
## fire, the three powers of Pride, and the other two answers to the question who pays.
## Run: godot --headless --path game -s res://tests/integration/act_three_ends_test.gd [-- only=fight]

const FLAGS := ["caravan_seen", "twins_met", "camp_sat", "camp", "court_seen", "tea_had", "ila_met", "sparrow_free", "twins_come", "rim_seen", "boy_struck", "boy_met", "scar_told", "bearer_top", "bearer_down",
	"touch_learned", "paid_beaten", "auction_begun", "soneri_beaten", "hall_seen", "soneri_heard", "pride", "pride_done", "gold_hand", "act3_letter", "act3_done", "osei", "asare", "rang_home", "cage_told", "bearer_down_soon"]


func _parts() -> Dictionary:
	return {"camp": _who_comes, "men": _among_his_men, "fight": _in_the_court, "powers": _pride, "nobody": _nobody, "soneri": _he_does}


## The story at this step of this quest, with everything before it done.
func at(quest: String, step_id: String) -> void:
	act.cut()
	three.cut()
	for f: String in FLAGS:
		st.flags.erase(f)
	for id: String in THREE:
		if q.is_active(id):
			q._leave_step(id)
		q.q.erase(id)
	skip_three(THREE.find(quest))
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
	st.apply_stats()
	st.changed.emit()
	await wait(1.0)
	await play_until(func() -> bool: return not story.in_dialogue(), 20.0)


## You fall here and now, and wake up at home.
func _fall(where_: String) -> void:
	hale = false
	p.saver = Callable()
	p.health = 1.0
	p.dodge_t = -1.0
	p.take_damage(1e5, p.global_position + Vector3(1, 0, 0))
	check(p.dead, "%s: you fall" % where_)
	await wait(0.5)
	check(three.scene == "" and three.bar().is_empty(), "%s: and it is over" % where_)
	check(await until(func() -> bool: return not p.dead, 12.0), "%s: you wake up" % where_)
	hale = true
	await wait(0.6)
	check(not p.in_conversation and p.controller == null and world.sky.hold_at == INF, "%s: you can move, and so does the clock" % where_)


# ---------- By the fire ----------

func _who_comes() -> void:
	print("--- Who comes along")
	await at("dont_mention", "gate")
	await go(on("camp", 0.6, -4.0), 18.0)
	var ids := ["elara", "kaizen", "osei", "asare"]
	check(Camp.instance.folk().size() == 4, "four who could come (%s)" % [Camp.instance.folk()])
	for pair in [["elara", "kaizen"], ["kaizen", "asare"], ["osei", "elara"], ["asare"], []]:
		Camp.instance.take(pair)
		await wait(0.5)
		var with: Array = Companion.party().map(func(c: Companion) -> String: return c.who_id())
		check(with.size() == pair.size() and pair.all(func(id: String) -> bool: return id in with), "%s come" % [pair])
		check(ids.all(func(id: String) -> bool: return id in pair or Companion.of(id).at_camp), "and the others stay")
	check(await play_until(func() -> bool: return ids.all(func(id: String) -> bool: return Companion.of(id).v.global_position.distance_to(Camp.place_of(id).at) < 0.6), 25.0), "everybody has their place by the fire %s" % [ids.map(func(id: String) -> Vector3: return Companion.of(id).v.global_position - Camp.place_of(id).at)])
	# Spoken to there, they come; and when two are with you already, you are asked.
	Camp.instance.take(["osei", "asare"])
	await wait(0.3)
	story._start_dialogue(Companion.of("kaizen").v)
	await play_until(func() -> bool: return Camp.instance.panel != null, 10.0, ["Come with me"])
	check(Camp.instance.panel != null and "kaizen" in Camp.instance.panel.chosen and Camp.instance.panel.chosen.size() == 2, "a third one: who stays? (%s)" % [Camp.instance.panel.chosen if Camp.instance.panel else null])
	if Camp.instance.panel:
		Camp.instance.panel._touch("elara")
		check(Camp.instance.panel.chosen.size() == 2, "never more than two")
		Camp.instance.panel._finish()
	await wait(0.4)
	check(Companion.party().size() == 2 and not p.in_conversation, "and you are off")
	# Sent home, they go to the fire.
	for c in Companion.party():
		c.leave()
	await wait(0.4)
	check(Companion.party().is_empty(), "wait at the camp")
	# A night by the fire.
	p.health = 5.0
	hale = false
	Camp.instance.rest(6.8, "Morning")
	check(await until(func() -> bool: return absf(world.sky.time_of_day - 6.8) < 0.3 and not p.in_conversation, 6.0), "you rest there until morning")
	check(p.health > p.max_health * 0.9, "and it does you good")
	hale = true
	# Saved and loaded: they are where they were.
	Camp.instance.take(["asare"])
	await wait(0.3)
	var flags: Dictionary = st.flags.duplicate(true)
	RegionStore.epoch += 1
	await wait(1.0)
	check(Companion.of("asare").on and Companion.of("osei").at_camp and Companion.of("elara").at_camp, "after a load Asare is with you, and the others are by the fire")
	check(st.flags.osei == flags.osei and st.flags.companion == flags.companion, "and it is still written so")


# ---------- His men ----------

func _among_his_men() -> void:
	print("--- Falling among his men")
	await at("drivers_seat", "paid")
	st.set_flag("bearer_top")
	st.set_flag("bearer_down")
	st.set_flag("touch_learned")
	Skills.grant(st, "p_touch", true)
	var b := three.bearer()
	await go(ground(b.global_position.x + 16.0, b.global_position.z + 4.0), 10.0)
	check(await until(func() -> bool: return three._men.size() > 0, 8.0), "there they come")
	await _fall("among his men")
	check(await until(func() -> bool: return three._men.is_empty(), 6.0), "they have gone home with it (%s, %s)" % [three._men, p.global_position])
	check(step("drivers_seat") == "paid", "and will be back")
	await go(ground(b.global_position.x + 16.0, b.global_position.z + 4.0), 10.0)
	check(await until(func() -> bool: return three._men.size() > 0, 8.0), "and they are")
	three._forget_men()


# ---------- The fight ----------

func _in_the_court() -> void:
	print("--- Falling in the Weighing Court")
	await at("the_auction", "fight")
	st.set_flag("auction_begun")
	await go(on("court", 0.4, 6.0), 12.0)
	check(await play_until(func() -> bool: return three.fight.on, 40.0), "'Back again.' (%s)" % where())
	check(is_equal_approx(world.sky.hold_at, 12.1), "it is noon as long as it lasts")
	await _fall("in the court")
	check(three.fight.man == null, "he has taken it off")
	check(step("the_auction") == "fight", "he is still to be stopped")
	await go(on("court", 0.4, 6.0), 9.0)
	check(await play_until(func() -> bool: return three.fight.on, 40.0), "and there he is again (%s)" % where())
	# Walk out on him, and he waits.
	p.global_position = on("court", 0.0, -46.0) + Vector3.UP * 0.2
	check(await until(func() -> bool: return not three.fight.on, 8.0), "walk out, and he doesn't come after you")
	check(await until(func() -> bool: return world.sky.hold_at == INF, 4.0), "the sun goes on")
	await go(on("court", 0.4, 6.0), 9.0)
	check(await play_until(func() -> bool: return three.fight.on, 40.0), "come back, and it begins again")
	# He himself, for a while: whatever he does, you are standing at the end of it, and nothing is left lying about.
	Engine.time_scale = 2.0
	var did := {}
	var m := three.fight.man
	m._grasp_t = 1.0
	m._prison_t = 6.0
	m.off = 1
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 26000 and is_instance_valid(m):
		did[m.state] = true
		if m.strike != "":
			did[m.strike] = true
		if is_instance_valid(three.fight._cage):
			did["cage"] = true
		if m.off > 1:
			did["fire"] = true
		await physics_frame
	Engine.time_scale = 1.0
	print("   he did: ", did.keys())
	check(did.has("grasp") and (did.has("slap") or did.has("stamp") or did.has("drop")) and did.has("order"), "he reaches, he strikes, he shuts you in")
	# Another adventure in the middle of it.
	p.global_position = ground(735.0, 60.0) + Vector3.UP * 0.2
	RegionStore.epoch += 1
	await wait(1.2)
	check(not three.fight.on and three.fight.man == null and three.scene == "" and three.bar().is_empty(), "another adventure: nothing of it is left")
	check(three.court == null or three.court.fires.all(func(f: Dictionary) -> bool: return f.lit), "and the fires are where they were")


# ---------- What you have of it ----------

func _do(power: String) -> void:
	p.oath.cd.clear()
	p.oath.current = power
	var did := [false]
	p.oath.used.connect(func(id: String) -> void: did[0] = did[0] or id == power, CONNECT_ONE_SHOT)
	p.use_oath()
	check(await until(func() -> bool: return did[0], 5.0), "you use %s" % Skills.power(power).name)
	await until(func() -> bool: return p.swing < 0, 4.0)


func _pride() -> void:
	print("--- Golden Touch, Avarice, King's Dominion")
	await at("the_auction", "zeenat")
	Skills.grant(st, "p_touch", true)
	Skills.grant(st, "p_avarice")
	Skills.grant(st, "p_dominion")
	await go(ground(756.0, 120.0), 10.0)
	var foes: Array = []
	for i in 3:
		var o := Oathless.new()
		var where_ := p.global_position + Vector3(2.0 + i * 0.4, 0.1, -1.2 + i * 1.2)
		o.setup("guard", p, where_, 0.0, 40 + i)
		three.add_child(o)
		o.state = "fight"
		foes.append(o)
	await wait(0.3)
	p.oath.cd.clear()
	st.oath_power = "golden_touch"
	st.apply_stats()
	await _do("golden_touch")
	check(p.oath.touch_t > 5.0 and p.body.has_meta("golden_hand"), "your hand is gold for a while")
	check(is_equal_approx(p.oath.against(foes[0]), float(Skills.power("golden_touch").worth)) and p.oath.is_brittle(foes[0]), "whom it strikes is brittle, and a blow counts more")
	check(not p.oath.is_brittle(foes[1]), "and nobody else")
	await _do("avarice")
	foes[0].health = 1.0
	foes[0].take_hit(50.0, p.global_position)
	p.health = p.max_health * 0.4
	hale = false
	p.oath.count_blow(foes[0])
	check(p.health > p.max_health * 0.45 and p.oath.greed == 1, "Avarice: a beaten foe pays you")
	hale = true
	await _do("kings_dominion")
	check(await until(func() -> bool: return p.oath.is_brittle(foes[1]) and p.oath.is_brittle(foes[2]), 3.0), "King's Dominion runs out over all of them")
	check(foes[1].health < foes[1].max_health, "and hurts")
	p.oath.clear()
	await wait(0.3)
	check(not p.oath.is_brittle(foes[1]) and not p.body.has_meta("golden_hand"), "and it is over, and leaves nothing")
	for f in foes:
		f.queue_free()


# ---------- The other answers ----------

func _settle(what: String) -> void:
	await at("who_pays", "decide")
	st.set_flag("hall_seen")
	st.coins = 1000
	await go(on("court", 0.4, 4.4), 12.6)
	check(await until(func() -> bool: return three.court != null and three._step_up.enabled, 8.0), "say who pays")
	three._step_up.use()
	check(await play_until(func() -> bool: return st.has_flag("pride_done"), 90.0, [what]), "'%s' (%s)" % [what, where()])
	check(await until(func() -> bool: return three.scene == "", 14.0), "and it is morning")
	check(st.coins == 1000, "it costs you nothing")
	check(not st.has_flag("gold_hand"), "your hand is your own")


func _nobody() -> void:
	print("--- Nobody pays")
	await _settle("Nobody")
	check(st.flags.pride == "nobody" and ActThree.price(st, "kesargarh") > 1.1 and ActThree.roads(st, ground(700, 200)) > 1.3, "the shops are dear, and the roads aren't safe")
	check(world.services != null, "there are shops")
	world.services.shop_kind = "kesargarh_fruit"
	var dear: int = world.services.buy_price("kesar_tea")
	st.flags["pride"] = "soneri"
	check(dear > world.services.buy_price("kesar_tea"), "you see it in the bazaar (%d against %d)" % [dear, world.services.buy_price("kesar_tea")])
	st.flags["pride"] = "nobody"
	await go(on("fort", 1.0, -9.0), 9.0)
	await meet("veer")
	check(said("four hundred times"), "the king has slept well")


func _he_does() -> void:
	print("--- He pays")
	await _settle("He does")
	check(st.flags.pride == "soneri" and ActThree.price(st, "kesargarh") < 0.9 and ActThree.roads(st, ground(700, 200)) < 0.5, "bread is cheap, and the roads are quiet")
	check(await until(func() -> bool: return three.court != null and three.court._statue != null, 5.0), "he stands by the scales")
	check(three.who("soneri") == null, "and nowhere else")
	check(Companion.instance.silent() and Companion.instance.thought() == ["..."], "Elara has nothing to say to you")
	world.sky.day += 1
	check(not Companion.instance.silent(), "until tomorrow")
	await go(on("fort", 1.0, -9.0), 9.0)
	await meet("veer")
	check(said("I walk round the other way"), "the king doesn't look at him")
