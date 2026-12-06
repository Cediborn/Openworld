extends SceneTree
## Swanmere Castle on foot (run: godot --headless --path game -s res://tests/integration/chateau_walk_test.gd).
## Walk from the road over the bridge, through the gate into the courtyard,
## through each doorway into every room of the ground floor, then up the
## courtyard stair and right round the upper storey.

var world: Node
var p: Player
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## Steers with the stick towards `to` (world, flat) until within 0.8 m or `secs` pass.
func walk_to(to: Vector3, secs := 20.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.8:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		while world.story.in_dialogue():   # the discovery's lines: read and closed
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	return false


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Chateau test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	var c: Chateau = world.expansion.chateau
	check(c != null, "Swanmere Castle is built")
	var bank := c.to_global(Vector3(0, 0, 46.0))
	p.respawn(Vector3(bank.x, world.data.height(bank.x, bank.z) + 0.2, bank.z))
	for i in 10:
		await physics_frame
	check(await walk_to(c.to_global(Vector3(0, 0, 26.0))), "over the bridge to the gate")
	check(p.swim_state == "dry", "without falling in")
	check(await walk_to(c.to_global(Vector3(0, 0, 6.0))), "through the gate into the courtyard")
	check(absf(p.global_position.y - c.isle) < 0.3, "standing on the courtyard (%.2f, island %.2f)" % [p.global_position.y, c.isle])
	check(c.furnished and c.rooms.size() == 7, "the rooms are furnished as you arrive")
	for r in c.rooms:
		var rr: Node3D = r.root
		var outside := rr.to_global(r.door + Vector3(0, 0, 1.6))
		var inside := rr.to_global(r.door + Vector3(0, 0, -2.0))
		var ok: bool = await walk_to(outside) and await walk_to(inside, 8.0)
		check(ok, "into the %s" % r.name)
		check(await walk_to(outside, 8.0), "and back out")
	# Up the courtyard stair and round the upper storey.
	var up := c.isle + Chateau.H1
	check(c.upper_rooms.size() == 4, "the upper storey is furnished too (%d rooms)" % c.upper_rooms.size())
	check(await walk_to(c.to_global(Vector3(-12.3, 0, 8.1))), "to the foot of the courtyard stair")
	check(await walk_to(c.to_global(Vector3(-12.3, 0, 0.6)), 12.0), "up the stair to the landing")
	check(p.global_position.y > up - 0.3, "on the landing, a storey up (%.2f, floor %.2f)" % [p.global_position.y, up])
	check(await walk_to(c.to_global(Vector3(-16.5, 0, 0.8)), 8.0), "through the door into the upper storey")
	var route := [Vector3(-15.5, 0, -11.5), Vector3(0, 0, -12.5), Vector3(15.5, 0, -11.5), Vector3(16.5, 0, 0), Vector3(15.5, 0, 11.5), Vector3(0, 0, 12.5), Vector3(-15.5, 0, 11.5), Vector3(-16.5, 0, 0.8)]
	var all_up := true
	for q in route:
		var ok: bool = await walk_to(c.to_global(q), 15.0)
		all_up = all_up and ok and absf(p.global_position.y - up) < 0.4
		check(ok, "round the upper storey to %s" % str(q))
	check(all_up, "and on the upper floor all the way (%.2f)" % p.global_position.y)
	check(await walk_to(c.to_global(Vector3(-12.3, 0, 0.6)), 8.0) and await walk_to(c.to_global(Vector3(-12.3, 0, 8.1)), 12.0), "and back down the stair")
	for i in 60:   # let any step or drop off the stair land before reading the height
		await physics_frame
	check(absf(p.global_position.y - c.isle) < 0.4, "to the courtyard (%.2f)" % p.global_position.y)
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
