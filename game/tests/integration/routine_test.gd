extends SceneTree
## Townsfolk daily routine (run: godot --headless --path game -s res://tests/integration/routine_test.gd).
## At night a strolling villager walks to their door, opens it, goes in and
## stays in the room (still there, visible, for you to find), and comes back
## out of the same door after dawn; where a door has no room behind it they
## go out of sight there instead (no invisible body left in the doorway).
## Evening tavern-goers walk to the tavern. Shopkeepers and quest people keep their posts.

var fails := 0

func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func make(mode: String, role: String, seed_value: int, home := [0, 0]) -> Villager:
	var v := Villager.new()
	v.setup({"id": "v%d" % seed_value, "name": "V", "role": role, "mode": mode, "outfit": {}, "home": home}, seed_value)
	root.add_child(v)
	return v


func run(v: Villager, seconds: float) -> void:
	for i in int(seconds * 30.0):
		v._process(1.0 / 30.0)


func _init() -> void:
	await process_frame
	Villager.doors = [Vector3(8, 0, 0), Vector3(-40, 0, 0)]
	Villager.insides = [Vector3(8, 0, -3), Vector3.INF]   # the second door has no room behind it
	var door_log: Array = []
	Villager.door_use = func(i: int, open: bool) -> void: door_log.append([i, open])
	Villager.places = {"tavern": Vector3(0, 0, 25), "church": Vector3(0, 0, -25)}
	var walker := make("stroll", "villager", 1)
	var shed := make("stroll", "villager", 9, [-38, 0])
	var smith := make("work", "smith", 2)

	Villager.hour = 23.0
	run(walker, 25.0)
	check(walker.routine == "home" and walker.indoors and walker.visible and not walker.hiding, "at 23:00 a townsperson has gone in, and is still there to be found")
	check(walker.global_position.distance_to(Vector3(8, 0, -3)) < 1.6, "in the room behind their own (nearest) door (%.1f m)" % walker.global_position.distance_to(Vector3(8, 0, -3)))
	check(door_log.has([0, true]), "they opened the door to go in")
	await create_timer(3.0).timeout
	check(door_log.has([0, false]), "and shut it behind them")
	run(shed, 70.0)
	check(shed.routine == "home" and shed.hiding and not shed.visible, "where there's no room behind the door, they go out of sight there")
	await physics_frame
	check(shed._col.disabled, "and leave no invisible body in the doorway")
	run(smith, 2.0)
	check(smith.visible and smith.routine == "", "the smith keeps his post")

	Villager.hour = 7.0
	door_log.clear()
	run(walker, 20.0)
	check(walker.visible and not walker.indoors and walker.routine == "", "after dawn they come back out")
	check(door_log.has([0, true]), "through the same door")
	check(walker.global_position.distance_to(Vector3(8, 0, -3)) > 3.0, "and are out of the house")

	# Find a tavern-goer and send them at dusk.
	var goer: Villager = null
	for s in range(3, 40):
		var v := make("wander", "villager", s)
		if v._likes.tavern:
			goer = v
			break
	goer._shift = 0.0
	Villager.hour = 19.0
	run(goer, 25.0)
	check(goer.routine == "tavern" and goer.global_position.distance_to(Vector3(0, 0, 25)) < 4.0, "in the evening a tavern-goer is at the tavern (%.1f m)" % goer.global_position.distance_to(Vector3(0, 0, 25)))
	check(goer.mode == "visit" and not goer.walking, "and stays there")
	goer.marker.visible = true   # someone with a job for you never leaves
	Villager.hour = 23.0
	run(goer, 3.0)
	check(goer.routine == "" and goer.visible, "a villager with a mission for you stays out")
	Villager.door_use = Callable()   # a lambda left in a static outlives the script at exit
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
