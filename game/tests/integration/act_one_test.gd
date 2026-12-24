extends SceneTree
## The second half of Act 1 from the mark on the shard to who wears the crown, in the real world,
## as you would play it: every conversation is tapped through, every scene is played out, and the
## three ways into Valcourt are all taken. (What can go wrong, and the other endings:
## act_one_ends_test.gd.)
## Run: godot --headless --path game -s res://tests/integration/act_one_test.gd

const BEFORE := ["last_quiet_day", "empty_pen", "under_the_hill", "empty_watch", "stone_hart"]

var world: Node
var act: ActOne
var p: Player
var q: Quests
var st: GameState
var story: Story
var fails := 0
var heard: Array[String] = []      # every line that was on the screen
var _tap := 0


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


func go(at: Vector3, hour := -1.0) -> void:
	if hour >= 0.0:
		world.sky.time_of_day = hour
	p.respawn(at + Vector3.UP * 0.2)
	await wait(0.3)
	await world.streamer.load_around(p.global_position)
	await wait(0.4)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.data.height(x, z), z)


func turn_to(at: Vector3) -> void:
	p.body.rotation.y = atan2(at.x - p.global_position.x, at.z - p.global_position.z)
	p.yaw = p.body.rotation.y + PI


func step(id: String) -> String:
	return str(q.current_step(id).get("id", "")) if q.is_active(id) else ("done" if act.done(id) else "-")


## Taps through whatever is said until something is so. picks: words of the answers to give, in order.
func play_until(cond: Callable, secs: float, picks: Array = []) -> bool:
	var left := picks.duplicate()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000):
		if cond.call():
			return true
		await process_frame
		if not story.in_dialogue():
			continue
		_tap += 1
		if _tap % 5 != 0:
			continue
		if heard.is_empty() or heard[-1] != world.hud.dlg_text.text:
			heard.append(world.hud.dlg_text.text)
		if not world.hud.has_choices():
			story._advance()
			continue
		var n := 0
		if not left.is_empty():
			for i in world.hud.choice_buttons.size():
				var b: Button = world.hud.choice_buttons[i]
				if b.visible and str(left[0]) in b.text:
					n = i
					left.pop_front()
					break
		story._choose(n)
	return cond.call()


## Goes up to somebody and hears them out.
func talk_to(id: String, picks: Array = []) -> void:
	var v: Villager = story.by_id.get(id)
	if v == null:
		check(false, "%s is there to talk to" % id)
		return
	if v.global_position.distance_to(p.global_position) > 3.0:
		p.respawn(v.global_position + Vector3(sin(v.rotation.y), 0.1, cos(v.rotation.y)) * 1.6)
		await wait(0.3)
	story._start_dialogue(v)
	await play_until(func() -> bool: return not story.in_dialogue(), 30.0, picks)
	await wait(0.2)


func said(words: String) -> bool:
	return heard.any(func(l: String) -> bool: return words in l)


func beat(who: Array) -> void:
	for k in 40:
		for s: Variant in who:
			if is_instance_valid(s) and s.alive() and not (s is Soldier and s.given_up()):
				s.decreed = 0.0 if s is Soldier else 0.0
				s.take_hit(45.0, p.global_position)
		await physics_frame


