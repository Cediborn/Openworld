extends SceneTree
## Valcourt Palace on foot (run: godot --headless --path game -s res://tests/integration/palace_walk_test.gd).
## From the ring road through the gate, round the fountain, up the steps into
## the Grand Foyer, and from there through the doors into every room; then
## up the stairs and through every room of the upper storey.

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


var pal: Palace
var by_name := {}


## The doorways from the foyer to a room, in order.
func chain(r: Dictionary) -> Array:
	var out := []
	while r.from != "":
		out.push_front(r)
		r = by_name[r.from]
	return out


func through(r: Dictionary, inward: bool) -> bool:
	var rr: Node3D = r.root
	var outside := rr.to_global(r.door + Vector3(0, 0, 1.6))
	var inside := rr.to_global(r.door + Vector3(0, 0, -1.8))
	if inward:
		return await walk_to(outside, 15.0) and await walk_to(inside, 8.0)
	return await walk_to(inside, 15.0) and await walk_to(outside, 8.0)


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Palace test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	pal = world.expansion.palace
	check(pal != null, "Valcourt Palace is built")
	var start := pal.to_global(Vector3(0, 0, Palace.FENCE.y + 30.0))
	p.respawn(Vector3(start.x, world.data.height(start.x, start.z) + 0.3, start.z))
	for i in 10:
		await physics_frame
	check(await walk_to(pal.to_global(Vector3(0, 0, Palace.FENCE.y - 3.0)), 25.0), "up the drive and through the gate")
	var walked := true
	for w in [Vector3(0, 0, 50.0), Vector3(4.8, 0, 38.0), Vector3(4.8, 0, 24.0), Vector3(0, 0, Palace.MD * 0.5 + 7.0)]:
		walked = walked and await walk_to(pal.to_global(w))
	check(walked, "through the arcade, round the fountain to the steps (at %s)" % pal.to_local(p.global_position))
	check(await walk_to(pal.to_global(Vector3(0, 0, 2.0))), "up the steps into the Grand Foyer")
	check(absf(p.global_position.y - pal.isle) < 0.3, "standing on the foyer floor (%.2f, floor %.2f)" % [p.global_position.y, pal.isle])
	check(pal.furnished and pal.rooms.size() == 8, "the rooms are furnished as you arrive")
	for r in pal.rooms:
		by_name[r.name] = r
	for r in pal.rooms:
		if r.from == "":
			continue
		var path := chain(r)
		var ok := true
		for step in path:
			ok = ok and await through(step, true)
		check(ok, "into the %s" % r.name)
		path.reverse()
		for step in path:
			ok = ok and await through(step, false)
		check(ok and await walk_to(pal.to_global(Vector3(0, 0, 2.0))), "and back to the foyer")
	# Up the stairs: a side flight to the landing, the middle flight to the upper storey.
	var back := -Palace.MD * 0.5 + Chateau.T * 0.5
	var up := pal.isle + Palace.PH1
	check(pal.upper_rooms.size() == 5, "the upper storey is furnished too (%d rooms)" % pal.upper_rooms.size())
	var climbed: bool = await walk_to(pal.to_global(Vector3(4.4, 0, back + 6.6)), 15.0) and await walk_to(pal.to_global(Vector3(4.4, 0, back + 1.4)), 10.0)
	check(climbed and p.global_position.y > pal.isle + 2.2, "up a side flight to the landing (%.2f at %s)" % [p.global_position.y - pal.isle, pal.to_local(p.global_position)])
	climbed = await walk_to(pal.to_global(Vector3(0, 0, back + 1.4)), 8.0) and await walk_to(pal.to_global(Vector3(0, 0, -0.8)), 10.0)
	check(climbed and absf(p.global_position.y - up) < 0.4, "up the middle flight to the upper storey (%.2f, floor %.2f)" % [p.global_position.y, up])
	for e in [["King's Bedchamber", [Vector3(6, 0, 0), Vector3(12, 0, 0), Vector3(16.5, 0, 0)]], ["Royal Study", [Vector3(22, 0, 0), Vector3(26, 0, 0), Vector3(27, 0, 3.0)]],
			["Queen's Bedchamber", [Vector3(26, 0, 0), Vector3(12, 0, 0), Vector3(0, 0, 2.0), Vector3(-6, 0, 0), Vector3(-12, 0, 0), Vector3(-16.5, 0, 0)]], ["Portrait Gallery", [Vector3(-22, 0, 0), Vector3(-27, 0, 0), Vector3(-29, 0, 0)]]]:
		var ok := true
		for q in e[1]:
			ok = ok and await walk_to(pal.to_global(q), 15.0)
		check(ok and absf(p.global_position.y - up) < 0.4, "upstairs into the %s (%.2f)" % [e[0], p.global_position.y])
	var down: bool = await walk_to(pal.to_global(Vector3(-12, 0, 0)), 15.0) and await walk_to(pal.to_global(Vector3(0, 0, -0.8)), 15.0)
	down = down and await walk_to(pal.to_global(Vector3(0, 0, back + 1.4)), 10.0) and await walk_to(pal.to_global(Vector3(-4.4, 0, back + 1.4)), 8.0) and await walk_to(pal.to_global(Vector3(-4.4, 0, back + 6.8)), 10.0)
	check(down and absf(p.global_position.y - pal.isle) < 0.4, "and back down to the foyer (%.2f)" % (p.global_position.y - pal.isle))
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
