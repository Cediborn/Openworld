extends "res://tests/integration/act_base.gd"
## Act 4, "Kinship", from the drums on the road to the shell on the table, in the real world, as you would play it: every
## conversation is tapped through, every scene is played out, the Weaver is run down, and nobody hits the old man.
## (What can go wrong, and the other endings: act_four_ends_test.gd.)
## Run: godot --headless --path game -s res://tests/integration/act_four_test.gd [-- from=visitor]

const ONE := ["the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt", "the_iron_crown", "who_wears_it"]
const TWO := ["no_such_person", "straw_hat", "off_the_map", "first_and_last", "nightfall", "one_line"]
const THREE := ["eleven_silver", "dont_mention", "barefoot_boy", "drivers_seat", "the_auction", "who_pays"]
const FOUR := ["one_place", "left_behind", "only_story", "visitor", "stool_house", "when_they_go"]

var four: ActFour


func _init() -> void:
	await begin("act four")
	four = ActFour.instance
	check(four != null, "the fourth act is there")
	_three_realms_are_settled()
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
		skip_four(parts.keys().find(from))
	else:
		q._starters()
	var on_ := from == ""
	for k: String in parts:
		on_ = on_ or k == from
		if on_:
			await parts[k].call()
		if k == to:
			break


func _parts() -> Dictionary:
	return {"home": _one_place, "left": _left_behind, "story": _only_story, "visitor": _visitor, "stools": _stool_house, "when": _when_they_go}


## Acts 1 to 3 are behind you, and all four are with you.
func _three_realms_are_settled() -> void:
	for id: String in ONE + TWO + THREE:
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	for f in ["companion_ready", "roll_called", "the_word", "odran_beaten", "law_taken", "crown_settled", "act1_done", "isolde_found", "ronin_met", "ronin_fought", "ume_taken",
			"pass_open", "pass_clear", "tsukimi_seen", "natsu_met", "scraps_all", "scraps_told", "name_read", "lions_greeted", "lions_free", "phantom_learned", "hisato_heard", "nightfall_begun", "kage_beaten", "kage_heard", "act2_done",
			"caravan_seen", "twins_met", "camp_sat", "camp", "court_seen", "tea_had", "ila_met", "sparrow_free", "twins_come", "rim_seen", "boy_struck", "boy_met", "scar_told", "bearer_top", "bearer_down", "touch_learned", "paid_beaten",
			"auction_begun", "soneri_beaten", "hall_seen", "pride_done", "act3_letter", "act3_done"]:
		st.set_flag(f)
	st.flags["crown"] = "maelis"
	st.flags["honour"] = "terukage"
	st.flags["pride"] = "nobody"
	st.flags["kaizen_asked"] = "together"
	RegionStore.put("eastern_isles", "gate.free", true)
	st.flags["osei"] = "with"
	st.flags["asare"] = "with"
	st.flags["ronin"] = "camp"
	st.flags["companion"] = "camp"
	Camp.instance._build(true)
	for id: String in Companion.all:
		Companion.of(id)._sync()
	for s in ["o_guard", "o_binding", "h_step", "h_counter", "p_touch", "p_avarice"]:
		Skills.grant(st, s)
	st.oath_power = "oathguard"
	while st.level < 17:
		st.add_xp(st.xp_for_next() - st.xp)
	st.changed.emit()


## Everything before part n of this act is behind you too.
func skip_four(n: int) -> void:
	for id: String in FOUR.slice(0, n):
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	if n > 0:
		for f in ["home_seen", "table_sat"]:
			st.set_flag(f)
	if n > 1:
		for f in ["thing_pipe", "thing_comb", "thing_song", "thing_snare", "thing_net", "thing_hat", "stools_seen", "boadu_supper"]:
			st.set_flag(f)
	if n > 2:
		for f in ["weaver_two", "weaver_caught", "story_told", "pierce_given", "asare_leopard"]:
			st.set_flag(f)
		Skills.grant(st, "n_companion", true)
	if n > 3:
		for f in ["guest_met", "yard_empty"]:
			st.set_flag(f)
	if n > 4:
		for f in ["ring_seen", "boadu_down"]:
			st.set_flag(f)
		Skills.grant(st, "n_drain", true)
	st.changed.emit()
	q._starters()


func on(plan: String, x: float, y: float) -> Vector3:
	return four.on_plan(plan, x, y)


func thing(label: String, r := 6.0) -> Interactable:
	for n in get_nodes_in_group("interactables"):
		if n is Interactable and n.label == label and n.enabled and n.global_position.distance_to(p.global_position) < r:
			return n
	return null


func meet(id: String, hour := -1.0) -> void:
	check(await until(func() -> bool: return story.by_id.has(id), 10.0), "%s is there" % id)
	if story.by_id.has(id):
		await go(story.by_id[id].global_position + Vector3(1.4, 0, 1.4), hour)
		await talk_to(id)


