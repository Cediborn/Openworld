extends SceneTree
## Tsukimi's land (data/tsukimi.json, baked by tools/bake_world.gd): the road up is one you can walk,
## the lake is deep and its islands dry, the stair and the court are where they should be, no tree
## stands in the way, the maps leave all of it out, and nobody walks off the edge of the world.
## godot --headless --path game -s res://tests/unit/tsukimi_land_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	fails += 0 if ok else 1


func _init() -> void:
	var data := WorldData.new()
	check(data.load_data(), "the land is there")
	var c := Tsukimi.config()

	# The way in, a step at a time: from the ring road over the saddle to the shore.
	var road := _soft(c.pass)
	var steepest := 0.0
	var tilt := 0.0
	var top := 0.0
	for i in road.size() - 1:
		var a := Tsukimi.out_there(road[i].x, road[i].y)
		var b := Tsukimi.out_there(road[i + 1].x, road[i + 1].y)
		var rise := absf(data.height(b.x, b.y) - data.height(a.x, a.y))
		steepest = maxf(steepest, rad_to_deg(atan2(rise, maxf(a.distance_to(b), 0.5))))
		tilt = maxf(tilt, rad_to_deg(acos(data.normal(a.x, a.y).y)))
		top = maxf(top, data.height(a.x, a.y))
	check(steepest < 24.0, "the road never climbs steeper than you can walk (%.0f degrees)" % steepest)
	check(tilt < 29.0, "and nowhere does its snow take your feet away (%.0f degrees, a slide starts at 34)" % tilt)
	check(top > float(c.level) + 15.0, "the saddle looks down on the lake (%.0f m over it)" % (top - float(c.level)))

	# Water.
	var mid := Tsukimi.out_there(0, 0)
	check(data.is_water(mid.x, mid.y) and float(c.level) - data.height(mid.x, mid.y) > 2.5, "the lake is deep in the middle (%.1f m)" % (float(c.level) - data.height(mid.x, mid.y)))
	for i: Array in c.isles:
		var p := Tsukimi.out_there(i[0], i[1])
		check(not data.is_water(p.x, p.y) and data.height(p.x, p.y) > float(c.level) + 0.8, "the island at %d, %d is dry" % [i[0], i[1]])
	var wet := 0
	for path: Array in c.paths:
		for p: Vector2 in _soft(path):
			var w := Tsukimi.out_there(p.x, p.y)
			wet += int(data.is_water(w.x, w.y))
	check(wet == 0, "the ways round the lake keep out of it")

	# The temple's court is level, and its stair climbs straight to it.
	var court: Array = c.pads[0]
	var lo := INF
	var hi := -INF
	for i in 9:
		for j in 7:
			var p := Tsukimi.out_there(court[0] + (i / 8.0 * 2.0 - 1.0) * float(court[2]), court[1] + (j / 6.0 * 2.0 - 1.0) * float(court[3]))
			lo = minf(lo, data.height(p.x, p.y))
			hi = maxf(hi, data.height(p.x, p.y))
	check(hi - lo < 0.1 and absf(lo - float(court[4])) < 0.1, "the court is level (%.2f to %.2f m)" % [lo, hi])
	var before := -INF
	var climbs := true
	for i in 20:
		var t := i / 19.0
		var p := Tsukimi.out_there(lerpf(c.stair.foot[0], c.stair.top[0], t), lerpf(c.stair.foot[1], c.stair.top[1], t))
		climbs = climbs and data.height(p.x, p.y) > before
		before = data.height(p.x, p.y)
	check(climbs, "the slope under the stair climbs all the way")

	# What was set by hand keeps out of the ways, the water, the stair and the court.
	var planted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planted.json")).kinds
	var badly := []
	var many := 0
	for kind: String in planted:
		for r: Array in planted[kind]:
			many += 1
			var p := Tsukimi.in_here(r[0], r[1])
			var bush: bool = kind in ["snow_stones", "snow_boulder"] or (kind == "bare_tree" and r[3] < 0.4)
			var room := 0.4 if bush else 1.6
			if _near(road, p) < 1.3 + room or (data.is_water(r[0], r[1]) and not bush) or (absf(p.x - float(c.stair.foot[0])) < float(c.stair.half) + 0.5 and p.y > float(c.stair.top[1]) and p.y < float(c.stair.foot[1])) or (absf(p.x - float(court[0])) < float(court[2]) and absf(p.y - float(court[1])) < float(court[3])):
				badly.append("%s at %.0f, %.0f" % [kind, p.x, p.y])
	check(many > 1500 and badly.is_empty(), "%d trees, bushes and rocks stand clear of the ways %s" % [many, badly.slice(0, 4)])

	# The maps: mountains and nothing else, and as high as they were before the pass was cut.
	var was := data.as_before(FileAccess.get_file_as_bytes("res://data/before_tsukimi.bin").to_int32_array())
	var off := 0.0
	var foot := Tsukimi.out_there(3.2, 350.0)
	var moved := 0
	for i in range(0, 150, 2):
		var p := Tsukimi.out_there(3.0, 400.0 - i)
		if p.length() > 780.0 and p.length() < WorldData.RING_OUTER:
			off = maxf(off, absf(Tsukimi.on_paper(p.x, p.y) - was.height(p.x, p.y)))
			moved += int(absf(was.height(p.x, p.y) - data.height(p.x, p.y)) > 0.01 or was.on_path(p.x, p.y) != data.on_path(p.x, p.y))
	check(data.on_path(foot.x, foot.y) > 0.8 and was.on_path(foot.x, foot.y) < 0.1, "asking what the land was does not change what it is")
	check(moved > 5 and off < 4.0, "on the maps the land is what it was before (%.2f m apart at most)" % off)
	check(Tsukimi.covers(mid.x, mid.y) and not Tsukimi.covers(-452.0, 452.0) and not Tsukimi.covers(-537.0, 537.0), "they leave out the valley, and keep Hanakawa and the ring road")
	check(data.place_name(mid.x, mid.y) == "A Valley on No Map", "nobody has told you its name yet")
	Tsukimi.named = true
	check(data.place_name(mid.x, mid.y) == "Tsukimi", "and then somebody has")
	Tsukimi.named = false
	check(data.place_name(-452.0, 452.0) == "The Eastern Isles" and data.place_name(-632.0, -112.0) == "The Western Crowns", "Hanakawa lies in the Eastern Isles, Valcourt in the Western Crowns")

	# The edge of the world.
	var land := Terrain.new()
	root.add_child(land)
	land.data = data
	land.mobile = true
	land._build_collision()
	await physics_frame
	await physics_frame
	var space := root.get_world_3d().direct_space_state
	var stops := 0
	for way in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(way * 900.0 + Vector3.UP * 600.0, way * 1100.0 + Vector3.UP * 600.0))
		stops += int(not hit.is_empty() and absf((hit.position as Vector3).dot(way) - (WorldData.SIZE * 0.5 - Terrain.MAP_EDGE)) < 0.1)
	check(stops == 4, "you are stopped on all four sides before the map ends")

	print("RESULT %d fails" % fails)
	quit(1 if fails else 0)


## The road as the baker rounds it off (tools/bake_world.gd).
func _soft(line: Array) -> Array[Vector2]:
	var now: Array[Vector2] = []
	for p: Array in line:
		now.append(Vector2(p[0], p[1]))
	for turn in 3:
		var out: Array[Vector2] = [now[0]]
		for k in now.size() - 1:
			for t: float in [0.25, 0.75]:
				if not ((k == 0 and t < 0.5) or (k == now.size() - 2 and t > 0.5)):
					out.append(now[k].lerp(now[k + 1], t))
		out.append(now[-1])
		now = out
	return now


func _near(line: Array[Vector2], p: Vector2) -> float:
	var best := INF
	for k in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])))
	return best
