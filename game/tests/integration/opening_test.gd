extends SceneTree
## The first morning (run: godot --headless --path game -s res://tests/integration/opening_test.gd).
## A new player is never left wondering where to go: you start at your own gate with
## the arrow on Maren; she, the well, the goats, a boar and Elara follow, then your
## bed; the wolves come that night, and in the morning the arrow is on Maren again.

var checks := 0
var fails := 0
var world: Node


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + what)


func wait(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame


func until(f: Callable, secs := 12.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if f.call():
			return true
		await process_frame
	return f.call()


## Finishes whatever is being said, answering `choice` if asked.
func hear_out(choice := 0) -> void:
	for i in 60:
		if not world.story.in_dialogue():
			return
		if world.hud.has_choices():
			world.story._choose(choice)
		else:
			world.story._advance()
		await wait(0.12)


## The arrow on screen points within `near` metres of here.
func arrow(at: Vector3, near := 6.0) -> bool:
	return world.hud.objective_pos != Vector3.INF and Vector2(world.hud.objective_pos.x - at.x, world.hud.objective_pos.z - at.z).length() < near


func step() -> String:
	var q: Quests = world.quests
	return str(q.current_step(q.tracked).get("id", "")) if q.tracked != "" and q.is_active(q.tracked) else ""


## Walks up to somebody and speaks with them, as the player would.
func speak(id: String) -> void:
	var v: Villager = world.story.by_id[id]
	world.player.respawn(v.global_position + Vector3(1.4, 0.3, 0))
	await until(func() -> bool: return v.lod == 0 and v.visible and not v.hiding, 6.0)
	world.player.respawn(v.global_position + Vector3(1.4, 0.3, 0))
	await wait(0.8)
	await hear_out()   # (what you see as you come to a new place)
	if not await until(func() -> bool: return world.story.focus == v, 5.0):
		print("  (%s is not who you'd speak to here: %s)" % [id, world.story.focus])
	world.story.interact()
	await wait(0.3)
	await hear_out()


## Uses the thing this step has put in the world, where the arrow points.
func use() -> void:
	var q: Quests = world.quests
	var key := "%s/%d/0" % [q.tracked, q.q[q.tracked].step]
	var it: Interactable = q.entities[key][0]
	world.player.respawn(it.global_position + Vector3(1.0, 0.3, 0.6))
	await wait(0.8)
	await hear_out()
	check(arrow(it.global_position, 1.0), "the arrow is on it (%s)" % it.label)
	if not await until(func() -> bool: return world.story.focus == it, 4.0):
		var f = world.story.focus
		print("  (what you'd use here is %s, not \"%s\")" % [f.label if f is Interactable else f, it.label])
	it.use()
	await wait(0.6)
	await hear_out()


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	world._new_game("opening")
	var p: Player = world.player
	var q: Quests = world.quests
	var farm: BricktonFarm = world.expansion.farm
	world.weather.set_weather("clear", 1000.0)
	await wait(0.8)

	var gate: Vector3 = world.expansion.home_gate()
	check(p.global_position.distance_to(gate) < 8.0, "a new adventure starts at your own garden gate (%s)" % p.global_position)
	check(q.tracked == "last_quiet_day" and step() == "maren", "with something to do: %s" % q.tracker_text(q.tracked).replace("\n", " / "))
	var maren: Villager = world.story.by_id.maren
	check(arrow(maren.global_position) and world.hud.objective_text == "Maren", "the arrow is on Maren, by name (\"%s\", %d m)" % [world.hud.objective_text, int(p.global_position.distance_to(world.hud.objective_pos))])
	check(p.global_position.distance_to(maren.global_position) < 150.0 and not maren.hiding, "she is a short walk away, and up")
	for id in ["maren", "elara"]:
		check(world.state.has_flag("met:" + id), "%s is in your journal from the start" % id)

	await speak("maren")
	check(step() == "well", "she sends you to the well (%s)" % step())
	await use()
	check(step() == "trough", "then to the goats' trough (%s)" % step())
	await use()
	await hear_out()
	check(step() == "boar", "then there's a boar in the cabbages (%s)" % step())
	await until(func() -> bool: return get_nodes_in_group("creatures").any(func(c: Node) -> bool: return c is Creature and c.cfg.get("model", "").contains("Boar") and arrow(c.global_position, 3.0)))
	for c in get_nodes_in_group("creatures"):
		if c is Creature and arrow(c.global_position, 3.0):
			check(c.cfg.model.contains("Boar") and farm.cfg.fields[1].rect[0] - 4.0 < c.global_position.x, "the arrow is on the boar, among the cabbages (%s)" % c.global_position)
			for i in 80:
				if c.alive():
					c.take_hit(60.0, p.global_position)
					await process_frame
			break
	await wait(1.0)
	await hear_out()
	check(step() == "elara", "then a loaf for Elara (%s)" % step())
	await wait(1.0)
	var elara: Villager = world.story.by_id.elara
	check(arrow(elara.global_position) and world.hud.objective_text == "Elara", "the arrow is on Elara, by name (\"%s\")" % world.hud.objective_text)
	check(elara.global_position.distance_to(farm.elara_home.door_out) < 14.0, "she is at her own door")
	var had: int = world.state.count("potion")
	await speak("elara")
	check(world.state.count("potion") == had + 2, "she gives you two draughts")
	await until(func() -> bool: return arrow(gate, 14.0), 3.0)
	check(step() == "sleep" and arrow(gate, 14.0), "then home to bed (%s)" % step())

	# Anyone you know can be found from the journal, wherever they have got to.
	world.journal.open_journal("people")
	var i: int = world.journal.list_ids.find("maren")
	check(i >= 0, "Maren is in the journal's People")
	world.journal.list.select(i)
	world.journal._select(i)
	check(world.journal.action_btn.visible and world.journal.action_btn.text == "Show me the way", "with a button that leads to her")
	world.journal._action()
	world.journal.close_journal()
	await wait(0.4)
	check(world.hud.waypoint_name == "Maren Holloway" and Vector2(world.hud.waypoint_pos.x - maren.global_position.x, world.hud.waypoint_pos.z - maren.global_position.z).length() < 3.0, "the way to her is on the screen (%s)" % world.hud.waypoint_name)
	world.state.flags.erase("waypoint")

	# The night: whatever the hour you turn in, the wolves come while you sleep.
	p.respawn(gate + Vector3(0, 0.3, 0))
	await wait(0.6)
	world.expansion.sleep(7.0)
	await until(func() -> bool: return farm.stage() == "raided", 20.0)
	check(farm.stage() == "raided", "the wolves break in while you sleep (day %d, %.1f h)" % [world.sky.day, Villager.hour])
	await until(func() -> bool: return q.is_active("empty_pen"), 10.0)
	check(q.is_done("last_quiet_day"), "the quiet day is over")
	await until(func() -> bool: return world.story.in_dialogue(), 8.0)
	check(world.story.in_dialogue(), "Tansy is at the door")
	await hear_out()
	await wait(1.0)
	check(q.tracked == "empty_pen" and step() == "hear", "the next quest has begun by itself (%s, %s)" % [q.tracked, step()])
	check(arrow(maren.global_position) and maren.global_position.distance_to(Vector3(-396, maren.global_position.y, 107.5)) < 8.0, "and the arrow is on Maren, at the broken pen")
	await speak("maren")
	check(step() == "fence", "she tells you what happened (%s)" % step())

	# An older save, already looking over the fence when Maren's part became a step of its own.
	q.load_state({"quests": {"empty_pen": {"state": "active", "step": 0, "prog": {}, "rewarded": false}}, "tracked": "empty_pen"})
	check(step() == "fence", "an older save stays where it was (%s)" % step())

	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
