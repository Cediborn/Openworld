extends SceneTree
## The horses' path finder (run: godot --headless --path game -s res://tests/unit/horse_nav_test.gd): a way
## goes round what is in it, a long way round is found as well, and there is none out of a closed
## ring. (That the file of where the land stops a horse is up to date: horse_test.gd.)

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	await process_frame
	var data := WorldData.new()
	data.load_data()
	var nav := HorseNav.new(data)
	var t := Time.get_ticks_usec()
	nav.build(null)
	check((Time.get_ticks_usec() - t) / 1000.0 < 100.0, "the land comes from the file (%.1f ms)" % ((Time.get_ticks_usec() - t) / 1000.0))
	check(nav.is_solid(nav.cell_of(Vector2(1020, 0))) and not nav.is_open(5000, 0) and nav.is_open(-200, 40), "the rim of the world and what lies past it are no way for a horse")
	# From the meadow to the far side of a long wall: round its end.
	var a := Vector2(-200, 40)
	var b := Vector2(-200, 90)
	check(nav.path(a, b).size() == 2, "straight on over open ground")
	var j := nav.cell_of(Vector2(0, 65)).y
	for i in range(nav.cell_of(Vector2(-330, 0)).x, nav.cell_of(Vector2(-120, 0)).x):
		nav.set_solid(Vector2i(i, j))
	var way := nav.path(a, b)
	var crosses := false
	for k in way.size() - 1:
		for s in 41:
			var p := way[k].lerp(way[k + 1], s / 40.0)
			crosses = crosses or not nav.is_open(p.x, p.y)
	check(way.size() > 2 and not crosses and way[0].distance_to(a) < 4.0 and way[-1].distance_to(b) < 4.0, "round the end of a wall, not through it (%d corners)" % way.size())
	# A wall longer than the first look reaches: found on the second.
	for i in range(nav.cell_of(Vector2(-420, 0)).x, nav.cell_of(Vector2(60, 0)).x):
		nav.set_solid(Vector2i(i, j))
	var before := OS.get_static_memory_usage()
	t = Time.get_ticks_usec()
	way = nav.path(a, b)
	check(way.size() > 2, "a long way round is found too (%d corners, %.1f ms)" % [way.size(), (Time.get_ticks_usec() - t) / 1000.0])
	check(OS.get_static_memory_usage() - before < 262144, "and the map it was looked for on is thrown away")
	# Shut in.
	var c := nav.cell_of(b)
	for dj in range(-2, 3):
		for di in range(-2, 3):
			if maxi(absi(di), absi(dj)) == 2:
				nav.set_solid(c + Vector2i(di, dj))
	check(nav.path(a, b).is_empty(), "no way into a closed ring")
	var near := nav.path(a, b, true)
	check(near.size() > 1 and near[-1].distance_to(b) < 120.0 and nav.is_open(near[-1].x, near[-1].y), "but as near as it can come (%.0f m)" % (near[-1].distance_to(b) if near.size() else INF))
	print("RESULT %d fails" % fails)
	quit(1 if fails else 0)
