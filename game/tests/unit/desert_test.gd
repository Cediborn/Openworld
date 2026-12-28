extends SceneTree
## The desert of Kesargarh (scripts/desert.gd, tools/world_generation/desert.py): it lies where it should and nowhere
## else, the fort and the roads are where they were, nothing grows on a road or in the well, and the Bearer's
## round can be walked.
## godot --headless --path game -s res://tests/unit/desert_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	fails += 0 if ok else 1


func _init() -> void:
	var land := WorldData.new()
	check(land.load_data(), "the land loads")
	var c := Desert.config()
	var was := land.as_before(PackedInt32Array())

	# Where it is, and where it isn't.
	check(Desert.sand(800, 60) > 0.9 and Desert.sand(830, -100) > 0.9 and Desert.sand(760, 330) > 0.8, "sand east of the fort")
	var green := 0.0
	for p: Vector2 in [Vector2(0, 0), Vector2(-540, 344), Vector2(-820, 900), Vector2(500, 0), Vector2(620, 520), Vector2(560, -560), Vector2(0, 700)]:
		green = maxf(green, Desert.sand(p.x, p.y))
	check(green < 0.02, "and none in the other countries (%.2f)" % green)
	check(land.place_name(800, 60) == "The Desert of Kesargarh", "it has a name: " + land.place_name(800, 60))
	check(Desert.loose(831, 185) > 0.8 and Desert.loose(740, -60) < 0.2, "there are dunes, and hard ground")

	# Nothing that stood there has moved: the fort's ground, the ring road and its ways.
	var fort: Dictionary = c.keep[0]
	var moved := 0.0
	var yaw := Basis(Vector3.UP, float(fort.rot))
	for x in range(-60, 61, 5):
		for z in range(-100, 101, 5):
			var p := yaw * Vector3(x, 0, z) + Vector3(fort.at[0], 0, fort.at[1])
			moved = maxf(moved, absf(land.height(p.x, p.z) - was.height(p.x, p.z)))
	check(moved < 0.05, "the fort's ground is as it was (%.3f m)" % moved)
	var road := 0.0
	var lost := 0
	var steps := 0
	for x in range(544, 956, 2):
		for z in range(-416, 436, 2):
			# (But for the last bit of the way to the gate: the bazaar's level ground was cut through a hump there.)
			if was.on_path(x, z) > 0.6 and Savanna.here(x, z) == 0.0 and not Rect2(660, 52, 28, 60).has_point(Vector2(x, z)):
				steps += 1
				road = maxf(road, absf(land.height(x, z) - was.height(x, z)))
				lost += 0 if land.on_path(x, z) > 0.55 else 1
	check(steps > 500 and road < 1.1 and lost == 0, "so are the roads (%d places, at most %.2f m lower at the ford)" % [steps, road])
	var edge := 0.0
	for t in 200:
		var f := t / 200.0
		for p: Vector2 in [Vector2(540, lerpf(-420, 440, f)), Vector2(960, lerpf(-420, 440, f)), Vector2(lerpf(540, 960, f), -420), Vector2(lerpf(540, 960, f), 440)]:
			if Savanna.here(p.x, p.y) == 0.0:      # (its southern end lies under the savanna: savanna_test)
				edge = maxf(edge, absf(land.height(p.x, p.y) - was.height(p.x, p.y)))
	check(edge < 0.02, "no step where the new land meets the old (%.3f m)" % edge)

	# What grows there.
	var page: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planted_desert.json"))
	var bad := []
	var many := 0
	var well := Vector2(c.well.at[0], c.well.at[1])
	for kind: String in page.kinds:
		for r: Array in page.kinds[kind]:
			many += 1
			var tree: bool = kind in ["palm", "acacia", "thorn", "desert_boulder"]
			if tree and land.on_path(r[0], r[1]) > 0.5 and Desert.sand(r[0], r[1]) > 0.5 and was.on_path(r[0], r[1]) > 0.5:
				bad.append([kind, "on the road", r])
			if Vector2(r[0], r[1]).distance_to(well) < 31.0:
				bad.append([kind, "in the well", r])
			if kind in ["palm", "acacia"] and land.normal(r[0], r[1]).y < 0.8:
				bad.append([kind, "on a cliff", r])
			if Desert.sand(r[0], r[1]) < 0.35:
				bad.append([kind, "on grass", r])
	check(many > 1500 and bad.is_empty(), "%d trees, bushes and stones stand where they can %s" % [many, bad.slice(0, 3)])

	# The Bearer's round: something that weighs as much as a house goes round it.
	var line: Array = c.round.line
	var steepest := 0.0
	for i in line.size():
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[(i + 1) % line.size()][0], line[(i + 1) % line.size()][1])
		for k in int(a.distance_to(b) / 6.0):
			var p := a.move_toward(b, k * 6.0)
			var q := a.move_toward(b, k * 6.0 + 6.0)
			steepest = maxf(steepest, absf(land.height(p.x, p.y) - land.height(q.x, q.y)) / 6.0)
	check(steepest < 0.30, "the Bearer's round climbs no more than %.0f degrees" % rad_to_deg(atan(steepest)))
	var y := float(c.well.y)
	check(absf(land.height(well.x + 26.0, well.y) - y) < 0.1 or absf(land.height(well.x, well.y + 31.0) - y) < 0.1, "level ground round the well")
	check(land.height(well.x, well.y) < y - 20.0, "and a hole for it, %.0f m deep" % (y - land.height(well.x, well.y)))

	# And what it costs to lay.
	var t0 := Time.get_ticks_usec()
	Desert.lay(land)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(ms < 150.0, "laid in %.0f ms" % ms)
	print("desert_test: ", "all passed" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)
