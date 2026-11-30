extends SceneTree
## Vermilion Keep test (run: godot --headless --path game -s res://tests/unit/fortress_test.gd).
## The roof curve sweeps up at the corners, every walk-in hall is built with
## things to use inside, and the double doors open and close.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	await process_frame
	# Roof shape: ridge at full rise, eave mid-points low, corners swept up.
	var rise := 4.0
	check(is_equal_approx(Fortress.roof_y(0, 0, 20, 10, rise), rise), "ridge sits at the full rise")
	var eave_mid := Fortress.roof_y(0, 5, 20, 10, rise)
	var corner := Fortress.roof_y(10, 5, 20, 10, rise)
	check(eave_mid < 0.01, "eave midpoint is at the eave line")
	check(corner > eave_mid + 0.5, "corners curl up above the eave")
	check(Fortress.roof_y(0, 2.5, 20, 10, rise) < rise * 0.5, "slopes are concave (shallow low down)")

	var data := WorldData.new()
	check(data.load_data(), "world data loads")
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var entry: Dictionary = {}
	for e: Dictionary in lm.landmarks:
		if e.kind == "fortress":
			entry = e
	check(not entry.is_empty(), "the keep is listed in landmarks.json")
	check(data.water.lakes.any(func(l: Dictionary) -> bool: return l.name == "Lantern Bay"), "Lantern Bay is added to the lakes")
	var f := Fortress.new()
	root.add_child(f)
	f.setup(data, entry)
	check(f.rooms.size() == 5, "five walk-in halls (shrine, library, kitchen, the Pit, the hero's room)")
	for r in f.rooms:
		var kids := (r.root as Node3D).find_children("*", "Interactable", true, false)
		# The hero's room is furnished by KeepRoom once the world is wired (siege_test).
		var need := 1 if (r.root as Node3D).name.contains("hero_room") else 3
		check(kids.size() >= need, "%s has a door and things to use (%d)" % [(r.root as Node3D).name, kids.size()])
	var e0: Dictionary = f.rooms[0]
	f._toggle(e0)
	check(bool(e0.open) and (e0.prompt as Interactable).label == "Close the doors", "doors open from the prompt")
	f._toggle(e0)
	check(not bool(e0.open), "and close again")
	check(data.height(-171, 145) > 4.0, "the upper terrace counts as a floor")
	print("fortress_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