func where() -> String:
	return "scene '%s', step %s" % [four.scene, FOUR.map(func(id: String) -> String: return step(id))]


# ---------- 1 ----------

func _one_place() -> void:
	print("--- One Place Too Many")
	check(await until(func() -> bool: return q.is_active("one_place"), 6.0), "the act begins of itself")
	await go(on("kw", 0.0, 58.0), 17.2)
	check(await until(func() -> bool: return Companion.party().size() == 4, 6.0), "all four of them ride with you")
	check(await until(func() -> bool: return four.yard != null and four._drums != null and four.cast.has("d_ntim"), 8.0), "drums before the hall, and people who died in the rains")
	p.respawn(on("kw", 0.0, 33.0) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return st.has_flag("home_seen"), 60.0), "the whole village is dancing (%s)" % where())
	check(said("Count the ones who aren't sweating"), "Kaizen has counted them")
	await go(on("yard", 2.0, -4.6))
	check(await play_until(func() -> bool: return st.has_flag("table_sat"), 90.0), "supper at Auntie Yaa's table (%s)" % where())
	check(said("It was never the gun"), "the grandfather sits at the end of it")
	check(said("And her hair is grey"), "and a girl of seven has grey hair")
	check(p.seat == null, "you are on your feet again")
	var a: Villager = story.by_id.get("afia")
	check(a != null and a.body.outfit.get("age", Vector3.ZERO) is Vector3 and a.body.outfit.age.x > 0.4, "(her hair is modelled so)")
	await meet("afia")
	check(said("It's from Tuesday."), "it's from Tuesday")
	await meet("kw_chief", 9.0)
	check(q.is_done("one_place"), "the chief has a brother (%s)" % where())


# ---------- 2 ----------

func _left_behind() -> void:
	print("--- What They Left Behind")
	await go(on("kw", 160.0, 28.0), 9.5)
	check(await until(func() -> bool: return Camp.place_of("elara").at.distance_to(on("yard", 0, 0)) < 12.0, 4.0), "those who wait, wait in the yard")
	await meet("kw_healer")
	await meet("kw_storyteller")
	check(step("left_behind") == "things", "a healer who counts, and a storyteller who knows about stools (%s)" % where())
	for id in ["kw_akua", "kw_abena", "kw_yaw", "kw_kofi"]:
		await meet(id)
	for f in ["thing_pipe", "thing_comb", "thing_song", "thing_snare"]:
		check(st.has_flag(f), "you have it: %s" % f)
	for e: Array in [[act4.NET, "Look at the net", "thing_net"], [act4.GRAVE, "Look at the hat", "thing_hat"]]:
		await go(ground(e[0][0] + 1.2, e[0][1] + 1.0))
		var it := thing(e[1], 4.0)
		check(it != null, e[1])
		if it:
			it.action.call(it)
			await play_until(func() -> bool: return st.has_flag(e[2]), 20.0)
	check(said("Rafi, of Jharna"), "the stranger has a name")
	check(step("left_behind") == "house", "six things (%s)" % where())
	await go(on("old", 0.0, -4.0), 16.0)
	check(await until(func() -> bool: return four.town() != null and four._stools_are == "up", 8.0), "eleven stools stand in the stool house")
	p.respawn(on("old", 0.0, 4.4) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return st.has_flag("stools_seen"), 60.0), "you lay one down, and it is standing (%s)" % where())
	p.respawn(on("old", 1.0, -3.0) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return st.has_flag("boadu_supper"), 100.0), "the best supper there is (%s)" % where())
	check(said("He won't hear it from me"), "Serwaa asks you")
	check(q.is_done("left_behind"), "what they left behind")


const act4 := {"NET": [541.5, 599.5], "GRAVE": [556.0, 455.0]}


# ---------- 3 ----------

