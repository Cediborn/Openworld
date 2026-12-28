class_name SolidParts
## The solid parts of a place, light enough for a phone. With a body and a shape node for every wall,
## post and step, the towns and castles were twelve thousand nodes and some thirty megabytes nobody
## ever looks at. Here all that are alike share one body, and its shapes have no nodes.

## One solid body made of boxes: [[size, where (Transform3D)], ...]. Boxes of one size share a shape.
static func boxes(list: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	var known := {}
	for e: Array in list:
		var size: Vector3 = e[0]
		if not known.has(size):
			var box := BoxShape3D.new()
			box.size = size
			known[size] = box
		add(body, known[size], e[1])
	return body


## One more shape for a body, without a node. (Put all of them in before the body joins the
## world: one that is there already is made anew each time.)
static func add(body: StaticBody3D, shape: Shape3D, where: Transform3D) -> void:
	var o := body.create_shape_owner(body)
	body.shape_owner_set_transform(o, where)
	body.shape_owner_add_shape(o, shape)


## A place is built: the bodies standing directly under it that are alike become one. Only for
## places whose walls nobody moves, switches off or takes away one by one; a part with a parent of
## its own (a door on its hinge, a crate) keeps to it. deep: the same for every plain node below.
static func join(place: Node3D, deep := false) -> void:
	var alike := {}
	for c in place.get_children():
		if c is StaticBody3D:
			var kind := _kind(c)
			if not kind.is_empty():
				(alike.get_or_add(kind, []) as Array).append(c)
		elif deep and c is Node3D and c.get_script() == null and c.get_child_count() > 0:
			join(c, true)
	for kind: Array in alike:
		if alike[kind].size() < 2:
			continue
		var whole := StaticBody3D.new()
		whole.collision_layer = kind[0]
		whole.collision_mask = kind[1]
		for m: StringName in kind[2]:
			whole.set_meta(m, kind[2][m])
		var known := {}
		for b: StaticBody3D in alike[kind]:
			for part: CollisionShape3D in b.get_children():
				add(whole, _same(part.shape, known), b.transform * part.transform)
			b.free()
		place.add_child(whole)


## What bodies must have in common to be made one (empty: leave this one alone).
static func _kind(b: StaticBody3D) -> Array:
	if b.get_script() or not b.get_groups().is_empty() or b.physics_material_override or b.process_mode != Node.PROCESS_MODE_INHERIT or b.get_child_count() == 0:
		return []
	for part in b.get_children():
		if not part is CollisionShape3D or part.disabled or part.shape == null or part.get_script():
			return []
	var said := {}
	for m in b.get_meta_list():
		said[m] = b.get_meta(m)
	return [b.collision_layer, b.collision_mask, said]


## The first shape seen that is just like this one.
static func _same(shape: Shape3D, known: Dictionary) -> Shape3D:
	var key: Variant = shape
	if shape is BoxShape3D:
		key = [0, (shape as BoxShape3D).size]
	elif shape is CylinderShape3D:
		key = [1, (shape as CylinderShape3D).radius, (shape as CylinderShape3D).height]
	return known.get_or_add(key, shape)


## How many solid shapes there are in a body, or in everything below a node.
static func count(from: Node) -> int:
	var n := 0
	for b: CollisionObject3D in ([from] if from is CollisionObject3D else from.find_children("*", "CollisionObject3D", true, false)):
		for o in b.get_shape_owners():
			n += b.shape_owner_get_shape_count(o)
	return n
