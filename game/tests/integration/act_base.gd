extends SceneTree
## What the tests of act 1's second half share (act_one_test.gd, act_one_ends_test.gd): a game that
## has got as far as the Stone Hart, and ways to go somewhere, hear people out and fight.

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
## Nothing keeps you hurt for long (off: you can be killed).
var hale := true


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
				if s is Soldier:
					s.decreed = 0.0
				s.take_hit(45.0, p.global_position)
		await physics_frame


## A new game with everything up to the Stone Hart behind you.
func begin(slot: String) -> void:
	seed(9)
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await until(func() -> bool: return world.booted, 300)
	world._new_game(slot, {"origin": "western_crowns", "class": "knight", "sex": "male", "name": "Rowan"})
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
		if hale and p and not p.dead:
			p.health = p.max_health)
	RegionStore.put("western_crowns", "ring.free", true)
	RegionStore.put("western_crowns", "ring.stage", 3)
	for f in ["oath_mark", "act1_begun", "hart_free", "muster_roll"]:
		st.set_flag(f)
	for id: String in BEFORE:
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	world.sky.time_of_day = 9.5


func finish() -> void:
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