func _init() -> void:
	seed(9)
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await until(func() -> bool: return world.booted, 300)
	world._new_game("act one", {"origin": "western_crowns", "class": "knight", "sex": "male", "name": "Rowan"})
	await wait(0.6)
	p = world.player
	q = world.quests
	st = world.state
	story = world.story
	act = ActOne.instance
	world.weather.set_weather("clear", 1e5)
	world.expansion.director.set_process(false)
	world.travellers.set_process(false)
	for d in world.features.cfg.discoveries:
		world.features.discovered[d.id] = true
	process_frame.connect(func() -> void:
		if p and not p.dead:
			p.health = p.max_health)
	# Everything up to the Stone Hart is behind you.
	RegionStore.put("western_crowns", "ring.free", true)
	RegionStore.put("western_crowns", "ring.stage", 3)
	for f in ["oath_mark", "act1_begun", "hart_free", "muster_roll"]:
		st.set_flag(f)
	for id: String in BEFORE:
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	world.sky.time_of_day = 9.5
	var parts := {"mark": _the_mark, "falconer": _the_falconer, "roll": _the_roll, "ways": _three_ways, "crown": _the_crown, "who": _who_wears_it}
	var from := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):      # (while working on one part of it)
			from = a.trim_prefix("from=")
	if from != "":
		_skip_to(parts.keys().find(from))
		for k in parts.keys().slice(0, parts.keys().find(from)):
			parts.erase(k)
	for k: String in parts:
		await parts[k].call()
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)


## Everything before part n of the act is behind you, done as this test does it.
func _skip_to(n: int) -> void:
	for id: String in ["the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt", "the_iron_crown", "who_wears_it"].slice(0, n):
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	st.set_flag("companion_ready")
	Companion.instance.join(true)
	Skills.grant(st, "o_guard")
	st.oath_power = "oathguard"
	st.changed.emit()
	if n > 1:
		st.flags["perrin"] = "tell"
		st.flags["maelis_promise"] = "given"
		act.weigh("promise", 1)
	if n > 2:
		st.set_flag("roll_called")
		st.set_flag("the_word")
	if n > 3:
		st.set_flag("valcourt_book")
		st.flags["tax_pay"] = "guard"
		st.set_flag("marr_turned")
	if n > 4:
		st.set_flag("odran_beaten")
		st.set_flag("law_taken")
	q._starters()


# ---------- The Mark ----------

func _the_mark() -> void:
	print("--- The Mark")
	check(await until(func() -> bool: return q.is_active("the_mark"), 6.0), "the shard leads on: The Mark begins")
	check(await until(func() -> bool: return Companion.with_you(), 4.0), "Elara has packed, and comes with you")
	await go(ground(-255.0, -5.0), 9.5)
	check(await until(func() -> bool: return act.cast.has("scholar"), 5.0), "there is a stranger by Bram's forge")
	await talk_to("smith")
	check(step("the_mark") == "aldric" and said("Valcourt's mark"), "Bram knows whose mark it is (%s)" % step("the_mark"))
	var man: Villager = act.who("scholar")
	check(man.body.sword_model == "scholar_staff" and man.body.sword_hand.visible, "Aldric has his staff in his hand")
	await talk_to("scholar")
	check(step("the_mark") == "ring" and st.has_flag("met_aldric"), "he knows what the mark on your arm is")
	await go(ground(-769.0, -316.0), 9.5)
	check(await until(func() -> bool: return act.cast.has("scholar") and act.who("scholar").global_position.distance_to(HartRing.instance.middle) < 30.0, 8.0), "he is at the Hart's Ring before you")
	check(await play_until(func() -> bool: return st.has_flag("hart_turned"), 45.0), "the Hart looks at him")
	var hart: StoneHart = HartRing.instance.hart
	man = act.who("scholar")
	var to := (man.global_position - hart.global_position).normalized()
	var fwd := -Vector3(sin(hart.rotation.y), 0, cos(hart.rotation.y))
	check(fwd.dot(to) < -0.2, "and turns its back on him (%.2f)" % fwd.dot(to))
	check(await until(func() -> bool: return not p.in_conversation and p.camera.current, 3.0), "your own eyes again")
	await go(HartRing.instance.middle, 9.8)
	check(await play_until(func() -> bool: return act.scene == "lesson" and st.has_flag("oath_lesson_begun"), 20.0), "on the five stones he teaches you a word")
	var waves := 0
	var t0 := Time.get_ticks_msec()
	while step("the_mark") == "lesson" and Time.get_ticks_msec() - t0 < 90000:
		if p.oath.wanted and p.oath.guard_t <= 0.0 and p.swing < 0:
			p.oath_pressed = true
			waves += 1
			await until(func() -> bool: return p.swing >= 0, 0.5)
		await play_until(func() -> bool: return p.oath.wanted or step("the_mark") != "lesson", 0.5)
		await process_frame
	check(step("the_mark") == "after" and "o_guard" in st.skills, "said in time, it holds (%d times)" % waves)
	await talk_to("scholar")
	check(act.done("the_mark"), "The Mark is done")
	check(await until(func() -> bool: return not act.cast.has("scholar"), 40.0), "and he goes his way")


