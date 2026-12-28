extends SceneTree
## The country round Kwaeso (scripts/savanna.gd, tools/world_generation/savanna.py): dry grass, river and forest lie
## where they should, the village and the ring road are where they were, you can ride along the road and wade the ford,
## the old town stands on level ground, and nothing grows on a road, in the water or in the village.
## godot --headless --path game -s res://tests/unit/savanna_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	fails += 0 if ok else 1


func _init() -> void:
	var land := WorldData.new()
	check(land.load_data(), "the land loads")
	var c := Savanna.config()
	var was := land.as_before(PackedInt32Array())

	# Where it is, and where it isn't.
	check(Savanna.here(600, 500) > 0.9 and Savanna.here(300, 620) > 0.9 and Savanna.here(420, 760) > 0.9, "dry grass round Kwaeso")
	check(Savanna.forest(480, 740) > 0.9 and Savanna.forest(600, 680) > 0.9 and Savanna.forest(400, 560) < 0.1, "a forest beyond the river, and none before it")
	var green := 0.0
	for p: Vector2 in [Vector2(0, 0), Vector2(-540, 344), Vector2(800, 60), Vector2(500, 0), Vector2(0, 700), Vector2(760, 330), Vector2(-620, 600), Vector2(330, 330)]:
		green = maxf(green, Savanna.here(p.x, p.y))
	check(green < 0.02, "and none in the other countries (%.2f)" % green)
	check(land.place_name(480, 740) == "The Forest of Kwaeso" and land.place_name(600, 500) == "The Savanna of Kwaeso", "they have names")
	check(Desert.loose(480, 740) == 0.0 and Desert.sand(480, 740) < 0.02, "a forest floor is no dune")

	# The village has not moved, and the road runs where it ran.
	var at := Vector2(c.village.at[0], c.village.at[1])
	var moved := 0.0
	for x in range(-60, 61, 4):
		for z in range(-60, 61, 4):
			if Vector2(x, z).length() < 62.0:
				moved = maxf(moved, absf(land.height(at.x + x, at.y + z) - was.height(at.x + x, at.y + z)))
	check(moved < 0.02, "Kwaeso's ground is as it was (%.3f m)" % moved)
	var lost := 0
	var steps := 0
	var steep := 0.0
	for x in range(180, 700, 2):
		for z in range(440, 800, 2):
			if was.on_path(x, z) > 0.6:
				steps += 1
				lost += 0 if land.on_path(x, z) > 0.55 else 1
				steep = maxf(steep, 1.0 - land.normal(x, z).y)
	check(steps > 500 and lost == 0, "the ring road keeps its line (%d places)" % steps)
	check(steep < 0.06, "and is no steeper than %.0f degrees" % rad_to_deg(acos(1.0 - steep)))
	var edge := 0.0
	var where := Vector2.ZERO
	for t in 200:
		var f := t / 200.0
		var b: Array = c.patch
		for p: Vector2 in [Vector2(b[0], lerpf(b[1], b[3], f)), Vector2(b[2], lerpf(b[1], b[3], f)), Vector2(lerpf(b[0], b[2], f), b[1]), Vector2(lerpf(b[0], b[2], f), b[3])]:
			if p.x >= 540.0 and p.y <= 440.0:
				continue      # (there it lies on the desert: desert_test)
			var step := absf(land.height(p.x, p.y) - was.height(p.x, p.y))
			if step > edge:
				edge = step
				where = p
	check(edge < 0.05, "no step where the new land meets the old (%.3f m at %s)" % [edge, where])

	# The river: water all along its middle, deep enough to swim in, but for the ford.
	var line: Array = Savanna.river().points
	var deep := float(c.river.deep)
	var ford := Vector2(c.ford.at[0], c.ford.at[1])
	var dry := 0
	var shallow := INF
	var swim := 0
	for q: Array in line:
		var top := float(q[2]) + deep
		var d := top - land.height(q[0], q[1])
		dry += 0 if land.is_water(q[0], q[1]) else 1
		if Vector2(q[0], q[1]).distance_to(ford) < 5.0:
			shallow = minf(shallow, d)
		elif d > 1.4:
			swim += 1
	check(dry == 0, "the river has water in it from end to end (%d dry)" % dry)
	check(shallow < 0.6 and swim > line.size() * 0.6, "it can be waded at the ford (%.2f m) and hardly anywhere else (%d of %d)" % [shallow, swim, line.size()])
	var climbs := 0.0
	for i in line.size() - 1:
		climbs = maxf(climbs, float(line[i + 1][2]) - float(line[i][2]))
	check(climbs <= 0.0, "and it runs downhill")

	# The way to the old town, and the ground it stands on.
	for way: Dictionary in c.ways:
		var worst := 0.0
		for i in way.line.size() - 1:
			var a := Vector2(way.line[i][0], way.line[i][1])
			var b := Vector2(way.line[i + 1][0], way.line[i + 1][1])
			for k in int(a.distance_to(b) / 3.0):
				var p := a.move_toward(b, k * 3.0)
				var q := a.move_toward(b, k * 3.0 + 3.0)
				worst = maxf(worst, absf(land.height(p.x, p.y) - land.height(q.x, q.y)) / 3.0)
		check(worst < 0.5, "a footpath climbs no more than %.0f degrees" % rad_to_deg(atan(worst)))
	var town: Dictionary = c.level[0]
	var lo := INF
	var hi := -INF
	for x in range(-30, 31, 3):
		for z in range(-30, 31, 3):
			if Vector2(x, z).length() < float(town.r) - 2.0:
				lo = minf(lo, land.height(town.at[0] + x, town.at[1] + z))
				hi = maxf(hi, land.height(town.at[0] + x, town.at[1] + z))
	check(hi - lo < 0.35, "the old town stands on level ground (%.2f m)" % (hi - lo))

	# What grows there.
	var page: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planted_savanna.json"))
	var bad := []
	var many := 0
	for kind: String in page.kinds:
		for r: Array in page.kinds[kind]:
			many += 1
			if kind != "broad" and land.on_path(r[0], r[1]) > 0.5:
				bad.append([kind, "on a road", r])
			if land.is_water(r[0], r[1]):
				bad.append([kind, "in the water", r])
			if Vector2(r[0], r[1]).distance_to(at) < 62.0:
				bad.append([kind, "in the village", r])
			if kind in ["kapok", "baobab", "acacia"] and Vector2(r[0] - town.at[0], r[1] - town.at[1]).length() < float(town.r) - 5.0:
				bad.append([kind, "in the old town", r])
	check(many > 1500 and bad.is_empty(), "%d trees, bushes and termite hills stand where they can %s" % [many, bad.slice(0, 3)])

	var t0 := Time.get_ticks_usec()
	Savanna.lay(land)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(ms < 150.0, "laid in %.0f ms" % ms)
	print("savanna_test: ", "all passed" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)
