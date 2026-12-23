extends SceneTree
## Navigation and realm saves
## (run: godot --headless --path game -s res://tests/integration/world_nav_test.gd).
## Tiles bake round the player; a path goes round a wall put in the way instead of
## through it; a wolf chasing round that wall never crosses it. Realm files: a
## value kept in one realm is written to its own file, survives a reload, leaves
## other realms' files alone, and goes with its slot. Old saves are migrated.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _init() -> void:
	SaveGame.save_dir = "user://test_nav_saves"
	SaveGame.legacy_path = "user://no_such_save.json"
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	world._new_game("Nav test")
	var p: Player = world.player
	var nav: WorldNav = world.nav

	# A long wall in the open meadow, the player on one side.
	var c := Vector3(20, 0, 60)
	c.y = world.data.height(c.x, c.z)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(16, 6, 0.6)
	cs.shape = bx
	wall.add_child(cs)
	world.add_child(wall)
	wall.global_position = c
	await physics_frame
	await physics_frame
	p.respawn(Vector3(c.x, world.data.height(c.x, c.z + 6) + 0.3, c.z + 6))
	nav.refresh(c)
	var a := Vector3(c.x, world.data.height(c.x, c.z - 6), c.z - 6)
	var b := p.global_position
	check(await wait_until(func(): return nav.covers(a) and nav.covers(b), 20.0), "tiles bake round the player")
	await wait_until(func(): return nav.path(a, b).size() > 2, 30.0)   # the map takes in new tiles on a worker thread, slowly on a busy machine
	var pts := nav.path(a, b)
	check(pts.size() >= 3, "the way round a wall has corners (%d points)" % pts.size())
	var through := false
	for i in pts.size() - 1:
		for k in 20:
			var q := pts[i].lerp(pts[i + 1], k / 19.0) - c
			if absf(q.x) < 8.0 and absf(q.z) < 0.3:
				through = true
	check(not through, "and never crosses it")

	# A wolf on the far side comes for you round the end of it.
	var wolf: Creature = world.features.spawn_creature("wolf", a, "navtest")
	check(wolf != null, "a wolf stands behind the wall")
	if wolf:
		p.set_physics_process(false)
		wolf.home = a
		wolf.temper = "threaten"
		wolf.threat = p
		wolf.state = Creature.State.CHASE
		wolf.timer = 30.0
		var crossed := false
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 15000 and wolf._threat_distance() > 2.5:
			await process_frame
			wolf.timer = 30.0
			wolf.visible = true
			var q := wolf.global_position - c
			if absf(q.x) < 7.6 and absf(q.z) < 0.25:
				crossed = true
		check(not crossed, "it never runs through the wall")
		check(wolf._threat_distance() <= 2.6, "and it reaches you (%.1f m away)" % wolf._threat_distance())
		# Backed against the wall: circling, springing back, lunging and being knocked
		# away follow no path, and none of them may end up on the other side.
		var worst := INF
		for move in ["circle", "back", "lunge", "shove"]:
			wolf.global_position = Vector3(c.x + 1.5, world.data.height(c.x + 1.5, c.z + 2.5), c.z + 2.5)
			wolf.state = Creature.State.CHASE
			var pz := 4.0 if move == "back" else 1.6   # springing back goes away from you, so into the wall
			var px := c.x + (6.0 if move == "lunge" else 1.5)   # not in the lunge's way
			p.global_position = Vector3(px, world.data.height(px, c.z + pz), c.z + pz)
			var least := INF
			var began := Time.get_ticks_msec()
			while Time.get_ticks_msec() - began < 2500:
				wolf.timer = 30.0
				wolf.attack_cd = 1.0
				if move in ["circle", "back"]:
					wolf.tactic = move
					wolf.tac_t = 1.0
				elif move == "shove":
					wolf.shove = Vector3(0, 0, -1.5)
				else:
					wolf.state = Creature.State.ATTACK
					wolf.atk = {"name": "bite", "windup": 0.01, "strike": 3.0, "recover": 1.0, "lunge": 12.0, "impact": 2.0, "track": 0.0}
					wolf.atk_t = 0.1
					wolf.atk_dir = Vector3(0.2, 0, -1).normalized()
				await process_frame
				var at := wolf.global_position - c
				if absf(at.x) < 7.9:
					least = minf(least, at.z)
			print("  %s: closest %.2f m from the middle of the wall" % [move, least])
			worst = minf(worst, least)
		check(worst > 0.3, "circling, springing back, lunging or knocked away, it stays on its side of the wall (%.2f m)" % worst)
		wolf.queue_free()
		p.set_physics_process(true)
	wall.queue_free()

	# Realm files.
	var slot: String = world.current_slot
	RegionStore.put("western_crowns", "test.den_cleared", true)
	RegionStore.put("western_crowns", "test.goats", 6)
	check(RegionStore.save(slot) == 1, "one realm changed, one file is written")
	check(RegionStore.save(slot) == 0, "nothing changed, nothing is written")
	var dir := "%s/%s.regions" % [SaveGame.save_dir, slot]
	check(FileAccess.file_exists(dir + "/western_crowns.json") and not FileAccess.file_exists(dir + "/kwaeso.json"), "only that realm has a file")
	RegionStore.clear()
	check(RegionStore.fetch("western_crowns", "test.goats", 8) == 8, "a new adventure starts untouched")
	RegionStore.load_slot(slot)
	check(int(RegionStore.fetch("western_crowns", "test.goats", 8)) == 6 and RegionStore.fetch("western_crowns", "test.den_cleared", false) == true, "loading brings the realm's changes back")
	SaveGame.delete_slot(slot)
	check(not DirAccess.dir_exists_absolute(dir), "deleting the adventure deletes its realm files")
	var old := SaveGame.migrate({"progress": {"level": 4}})
	check(old.progress.hero.get("class") == "knight" and int(old.progress.level) == 4, "an old save becomes a Knight of the Western Crowns")
	world.current_slot = ""

	print("world nav: %d failures" % fails)
	quit(1 if fails else 0)