# ---------- The King's Falconer ----------

func _the_falconer() -> void:
	print("--- The King's Falconer")
	check(await until(func() -> bool: return step("the_falconer") == "ambrose", 6.0), "ask the priest who wrote it down")
	await go(ground(-290.0, 148.0), 10.0)
	await talk_to("aldric")
	check(step("the_falconer") == "register" and said("held the candle"), "Father Ambrose held the candle")
	var book: Interactable = null
	await go(ground(-296.6, 164.4), 10.0)
	for n in get_nodes_in_group("interactables"):
		if n is Interactable and n.label == "Open the old register":
			book = n
	check(book != null, "the register is at the back of the library")
	if book:
		p.global_position = book.global_position + Vector3(0.8, 0.2, 0)
		await wait(0.2)
		book.use()
		await play_until(func() -> bool: return step("the_falconer") == "falcon", 20.0)
	check(step("the_falconer") == "falcon" and said("aged four"), "a child of four, crossed out with one careful stroke")
	var marks: Array = act.cfg.mews.marks
	for i in marks.size():
		await go(ground(float(marks[i][1]) + 4.0, float(marks[i][2]) + 5.0), 10.0)
		check(await until(func() -> bool: return int(st.flags.get("mews_lead", 0)) > i, 8.0), "the falcon waits on mark %d, and flies on" % (i + 1))
	check(act.bird != null, "with its bells on")
	await go(act.mews.spot(6.0, 9.5), 10.0)
	check(await play_until(func() -> bool: return st.has_flag("mews_found"), 40.0), "it goes home to a woman's fist")
	check(said("Who's asking"), "her name is Maelis")
	check(await until(func() -> bool: return act._riders.size() == 3, 10.0), "three of Lord Odran's men come up the path")
	var men := act._riders.duplicate()
	await wait(2.0)
	check(men.all(func(s: Soldier) -> bool: return s.is_hostile_to_player()), "they want her, and you are in the way")
	await beat(men)
	check(men.all(func(s: Variant) -> bool: return not is_instance_valid(s) or s.given_up() or s.state == "gone"), "they have had enough before they are dead")
	check(await play_until(func() -> bool: return st.has_flag("riders_beaten"), 15.0) and await until(func() -> bool: return step("the_falconer") == "perrin", 5.0), "and there is a boy who can't put his sword down")
	await wait(0.6)
	await talk_to("perrin")
	check(st.has_flag("perrin_free") and not act.who("perrin").body.sword_hand.visible, "she says a word, and his hand opens")
	await play_until(func() -> bool: return step("the_falconer") == "freed" and not story.in_dialogue(), 8.0)
	await wait(0.8)
	await talk_to("perrin", ["tell the others"])
	check(st.flags.get("perrin", "") == "tell", "he goes back to tell the others")
	await talk_to("maelis", ["You have my word"])
	check(act.done("the_falconer") and st.flags.get("maelis_promise", "") == "given", "nobody crowns her unless she says so")
	check(int(st.flags.oath.choices.get("promise", 0)) == 1, "and that is remembered")


# ---------- Word from the Crown ----------

