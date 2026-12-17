extends SceneTree
## Shrines, ruins and caves rebuilt in Blender (run: godot --headless --path game -s res://tests/integration/ancient_sites_test.gd).
## Every shrine, the Frostbound Ruins, the Golem Forge and the three caves are
## the modelled sites (no stacked boxes): each comes in near you with its own
## materials and collision and is dropped when you are far; every shrine keeps
## its puzzle, hint and place; inside a cave the floor holds you, people and
## animals stand on it, and the light is dim past the mouth.

var world: Node
var fails := 0
var p: Player


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func put(at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at


func _init() -> void:
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/skip_steps.json")
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.5)
	p = world.player
	var f: WorldFeatures = world.features
	var sites := []
	for n in f.find_children("*", "AncientSite", true, false):
		sites.append(n)
	var names := sites.map(func(s: AncientSite) -> String: return s.site)
	for want in ["shrine_hub", "shrine_frost", "shrine_ember", "shrine_glow", "shrine_west", "shrine_hidden", "ruin_fort", "ruin_forge", "cave_glacier", "cave_frost", "cave_grotto"]:
		check(want in names, "%s is the modelled site" % want)
	for sh in f.cfg.shrines:
		var r: Node3D = f.shrine_nodes.get(sh.id)
		var boxes := 0
		for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", false, false):
			if mi.mesh is BoxMesh and (mi.mesh as BoxMesh).size.x > 5.0:
				boxes += 1
		check(boxes == 0, "%s: no stacked boxes left" % sh.name)

	for s: AncientSite in sites:
		put(s.global_position + Vector3(0, 30, 0))
		await wait(1.3)
		var meshes := s.find_children("*", "MeshInstance3D", true, false)
		var bodies := s.find_children("*", "StaticBody3D", true, false)
		check(s.is_loaded() and meshes.size() >= 2 and bodies.size() >= 1 and meshes.all(func(m: MeshInstance3D) -> bool: return m.material_override != null),
			"%s comes in near you: %d meshes, all dressed, %d solid parts" % [s.site, meshes.size(), bodies.size()])
	var any: AncientSite = sites[0]
	put(any.global_position + Vector3(600, 30, 0))
	await wait(1.5)
	check(not any.is_loaded(), "and is dropped when you are far (no memory across the island)")

	# Shrine puzzles are still there.
	for sh in f.cfg.shrines:
		var r: Node3D = f.shrine_nodes.get(sh.id)
		var its := r.find_children("*", "Interactable", true, false)
		check(its.size() >= 1, "%s keeps its hint and puzzle (%d things to use)" % [sh.name, its.size()])

	# Inside the caves.
	for s: AncientSite in sites:
		if not s.site.begins_with("cave"):
			continue
		put(s.global_position + Vector3(0, 30, 0))
		await wait(1.3)
		var fl: MeshInstance3D = null
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			if str(mi.name).begins_with("floor"):
				fl = mi
		var deep := s.global_transform * (fl.get_aabb().get_center() + Vector3(0, 0, -fl.get_aabb().size.z * 0.3))
		var space := p.get_world_3d().direct_space_state
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(deep + Vector3(0, 2.5, 0), deep - Vector3(0, 5, 0)))
		check(not hit.is_empty() and absf((hit.position as Vector3).y - (s.global_position.y + 0.05)) < 0.4, "%s: a floor under you deep inside" % s.site)
		check(absf(world.data.height(deep.x, deep.z) - (s.global_position.y + 0.05)) < 0.4, "%s: people and animals stand on that floor too" % s.site)
		check(world.data.terrain_height(deep.x, deep.z) <= s.global_position.y + 0.25, "%s: no hillside pokes through the floor" % s.site)
		check(not s.find_children("*", "ReflectionProbe", true, false).is_empty(), "%s: the light falls off past the mouth" % s.site)
		if not hit.is_empty():
			put((hit.position as Vector3) + Vector3(0, 0.3, 0))
			await wait(1.0)
			check(absf(p.global_position.y - (hit.position as Vector3).y) < 0.4 and p.is_on_floor(), "%s: you can stand inside" % s.site)

	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
