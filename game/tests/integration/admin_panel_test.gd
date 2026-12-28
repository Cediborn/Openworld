extends SceneTree
## Admin panel (run: godot --headless --path game -s res://tests/integration/admin_panel_test.gd).
## Boots the real world and checks every tab's actions: opening pauses the
## game and closing resumes it; teleport puts the player on the ground at the
## place; the story can be put at any chapter; a creature and a boss spawn in front of the player; a world event can
## be started; time and weather change; god mode keeps health full; levels,
## coins and items are given.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 240000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game()
	await process_frame
	var a: AdminPanel = world.admin
	check(a != null, "the admin panel exists (admin_panel flag is on)")
	if a == null:
		quit(1)
		return
	var p: Player = world.player

	# Open and close.
	check(not a.is_open(), "the panel starts closed")
	a.open()
	check(a.is_open() and paused, "opening the panel pauses the game")
	a.close()
	check(not a.is_open() and not paused, "closing it resumes the game")

	# Travel.
	check(a._places.size() >= 10, "%d places to travel to" % a._places.size())
	a.teleport(-452.55, 470.0)
	var ground: float = world.data.height(-452.55, 470.0)
	check(Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(-452.55, 470.0)) < 0.5, "teleport moves the player")
	check(absf(p.global_position.y - ground) < 1.0, "and puts them on the ground (%.1f vs %.1f)" % [p.global_position.y, ground])
	a.teleport(0, 40)
	await process_frame

	# Story: every chapter, there and back again.
	var act := ActOne.instance
	var q: Quests = world.quests
	for k in [4, 1, 5, 0, 2, 3]:
		var id: String = StoryJump.CHAPTERS[k][0]
		check(a.story_to(id), "to %s" % id)
		var n: int = StoryJump.ROAD.find(id)
		await create_timer(0.5).timeout
		await world.streamer.load_around(p.global_position)
		await create_timer(1.5).timeout
		check(q.is_active(id) and q.tracked == id and StoryJump.ROAD.slice(0, n).all(func(e: String) -> bool: return act.done(e)) and StoryJump.ROAD.slice(n + 1).all(func(e: String) -> bool: return not q.q.has(e)), "it has begun, with what goes before it done and nothing after it")
		check(world.state.level >= int(StoryJump.CHAPTERS[k][3]) and Companion.with_you() and not p.dead, "you are level %d, and Elara is with you" % world.state.level)
		var who: String = {"the_mark": "scholar", "word_from_the_crown": "maelis", "house_of_valcourt": "maelis", "the_iron_crown": "odran", "who_wears_it": "odran"}.get(id, "")
		if who != "":
			var t := Time.get_ticks_msec()
			while not (act.cast.has(who) and act.who(who).global_position.distance_to(p.global_position) < 70.0) and Time.get_ticks_msec() - t < 12000:
				await process_frame
			check(act.cast.has(who) and act.who(who).global_position.distance_to(p.global_position) < 70.0, "%s is there" % who)
	a.teleport(0, 40)
	await create_timer(0.5).timeout

	# Spawn.
	var f: WorldFeatures = world.features
	var before := f.get_child_count()
	check(a.spawn("wolf", 3) == 3, "three wolves spawn")
	var boss_id: String = f.boss_cfg.keys()[0]
	check(a.spawn(boss_id, 1) == 1, "a boss (%s) spawns" % boss_id)
	check(f.get_child_count() >= before + 4, "they are in the world")

	# Events.
	check(WorldDirector.instance != null and WorldDirector.instance.events.size() > 0, "the event list is filled")
	a.start_event("bard_song")   # may refuse at this spot; it must report why, not crash
	check(a.status.text != "", "starting an event reports the result (%s)" % a.status.text)

	# World.
	a.set_hour(23.0)
	check(absf(world.sky.time_of_day - 23.0) < 0.01, "time set to night")
	a.set_weather("storm")
	check(world.weather.kind == "storm", "weather set to storm")

	# Player.
	var lvl: int = world.state.level
	a.add_levels(2)
	check(world.state.level == lvl + 2, "two levels added (%d -> %d)" % [lvl, world.state.level])
	var coins: int = world.state.coins
	a.give_coins(500)
	check(world.state.coins == coins + 500, "500 coins given")
	var kinds := a.give_everything()
	check(kinds > 10 and world.state.count("potion") >= 10, "every item given (%d kinds)" % kinds)
	a.god_mode = true
	p.health = 1.0
	a._process(0.016)
	check(p.health == p.max_health, "god mode keeps health full")

	print("admin panel: %d failures" % fails)
	quit(1 if fails else 0)
