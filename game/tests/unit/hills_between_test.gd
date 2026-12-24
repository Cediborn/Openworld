extends SceneTree
## Houses behind a hill are left out (run: godot --headless --path game -s res://tests/unit/hills_between_test.gd),
## on the real ground: from Valcourt you can't see Brickton, from the lane outside it you can.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	await process_frame
	var data := WorldData.new()
	check(data.load_data(), "world data loads")
	var hills := HillsBetween.new()
	hills.data = data
	root.add_child(hills)
	hills.set_process(false)
	# Forty houses where Brickton stands, and a palace where Valcourt does.
	var town: Array[Node3D] = []
	for i in 40:
		town.append(_house(data, Vector2(-289 + (i % 8 - 3.5) * 22.0, -10 + (i / 8 - 2) * 24.0), Vector3(9, 8, 8)))
	var palace := _house(data, Vector2(-632, -112), Vector3(80, 20, 30))
	for h in town + [palace]:
		hills.add_place(h)
	check(hills.places.size() == 41 and hills.places[40].roofs.size() == 5, "every house is a place, and a big one has more than one roof to look for")

	_look(hills, Vector3(-690, data.terrain_height(-690, -112) + 3.0, -112))
	check(town.all(func(h: Node3D) -> bool: return not h.visible), "from Valcourt's gate the mountain hides the town (%d still drawn)" % town.filter(func(h: Node3D) -> bool: return h.visible).size())
	check(palace.visible, "but the palace in front of you is there")

	_look(hills, Vector3(-455, data.terrain_height(-455, 60) + 3.0, 60))
	check(town.all(func(h: Node3D) -> bool: return h.visible), "from the lane west of it the town is there")

	# Walked up to from behind the hill: there before you are near, whatever the lines say.
	_look(hills, Vector3(-690, data.terrain_height(-690, -112) + 3.0, -112))
	hills.step(Vector3(-289, data.terrain_height(-289, -10) - 40.0, -10))
	check(town.all(func(h: Node3D) -> bool: return h.visible), "and close by it is always drawn, from the first frame")
	hills.step(Vector3(-289, 5, -10))
	var t0 := Time.get_ticks_usec()
	for i in 300:
		hills.step(Vector3(-690, 13.0, -112))
	var each := (Time.get_ticks_usec() - t0) / 300.0
	check(each < 1500.0, "a frame's worth of looking is cheap (%.0f us)" % each)

	for h in town + [palace]:
		h.free()
	hills.queue_free()
	await process_frame
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)


## Long enough for a line to every roof.
func _look(hills: HillsBetween, eye: Vector3) -> void:
	for i in 120:
		hills.step(eye)


func _house(data: WorldData, at: Vector2, size: Vector3) -> Node3D:
	var h := Node3D.new()
	root.add_child(h)
	h.position = Vector3(at.x, data.terrain_height(at.x, at.y), at.y)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position.y = size.y * 0.5
	h.add_child(mi)
	return h