func _only_story() -> void:
	print("--- The Only Story He Hasn't Got")
	await go(on("kw", 190.0, 22.0), 10.0)
	await meet("kw_storyteller")
	check(step("only_story") == "hunt", "not with a cup (%s)" % where())
	await go(ground(505.0, 650.0), 15.0)
	check(await until(func() -> bool: return Companion.of("osei").on and Companion.of("asare").on and Companion.party().size() == 2, 6.0), "the twins come with you")
	check(await until(func() -> bool: return four._wait.enabled, 4.0), "by day you may wait")
	world.sky.time_of_day = 21.0
	p.respawn(ground(504.5, 638.0) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return four.hunt.stage == "run", 60.0), "a golden thread, and he who spins it (%s)" % where())
	var webs := 0
	var told := Time.get_ticks_msec()
	var t0 := Time.get_ticks_msec()
	while four.hunt.stage != "tree" and Time.get_ticks_msec() - t0 < 200000:
		var h := four.hunt
		if h.stage == "":
			break
		var to: Vector3 = h.weaver.global_position if h.stage != "two" else h.twin.global_position      # (you fall for it, too)
		for k: int in h._webs:
			if h._webs[k].gone < 0.0 and four.near_far(h._webs[k].at, 11.0):
				to = p.global_position
				webs = maxi(webs, h._webs.size())
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() > (3.0 if h.stage == "two" else 9.0):
			var at := p.global_position + d.normalized() * minf(7.0 * 0.15, d.length())
			p.global_position = Vector3(at.x, world.data.height(at.x, at.z) + 0.1, at.z)
			p.velocity = Vector3.ZERO
		if story.in_dialogue():
			await play_until(func() -> bool: return not story.in_dialogue(), 5.0)
		if Time.get_ticks_msec() - told > 10000:
			told = Time.get_ticks_msec()
			print("  (he is at %d of %d, %.0f m off, %s; webs %s)" % [h._i, h.way.size(), h.weaver.global_position.distance_to(p.global_position) if is_instance_valid(h.weaver) else 0.0, h.stage, h._webs.keys()])
		await wait(0.15)
	check(webs > 0, "he hangs webs across the way, and Osei shoots them down")
	check(st.has_flag("weaver_two"), "there were two of him")
	check(four.hunt.stage == "tree", "he goes up the great tree (%s)" % four.hunt.stage)
	await wait(2.8)
	var g := four.hunt._grip
	check(g != null and g.enabled, "and forgets his rope")
	if g:
		p.respawn(g.global_position + Vector3(0.6, 0.1, 0.6))
		await wait(0.4)
		g.action.call(g)
		check(p.climbing, "you have hold of it")
		p.move_input = Vector2(0, -1)
		var up := await until(func() -> bool: return not p.climbing, 40.0)
		p.move_input = Vector2.ZERO
		await wait(0.5)
		check(up and p.global_position.y > four.town().global_position.y + 10.0, "up his rope, on to the low bough (%.1f m)" % (p.global_position.y - four.town().global_position.y))
	p.global_position = four.town().place(-7.1, 12.24, 11.5)
	p.velocity = Vector3.ZERO
	await wait(0.6)
	print("  (on the bough: %s, on the floor %s, %s)" % [four.town().to_local(p.global_position), p.is_on_floor(), four.hunt.stage])
	var coins := [["Maelis", "Terukage", "Nobody"]]
	check(await play_until(func() -> bool: return st.has_flag("story_told"), 120.0, coins[0]), "caught, by the foot (%s)" % where())
	check(int(st.flags.get("weaver_truth", -1)) == 3, "three true answers")
	check("n_companion" in st.skills and st.oath_power == "spirit_companion", "somebody has come back of his own accord")
	check(await until(func() -> bool: return four.scene == "", 15.0), "morning")
	await go(ground(ActFour.BAOBAB.x + 5.0, ActFour.BAOBAB.y + 6.0), 8.0)
	check(await play_until(func() -> bool: return st.has_flag("pierce_given"), 60.0), "what he buried under the baobab (%s)" % where())
	check((Companion.of("osei") as Osei)._big("k") > 2.0, "Oathpiercer goes deeper")
	check(q.is_done("only_story"), "the only story he hasn't got")


# ---------- 4 ----------

func _visitor() -> void:
	print("--- A Visitor for Supper")
	await go(on("yard", 1.0, -14.0), 17.6)
	check(await until(func() -> bool: return Companion.party().size() == 4 and four.cast.has("man"), 8.0), "somebody sits on the grandfather's stool")
	p.respawn(on("yard", 1.4, -5.5) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return st.has_flag("guest_met"), 150.0, ["Get up"]), "he has eaten it all (%s)" % where())
	check(said("You *kept* it. How sentimental") or said("you *kept* it"), "he remembers Osei")
	check(said("Does she know?"), "and says what nobody has said")
	check(await play_until(func() -> bool: return four.supper.on, 40.0), "he lets them out (%s)" % where())
	check(four.supper.dreams.size() == 3, "all three of them")
	var b: BadDream = four.supper.dreams[0]
	b.take_hit(500.0, p.global_position)
	await wait(0.2)
	check(b.alive(), "nobody can beat them")
	for id: String in four.cfg.yard.out:
		var v: Villager = four.who(id)
		check(v != null, "%s is in the yard" % id)
		if v == null:
			continue
		p.global_position = v.global_position + Vector3(0.8, 0.1, 0.8)
		await wait(0.4)
		var i: Interactable = four.supper._ways.get(id)
		if i:
			i.action.call(i)
	check(await play_until(func() -> bool: return st.has_flag("yard_empty"), 80.0), "everybody is out, and he goes (%s)" % where())
	check(said("He knows."), "he knows")
	await wait(1.0)
	await meet("nana_asare")
	await meet("scholar")
	check(said("did he eat?"), "Aldric only asks")
	check(q.is_done("visitor"), "a visitor for supper (%s)" % where())


