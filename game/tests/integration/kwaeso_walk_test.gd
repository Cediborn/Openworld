extends SceneTree
## Kwaeso on foot (run: godot --headless --path game -s res://tests/integration/kwaeso_walk_test.gd).
## Up the track from the ring road to the paved ring path; into the round hall
## by its doorway, round its gallery and to the courtyard pool; into every
## stall; out along each dirt path, through the doorway of every round house
## to its hearth, and back.

var world: Node
var p: Player
var k: Kwaeso
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## Steers with the stick towards `to` (village space, flat) until within 0.6 m or `secs` pass.
func walk_to(to: Vector3, secs := 15.0) -> bool:
	var g := k.to_global(to)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var d := (g - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.6:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		while world.story.in_dialogue():   # the discovery's lines: read and closed
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	var at := k.to_local(p.global_position)
	print("  (stuck short of %s, at %s)" % [to, at])
	return false


func route(pts: Array) -> bool:
	for q in pts:
		if not await walk_to(q):
			return false
	return true


## Height above the village's ground.
func up() -> float:
	return p.global_position.y - k.global_position.y - k.base


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Kwaeso test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	k = world.expansion.kwaeso
	check(k != null, "Kwaeso is built")
	# Up the track from the ring road.
	var out := k.to_global(Vector3(0, 0, 74))
	p.respawn(Vector3(out.x, world.data.height(out.x, out.z) + 0.3, out.z))
	for i in 20:
		await physics_frame
	var ring := (Kwaeso.PATH_RING.x + Kwaeso.PATH_RING.y) * 0.5
	check(await walk_to(k.at(0, ring), 25.0), "up the track to the ring path")
	check(world.state.has_flag("disc:d_kwaeso"), "Kwaeso is discovered on arrival")
	# The hall: in by the doorway, round the gallery, to the pool.
	var ok: bool = await route([k.at(0, 15.5), k.at(0, 11.0)])
	check(ok and absf(up() - Kwaeso.FLOOR) < 0.1, "into the round hall (on its deck, %.2f m up)" % up())
	var gallery := []
	for a in range(0, 405, 45):
		gallery.append(k.at(a, 10.0))
	check(await route(gallery), "all the way round the hall's gallery")
	check(await route([k.at(0, 6.0)]), "to the courtyard pool's rim")
	check(await route([k.at(0, 11.0), k.at(0, 15.5), k.at(0, ring)]), "out of the hall by its doorway")
	# Every stall: from the ring path in at its open front.
	for s in k.stalls:
		var xf: Transform3D = s.xf
		ok = await route([k.at(s.phi, ring), xf * Vector3(1.0, 0, 3.4), xf * Vector3(1.0, 0, -0.2)])
		check(ok and absf(up() - Kwaeso.FLOOR) < 0.1, "into the %s's stall" % s.name)
		check(await route([xf * Vector3(1.0, 0, 3.4), k.at(s.phi, ring)]), "and out again")
	# Every house: out along its path, in at the door to the hearth, and back.
	for h in k.houses:
		var xf: Transform3D = h.xf
		ok = await route([k.at(h.phi, ring), k.at(h.phi, Kwaeso.HOUSE_R - Kwaeso.R_OUT - 2.0), xf * Vector3(0, 0, Kwaeso.R_OUT - 0.3), xf * Vector3(0, 0, 1.9)])
		var inside := (k.to_local(p.global_position) - xf.origin) * Vector3(1, 0, 1)
		check(ok and inside.length() < Kwaeso.R_IN and absf(up() - Kwaeso.FLOOR) < 0.1, "into %s, by the hearth (%.2f m up)" % [h.name, up()])
		# Round the fire pit to the back, then out.
		ok = await route([xf * Vector3(1.8, 0, 0.6), xf * Vector3(1.6, 0, -1.8), xf * Vector3(1.8, 0, 0.6), xf * Vector3(0, 0, 1.9),
			xf * Vector3(0, 0, Kwaeso.R_OUT + 1.5), k.at(h.phi, ring)])
		check(ok, "round its fire pit and back out to the ring path")
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
