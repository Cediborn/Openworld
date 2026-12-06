extends SceneTree
## Hanakawa on foot (run: godot --headless --path game -s res://tests/integration/hanakawa_walk_test.gd).
## In through the town gate; into every shop and up its stair to the upper
## floor and back; up the fire watchtower's four flights to the lookout and
## its bell; up Kasumi Keep's stone base and its stairs to the top storey;
## and over the bridge without getting wet.

var world: Node
var p: Player
var t: Hanakawa
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## Steers with the stick towards `to` (world, flat) until within 0.6 m or `secs` pass.
func walk_to(to: Vector3, secs := 12.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.6:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		while world.story.in_dialogue():   # the discovery's lines: read and closed
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	return false


## Walks a route of points in the frame xf (town local), all of them.
func route(xf: Transform3D, pts: Array, secs := 12.0) -> bool:
	for q in pts:
		if not await walk_to(t.to_global(xf * q), secs):
			print("  (stuck short of %s, at %s)" % [q, xf.affine_inverse() * t.to_local(p.global_position)])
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
	var gate := t.to_global(Vector3(0, 0, -Hanakawa.LEN - 8.0))
	p.respawn(Vector3(gate.x, world.data.height(gate.x, gate.z) + 0.3, gate.z))
	for i in 20:
		await physics_frame
	var town := Transform3D()
	check(await route(town, [Vector3(0, 0, -60)], 15.0), "in through the town gate")

	# Every shop: in at the door, up the stair, round the upper floor, back down and out.
	var bank := -1.0   # which side of the river we are on
	for e in t.shops:
		var xf: Transform3D = (e.root as Node3D).transform
		var z: float = xf.origin.z
		if signf(z) != bank:   # over the bridge, along the street
			await route(town, [Vector3(0, 0, bank * 8.0), Vector3(0, 0, -bank * 8.0)], 15.0)
			bank = signf(z)
		await route(town, [Vector3(0, 0, z)], 20.0)
		var front := Hanakawa.SHOP_D * 0.5
		var x0 := Hanakawa.STAIR_X
		var inn: bool = await route(xf, [Vector3(Hanakawa.SDOOR_X, 0, front + 2.0), Vector3(Hanakawa.SDOOR_X, 0, front - 1.6)])
		var climbed: bool = inn and await route(xf, [Vector3(x0, 0, Hanakawa.STAIR_Z0 + 0.9), Vector3(x0, 0, Hanakawa.STAIR_Z1 - 0.9)])
		check(climbed and absf(up() - Hanakawa.SH1) < 0.3, "%s: in and up the stair (%.2f)" % [e.name, up()])
		var about: bool = climbed and await route(xf, [Vector3(0.0, 0, -1.0), Vector3(1.5, 0, 2.6)])
		check(about and absf(up() - Hanakawa.SH1) < 0.3, "%s: round the upper floor" % e.name)
		var down: bool = about and await route(xf, [Vector3(x0, 0, Hanakawa.STAIR_Z1 - 0.9), Vector3(x0, 0, Hanakawa.STAIR_Z0 + 0.9), Vector3(Hanakawa.SDOOR_X, 0, front - 1.6), Vector3(Hanakawa.SDOOR_X, 0, front + 2.0)])
		check(down and up() < 0.4, "%s: and back down and out" % e.name)

	# The fire watchtower: four flights up to the lookout.
	var tw := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(Hanakawa.TOWER.x, 0, Hanakawa.TOWER.y))
	var s := Hanakawa.TOWER_STEP
	await route(town, [Vector3(0, 0, 8.0), Vector3(0, 0, -8.0), Vector3(0, 0, -40.0)], 20.0)
	check(await route(tw, [Vector3(-0.65, 0, -5.0), Vector3(-0.65, 0, -2.4)]), "to the watchtower's door")
	var ok: bool = await route(tw, [Vector3(-0.65, 0, 2.45), Vector3(0.65, 0, 2.45)])
	check(ok and absf(up() - s) < 0.3, "up the first flight (%.2f)" % up())
	ok = ok and await route(tw, [Vector3(0.65, 0, -2.45), Vector3(-0.65, 0, -2.45)])
	check(ok and absf(up() - s * 2.0) < 0.3, "the second (%.2f)" % up())
	ok = ok and await route(tw, [Vector3(-0.65, 0, 2.45), Vector3(0.65, 0, 2.45)])
	check(ok and absf(up() - s * 3.0) < 0.3, "the third (%.2f)" % up())
	ok = ok and await route(tw, [Vector3(0.65, 0, -2.75), Vector3(-0.6, 0, -2.5), Vector3(-0.6, 0, -1.4)])
	check(ok and absf(up() - s * 4.0) < 0.3, "and the fourth, out onto the lookout (%.2f)" % up())
	var bell: Interactable = null
	for it: Interactable in t.find_children("*", "Interactable", false, false):
		if it.label == "Ring the alarm bell":
			bell = it
	check(bell != null and bell.global_position.distance_to(p.global_position) < bell.radius, "the alarm bell is in reach")
	ok = await route(tw, [Vector3(-0.6, 0, -2.5), Vector3(0.65, 0, -2.5), Vector3(0.65, 0, 2.45), Vector3(-0.65, 0, 2.45), Vector3(-0.65, 0, -2.45), Vector3(0.65, 0, -2.45), Vector3(0.65, 0, 2.45), Vector3(-0.65, 0, 2.45), Vector3(-0.65, 0, -2.4), Vector3(-0.65, 0, -5.0)])
	check(ok and up() < 0.4, "and all the way back down (%.2f)" % up())

	# Kasumi Keep: up the stone base, in at the door, up storey by storey.
	var k := Transform3D(Basis(), Vector3(Hanakawa.KEEP.x, 0, Hanakawa.KEEP.y))
	var bh := Hanakawa.BASE_H
	ok = await route(town, [Vector3(0, 0, -22.75), Vector3(20, 0, -22.75), Vector3(Hanakawa.KEEP.x, 0, -27.0)], 20.0) and await route(k, [Vector3(0, 0, 9.5)], 15.0)
	check(ok and absf(up() - bh) < 0.3, "up the stair onto the keep's stone base (%.2f)" % up())
	ok = ok and await route(k, [Vector3(0, 0, 4.5), Vector3(-4.1, 0, 4.6), Vector3(-4.1, 0, -1.3)])
	check(ok and absf(up() - bh - 3.4) < 0.3, "up to the second storey (%.2f)" % up())
	ok = ok and await route(k, [Vector3(-1.0, 0, -1.5), Vector3(2.5, 0, 4.6), Vector3(2.5, 0, -1.3)])
	check(ok and absf(up() - bh - 6.6) < 0.3, "and to the top storey (%.2f)" % up())
	ok = ok and await route(k, [Vector3(0.8, 0, -2.5)])
	check(ok and absf(up() - bh - 6.6) < 0.3, "standing in the lookout room at the top")
	ok = ok and await route(k, [Vector3(2.5, 0, -1.3), Vector3(2.5, 0, 4.6), Vector3(-1.0, 0, 1.5), Vector3(-4.1, 0, -1.3), Vector3(-4.1, 0, 4.6), Vector3(0, 0, 4.5), Vector3(0, 0, 9.5), Vector3(0, 0, 21.0)], 15.0)
	check(ok and up() < 0.4, "and back down to the town (%.2f)" % up())

	# Over the bridge.
	ok = await route(town, [Vector3(20, 0, -22.75), Vector3(0, 0, -22.75), Vector3(0, 0, -12), Vector3(0, 0, -7)], 20.0)
	var lowest := INF
	t0 = Time.get_ticks_msec()
	var target := t.to_global(Vector3(0, 0, 9))
	var flat := func() -> float: return ((target - p.global_position) * Vector3(1, 0, 1)).length()
	while ok and Time.get_ticks_msec() - t0 < 10000 and flat.call() > 0.8:
		var d := (target - p.global_position) * Vector3(1, 0, 1)
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		lowest = minf(lowest, up())
		await physics_frame
	p.move_input = Vector2.ZERO
	check(ok and flat.call() < 1.2 and lowest > -0.3 and p.swim_state == "dry", "over the bridge and dry (lowest %.2f)" % lowest)
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
