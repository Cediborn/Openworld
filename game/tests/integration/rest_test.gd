extends SceneTree
## Sitting and sleeping test (run: godot --headless --path game -s res://tests/integration/rest_test.gd).
## Measures the explorer's skeleton against real furniture: on a chair, a
## table bench and a church pew the backs of the thighs rest on the seat (not
## in it, not above it), the pelvis meets the backrest without passing it and
## the feet stay on the floor; getting up puts you back where you stood. In a
## bed you sit on the edge on the free side, lie back with your back on the
## mattress and head on the pillow, every bone inside the bed's footprint, and
## get out beside it. Your own bed offers lie down / sleep to morning / sleep
## to evening: lying down leaves the clock alone, sleeping moves it (and the
## day) on. A private bed is refused.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func bone(p: Player, n: String) -> Vector3:
	var sk := p.body.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	var p: Player = world.player
	var ins: Interiors = world.expansion.interiors

	# A scratch room on open ground: a chair, a table with benches, a pew, beds.
	var at := Vector3(0, world.data.height(0, 60), 60)
	var room := Node3D.new()
	world.add_child(room)
	room.global_position = at
	room.rotation.y = 0.7   # turned, so nothing depends on world axes
	var wood := Structures.plain(Color(0.5, 0.35, 0.2))
	Furniture.chair(room, Vector3(0, 0, 0), 0.0, wood)
	Furniture.table(room, Vector3(4, 0, 0), 0.0, wood, 2, true)
	Furniture.pew(room, Vector3(-4, 0, 0), 0.0, 3.0, wood)
	var bed_n := Furniture.bed(room, Vector3(0, 0, 6), 0.0, Color(0.3, 0.3, 0.6), wood, 1.0, "own")
	Structures.box(room, Vector3(0.2, 2.5, 3.0), Vector3(-1.0, 1.25, 6), wood, Vector3.ZERO, true)   # a wall on the bed's -x side
	var other := Furniture.bed(room, Vector3(6, 0, 6), PI * 0.5, Color(0.6, 0.3, 0.3), wood, 1.0, "rest")
	var priv := Furniture.bed(room, Vector3(-6, 0, 6), 0.0, Color(0.6, 0.6, 0.3), wood, 1.0, "private")
	await wait(0.2)
	var seats: Array[Interactable] = []
	for it in room.find_children("*", "Interactable", true, false):
		if (it as Interactable).label == "Sit down":
			seats.append(it)
	check(seats.size() == 4, "chair, two benches and a pew (%d seats)" % seats.size())

	for spot in seats:
		var nm := "chair" if float(spot.get_meta("span")) == 0.0 else ("pew" if float(spot.get_meta("back")) > 0.0 else "bench")
		var xf := spot.global_transform
		var stand := xf * Vector3(0.6 if nm != "chair" else 0.0, 0, 0.9)
		p.global_position = stand + Vector3(0, 0.05, 0)
		await wait(0.3)
		var stood := p.global_position
		spot.action.call(spot)
		await wait(0.9)
		check(p.seat == spot and p.pose_busy <= 0.0, "%s: seated" % nm)
		var seat_y := xf.origin.y + float(spot.get_meta("seat_h"))
		var thigh := (bone(p, "LeftUpperLeg") + bone(p, "RightUpperLeg")) * 0.5
		var under := thigh.y - Player.THIGH_R
		check(absf(under - seat_y) < 0.025, "%s: thighs rest on the seat (%.3f vs seat %.3f)" % [nm, under, seat_y])
		var hip_local := xf.affine_inverse() * thigh
		var back := float(spot.get_meta("back"))
		if back > 0.0:
			var pelvis_back := hip_local.z - Player.SEAT_BACK
			check(pelvis_back > -back - 0.005 and pelvis_back < -back + 0.04, "%s: pelvis against the backrest, not through it (%.3f, rest at %.3f)" % [nm, pelvis_back, -back])
		var foot := bone(p, "LeftFoot")
		var floor_y := xf.origin.y
		check(foot.y - floor_y > 0.0 and foot.y - floor_y < 0.15, "%s: feet on the floor (%.3f m up)" % [nm, foot.y - floor_y])
		check((xf.affine_inverse() * bone(p, "Head")).y > 1.0, "%s: sitting up straight" % nm)
		check(absf(angle_difference(p.body.global_rotation.y, spot.global_rotation.y)) < 0.05, "%s: facing the way the seat faces" % nm)
		if nm == "pew":
			check(absf(hip_local.x - 0.6) < 0.05, "pew: you sit where you stood along it, not in the middle (%.2f)" % hip_local.x)
		p.move_input = Vector2(0, 1)
		await wait(0.05)
		p.move_input = Vector2.ZERO
		await wait(0.8)
		check(p.seat == null and p.global_position.distance_to(stood) < 0.3 and p.body.position.length() < 0.01, "%s: up again where you stood" % nm)

	# --- Lying down on someone else's (guest) bed: no clock change. ---
	var spot2: Interactable = null
	for it in other.get_children():
		if it is Interactable:
			spot2 = it
	var hour0: float = world.sky.time_of_day
	p.global_position = spot2.global_transform * Vector3(1.4, 0.05, -0.7)
	await wait(0.3)
	spot2.action.call(spot2)
	await wait(1.9)
	check(p.lying and p.seat == spot2, "guest bed: you lie down on it")
	_check_lying(p, spot2, "guest bed")
	check(absf(world.sky.time_of_day - hour0) < 0.2, "lying down doesn't move the clock")
	await wait(0.5)
	check(p.lying, "you stay in bed until you choose to get up")
	p.move_input = Vector2(1, 0)
	await wait(0.05)
	p.move_input = Vector2.ZERO
	await wait(1.8)
	var bx := spot2.global_transform.affine_inverse() * p.global_position
	check(not p.lying and p.seat == null, "moving gets you out of bed")
	check(absf(bx.x) > 0.75, "standing beside the bed, not inside it (%.2f m from its middle)" % absf(bx.x))
	await wait(0.4)
	check(p.is_on_floor() or p.velocity.length() < 0.5, "and free to walk")

	# --- Your own bed: the menu, sleeping on the free side, time skip. ---
	var own: Interactable = null
	for it in bed_n.get_children():
		if it is Interactable:
			own = it
	check(own.label == "Use your bed", "your bed says so")
	var menu := ins.bed_menu(own)
	check(menu.choices == ["Just lie down", "Sleep until morning", "Sleep until evening", "Not now"], "three ways to use it: %s" % [menu.choices])
	p.global_position = own.global_transform * Vector3(-0.3, 0.05, 0.6)   # on the wall side's foot
	await wait(0.3)
	world.sky.time_of_day = 13.0
	var d0: int = world.sky.day
	menu.on_choice.call(2)   # sleep until evening
	await wait(0.6)
	check(p.lying, "sleeping starts by lying down")
	var side := own.global_transform.affine_inverse() * p.global_position
	check(side.x > 0.5, "you get in on the free side, not through the wall (%.2f)" % side.x)
	await wait(1.5)
	_check_lying(p, own, "your bed")
	var t1 := Time.get_ticks_msec()
	while p.seat != null and Time.get_ticks_msec() - t1 < 8000:
		await process_frame
	check(absf(world.sky.time_of_day - 18.0) < 0.1 and world.sky.day == d0, "slept until 18:00 the same day (%.1f, day %d)" % [world.sky.time_of_day, world.sky.day])
	check(p.seat == null and not p.lying, "woke up and got out of bed")
	await wait(1.8)
	world.sky.time_of_day = 23.0
	await ins.sleep_in(own, 7.0)
	check(absf(world.sky.time_of_day - 7.0) < 0.1 and world.sky.day == d0 + 1, "slept until morning: the next day (%.1f, day %d of %d)" % [world.sky.time_of_day, world.sky.day, d0 + 1])

	# --- A private bed is refused. ---
	var ps: Interactable = null
	for it in priv.get_children():
		if it is Interactable:
			ps = it
	var said: Array = []
	ins.open_text = func(c: Dictionary) -> void: said.append(c)
	p.global_position = ps.global_transform * Vector3(1.2, 0.05, -0.7)
	await wait(0.3)
	await wait(0.8)
	ps.action.call(ps)
	await wait(0.4)
	check(p.seat == null and said.size() == 1, "a private bed isn't yours to use (%s)" % [said])

	print("rest_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)


func _check_lying(p: Player, spot: Interactable, nm: String) -> void:
	var inv := spot.global_transform.affine_inverse()
	var floor_y := spot.global_position.y - float(spot.get_meta("spot_y"))
	var top := floor_y + float(spot.get_meta("seat_h"))
	var spine := bone(p, "Chest")
	check(absf(spine.y - Player.LIE_BACK * 0.9 - top) < 0.08, "%s: back on the mattress (chest %.2f, quilt top %.2f)" % [nm, spine.y, top])
	var head := inv * bone(p, "Head")
	check(absf(head.z - float(spot.get_meta("pillow_z"))) < 0.15, "%s: head on the pillow (%.2f vs %.2f)" % [nm, head.z, float(spot.get_meta("pillow_z"))])
	var w := float(spot.get_meta("bed_w"))
	var inside := true
	for n in ["Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Hips", "LeftToes", "RightToes"]:
		var l := inv * bone(p, n)
		if absf(l.x) > w * 0.5 + 0.02 or l.z > 0.25 or l.z < -1.95 or bone(p, n).y < top - 0.12:
			inside = false
			print("   outside: %s at %s" % [n, l])
	check(inside, "%s: whole body on the bed, nothing through it or hanging off" % nm)
	check(p.body.global_transform.basis.z.y > 0.95, "%s: on your back, facing up" % nm)
