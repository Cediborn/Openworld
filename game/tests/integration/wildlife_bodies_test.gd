extends SceneTree
## Animals have a body only while you are near them (run: godot --headless --path game -s
## res://tests/integration/wildlife_bodies_test.gd -- --mobile). Walks up to the goats and away again and
## checks: far off they have no model and their kind's file isn't held; near, the same ones stand
## there, looking as they did; what happened to them stays (hurt, dead); and a horse left far away
## comes when you whistle, with a body by the time you see it.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func wait(secs: float) -> void:
	await create_timer(secs).timeout


func go(at: Vector3) -> void:
	world.player.global_position = Vector3(at.x, world.data.height(at.x, at.z) + 0.3, at.z)
	world.player.velocity = Vector3.ZERO
	await wait(2.2)


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	world._new_game()
	var p: Player = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	var wild: Wildlife = root.find_children("*", "Wildlife", true, false)[0]
	var bodies := func() -> int: return wild.animals.filter(func(c: Creature) -> bool: return c.model != null).size()
	var goats := wild.animals.filter(func(c: Creature) -> bool: return "Goat" in str(c.cfg.model))
	var file: String = goats[0].cfg.model

	# --- Far from the goats. ---
	await go(Vector3(500, 0, 206))
	check(wild.animals.size() > 100, "%d animals live in the world" % wild.animals.size())
	check(bodies.call() < 25, "only %d of them have a body" % bodies.call())
	check(goats.all(func(c: Creature) -> bool: return c.model == null and not c.visible), "the goats, far away, have none")
	check(not wild._kinds.has(file), "and their model isn't held")

	# --- Beside them. ---
	var goat: Creature = goats[0]
	await go(goat.home + Vector3(6, 0, 0))
	var near := goats.filter(func(c: Creature) -> bool: return c.model != null and c.visible)
	check(near.size() >= 2 and wild._kinds.has(file), "beside them they have (%d of %d)" % [near.size(), goats.size()])
	goat = near[0]
	var tint: float = goat.mat.get_shader_parameter("tint")
	var big := goat.model.scale.x
	check(goat.skeleton != null and goat.model_size.y > 0.3 and goat.is_processing() and goat.can_process(), "it stands there and goes about its day")
	goat.take_hit(5.0, goat.global_position + Vector3(0, 0, 3))
	var hurt := goat.health
	check(hurt < float(goat.cfg.get("health", 60.0)) and goat.alive(), "one is hurt (%.0f left)" % hurt)
	var other: Creature = near[1]
	other.take_hit(1.0e6, other.global_position + Vector3(0, 0, 3))
	check(not other.alive(), "and another killed")
	await wait(1.0)

	# --- Gone, and back. ---
	await go(Vector3(500, 0, 206))
	check(goat.model == null and goat.mat == null and goat.skeleton == null, "you leave: its body is put away")
	check(other.model != null, "the dead one keeps its body (it still lies there)")
	var at := goat.global_position
	await wait(1.0)
	check(goat.global_position == at and goat.health == hurt, "it stays where it was, and as hurt")
	await go(goat.home + Vector3(6, 0, 0))
	check(goat.model != null and goat.visible and goat.health == hurt, "back again, there it is, still hurt")
	check(is_equal_approx(goat.mat.get_shader_parameter("tint"), tint) and is_equal_approx(goat.model.scale.x, big), "and it is the same goat to look at")
	check(not other.alive(), "the dead one is still dead")

	# --- Horses. ---
	var stable: Stable = world.stable
	var white := stable.owned()
	var brown: Horse = stable.horses[2]
	await go(Vector3(-250, 0, -3))
	check(brown.model == null and not brown.can_process(), "the horses at the rail, far away, have no body either (%.0f m)" % brown.global_position.distance_to(p.global_position))
	check(stable.whistle() == "coming", "you whistle for yours")
	var had := INF
	var t := Time.get_ticks_msec()
	while white.is_coming() and Time.get_ticks_msec() - t < 60000:
		white._process(0.1)
		stable._look_t = 0.0
		await process_frame
		if white.model and had == INF:
			had = white.global_position.distance_to(p.global_position)
	check(had > 100.0 and had < 1000.0, "it has a body long before you see its face (%.0f m off)" % had)
	check(not white.is_coming() and white.global_position.distance_to(p.global_position) < 6.0 and white.model != null, "and comes")
	brown.set_ridden(p)
	check(brown.model != null, "nobody ever rides a horse without a body")
	brown.set_ridden(null)

	# --- The golem who means no harm. ---
	var golem: Creature = world.features.named("ashwarden")
	check(golem != null and golem.model == null, "the golem of the Ember Wastes, far off, has none")
	await go(golem.home + Vector3(12, 0, 0))
	check(golem.model != null and (golem.mat.get_shader_parameter("glow_color") as Color).is_equal_approx(Color(0.4, 1.0, 0.5)), "it has when you visit, and glows green")
	print("RESULT %d fails" % fails)
	quit(1 if fails else 0)
