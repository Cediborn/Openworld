extends SceneTree
## Hanakawa on foot (run: godot --headless --path game -s res://tests/integration/hanakawa_walk_test.gd).
## Over the bridge into the square without getting wet; into every building
## (by the street, the cross streets and the lanes), up its stair to the upper
## floor where it has one, and back out; up both fire watchtowers' four flights
## to the lookout and its bell; up the keep's hill, its stone base and its
## stairs to the top storey.

var world: Node
var p: Player
var t: Hanakawa
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## Steers with the stick towards `to` (world, flat) until within 0.6 m or `secs` pass.
## Someone standing in the way is stepped round, as a player would.
func walk_to(to: Vector3, secs := 12.0) -> bool:
	var t0 := Time.get_ticks_msec()
	var best := INF
	var held := 0        # physics frames without getting any nearer
	var step := 0        # frames left of a step to the side
	var side := 1.0
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.6:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		if d.length() < best - 0.05:
			best = d.length()
			held = 0
		else:
			held += 1
		if held > 45 and step <= 0:
			step = 24
			held = 0
			best = INF
			side = -side
		step -= 1
		p.move_input = Vector2(side, -0.25) if step > 0 else Vector2(0, -1)
		while world.story.in_dialogue():   # the discovery's lines: read and closed
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	return false


## Walks a route of points in the frame xf (town local), all of them.
func route(xf: Transform3D, pts: Array, secs := 12.0) -> bool:
	for q in pts:
		if not await walk_to(t.to_global(xf * q), secs):
			print("  (stuck short of %s, at %s)" % [q, xf.affine_inverse() * (t.to_local(p.global_position) - Vector3(0, t.base, 0))])
			return false
	return true


