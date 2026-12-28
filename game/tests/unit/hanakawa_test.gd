extends SceneTree
## Hanakawa test (run: godot --headless --path game -s res://tests/unit/hanakawa_test.gd).
## The Edo town where landmarks.json says, in the outer lands, on level ground
## at the end of a pass cut through the old mountain wall; the river runs
## through it in its channel; every shop has an open doorway with wall beside
## it, a floor upstairs with an opening for its stair, and is furnished and
## lit when you come near; the watchtower and the keep are open at the door.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))


func _init() -> void:
	await process_frame
	var data := WorldData.new()
	check(data.load_data(), "world data loads")
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var entry: Dictionary = {}
	for e: Dictionary in lm.landmarks:
		if e.kind == "edo_town":
			entry = e
	check(not entry.is_empty(), "Hanakawa is listed in landmarks.json")
	var c := Vector2(float(entry.x), float(entry.z))
	check(c.length() > WorldData.RING_INNER and c.length() < WorldData.RING_OUTER, "it stands in the outer lands (%.0f m out)" % c.length())
	check(c.x < 0.0 and c.y > 0.0, "to the south-west")
	# The pass: on the way out from the keep, the old wall is cut down to a road.
	var worst := 0.0
	for r in [440.0, 480.0, 520.0, 560.0]:
		var q: Vector2 = c.normalized() * r
		worst = maxf(worst, data.terrain_height(q.x, q.y))
	check(worst < 25.0, "a pass is cut through the old mountain wall (highest %.1f m)" % worst)
	var beside: Vector2 = c.normalized() * 500.0 + Vector2(110, 110)   # 155 m to the side
	check(data.terrain_height(beside.x, beside.y) > 60.0, "with the wall still standing beside it (%.0f m)" % data.terrain_height(beside.x, beside.y))
	var village := Village.new()
	root.add_child(village)
	var t := Hanakawa.new()
	root.add_child(t)
	t.setup_town(data, entry, village)
	await physics_frame
	await physics_frame
	# Level ground for the town, the keep up on its hill.
	var spread := 0.0
	for z in [-60.0, -40.0, -10.0, 10.0, 28.0]:
		for x in [-45.0, -20.0, 0.0, 20.0, 45.0]:
			var g := t.to_global(Vector3(x, 0, z))
			spread = maxf(spread, absf(data.terrain_height(g.x, g.z) - t.base))
	check(spread < 0.3, "the town stands on level ground (worst %.2f m)" % spread)
	var hill := t.to_global(Vector3(Hanakawa.KEEP.x, 0, Hanakawa.KEEP.y))
	check(data.terrain_height(hill.x, hill.z) > t.base + 3.0, "the keep stands on a hill (%.1f m up)" % (data.terrain_height(hill.x, hill.z) - t.base))
	var mid := t.to_global(Vector3(20, 0, Hanakawa.RIVER_Z))
	check(data.is_water(mid.x, mid.z), "the Hana River runs across the front of the town")
	check(data.terrain_height(mid.x, mid.z) < t.base - 1.0, "in a channel below the square (%.1f m down)" % (t.base - data.terrain_height(mid.x, mid.z)))
	for q in [Vector3(0, 0, -20), Vector3(0, 0, -55)]:
		var g := t.to_global(q)
		check(not data.is_water(g.x, g.z), "dry at %s" % str(q))
	var space := t.get_world_3d().direct_space_state
	# Over the bridge: something to walk on all the way across, at the square's level.
	var bridged := true
	for dz in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		var z: float = Hanakawa.RIVER_Z + dz
		var hit := ray(space, t.to_global(Vector3(0, t.base + 5.0, z)), t.to_global(Vector3(0, t.base - 5.0, z)))
		bridged = bridged and not hit.is_empty() and absf(hit.position.y - t.global_position.y - t.base) < 0.15
	check(bridged, "the flat bridge spans the river")
	var kinds := {}
	for b in t.buildings:
		kinds[b.kind] = kinds.get(b.kind, 0) + 1
	check(t.buildings.size() >= 40, "the town is built (%d buildings and the keep)" % t.buildings.size())
	check(kinds.get("kura", 0) == 4 and kinds.get("tower", 0) == 2 and kinds.get("house", 0) >= 18, "with houses, storehouses and two watchtowers (%s)" % str(kinds))
	for b in t.buildings:
		if b.kind == "tower":
			continue
		var r: Node3D = b.root
		var door := Vector3(Hanakawa.SDOOR_X, 1.0, float(b.d) * 0.5)
		var name := "%s at %s" % [b.kind, str(b.xf.origin)]
		check(ray(space, r.to_global(door + Vector3(0, 0, 1.2)), r.to_global(door + Vector3(0, 0, -1.2))).is_empty(), "%s: the doorway is open" % name)
		check(not ray(space, r.to_global(door + Vector3(-2.2, 0, 1.2)), r.to_global(door + Vector3(-2.2, 0, -1.2))).is_empty(), "%s: beside the doorway is wall" % name)
		if float(b.h2) > 0.0:
			var st := Hanakawa.stair(b)
			var floor_hit := ray(space, r.to_global(Vector3(float(b.f) * 0.5 - 1.0, float(b.h1) + 1.0, -1.0)), r.to_global(Vector3(float(b.f) * 0.5 - 1.0, 0.5, -1.0)))
			check(not floor_hit.is_empty() and absf(floor_hit.position.y - r.global_position.y - float(b.h1)) < 0.05, "%s: there is a floor upstairs" % name)
			check(ray(space, r.to_global(Vector3(st.x, float(b.h1) + 1.0, st.z0 - 0.5)), r.to_global(Vector3(st.x, float(b.h1) - 0.5, st.z0 - 0.5))).is_empty(), "%s: open over the stair" % name)
	# Come near: the buildings close by are furnished and lit; the far ones wait.
	t.player = Node3D.new()
	root.add_child(t.player)
	t.player.global_position = t.to_global(Vector3(0, t.base, -10))
	for i in 60:      # (one house at a time)
		t._check_t = 0.0
		t._process(0.1)
	var near := t.buildings.filter(func(e: Dictionary) -> bool: return e.interior != null)
	check(near.size() >= 4 and near.size() < 25, "buildings nearby are furnished, far ones wait (%d)" % near.size())
	for e in near:
		check((e.interior as Node3D).find_children("*", "OmniLight3D", true, false).size() >= (2 if float(e.h2) > 0.0 else 1), "%s is lit on every floor" % e.kind)
	t.player.global_position = t.to_global(Vector3(0, t.base, 40))
	t._check_t = 0.0
	t._process(0.1)
	check(t.keep_furnished and t.keep_rooms.size() == 3, "the keep's three storeys are furnished")
	var kd := t.keep_door()
	check(ray(space, t.to_global(kd + Vector3(0, 1.0, 0) + (kd - t._k(0, Hanakawa.BASE_H, 0)).normalized() * 0.5), t.to_global(t._k(0, Hanakawa.BASE_H + 1.0, 4.0))).is_empty(), "the keep's door is open")
	print("hanakawa_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