func _the_roll() -> void:
	print("--- Word from the Crown")
	await go(LastMuster.instance.spot(4.0, 9.0), 12.0)
	check(await until(func() -> bool: return act.cast.has("maelis") and act.who("maelis").global_position.distance_to(LastMuster.instance.middle) < 12.0, 12.0), "she is at the Last Muster before you")
	await until(func() -> bool: return act.roll.figures.size() == 39, 8.0)
	check(act.roll.figures.size() == 39 and act.roll.captain != null, "thirty-nine in their ranks, and one before them")
	check(act.roll.figures.all(func(f: Dictionary) -> bool: return f.light < 0.1), "by day they are only armour")
	await talk_to("maelis", ["until dark"])
	check(await until(func() -> bool: return act.roll.is_night(), 6.0), "you wait with her until dark (%.1f h)" % world.sky.time_of_day)
	await wait(1.2)
	p.respawn(act.who("maelis").global_position + Vector3(1.8, 0.1, 1.2))
	check(await play_until(func() -> bool: return st.has_flag("roll_begun") and act.roll.reading, 40.0), "she reads")
	check(act.roll.figures.any(func(f: Dictionary) -> bool: return f.light > 0.5), "and there is a light in every helm")
	check(act.bar().size() == 2, "how many are left stands over it")
	var r := act.roll
	check(await until(func() -> bool: return not r.live().is_empty(), 14.0), "one steps out of the ranks")
	Engine.time_scale = 2.0
	var stand := LastMuster.instance.spot(act.cfg.roll_call.stand[0], act.cfg.roll_call.stand[1])
	check(await until(func() -> bool: return r._crowding(stand) != null, 25.0), "and goes to her, and stands over her")
	var was := r.read
	await wait(3.0)
	check(r._crowding(stand) == null or r.read <= was + 1, "with him breathing on the paper she can't read (%d, %d)" % [was, r.read])
	var t0 := Time.get_ticks_msec()
	while r.read < 39 and Time.get_ticks_msec() - t0 < 120000:
		for f in r.live():
			if f.live.global_position.distance_to(stand) < 5.0:
				f.live.take_hit(60.0, p.global_position)
				if f.live.alive():
					f.live.stagger()
		await wait(0.25)
	Engine.time_scale = 1.0
	check(r.read == 39, "you keep them off, and she reads every name (%d)" % r.read)
	check(await play_until(func() -> bool: return st.has_flag("roll_called"), 45.0), "and the last of them is told that he can stop")
	check(r.captain.state == "released" and r.figures.all(func(f: Dictionary) -> bool: return f.called), "nobody is left standing")
	check(act.bar().is_empty() and not p.in_conversation, "it is over")
	await talk_to("maelis")
	check(act.done("word_from_the_crown") and RollCall.has_word(st), "you have her word, for any more of them you meet")


# ---------- The House of Valcourt ----------

