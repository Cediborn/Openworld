extends SceneTree
## Simulation LOD for townsfolk
## (run: godot --headless --path game -s res://tests/integration/simulation_lod_test.gd).
## Far people keep their name, place in story, home and routine but have no body;
## arriving in a town wakes its people, nearest first, dressed as before; leaving
## lets the bodies go again and gives the memory back.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func mem() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0


func seconds(n: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < n * 1000.0:
		await process_frame


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	world._new_game("Simulation LOD test")
	var story: Story = world.story
	var p: Player = world.player
	var far := Vector3(700, 0, -300)
	far.y = world.data.height(far.x, far.z) + 0.3
	p.respawn(far)
	await seconds(1.5)
	var n := story.villagers.size()
	check(n > 60, "%d people are in the story" % n)
	check(story.awake_bodies() <= 6, "out in the wilds nearly nobody has a body (%d)" % story.awake_bodies())
	var low := mem()

	# Someone asleep still lives: named, at home, with lines to say.
	var tobin: Villager = story.by_id.get("tobin", story.villagers[0])
	check(tobin.display_name != "" and tobin.body.is_asleep(), "%s is asleep but known" % tobin.display_name)
	tobin.body.play("Idle_Talking")
	check(tobin.body.play_once("Cheer") == 0.0, "telling a sleeping body to act is harmless")

	# Arrive in Brickton.
	p.respawn(tobin.global_position + Vector3(4, 0.4, 0))
	await seconds(0.8)
	check(not tobin.body.is_asleep() and tobin.body.skeleton != null, "the person next to you wakes at once")
	await seconds(6.0)
	var here := story.villagers.filter(func(v: Villager) -> bool: return v.visible and v.body.visible)
	check(here.size() >= 8, "%d townsfolk are drawn round you" % here.size())
	check(here.all(func(v: Villager) -> bool: return not v.body.is_asleep()), "and every one of them has a body")
	var look: Dictionary = tobin.body.look.duplicate()
	var high := mem()

	# Leave again.
	p.respawn(far)
	await seconds(2.0)
	check(tobin.body.is_asleep(), "leaving town lets the bodies go")
	check(mem() < high - 1.0, "and the memory comes back (%.1f in town, %.1f after, %.1f before)" % [high, mem(), low])
	tobin.body.wake()
	check(tobin.body.look == look, "the same person comes back: same face, hair and clothes")

	print("simulation lod: %d failures" % fails)
	quit(1 if fails else 0)
