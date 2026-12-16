extends SceneTree
## Houses: their modelled parts come and go with you, and none covers a doorway.
## godot --headless --path . -s res://tests/unit/house_kit_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _init() -> void:
	await process_frame
	var data := WorldData.new()
	data.load_data()
	var v := Village.new()
	root.add_child(v)
	v.setup(data)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	await process_frame
	var at: Vector3 = (v.buildings[0].root as Node3D).global_position
	cam.global_position = at + Vector3(0, 2, 12)
	for i in 40:
		v._process(1.0)
	var near := v.buildings.filter(func(b: Dictionary) -> bool: return b.get("dress") != null)
	check(near.size() > 0 and near.size() < v.buildings.size(), "only the houses near you are dressed (%d of %d)" % [near.size(), v.buildings.size()])
	check(v.buildings[0].get("dress") != null, "the house in front of you is dressed")
	check((v.buildings[0].door as Node).has_node("DoorDressing"), "its door has its planks")
	for piece in ["Tile0", "Slate0", "Thatch0", "RidgeTile", "RidgeSlate", "RidgeThatch", "Foot0", "FootTop", "FootCorner", "Beam", "Window", "Shutter", "FlowerBox", "Door", "DoorFrame", "Hood", "Chimney", "Slab"]:
		check(HouseKit._pieces.has(piece), "the kit has its " + piece)
	var blocked := 0
	for b: Dictionary in v.buildings:
		for t: Array in b.kit.frame:
			var local: Vector3 = Transform3D(Basis.from_euler(t[2]), t[1]).affine_inverse() * Vector3(b.kit.door_x, Village.FLOOR_Y + 1.2, b.d * 0.5)
			var s: Vector3 = t[0] * 0.5 + Vector3.ONE * 0.3
			if absf(local.x) < s.x and absf(local.y) < s.y and absf(local.z) < s.z:
				blocked += 1
	check(blocked == 0, "no beam crosses a doorway (%d do)" % blocked)
	cam.global_position = at + Vector3(900, 0, 900)
	for i in 80:
		v._process(1.0)
	await process_frame
	check(v.buildings.all(func(b: Dictionary) -> bool: return b.get("dress") == null), "they are plain again once you are far away")
	check(not (v.buildings[0].door as Node).has_node("DoorDressing"), "and the door's planks went with them")
	print("house_kit_test: %d failed" % fails)
	quit(1 if fails > 0 else 0)
