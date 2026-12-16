extends SceneTree
## Swanmere Castle test (run: godot --headless --path game -s res://tests/unit/chateau_test.gd).
## Built where landmarks.json says, its moat is a lake, the island is a floor,
## and all seven rooms of the floor plan are built, lit and furnished, with a
## doorway you can walk through from the courtyard.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	await process_frame
	var data := WorldData.new()
	check(data.load_data(), "world data loads")
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var entry: Dictionary = {}
	for e: Dictionary in lm.landmarks:
		if e.kind == "chateau":
			entry = e
	check(not entry.is_empty(), "the chateau is listed in landmarks.json")
	check(data.water.lakes.any(func(l: Dictionary) -> bool: return l.name == "Swanmere Moat"), "its moat is added to the lakes")
	check(data.water.lakes.any(func(l: Dictionary) -> bool: return l.name == "Lantern Bay"), "Lantern Bay is still there")
	var village := Village.new()
	root.add_child(village)
	var c := Chateau.new()
	root.add_child(c)
	c.setup_chateau(data, entry, village)
	check(c.model._near == null, "from afar only the plain version is in memory")
	check(c.rooms.is_empty(), "the rooms wait until you come near")
	c.player = Node3D.new()
	root.add_child(c.player)
	c.player.global_position = c.global_position + Vector3(0, 0, 200)
	c._process(0.1)
	check(not c.furnished, "still empty from 200 m")
	c.player.global_position = c.global_position + Vector3(0, 0, 60)
	c._process(0.1)
	check(c.furnished and c.rooms.size() == 7, "and are furnished when you do")
	c._check = 0.0
	c._process(0.1)
	var meshes := c.find_children("*_*_*", "MeshInstance3D", true, false).filter(func(mi: Node) -> bool: return mi.has_meta("model"))
	var chunks := {}
	for mi: MeshInstance3D in meshes:
		var part := str(mi.name).split("_")
		if part[1] in ["near", "far"]:
			chunks.get_or_add(part[0], {})[part[1]] = true
	check(meshes.all(func(mi: MeshInstance3D) -> bool: return mi.material_override != null), "every piece of the model has a material (%d pieces)" % meshes.size())
	for n in ["RangeN", "RangeS", "RangeE", "RangeW", "TowerNE", "TowerNW", "TowerSE", "TowerSW", "Gate", "Bridge", "Court"]:
		check(chunks.has(n) and chunks[n].size() == 2, "%s has its stones and its distant version" % n)
	c.player.global_position = c.global_position + Vector3(0, 0, 400)
	c._check = 0.0
	c._process(0.1)
	check(c.model._near == null and c.model._far.all(func(mi: MeshInstance3D) -> bool: return is_instance_valid(mi) and mi.visibility_range_begin == 0.0), "walk away and only the plain version is left, at every distance")
	c.player.global_position = c.global_position + Vector3(0, 0, 60)
	c._check = 0.0
	c._process(0.1)
	check(c.model._near != null, "and the stones come back when you do")
	await physics_frame
	await physics_frame
	var x := float(entry.x)
	var z := float(entry.z)
	check(absf(data.height(x, z) - c.isle) < 0.01, "the island counts as a floor (%.2f)" % data.height(x, z))
	check(c.isle > float(entry.moat.level) + 1.0, "the island stands above the water")
	check(not data.is_water(x, z) and not data.is_water(c.to_global(Vector3(22, 0, 18)).x, c.to_global(Vector3(22, 0, 18)).z), "the island is dry land (also at its corner)")
	var ring := c.to_global(Vector3(0, 0, -34.0))
	check(data.is_water(ring.x, ring.z), "there is water behind the castle")
	check(data.terrain_height(ring.x, ring.z) < float(entry.moat.level) - 1.3, "deep enough to swim (%.1f m)" % (float(entry.moat.level) - data.terrain_height(ring.x, ring.z)))
	var names := c.rooms.map(func(r: Dictionary) -> String: return r.name)
	for n in ["Great Hall", "Kitchen", "Chapel", "Armory", "Stores", "Guardroom", "Guest Chambers"]:
		check(names.has(n), "%s is built" % n)
	var space := c.get_world_3d().direct_space_state
	for r in c.rooms:
		var rr: Node3D = r.root
		var kids := rr.find_children("*", "Interactable", true, false)
		check(kids.size() >= 2 and r.light is OmniLight3D, "%s is lit and has things to use (%d)" % [r.name, kids.size()])
		# Walk in: nothing solid between a point in the courtyard 2 m out from the doorway and the room's middle.
		var door: Vector3 = rr.to_global(r.door + Vector3(0, 1.0, 2.0))
		var mid: Vector3 = rr.to_global(Vector3(r.door.x, 1.0, 0.0))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(door, mid))
		check(hit.is_empty(), "%s: the doorway is open (hit %s)" % [r.name, hit.get("position", "")])
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(rr.to_global(Vector3(r.door.x + 1.6, 1.0, r.door.z + 2.0)), rr.to_global(Vector3(r.door.x + 1.6, 1.0, 0.0))))
		check(not wall.is_empty(), "%s: beside the doorway is wall" % r.name)
	# The gate: from the bridge into the courtyard is open; the fountain is in the middle.
	var gate := space.intersect_ray(PhysicsRayQueryParameters3D.create(c.to_global(Vector3(0, c.isle + 1.2, 24.0)) * Vector3(1, 0, 1) + Vector3(0, c.isle + 1.2, 0), c.to_global(Vector3(0, 0, 4.0)) * Vector3(1, 0, 1) + Vector3(0, c.isle + 1.2, 0)))
	check(gate.is_empty(), "the gate passage is open")
	print("chateau_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
