extends SceneTree
func _init() -> void:
	await process_frame
	var data := WorldData.new()
	data.load_data()
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var entry: Dictionary = {}
	for e: Dictionary in lm.landmarks:
		if e.kind == "edo_town":
			entry = e
	var village := Village.new()
	root.add_child(village)
	var t := Hanakawa.new()
	root.add_child(t)
	t.setup_town(data, entry, village)
	await physics_frame
	var shops: Array = t.buildings.filter(func(b: Dictionary) -> bool: return not str(b.kind) in ["house", "kura", "tower"])
	for i in shops.size():
		var b: Dictionary = shops[i]
		var xf: Transform3D = b.xf
		var door: Vector3 = xf * Vector3(Hanakawa.SDOOR_X, 0, b.d * 0.5 + 0.6)
		var c: Vector3 = xf.origin
		print(i, " ", b.kind, " '", b.name, "' at ", Vector2(c.x, c.z), " f ", b.f, " d ", b.d, " door(town) ", Vector2(door.x, door.z).snappedf(0.1), " facing ", (xf.basis * Vector3(0, 0, 1)).snappedf(0.1))
	for q in {"base": Vector3.ZERO}:
		pass
	print("base ", t.base, " keep door ", t.keep_door(), " world ", t.to_global(Vector3(t.keep_door().x, t.base + t.keep_door().y, t.keep_door().z)), " stair foot ", t.keep_stair_foot())
	print("top storey floor centre ", t._k(0, Hanakawa.BASE_H + 6.6, 0), " g ", t.to_global(t._k(0, Hanakawa.BASE_H + 6.6, 0)))
	quit()