func _three_ways() -> void:
	print("--- The House of Valcourt")
	check(await until(func() -> bool: return step("house_of_valcourt") == "plan", 6.0), "now for Lord Odran")
	await talk_to("maelis")
	check(step("house_of_valcourt") == "ways", "the book, the pay, the captain")
	await talk_to("maelis")
	check(step("house_of_valcourt") == "ways" and said("three people walking into a wall"), "one of them at least")
	check(q.objective_position() != Vector3.INF and q.objective_name() in ["The Book", "The Pay", "The Captain"], "the marker leads to one of them (%s)" % q.objective_name())
	check(act.crown.guards() == 7, "eight men, less what Perrin told them (%d)" % act.crown.guards())

	# The captain
	await go(act.ways.post_spot(6.0, 5.0), 10.0)
	check(await until(func() -> bool: return act.cast.has("marr") and act.ways._camp != null, 8.0), "Thessaly Marr is at the west road post, counting")
	await talk_to("marr", ["draw your sword", "How many are left", "What is happening", "only don't raise it"])
	if not st.has_flag("marr_turned"):
		await talk_to("marr", ["How many are left", "What is happening", "only don't raise it"])
	check(st.has_flag("marr_turned") and said("like lamps"), "she says it herself")

	# The pay
	await go(ground(-704.0, 3.0), 9.0)
	check(await until(func() -> bool: return act.ways.wagon != null, 10.0), "by day the tax wagon is on the road")
	if act.ways.wagon:
		check(act.ways.wagon.global_position.distance_to(p.global_position) > 40.0, "it comes from far off (%.0f m)" % act.ways.wagon.global_position.distance_to(p.global_position))
		var from: Vector3 = act.ways.wagon.global_position
		Engine.time_scale = 3.0
		check(await until(func() -> bool: return act.ways._halted, 40.0), "and stops in front of you (it has come %.0f m)" % act.ways.wagon.global_position.distance_to(from))
		Engine.time_scale = 1.0
		p.respawn(act.ways.wagon.global_position + Vector3(-4.0, 0.2, 4.0))
		check(await until(func() -> bool: return act.ways._fight, 5.0), "come nearer, and they fight")
		await beat(act.ways.escort)
		check(await until(func() -> bool: return act.ways._chest != null, 6.0), "nobody is guarding it any more")
		if act.ways._chest:
			act.ways._chest.use()
			await play_until(func() -> bool: return st.flags.has("tax_pay") and act.scene == "", 25.0, ["Give it to his guard"])
	check(str(st.flags.get("tax_pay", "")) == "guard", "their pay goes to the people it was kept from")

	# The book
	await go(act.ways.hall(23.5, -0.5, -54.0), 22.6)
	check(await until(func() -> bool: return act.cast.has("vc_maid") and not act.ways.watch.is_empty(), 12.0), "Nell is at the servants' door, and men with lanterns are in the house")
	await wait(1.5)
	var nell: Villager = act.who("vc_maid")
	check(nell.global_position.distance_to(act.ways.hall(22.0, -0.6, -50.4)) < 1.2, "she stands outside it (%.1f m off)" % nell.global_position.distance_to(act.ways.hall(22.0, -0.6, -50.4)))
	await talk_to("vc_maid")
	check(st.has_flag("nell_in"), "you may come in")
	var man: ValcourtWays.Watchman = act.ways.watch[1]
	p.respawn(man.global_position + Vector3(sin(man.rotation.y), 0.1, cos(man.rotation.y)) * 2.6)
	await until(func() -> bool: return act.ways._elara_waits or act.scene == "caught", 3.0)
	check(await until(func() -> bool: return act.scene == "caught", 6.0), "one of them holds up his lantern")
	await play_until(func() -> bool: return act.scene == "", 15.0)
	var out := act.ways.in_house(p.global_position)
	check(out.z > 55.0 and not p.in_conversation and not st.has_flag("valcourt_book"), "and sees you to the gate (%.0f, %.0f)" % [out.x, out.z])
	# Past them, this time.
	for w in act.ways.watch:
		w.set_process(false)
	p.respawn(act.ways.hall(26.9, Palace.PH1 + 0.1, 0.35))
	await wait(1.0)
	check(act.ways._elara_waits, "Elara waits with Nell")
	check(act.ways._book != null and act.ways._book.global_position.distance_to(p.global_position) < 2.6, "the book of oaths lies in the Royal Study")
	for n in act.ways._book.find_children("*", "Interactable", true, false):
		n.use()
		break
	await play_until(func() -> bool: return st.has_flag("valcourt_book") and act.scene == "", 20.0)
	check(st.has_flag("valcourt_book") and said("Two hundred and eleven names"), "two hundred and eleven names")
	await go(act.ways.hall(23.5, -0.5, -58.0), 23.2)
	await wait(1.0)
	check(act.ways.watch.is_empty() and Companion.with_you() and not act.ways._elara_waits, "out again, and she is with you")
	check(act.crown.guards() == int(act.cfg.court.fewest), "and hardly anybody is left who will stand behind him (%d)" % act.crown.guards())
	await go(LastMuster.instance.spot(4.0, 6.0), 9.0)
	check(await until(func() -> bool: return act.cast.has("maelis"), 8.0), "back to Maelis")
	await talk_to("maelis")
	check(act.done("house_of_valcourt"), "dusk, then")