## Height above the town's ground.
func up() -> float:
	return p.global_position.y - t.global_position.y - t.base


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Hanakawa test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	t = world.expansion.hanakawa
	check(t != null, "Hanakawa is built")
	var town := Transform3D()
	# In over the bridge, dry all the way.
	var out := t.to_global(Vector3(0, 0, Hanakawa.RIVER_Z - 12.0))
	p.respawn(Vector3(out.x, world.data.height(out.x, out.z) + 0.3, out.z))
	for i in 20:
		await physics_frame
	var lowest := INF
	var target := t.to_global(Vector3(0, 0, -55))
	t0 = Time.get_ticks_msec()
	var flat := func() -> float: return ((target - p.global_position) * Vector3(1, 0, 1)).length()
	while Time.get_ticks_msec() - t0 < 15000 and flat.call() > 0.8:
		var d := (target - p.global_position) * Vector3(1, 0, 1)
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		lowest = minf(lowest, up())
		while world.story.in_dialogue():
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	check(flat.call() < 1.2 and lowest > -0.3 and p.swim_state == "dry", "over the bridge into the square, dry (lowest %.2f)" % lowest)

	# Every building: by its approach to the door, in, up the stair where it has one, back out.
	for b in t.buildings:
		var xf: Transform3D = b.xf
		var name := "%s %s" % [b.kind, str(xf.origin).replace(" ", "")]
		var appr: Array = b.approach
		var back := appr.duplicate()
		back.reverse()
		var reached: bool = await route(town, appr, 25.0)
		if b.kind == "tower":
			var tw := Transform3D(xf.basis * Basis(Vector3.UP, PI), xf.origin)
			var s := Hanakawa.TOWER_STEP
			var ok: bool = reached and await route(tw, [Vector3(-0.65, 0, -2.4), Vector3(-0.65, 0, 2.45), Vector3(0.65, 0, 2.45), Vector3(0.65, 0, -2.45), Vector3(-0.65, 0, -2.45),
				Vector3(-0.65, 0, 2.45), Vector3(0.65, 0, 2.45), Vector3(0.65, 0, -2.75), Vector3(-0.6, 0, -2.5), Vector3(-0.6, 0, -1.4)])
			check(ok and absf(up() - s * 4.0) < 0.3, "%s: up four flights to the lookout (%.2f)" % [name, up()])
			var bell: Interactable = null
			for it: Interactable in t.find_children("*", "Interactable", false, false):
				if it.label == "Ring the alarm bell" and it.global_position.distance_to(p.global_position) < it.radius:
					bell = it
			check(bell != null, "%s: the alarm bell is in reach" % name)
			ok = ok and await route(tw, [Vector3(-0.6, 0, -2.5), Vector3(0.65, 0, -2.5), Vector3(0.65, 0, 2.45), Vector3(-0.65, 0, 2.45), Vector3(-0.65, 0, -2.45), Vector3(0.65, 0, -2.45),
				Vector3(0.65, 0, 2.45), Vector3(-0.65, 0, 2.45), Vector3(-0.65, 0, -2.4), Vector3(-0.65, 0, -5.0)])
			check(ok and up() < 0.4 and await route(town, back, 25.0), "%s: and back down and out" % name)
			continue
		var bx := Transform3D(xf.basis, xf.origin)
		var front: float = float(b.d) * 0.5
		var inn: bool = reached and await route(bx, [Vector3(Hanakawa.SDOOR_X, 0, front - 1.6)])
		check(inn and up() < 0.4, "%s: in at the door" % name)
		if float(b.h2) > 0.0:
			var st := Hanakawa.stair(b)
			var climbed: bool = inn and await route(bx, [Vector3(st.x, 0, st.z0 + 0.9), Vector3(st.x, 0, st.z1 - 0.9)])
			check(climbed and absf(up() - float(b.h1)) < 0.3, "%s: up the stair (%.2f)" % [name, up()])
			var down: bool = climbed and await route(bx, [Vector3(st.x, 0, st.z1 - 0.9), Vector3(st.x, 0, st.z0 + 0.9)])
			check(down and up() < 0.4, "%s: and back down" % name)
		check(await route(bx, [Vector3(Hanakawa.SDOOR_X, 0, front - 1.6), Vector3(Hanakawa.SDOOR_X, 0, front + 2.0)]) and await route(town, back, 25.0), "%s: and out to the street" % name)

	# Kasumi Keep: up the hill and the stone base, in at the door, up storey by storey.
	var k := t._kx
	k.origin.y = 0.0
	var bh := Hanakawa.BASE_H
	var hill := t._kx.origin.y - t.base
	var ok: bool = await route(town, [Vector3(0, 0, 30)], 25.0) and await route(k, [Vector3(0, 0, 21.0), Vector3(0, 0, 9.5)], 20.0)
	check(ok and absf(up() - hill - bh) < 0.3, "up the hill and onto the keep's stone base (%.2f)" % up())
	ok = ok and await route(k, [Vector3(0, 0, 4.5), Vector3(-4.1, 0, 4.6), Vector3(-4.1, 0, -1.3)])
	check(ok and absf(up() - hill - bh - 3.4) < 0.3, "up to the second storey (%.2f)" % up())
	ok = ok and await route(k, [Vector3(-1.0, 0, -1.5), Vector3(2.5, 0, 4.6), Vector3(2.5, 0, -1.3)])
	check(ok and absf(up() - hill - bh - 6.6) < 0.3, "and to the top storey (%.2f)" % up())
	ok = ok and await route(k, [Vector3(0.8, 0, -2.5)])
	check(ok and absf(up() - hill - bh - 6.6) < 0.3, "standing in the lookout room at the top")
	ok = ok and await route(k, [Vector3(2.5, 0, -1.3), Vector3(2.5, 0, 4.6), Vector3(-1.0, 0, 1.5), Vector3(-4.1, 0, -1.3), Vector3(-4.1, 0, 4.6), Vector3(0, 0, 4.5), Vector3(0, 0, 9.5), Vector3(0, 0, 21.0)], 15.0)
	ok = ok and await route(town, [Vector3(0, 0, 30)], 20.0)
	check(ok and up() < 0.4, "and back down to the town (%.2f)" % up())
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
