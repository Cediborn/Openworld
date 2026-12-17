extends SceneTree
## Birds and things to pick up (run: godot --headless --path game -s res://tests/integration/birds_pickups_test.gd).
## Songbird flocks settle near you in the meadow by day (none in the lava, none
## at night), take off as one when you walk up, flap and glide to somewhere
## else and land again; an eagle soars high over the mountains and calls now
## and then (not constantly); carrion birds circle over remains. Stones,
## branches and herbs lie about the meadow (always the same spot), never on
## roads or in towns; picking one puts it in your pack and the spot is bare
## until it grows back days later; moonbells only after dusk.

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
	p.global_position = Vector3(at.x, world.data.height(at.x, at.z) + 0.3, at.z)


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
	world.sky.time_of_day = 11.0
	world.sky.night = 0.0
	var b: Birds = world.birds
	var pk: Pickups = world.pickups
	check(b != null and pk != null, "the world has birds and things to pick up")

	# Songbirds.
	var meadow := Vector3(-150, 0, -150)
	put(meadow)
	await wait(5.0)
	check(not b.flocks.is_empty() and b.flocks.all(func(f: Dictionary) -> bool: return b.songbird_ground(f.home)), "songbird flocks settle around you in the meadow (%d)" % b.flocks.size())
	check(not b.songbird_ground(Vector3(360, 0, 0)), "but never in the lava")
	var f: Dictionary = b.flocks[0] if not b.flocks.is_empty() else b.spawn_flock(meadow + Vector3(20, 0, 0))
	f.state = "perched"
	var home: Vector3 = f.home
	check(f.birds.all(func(x: Node3D) -> bool: return absf(x.global_position.y - world.data.height(x.global_position.x, x.global_position.z)) < 15.0), "they sit on the ground, a roof or a tree")
	put(home + Vector3(2, 0, 0))
	await wait(0.6)
	check(f.state == "flying", "walk up and they take off as one")
	var y0: float = f.birds[0].global_position.y
	await wait(0.8)
	var w: Node3D = b._wings(f.birds[0])[0]
	check(f.birds[0].global_position.y > y0 + 0.5 and w and absf(w.rotation.z) > 0.0, "up they go, wings working")
	var t := 0.0
	while f.state == "flying" and t < 15.0:
		await wait(0.5)
		t += 0.5
	check(f.state == "perched" and (f.home as Vector3).distance_to(home) > 15.0, "and land again somewhere else (%.0f m away)" % (f.home as Vector3).distance_to(home))
	world.sky.night = 1.0
	b._manage(p.global_position)
	check(b.flocks.is_empty(), "at night the songbirds are gone to roost")
	world.sky.night = 0.0

	# The eagle.
	put(Vector3(-166, 0, -300))   # the Frost Peaks
	await wait(3.0)
	check(b.eagle != null, "an eagle soars over the mountains")
	if b.eagle:
		var a0 := b.eagle.global_position
		await wait(2.0)
		var hgt: float = b.eagle.global_position.y - world.data.height(b.eagle.global_position.x, b.eagle.global_position.z)
		check(b.eagle.global_position.distance_to(a0) > 8.0 and hgt > 30.0, "circling high (%.0f m up)" % hgt)
		check(float(b.cfg.eagle_every[0]) >= 60.0, "its call comes a minute or more apart, not constantly")
		b._eagle_call = 0.0
		await wait(0.2)
		check(b._eagle_voice.playing, "and its scream carries down")

	# Pickups.
	put(meadow)
	await wait(2.0)
	var spots: Array = pk.live.values()
	check(spots.size() >= 3, "things to pick up lie about the meadow (%d)" % spots.size())
	check(spots.all(func(n: Interactable) -> bool: return world.data.on_path(n.global_position.x, n.global_position.z) <= 0.2 and absf(n.global_position.y - world.data.height(n.global_position.x, n.global_position.z)) < 0.05),
		"none on the roads, each sitting on the ground")
	var key: Vector2i = pk.live.keys()[0]
	var again := pk.spot_in(key)
	check(not again.is_empty() and (again.at as Vector3).distance_to((pk.live[key] as Node3D).global_position) < 0.01, "always the same thing in the same spot")
	var n: Interactable = pk.live[key]
	var item: String = pk.cfg.kinds[n.get_meta("kind")].item
	var had: int = world.state.count(item)
	n.action.call(n)
	await wait(0.2)
	check(world.state.count(item) == had + 1, "picking it puts %s in your pack" % world.state.item_name(item))
	pk.refresh(p.global_position)
	check(not pk.live.has(key) and pk.spot_in(key).is_empty(), "and the spot is bare")
	world.sky.day += int(pk.cfg.regrow_days)
	check(not pk.spot_in(key).is_empty(), "until it grows back a couple of days later")
	var town := Vector3(-300, 0, -20)
	put(town)
	await wait(1.5)
	check(pk.live.values().all(func(x: Node3D) -> bool: return Economy.instance.settlement_at(x.global_position) == ""), "nothing to pick in Brickton's streets")
	var moon := 0
	world.sky.night = 0.0
	for i in 200:
		for j in 30:
			var s := pk.spot_in(Vector2i(-25 + i % 60, 8 + j))
			if not s.is_empty() and s.kind == "moonbell":
				moon += 1
	check(moon == 0, "no moonbells by day")

	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
