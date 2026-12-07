extends SceneTree
## The old mill in Hub Meadow (run: godot --headless --path game -s res://tests/integration/mill_test.gd).
## Regression: the Hidden Treasure's "!" stands at the centre of the mill, but
## the tower was solid, so you could never get in reach of the map and nothing
## came up. Walk in through the mill's doorway, get the prompt, take the map.

var world: Node
var p: Player
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Mill test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1.0e7
	p.health = 1.0e7
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	var q: Quests = world.quests
	check(q.status("hidden_treasure") == "available", "the Hidden Treasure is waiting to be found")
	# Stand 10 m out in front of the doorway; the map waits at the mill's centre.
	var mill := Vector3(60, 0, 62)
	var out := mill + Vector3(sin(WorldFeatures.MILL_DOOR), 0, cos(WorldFeatures.MILL_DOOR)) * 10.0
	p.respawn(Vector3(out.x, world.data.height(out.x, out.z) + 0.4, out.z))
	for i in 30:
		await physics_frame
	var it: Interactable = q.triggers.get("hidden_treasure")
	check(it != null and it.quest_mark != null and it.quest_mark.visible, "the mill shows a \"!\"")
	# Walk straight at the "!" (through the doorway) until the prompt comes up.
	var prompted := false
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not prompted:
		var d := (it.global_position - p.global_position) * Vector3(1, 0, 1)
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -1) if d.length() > 0.8 else Vector2.ZERO
		await physics_frame
		prompted = world.story.focus == it
	p.move_input = Vector2.ZERO
	check(prompted, "walking in through the doorway brings up \"%s\" (%.1f m from it)" % [it.label, p.global_position.distance_to(it.global_position)])
	check(Vector2(p.global_position.x - mill.x, p.global_position.z - mill.z).length() < WorldFeatures.MILL_R, "you are inside the mill")
	if prompted:
		it.use()
		check(world.story.in_dialogue(), "the old map's lines open")
		world.story._choose(0)   # "Yes, follow the trail"
		check(q.status("hidden_treasure") == "active", "and the treasure hunt begins (%s)" % q.status("hidden_treasure"))
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
