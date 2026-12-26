extends SceneTree
## Kesargarh and Whitecrest Castle in the game (run: godot --headless --path game -s res://tests/integration/sites_walk_test.gd).
## Both are built and discovered; every named room and roof in their JSON holds you
## (dropped in, you stand on its floor at its level, not pushed through a wall);
## then on foot: through the fort's gates and gardens into the throne hall, up the
## Rang Mahal's stairs, up onto the wall walk; up the castle's road and ramps to the
## keep and up its stairs.

var world: Node
var p: Player
var s: BlenderSite
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## A point in Blender's coordinates (x, y on the plan) in the world.
func B(x: float, y: float) -> Vector3:
	return s.to_global(Vector3(x, 0.0, -y))


## Height above the site's ground.
func up() -> float:
	return p.global_position.y - s.global_position.y


func walk_to(to: Vector3, secs := 20.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.5:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		while world.story.in_dialogue():
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	var at := s.to_local(p.global_position)
	print("  (stuck short of plan %s, at plan (%.1f, %.1f) %.2f m up)" % [s.to_local(to) * Vector3(1, 0, -1), at.x, -at.z, up()])
	return false


## Walks through plan points [[x, y], ...].
func route(pts: Array) -> bool:
	for q in pts:
		if not await walk_to(B(q[0], q[1])):
			return false
	return true


func drop_at(g: Vector3) -> void:
	p.respawn(g + Vector3(0, 0.25, 0))
	for i in 40:
		await physics_frame


func rooms_hold() -> void:
	var bad := []
	for r: Dictionary in s.site.rooms:
		var g := s.to_global(Vector3(r.c[0], r.c[1], r.c[2]))
		await drop_at(g)
		var off := (p.global_position - g) * Vector3(1, 0, 1)
		if absf(p.global_position.y - g.y) > 0.35 or off.length() > 0.8:
			bad.append("%s (%.2f m off, %.2f m out)" % [r.name, p.global_position.y - g.y, off.length()])
	check(bad.is_empty(), "%s: all %d rooms hold you on their floors %s" % [s.info.name, s.site.rooms.size(), bad])


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Sites test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	var by_id := {}
	for site in world.expansion.sites:
		by_id[site.name] = site
	check(by_id.has("red_fort") and by_id.has("white_castle"), "both sites are built")

	# ---- Kesargarh ----
	s = by_id.red_fort
	check(SolidParts.count(s.get_node("Colliders")) == (JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s.json" % s.info.site)).colliders as Array).size(), "the fort's colliders are all in")
	await drop_at(s.spot("gate_out"))
	check(await route([[0, -82], [0, -75], [0, -66], [0, -60], [0, -50], [8, -42], [8, -24], [3, -12], [0, -8], [0, -3]]),
		"through the main gate, the drum house and the charbagh to the palace gate")
	check(world.state.has_flag("disc:d_kesargarh"), "Kesargarh is discovered")
	check(await route([[3.5, 3.0], [0, 4.0], [0, 9.5], [0, 20.0], [0, 27.5]]) and absf(up() - 1.2) < 0.15, "up the Rang Mahal's steps into the throne hall (%.2f m up)" % up())
	check(await route([[0, 15.0], [8.0, 15.0], [11.5, 15.0], [11.5, 9.6], [14.85, 9.6], [14.85, 15.4], [13.35, 15.4], [13.35, 9.8]]) and absf(up() - 7.0) < 0.2,
		"up the stair hall to the upper floor (%.2f m up)" % up())
	await drop_at(s.spot("gate_in"))
	check(await route([[30, -77.8], [42.85, -77.8], [42.85, -62.4], [46.0, -62.4]]) and absf(up() - 9.0) < 0.2, "up the stairs onto the wall walk (%.2f m up)" % up())
	check(await route([[46.0, -40.0], [46.0, -10.0]]), "along the wall walk past the middle bastion")
	await rooms_hold()

	# ---- Whitecrest Castle ----
	s = by_id.white_castle
	await drop_at(s.spot("gate_out"))
	check(await route([[0, -60], [0, -52], [0, -47], [0, -40], [0, -35], [0, -30], [0, -25], [3.2, -22], [3.2, -11], [0, -9.5]]) and absf(up() - 8.05) < 0.25,
		"through the gatehouse and up both ramps to the inner court (%.2f m up)" % up())
	check(world.state.has_flag("disc:d_whitecrest"), "Whitecrest is discovered")
	check(await route([[0, -4.0]]) and absf(up() - 8.9) < 0.15, "up the keep's steps into its entrance hall (%.2f m up)" % up())
	check(await route([[2.35, 10.3], [2.35, 15.7], [0.85, 15.7], [0.85, 10.4]]) and absf(up() - 14.4) < 0.2, "up the keep's stairs to the first floor (%.2f m up)" % up())
	await rooms_hold()

	# ---- Jharna ----
	s = by_id.jharna
	check(absf(s.global_position.y - 6.6) < 0.01, "Jharna stands on the ground, not in its own well")
	await drop_at(s.spot("gate_out"))
	check(await route([[-26, 1.6], [-21.5, 0.0], [-19.8, 0.0]]) and absf(up() - 0.1) < 0.15, "in from the desert to the rim of the well (%.2f m up)" % up())
	check(world.state.has_flag("disc:d_jharna"), "Jharna is discovered")
	var down := []
	for j in range(1, 11):          # down the west side: every flight ends where the next one begins
		var x := -(19.0 - 1.25 * (j - 1)) + 0.39
		down.append_array([[x, 0.0], [x, 3.0]] if j % 2 else [[x, 2.975], [x, 0.0]])
	check(await route(down + [[-4.0, 0.0]]) and absf(up() + 22.0) < 0.2, "down ten flights of small steps to the bottom (%.2f m up)" % up())
	var floors := []
	var well := await route([[0, 0], [8, 0], [12, 0], [12, -5.5], [14.7, -5.5]])
	for k in 5:
		var side := -1.0 if k % 2 == 0 else 1.0
		well = well and await route([[14.7, 0.3 * side], [14.7, 6.95 * side], [16.4, 6.95 * side], [16.4, 0.2 * side]])
		floors.append(snappedf(up(), 0.1))
	for k in 5:
		well = well and absf(float(floors[k]) - [-17.6, -13.2, -8.8, -4.4, 0.1][k]) < 0.12
	check(well, "and up through the five galleries to the hall on the rim %s" % [floors])
	await rooms_hold()
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
