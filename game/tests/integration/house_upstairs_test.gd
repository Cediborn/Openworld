extends SceneTree
## Brickton's upper floors on foot (run: godot --headless --path game -s res://tests/integration/house_upstairs_test.gd).
## For every two-storey building (homes, the Brickton Arms, the town hall,
## your house): from the foot of the back stair, up to the landing, through
## the upstairs doorway onto the upper floor, which is furnished and lit, and
## back down to the ground.

var world: Node
var p: Player
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## Steers with the stick towards `to` (world, flat) until within 0.6 m or `secs` pass.
func walk_to(to: Vector3, secs := 12.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.6:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1)
		while world.story.in_dialogue():
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	return false


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Upstairs test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	var ins: Interiors = world.expansion.interiors
	var count := 0
	for i in world.village.buildings.size():
		var b: Dictionary = world.village.buildings[i]
		if int(b.floors) < 2:
			continue
		count += 1
		var r: Node3D = b.root
		var w: float = b.w
		var d: float = b.d
		var name := str(b.h.get("name", "house %d" % i))
		var foot := r.to_global(Village.stair_foot(w, d) + Vector3(0.8, 0, 0))
		p.respawn(Vector3(foot.x, world.data.terrain_height(foot.x, foot.z) + 0.4, foot.z))
		for k in 20:
			await physics_frame
		var land := Village.stair_landing(w, d)
		var floor_y := r.global_position.y + Village.UPPER_Y
		var up: bool = await walk_to(r.to_global(Vector3(w * 0.5 - 0.6, 0, land.z))) and await walk_to(r.to_global(land))
		check(up and absf(p.global_position.y - floor_y) < 0.35, "%s: up the back stair to the landing (%.2f, floor %.2f)" % [name, p.global_position.y, floor_y])
		var inside := r.to_global(Vector3(land.x, 0, -d * 0.5 + 1.6))
		check(await walk_to(inside, 6.0) and absf(p.global_position.y - floor_y) < 0.35, "%s: through the doorway onto the upper floor" % name)
		await create_timer(0.6).timeout   # Interiors looks every half second
		var interior: Node3D = ins._built.get(i)
		var upstairs: Node3D = interior.get_node_or_null("Upstairs") if interior else null
		check(upstairs != null and upstairs.get_child_count() >= 3, "%s: the upper floor is furnished" % name)
		check(interior != null and (interior.get_meta("warm", []) as Array).any(func(l: OmniLight3D) -> bool: return upstairs != null and l.get_parent() == upstairs), "%s: and lit" % name)
		var down: bool = await walk_to(r.to_global(land), 6.0) and await walk_to(r.to_global(Vector3(w * 0.5 - 0.6, 0, land.z))) and await walk_to(foot)
		check(down and absf(p.global_position.y - world.data.terrain_height(p.global_position.x, p.global_position.z)) < 0.5, "%s: and back down to the ground" % name)
	check(count >= 16, "every two-storey building has a way up (%d)" % count)
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
