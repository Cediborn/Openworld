extends SceneTree
## World map and fast travel test (run: godot --headless --path game -s res://tests/integration/travel_test.gd).
## The journal map lists places; tapping one shows what it is and how far.
## You can only travel to places you've been. Travel is refused while
## something hunts you or in the Pit, and works otherwise: you arrive on dry
## ground near the place, never in water, a wall or a crowd of monsters, and
## your horse comes along. Brickton (Elder Tobin), the Vermilion Keep and
## Lantern Bay are all reachable.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func place(f: WorldFeatures, name: String) -> Array:
	for pt in f.map_points():
		if pt[0] == name:
			return pt
	return []


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	var p: Player = world.player
	var f: WorldFeatures = world.features
	var ex: Expansion = world.expansion
	var j: Journal = world.journal
	for n in ["Brickton Market Square", "The Vermilion Keep", "Lantern Bay Pier"]:
		check(not place(f, n).is_empty(), "the map shows " + n)

	# Not been there: no travel.
	j.open_journal("map")
	await wait(0.3)
	var keep := place(f, "The Vermilion Keep")
	j.map_sel = keep
	j._show_place()
	check(not keep[2] and j.travel_btn.disabled and j.travel_info.text.contains("haven't been"), "an unvisited place can't be travelled to")
	# Picking by tapping near its mark on the map.
	j.map_sel = []
	j.pick_place(j._to_map(keep[1]) + Vector2(6, 4))
	check(not j.map_sel.is_empty() and j.map_sel[0] == "The Vermilion Keep", "tapping its mark picks it")
	j.close_journal()

	# Visit the keep (discovering it), then go back to Brickton.
	p.global_position = Vector3(-100, world.data.height(-100, 145) + 1.0, 145)
	await wait(1.5)
	check(place(f, "The Vermilion Keep")[2], "visiting the keep marks it on the map")
	# There is something to read about a place you find: first that, then the road.
	check(world.story.in_dialogue() and ex.travel_block() != "", "with words on the screen you can't travel (%s)" % ex.travel_block())
	while world.story.in_dialogue():
		world.story._advance()
		await process_frame
	var brick := place(f, "Brickton Market Square")
	if not brick[2]:
		f.discovered["d_market"] = true
	check(ex.travel_block() == "", "nothing stops you travelling now")
	var why: String = await ex.fast_travel("Brickton Market Square", brick[1])
	await wait(0.6)
	var at := Vector2(p.global_position.x, p.global_position.z)
	check(why == "" and at.distance_to(brick[1]) < 20.0, "you arrive in Brickton (%.0f m from the square)" % at.distance_to(brick[1]))
	check(Water.depth_at(p.global_position) < 0.2 and p.is_on_floor(), "on dry ground, standing")

	# Hunted: no travelling.
	var c: Creature = f.spawn_creature("wolf", p.global_position + Vector3(8, 0, 0), "test:hunt")
	c.threat = p
	c.state = Creature.State.CHASE
	c.timer = 30.0
	await wait(0.2)
	check(ex.travel_block() != "", "with a wolf on your heels you can't travel (%s)" % ex.travel_block())
	why = await ex.fast_travel("The Vermilion Keep", keep[1])
	check(why != "" and at.distance_to(Vector2(p.global_position.x, p.global_position.z)) < 15.0, "and you stay put")
	c.take_hit(9999.0, p.global_position)
	await wait(0.3)

	# To the keep: arrive clear of walls; the horse comes too.
	why = await ex.fast_travel("The Vermilion Keep", keep[1])
	await wait(0.6)
	check(why == "" and Vector2(p.global_position.x, p.global_position.z).distance_to(keep[1]) < 20.0, "travel to the keep")
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	q.shape = cap
	q.transform = Transform3D(Basis(), p.global_position + Vector3(0, 1.0, 0))
	q.exclude = [p.get_rid()]
	check(p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(), "not inside a wall or anything solid")

	# The pier: arrives on the deck or the shore, not in the bay.
	f.discovered["d_lantern_pier"] = true
	why = await ex.fast_travel("Lantern Bay Pier", place(f, "Lantern Bay Pier")[1])
	await wait(0.6)
	check(why == "" and Water.depth_at(p.global_position) < 0.2, "Lantern Bay: on the pier or shore, dry (%.2f)" % p.global_position.y)

	# In the Pit: no.
	FightClub.match_on = true
	check(ex.travel_block().contains("Pit"), "not in the middle of a Pit fight")
	FightClub.match_on = false

	print("travel_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
