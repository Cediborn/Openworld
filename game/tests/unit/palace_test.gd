extends SceneTree
## Valcourt Palace test (run: godot --headless --path game -s res://tests/unit/palace_test.gd).
## Built where landmarks.json says, on level ground, its floors raised above the
## lawn; all eight rooms built, lit and furnished once you come near, each with
## an open doorway from the room before it.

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
		if e.kind == "palace":
			entry = e
	check(not entry.is_empty(), "the palace is listed in landmarks.json")
	var x := float(entry.x)
	var z := float(entry.z)
	check(Vector2(x, z).length() > WorldData.RING_INNER, "it stands in the outer lands (%.0f m out)" % Vector2(x, z).length())
	var village := Village.new()
	root.add_child(village)
	var p := Palace.new()
	root.add_child(p)
	p.setup_palace(data, entry, village)
	await physics_frame
	# Level ground: the lawn round the house is the pad's height.
	var worst := 0.0
	for k in 16:
		var q := p.to_global(Vector3(cos(TAU * k / 16.0) * 60.0, 0, sin(TAU * k / 16.0) * 50.0))
		worst = maxf(worst, absf(data.terrain_height(q.x, q.z) - float(entry.y)))
	check(worst < 0.5, "the grounds are level (worst %.2f m)" % worst)
	check(absf(data.height(x, z) - p.isle) < 0.01, "the house floor counts as a floor (%.2f)" % data.height(x, z))
	check(not data.is_water(x, z), "the house is dry")
	check(p.rooms.is_empty(), "the rooms wait until you come near")
	p.player = Node3D.new()
	root.add_child(p.player)
	p.player.global_position = p.global_position + Vector3(90, 0, 0)
	p._process(0.1)
	check(p.furnished and p.rooms.size() == 8, "and are furnished when you do (%d rooms)" % p.rooms.size())
	await physics_frame
	await physics_frame
	var space := p.get_world_3d().direct_space_state
	for r in p.rooms:
		var rr: Node3D = r.root
		var kids := rr.find_children("*", "Interactable", true, false)
		check(kids.size() >= 2 and r.light is OmniLight3D, "%s is lit and has things to use (%d)" % [r.name, kids.size()])
		var outside: Vector3 = rr.to_global(r.door + Vector3(0, 1.0, 1.5))
		var inside: Vector3 = rr.to_global(r.door + Vector3(0, 1.0, -1.5))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(outside, inside))
		check(hit.is_empty(), "%s: the doorway is open (hit %s)" % [r.name, hit.get("position", "")])
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(rr.to_global(r.door + Vector3(2.0, 1.0, 1.5)), rr.to_global(r.door + Vector3(2.0, 1.0, -1.5))))
		check(not wall.is_empty(), "%s: beside the doorway is wall" % r.name)
	print("palace_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
