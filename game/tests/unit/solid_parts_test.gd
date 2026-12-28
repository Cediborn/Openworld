extends SceneTree
## Solid parts without nodes (run: godot --headless --path game -s res://tests/unit/solid_parts_test.gd): a
## place whose walls, posts and steps became one body stops you exactly where it did before; what
## you may walk up stays apart from what you may not; and doors, crates and anything switched off
## or watched on its own are left alone.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


## What rays from everywhere hit: where, and whether you may walk on it.
func feel(place: Node3D) -> Array:
	var space := place.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var out := []
	for i in 3000:
		var from := Vector3(rng.randf_range(-14, 14), rng.randf_range(-1, 7), rng.randf_range(-14, 14))
		var to := Vector3(rng.randf_range(-14, 14), rng.randf_range(-1, 7), rng.randf_range(-14, 14))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(place.to_global(from), place.to_global(to)))
		out.append([] if hit.is_empty() else [hit.position, hit.normal, hit.collider.has_meta("walkable"), hit.collider.get_parent()])
	return out


func settle() -> void:
	for i in 3:
		await physics_frame


func _init() -> void:
	await process_frame
	var place := Node3D.new()
	root.add_child(place)
	place.position = Vector3(300, 4, -120)
	place.rotation.y = 0.7
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 60:
		var at := Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 5), rng.randf_range(-12, 12))
		var turn := Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, 0.0)
		if i % 4 == 0:
			Structures.cyl(place, 0.4, 0.4 + (i % 3) * 0.1, 2.0, at, null, turn, true)
		else:
			var b := Structures.collider(place, Vector3(1.0 + i % 3, 0.5 + i % 2, 0.4), at, turn)
			if i % 7 == 0:
				b.set_meta("walkable", true)
	var hinge := Node3D.new()
	hinge.position = Vector3(0, 0, 13)
	place.add_child(hinge)
	Structures.collider(hinge, Vector3(1, 2, 0.1), Vector3(0.5, 1, 0))
	Structures.collider(hinge, Vector3(1, 0.1, 0.3), Vector3(0.5, 1, 0.1))
	var off := Structures.collider(place, Vector3(3, 3, 3), Vector3(-5, 1.5, 5))
	(off.get_child(0) as CollisionShape3D).disabled = true
	var watched := Structures.collider(place, Vector3.ONE, Vector3(8, 0.5, 8))
	watched.add_to_group("watched")
	await settle()
	var before := feel(place)
	var shapes := SolidParts.count(place)
	SolidParts.join(place)
	await settle()
	var after := feel(place)
	var same := 0
	for i in before.size():
		var a: Array = before[i]
		var b: Array = after[i]
		if a.is_empty() == b.is_empty() and (a.is_empty() or (a[0].distance_to(b[0]) < 0.002 and a[1].distance_to(b[1]) < 0.01 and a[2] == b[2] and a[3] == b[3])):
			same += 1
	var hits := before.filter(func(e: Array) -> bool: return not e.is_empty()).size()
	check(hits > 800 and same == before.size(), "3000 rays (%d of them stopped) find just what they found before: %d" % [hits, same])
	var bodies := place.get_children().filter(func(c: Node) -> bool: return c is StaticBody3D)
	check(bodies.size() == 4 and SolidParts.count(place) == shapes, "62 bodies are 4 now, with all %d shapes" % shapes)
	check(place.find_children("*", "CollisionShape3D", true, false).size() == 4, "and only what was left alone still has shape nodes")
	check(is_instance_valid(off) and (off.get_child(0) as CollisionShape3D).disabled and watched.is_in_group("watched"), "what is switched off or watched on its own stays as it is")
	check(hinge.get_child_count() == 2, "a door keeps its own")
	SolidParts.join(place, true)
	check(hinge.get_child_count() == 1 and SolidParts.count(hinge) == 2, "(or, asked for everything below, one that still turns with it)")
	await settle()
	hinge.rotation.y = PI * 0.5
	await settle()
	var probe := PhysicsRayQueryParameters3D.create(place.to_global(Vector3(-2, 1.5, 12.5)), place.to_global(Vector3(2, 1.5, 12.5)))
	check(not place.get_world_3d().direct_space_state.intersect_ray(probe).is_empty(), "it does")
	# Many boxes at once.
	var list := []
	for i in 200:
		list.append([Vector3(1, 1 + i % 4, 1), Transform3D(Basis(Vector3.UP, i * 0.1), Vector3(i * 2.0, 0, 40))])
	var fort := SolidParts.boxes(list)
	var kinds := {}
	for o in fort.get_shape_owners():
		kinds[fort.shape_owner_get_shape(o, 0)] = true
	root.add_child(fort)
	await settle()
	var hit := fort.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(20, 5, 40), Vector3(20, -5, 40)))
	check(SolidParts.count(fort) == 200 and kinds.size() == 4 and not hit.is_empty() and absf(hit.position.y - 1.5) < 0.01, "a castle of 200 boxes of four sizes needs four shapes, and stands")
	print("RESULT %d fails" % fails)
	quit(1 if fails else 0)
