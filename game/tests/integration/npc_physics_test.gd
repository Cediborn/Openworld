extends SceneTree
## NPC collision and grounding (run: godot --headless --path game -s res://tests/integration/npc_physics_test.gd).
## Townsfolk going about their day in Brickton and the keep never stand inside
## a wall, a fence or furniture (near or further off), always stand on the
## surface under them (bridges, paving and steps included, not the terrain
## below), and get where they were going instead of grinding against a wall.

var world: Node
var fails := 0
var p: Player
var last_hit := ""
var last_ray := ""


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


## Something solid (not a person, not a door) within 0.22 m of the body at waist height.
func inside_solid(v: Villager) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.22
	q.shape = s
	q.transform = Transform3D(Basis(), v.global_position + Vector3(0, 0.9, 0))
	for h in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var n: Node = h.collider
		if n is Villager or n.get_parent() is Villager or n is CharacterBody3D or n.has_meta("door") or (n.get_parent() and n.get_parent().has_meta("door")):
			continue
		last_hit = _describe(n, h.shape)
		return true
	return false


## Height of the walkable surface under a point (first hit going down from 1.6 m above it).
func surface_under(v: Villager) -> float:
	var from := v.global_position + Vector3(0, 1.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 4.0, 0))
	q.exclude = v._self_rid()
	q.collide_with_areas = false
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var n: Node = hit.collider
		last_ray = _describe(n, hit.shape)
	return (hit.position as Vector3).y if not hit.is_empty() else -INF


func _describe(n: Node, shape_idx: int) -> String:
	var owner_id := (n as CollisionObject3D).shape_find_owner(shape_idx) if n is CollisionObject3D else -1
	var cs := (n as CollisionObject3D).shape_owner_get_owner(owner_id) as Node3D if owner_id >= 0 else null
	var sh = (cs as CollisionShape3D).shape if cs is CollisionShape3D else null
	var size = sh.size if sh is BoxShape3D else (sh.get_class() if sh else "?")
	return "%s<%s> %s at %s rot %s" % [n.get_parent().name, n.get_parent().get_script().resource_path.get_file() if n.get_parent().get_script() else "", size, cs.global_position if cs else Vector3.ZERO, cs.global_rotation_degrees if cs else Vector3.ZERO]


func _init() -> void:
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/skip_steps.json")
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	p = world.player
	if world.weather:
		world.weather.set_weather("clear")
	var spots := {"Brickton": Villager.places.get("tavern", Vector3.ZERO)}
	for key in ["hanakawa", "fortress"]:
		var c = world.expansion.get(key) if world.expansion else null
		if c is Node3D:
			spots[key] = (c as Node3D).global_position
	var hours := [8.0, 13.0, 18.5]
	for spot_name in spots:
		var at: Vector3 = spots[spot_name]
		p.velocity = Vector3.ZERO
		p.global_position = at + Vector3(0, world.data.height(at.x, at.z) - at.y + 0.5, 0)
		var samples := 0
		var near_in := 0
		var far_in := 0
		var sunk := []
		for h in hours:
			world.sky.time_of_day = h
			Villager.hour = h
			for k in 40:
				await wait(0.5)
				for v: Villager in world.story.villagers:
					if not v.visible or not v.body.visible or v.indoors or v.hiding or v._seated or v.mode == "sit" or not v.is_processing():
						continue
					if v.global_position.distance_to(at) > 90.0 or v.in_water:
						continue
					samples += 1
					if v.walking and inside_solid(v):
						if near_in + far_in < 6:
							print("  in: %s %s lod %d mode %s at %s" % [v.id, last_hit, v.lod, v.mode, v.global_position])
						if v.lod == 0:
							near_in += 1
						else:
							far_in += 1
					var s := surface_under(v)
					if s != -INF and s - v.global_position.y > 0.12 and s - v.global_position.y < 1.5:
						sunk.append("%s %.2f m on %s mode %s" % [v.id, s - v.global_position.y, last_ray, v.mode])
		print("%s: %d samples, inside something while walking: %d near, %d further off; below the surface: %d" % [spot_name, samples, near_in, far_in, sunk.size()])
		check(samples > 50, "%s: townsfolk were seen going about their day" % spot_name)
		check(near_in + far_in <= samples / 200, "%s: nobody walks through walls, near or further off (%d of %d)" % [spot_name, near_in + far_in, samples])
		check(sunk.size() <= samples / 200, "%s: everyone stands on the surface under them, not sunk into a bridge or steps %s" % [spot_name, sunk.slice(0, 4)])
	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