# ---------- The Iron Crown ----------

func _the_crown() -> void:
	print("--- The Iron Crown")
	var c := act.crown
	await go(act.ways.hall(1.5, -0.5, 62.0), 12.0)
	check(await until(func() -> bool: return act.cast.has("maelis") and act.who("maelis").global_position.distance_to(p.global_position) < 14.0, 30.0), "she waits at the gate")
	await talk_to("maelis", ["Wait with her"])
	check(await until(func() -> bool: return c.is_dusk(), 6.0), "until dusk (%.1f h)" % world.sky.time_of_day)
	await wait(1.5)
	p.respawn(act.ways.hall(0.0, -0.5, 22.0))
	check(await play_until(func() -> bool: return c.stage == "court" and act.cast.has("odran"), 10.0), "Lord Odran is on his steps")
	check(c.men.size() == 2, "with the two who are left (%d)" % c.men.size())
	check(await play_until(func() -> bool: return st.has_flag("court_entered") and c.stage == "guard", 60.0), "words come first")
	check(said("a girl who died when she was four") and said("I've counted, my lord"), "and the captain has counted")
	var held_at: float = world.sky.time_of_day
	await wait(3.0)
	check(not p.in_conversation and p.camera.current, "the fight is yours")
	check(not act.bar().is_empty(), "his name stands over it")
	check(story.villagers.all(func(v: Villager) -> bool: return not v.id.begins_with("vc_") or act.cast.has(v.id) or v.hiding), "his household keeps indoors")
	await beat(c.men)
	check(await play_until(func() -> bool: return c.stage == "marshal" and c.odran != null, 20.0), "nobody is in front of him: he comes down himself")
	var o := c.odran
	check(not act.who("odran").body.visible, "there is only one of him")
	await wait(0.8)
	var hp := o.health
	o.take_hit(100.0, p.global_position)
	check(absf(hp - o.health - 30.0) < 1.0, "while the stone is lit little can hurt him (%.0f of 100)" % (hp - o.health))
	p.respawn(act.ways.hall(0.0, -0.5, 21.0))
	await until(func() -> bool: return p.is_on_floor() and o.state == "fight", 6.0)
	o._order_t = 0.0
	check(await until(func() -> bool: return p.bound_t > 0.0, 8.0), "his ring closes round your feet")
	p.oath.cd["oathguard"] = 0.0
	p.oath_pressed = true
	check(await until(func() -> bool: return o.dark_t > 0.0, 3.0) and p.bound_t <= 0.0, "you say your own word: it breaks, and his stone goes dark (%.1f s)" % o.dark_t)
	hp = o.health
	o.take_hit(100.0, p.global_position)
	check(hp - o.health > 100.0, "now he can be hurt (%.0f of 100)" % (hp - o.health))
	check(absf(world.sky.time_of_day - held_at) < 0.3, "the sun waits (%.2f h)" % world.sky.time_of_day)
	o.dark_t = 9.0
	for k in 12:
		if o.state != "spent" and c.stage == "marshal":
			o.dark_t = 9.0
			o.take_hit(100.0, p.global_position)
		await wait(0.05)
	check(c.stage == "tyranny" and o.health > 1.0, "at %.0f of his strength he calls the dead" % o.health)
	check(await play_until(func() -> bool: return not c.ghosts.is_empty(), 30.0), "empty armour comes out of his front door (%d)" % c.ghosts.size())
	Engine.time_scale = 2.0
	var t0 := Time.get_ticks_msec()
	while c.stage == "tyranny" and Time.get_ticks_msec() - t0 < 60000:
		var her: Villager = act.who("maelis")
		for g in c._haunting():
			if g.global_position.distance_to(her.global_position) < 5.0:
				g.stagger()
		await wait(0.4)
	Engine.time_scale = 1.0
	check(c.stage == "last" and c._haunting().is_empty(), "Maelis finds their names")
	check(o.alive() and not o.aside, "there is nobody behind him any more")
	for k in 14:
		if c.stage == "last" and o.state != "spent":
			o.dark_t = 9.0
			o.take_hit(100.0, p.global_position)
		await wait(0.05)
	check(await play_until(func() -> bool: return st.has_flag("odran_beaten"), 45.0), "Kneel, he says, and nothing holds you")
	check(said("You never asked me for anything"), "you have sworn him nothing")
	check(await play_until(func() -> bool: return act.scene == "", 30.0), "he takes off the crown and sits down")
	check(act.who("odran").body.visible and c.men.is_empty() and act.bar().is_empty(), "nobody is dead")
	check(c._crown != null and c._stone_ask.enabled and not c._crown_ask.enabled, "the crown lies on the steps, and the stone is still on his arm")
	c._stone_ask.use()
	await play_until(func() -> bool: return st.has_flag("law_taken") and act.scene == "", 25.0)
	check("o_binding" in st.skills and st.oath_power == "binding_law", "the Law is yours: Binding Law")
	check(await until(func() -> bool: return act.done("the_iron_crown"), 4.0), "The Iron Crown is done")


