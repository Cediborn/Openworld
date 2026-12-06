extends SceneTree
## Valcourt Palace on foot (run: godot --headless --path game -s res://tests/integration/palace_walk_test.gd).
## From the ring road through the gate, round the fountain, up the steps into
## the Grand Foyer, and from there through the doors into every room.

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
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
