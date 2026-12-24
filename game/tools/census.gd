extends SceneTree
## Counts what the running world is made of, by class and by branch, and weighs the big
## kinds (meshes kept in memory, collision shapes). For finding memory to save.
## godot --headless --path game -s res://tools/census.gd -- --mobile
func _init() -> void:
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	w._new_game("census")
	for i in 30:
		await process_frame
	print("cpu %d MB, objects %d, nodes %d, resources %d" % [OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	var by := {}
	var branch := {}
	var shapes := {}
	var stack: Array = [[w, "world"]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		by[n.get_class()] = int(by.get(n.get_class(), 0)) + 1
		branch[e[1]] = int(branch.get(e[1], 0)) + 1
		if n is CollisionObject3D:
			for o: int in n.get_shape_owners():
				for i in n.shape_owner_get_shape_count(o):
					var shape: Shape3D = n.shape_owner_get_shape(o, i)
					(shapes.get_or_add(shape.get_class(), {}) as Dictionary)[shape] = true
		for c in n.get_children(true):
			var name := str(e[1])
			if n == w or (n.get_parent() == w and n.get_script()):
				var s: Script = c.get_script()
				name = (str(e[1]) + "/" if n != w else "") + (str(s.get_global_name()) if s and s.get_global_name() != &"" else c.get_class())
			stack.append([c, name])
	for d in [by, branch]:
		var keys: Array = d.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return d[a] > d[b])
		print("---")
		for k in keys.slice(0, 40):
			print("%7d  %s" % [d[k], k])
	print("--- shapes")
	for k in shapes:
		var tris := 0
		if k == "ConcavePolygonShape3D":
			for s in shapes[k]:
				tris += s.get_faces().size() / 3
		print("%s: %d %s" % [k, shapes[k].size(), "(%d triangles)" % tris if tris else ""])
	quit()
