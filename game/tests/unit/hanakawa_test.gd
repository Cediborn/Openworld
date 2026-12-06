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
	# Level ground along the street (off the river).
	var spread := 0.0
	for z in [-70.0, -50.0, -20.0, 20.0, 50.0, 70.0]:
		for x in [-20.0, 0.0, 20.0]:
			var g := t.to_global(Vector3(x, 0, z))
			spread = maxf(spread, absf(data.terrain_height(g.x, g.z) - t.base))
	check(spread < 0.3, "the town stands on level ground (worst %.2f m)" % spread)
	var mid := t.to_global(Vector3(20, 0, 0))
	check(data.is_water(mid.x, mid.z), "the Hana River runs through it")
	check(data.terrain_height(mid.x, mid.z) < t.base - 1.0, "in a channel below the street (%.1f m down)" % (t.base - data.terrain_height(mid.x, mid.z)))
	check(not data.is_water(t.to_global(Vector3(0, 0, -20)).x, t.to_global(Vector3(0, 0, -20)).z), "the street is dry")
	var space := t.get_world_3d().direct_space_state
	# Over the bridge: something to walk on all the way across.
	var bridged := true
	for z in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		var hit := ray(space, t.to_global(Vector3(0, 5.0, z)) + Vector3(0, t.base, 0), t.to_global(Vector3(0, -5.0, z)) + Vector3(0, t.base, 0))
		bridged = bridged and not hit.is_empty() and hit.position.y > t.base - 0.2
	check(bridged, "the bridge spans the river")
	check(t.shops.size() == Hanakawa.SHOPS.size() and t.shops.size() >= 14, "the shops are built (%d)" % t.shops.size())
	for e in t.shops:
		var r: Node3D = e.root
		var door := Vector3(Hanakawa.SDOOR_X, 1.0, Hanakawa.SHOP_D * 0.5)
		check(ray(space, r.to_global(door + Vector3(0, 0, 1.2)), r.to_global(door + Vector3(0, 0, -1.2))).is_empty(), "%s: the doorway is open" % e.name)
		check(not ray(space, r.to_global(door + Vector3(-2.6, 0, 1.2)), r.to_global(door + Vector3(-2.6, 0, -1.2))).is_empty(), "%s: beside the doorway is wall" % e.name)
		var floor_hit := ray(space, r.to_global(Vector3(2.0, Hanakawa.SH1 + 1.0, -1.0)), r.to_global(Vector3(2.0, 0.5, -1.0)))
		check(not floor_hit.is_empty() and absf(floor_hit.position.y - r.global_position.y - Hanakawa.SH1) < 0.05, "%s: there is a floor upstairs" % e.name)
		check(ray(space, r.to_global(Vector3(-3.8, Hanakawa.SH1 + 1.0, 1.0)), r.to_global(Vector3(-3.8, Hanakawa.SH1 - 0.5, 1.0))).is_empty(), "%s: open over the stair" % e.name)
	# Come near: the shops close by are furnished and lit; the far ones wait.
	t.player = Node3D.new()
	root.add_child(t.player)
	t.player.global_position = t.to_global(Vector3(0, 0, -30))
	t._shop_check = 0.0
	t._process(0.1)
	var near := t.shops.filter(func(e: Dictionary) -> bool: return e.interior != null)
	check(near.size() >= 2 and near.size() < t.shops.size(), "shops nearby are furnished, far ones wait (%d)" % near.size())
	for e in near:
		var kids := (e.interior as Node3D).find_children("*", "OmniLight3D", true, false)
		check(kids.size() >= 2, "%s is lit, downstairs and up" % e.name)
	check(t.keep_furnished and t.keep_rooms.size() == 3, "the keep's three storeys are furnished")
	# The watchtower's door and the keep's door are open.
	var tw := t.to_global(Vector3(Hanakawa.TOWER.x + 3.0, t.base + 1.0, Hanakawa.TOWER.y - 0.65))
	check(ray(space, tw + Vector3.ZERO, t.to_global(Vector3(Hanakawa.TOWER.x + 1.5, t.base + 1.0, Hanakawa.TOWER.y - 0.65))).is_empty(), "the watchtower's door is open")
	var kd := t.keep_door()
	check(ray(space, t.to_global(kd + Vector3(0, 1.0, 0.5)), t.to_global(kd + Vector3(0, 1.0, -2.5))).is_empty(), "the keep's door is open")
	print("hanakawa_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