# ---------- Who Wears It ----------

func _who_wears_it() -> void:
	print("--- Who Wears It")
	var c := act.crown
	check(await until(func() -> bool: return step("who_wears_it") == "hear", 6.0), "everybody is looking at you")
	check(await until(func() -> bool: return act.cast.has("marr") and act.cast.has("maelis") and act.cast.has("odran"), 6.0), "the three of them wait on the steps")
	for id in ["maelis", "odran", "marr"]:
		await talk_to(id)
	check(st.has_flag("odran_heard") and said("You feed them, and you open your hand") and said("Let them shout"), "you hear all three")
	check(IronCrown.ruler(st) == "" and IronCrown.price(st) == 1.0, "nothing is settled yet")
	p.respawn(act.ways.hall(0.5, -0.5, 16.4))
	await until(func() -> bool: return c._crown_ask != null and c._crown_ask.enabled, 4.0)
	c._crown_ask.use()
	check(await play_until(func() -> bool: return st.has_flag("crown_settled") and act.scene == "", 40.0, ["Ask Maelis"]), "you ask her")
	check(said("...You remembered") and str(st.flags.get("crown", "")) == "maelis" and str(st.flags.get("crown_how", "")) == "asked", "and she says yes")
	check(c._whose == "caldor" and c._crown == null, "the crowned tree is back on Valcourt")
	check(IronCrown.price(st) < 1.0 and world.services._town() != null, "and the taxes have come down")
	check(await until(func() -> bool: return step("who_wears_it") == "nell", 4.0), "somebody is trying to catch Elara's eye")
	check(await until(func() -> bool: return act.cast.has("vc_maid") and act.who("vc_maid").global_position.distance_to(c.post("door").at) < 2.0, 6.0), "Nell is by the door")
	await talk_to("vc_maid")
	check(st.has_flag("act1_done") and act.done("who_wears_it"), "East. She went east.")
	check(said("Who carries a lantern in the middle of the day"), "with somebody who carries a lantern by day")
	check(int(st.flags.oath.score) >= 4, "the hidden score of the oath stands at %d" % int(st.flags.oath.score))
	check(world.sky.hold_at == INF, "the sun goes down at last")
	# Saved, and loaded: it stays so.
	world.save_game()
	world._load_slot(SaveGame.latest_slot())
	await wait(2.0)
	st = world.state
	await go(act.ways.hall(25.0, 0.1, 0.4), 11.0)
	check(await until(func() -> bool: return act.cast.has("maelis") and act.who("maelis").global_position.distance_to(act.ways.hall(30.4, 0.0, 0.0)) < 2.0, 12.0), "after a load she is in the Audience Chamber")
	check(IronCrown.ruler(st) == "maelis" and c._whose == "caldor", "and has the west")
	check(not act.cast.has("vc_maid"), "Nell is back at her work")