# ---------- 5 ----------

func _stool_house() -> void:
	print("--- The Stool House")
	await go(on("yard", -1.0, -3.0), 11.0)
	await meet("kw_yaa")
	check(step("stool_house") == "fight", "everybody has brought something (%s)" % where())
	await go(on("old", 0.0, -13.5), 21.2)
	check(await until(func() -> bool: return Companion.party().size() == 4 and four._stools_are == "ring", 10.0), "eleven stools stand in a ring under the trees")
	p.respawn(on("old", 0.0, -11.0) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return four.fight.on, 90.0), "he asks you once, and nicely (%s)" % where())
	await set_them_free()
	check(await play_until(func() -> bool: return four.fight.part == "lost", 90.0), "the grandfather's is Osei's; and then he calls everybody (%s)" % where())
	var most := 0
	var t0 := Time.get_ticks_msec()
	while four.fight.part == "lost" and Time.get_ticks_msec() - t0 < 120000:
		most = maxi(most, four.fight.lost.size())
		for u in four.fight.lost:
			if is_instance_valid(u) and u.alive():
				u.take_hit(400.0, p.global_position)
				break
		await wait(0.25)
	check(most > 0, "the uninvited come out of the forest (%d at once)" % most)
	check(await play_until(func() -> bool: return st.has_flag("boadu_down"), 120.0), "nobody hits him (%s)" % where())
	check(said("I wasn't waiting"), "she wasn't waiting")
	check("n_drain" in st.skills, "Life Drain")
	check(q.is_done("stool_house"), "the stool house")


## Each of them gets what they left behind, and their stool is laid down.
func set_them_free() -> void:
	var f := four.fight
	var t0 := Time.get_ticks_msec()
	while f.part == "wave" and f.on and Time.get_ticks_msec() - t0 < 160000:
		for id: String in f.dead.keys():
			if id in f.laid or not is_instance_valid(f.dead[id]) or not f._give.has(id):
				continue
			p.global_position = f.dead[id].global_position + Vector3(0.9, 0.1, 0.3)
			await wait(0.2)
			var g: Interactable = f._give.get(id)
			if g:
				g.action.call(g)
			await wait(0.3)
			check(f._lay.has(id), "%s looks at it" % id)
			if f._lay.has(id):
				var s: Interactable = f._lay[id]
				p.global_position = s.global_position + (on("old", 0, -8) - s.global_position).normalized() * 1.2
				await wait(0.2)
				if is_instance_valid(s):
					s.action.call(s)
				await wait(1.2)
				check(id in f.laid and f.dead[id].free, "and the stool lies on its side")
			break
		await wait(0.2)
	check(f.laid.size() >= 9, "nine stools (%d)" % f.laid.size())


# ---------- 6 ----------

func _when_they_go() -> void:
	print("--- When Do They Go?")
	await decide("for them", "theirs")
	check(ActFour.price(st, "kwaeso") < 0.8, "the best prices anywhere")


## Hears them out, picks up the stone and says when; then the morning after.
func decide(words: String, what: String) -> void:
	if p.global_position.distance_to(on("old", 0, -8)) > 20.0:
		await go(on("old", 0.0, -12.0), 22.0)
	check(await until(func() -> bool: return four.scene == "" and four.cast.has("serwaa") and four.cast.has("ato") and four._stone.enabled, 12.0), "ten of them stand at the edge of the light (%s)" % where())
	check(four._stone_model != null, "the stone lies there, and beats")
	for id in ["nana_asare", "serwaa", "boadu", "ato"]:
		await talk_to(id)
	check(said("bring back salt"), "bring back salt")
	p.respawn(on("old", 0.3, -8.4) + Vector3.UP * 0.2)
	await wait(0.5)
	four._stone.action.call(four._stone)
	check(await play_until(func() -> bool: return st.flags.get("kinship", "") == what, 150.0, [words]), "you say it: %s (%s)" % [what, where()])
	check(await play_until(func() -> bool: return four.scene == "", 30.0), "and it is morning")
	check(step("when_they_go") == "morning", "(%s)" % where())
	p.respawn(on("yard", 1.4, -2.4) + Vector3.UP * 0.2)
	check(await play_until(func() -> bool: return st.has_flag("act4_shell"), 90.0), "a shell on the table (%s)" % where())
	check(said("somebody is ringing it"), "somebody is ringing")
	check(await play_until(func() -> bool: return q.is_done("when_they_go") and st.has_flag("act4_done"), 8.0), "the end of act four")
