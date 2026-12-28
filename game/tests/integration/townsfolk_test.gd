extends SceneTree
## The other towns' people (run: godot --headless --path game -s res://tests/integration/townsfolk_test.gd).
## Hanakawa, Kwaeso, Lantern Bay, Swanmere and Valcourt have their people (data/townsfolk.json),
## each standing somewhere clear (not inside a wall or a counter); the
## shopkeepers are inside their shops; Lantern Bay has its two fishers'
## cottages, walk-in. At night the residents of each town walk to their own
## door by their town's ways, go in, and are there, visible; in the morning
## they come out again. Nobody from the keep walks to Brickton for the night.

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
	p.global_position = at + Vector3(0, 0.3, 0)


func hour(h: float) -> void:
	world.sky.time_of_day = h
	Villager.hour = h


## No solid thing (other than the person) within 0.3 m of where they stand, at waist height.
func clear_at(v: Villager) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.3
	q.shape = s
	q.transform = Transform3D(Basis(), v.global_position + Vector3(0, 0.9, 0))
	for h in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var n: Node = h.collider
		if n is Villager or n.get_parent() is Villager or n is Player:
			continue
		return false
	return true


## Waits (up to `limit` s) until the town's residents are all home, with the player nearby so they're simulated.
func night_in(people: Array, near: Vector3, limit: float) -> Array:
	put(near)
	hour(22.5)
	var res: Array = people.filter(func(v: Villager) -> bool: return v.cfg.has("house"))
	var t := 0.0
	while t < limit and res.any(func(v: Villager) -> bool: return not v.indoors):
		await wait(1.0)
		t += 1.0
	return res


func _init() -> void:
	SaveGame.save_dir = "user://test_saves_townsfolk"
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	p = world.player
	var ex: Expansion = world.expansion
	ex.director.set_process(false)
	ex.encounters.set_process(false)
	if world.weather:
		world.weather.set_weather("clear")
	hour(11.0)
	var tf: Townsfolk = ex.townsfolk
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/townsfolk.json"))
	var rng := RandomNumberGenerator.new()
	var pale: Array = cfg["kwaeso"].filter(func(k): return int(k.outfit.get("skin", 0)) < 3 \
		or not ExplorerBody._photo_face(String(k.outfit.get("model", "male")), k.outfit, rng).is_empty()).map(func(k): return k.name)
	check(pale.is_empty(), "Kwaeso's people have dark skin, never a pale photo face %s" % [pale])
	for town in ["hanakawa", "kwaeso", "kesargarh", "lantern_bay", "swanmere", "valcourt"]:
		check(tf.people.get(town, []).size() == cfg[town].size(), "%s has its %d people (%d)" % [town, cfg[town].size(), tf.people.get(town, []).size()])

	# Everyone stands somewhere clear, and the shopkeepers are in their shops.
	for town in ["hanakawa", "kwaeso", "kesargarh", "lantern_bay", "swanmere", "valcourt"]:
		var centre: Vector3 = tf.people[town][0].global_position
		put(centre)
		await wait(1.0)
		var stuck: Array = []
		for v: Villager in tf.people[town]:
			if not clear_at(v):
				stuck.append(v.display_name)
		check(stuck.is_empty(), "in %s nobody stands inside a wall, counter or post %s" % [town, stuck])
	var h: Hanakawa = ex.hanakawa
	var oharu: Villager = world.story.by_id.get("hk_oharu")
	var shop: Dictionary = h.buildings.filter(func(b: Dictionary) -> bool: return not str(b.kind) in ["house", "kura", "tower"])[0]
	var local: Vector3 = (shop.xf as Transform3D).affine_inverse() * h.to_local(oharu.global_position)
	check(absf(local.x) < float(shop.f) * 0.5 and absf(local.z) < float(shop.d) * 0.5, "Oharu is inside %s" % shop.name)
	# The castle staff stand on the floor of their own room, off its doorway line (the gate guards outside).
	for pair in [["swanmere", ex.chateau], ["valcourt", ex.palace]]:
		var c: Chateau = pair[1]
		var wrong: Array = []
		for k in cfg[pair[0]].size():
			var e: Dictionary = cfg[pair[0]][k]
			var v: Villager = tf.people[pair[0]][k]
			var ok := true
			var room: Array = c.rooms.filter(func(r: Dictionary) -> bool: return r.name == e.get("room", ""))
			if e.has("room"):
				var l: Vector3 = (room[0].root as Node3D).to_local(v.global_position) if room.size() == 1 else Vector3.INF
				ok = absf(l.y) < 0.25 and absf(l.z) < absf(room[0].door.z) and absf(l.x - room[0].door.x) > 1.0
			if not ok:
				wrong.append(v.display_name)
		check(c.furnished and wrong.is_empty(), "%s's people are at their posts, off the doorways %s" % [pair[0], wrong])
	check(tf.cottages.size() == 2, "Lantern Bay has two fishers' cottages")
	if tf.cottages.size() > 0:
		var c: Cottage = tf.cottages[0]
		for o in [ex.mira.cottage] + tf.cottages:
			if o != c:
				check(c.global_position.distance_to(o.global_position) > 7.0, "the cottages don't overlap")
		check(not world.data.is_water(c.global_position.x, c.global_position.z), "and stand on dry land")

	# Night: home through their own doors, and they're there.
	for town in ["hanakawa", "kwaeso", "kesargarh", "lantern_bay"]:
		var people: Array = tf.people[town]
		var res: Array = await night_in(people, people[0].global_position, 120.0)
		var out: Array = res.filter(func(v: Villager) -> bool: return not v.indoors).map(func(v: Villager) -> String: return v.display_name)
		check(not res.is_empty() and out.is_empty(), "in %s every resident (%d) went home %s" % [town, res.size(), out])
		await wait(10.0)   # the last ones in still have a few steps to their spot
		var lost: Array = []
		for v: Villager in res:
			put(v.global_position + Vector3(1.5, 0, 0))
			await wait(0.8)
			var di: int = v._home_door_index()
			var off: float = (v.global_position * Vector3(1, 0, 1)).distance_to(Villager.insides[di])
			if off > 3.0 or not v.visible:   # in the room (spots spread people about)
				lost.append("%s %.1f m %s" % [v.display_name, off, "seen" if v.visible else "unseen"])
		check(lost.is_empty(), "and each is in their own home, to be found %s" % [lost])
		# Morning, as you come back to town: they're out and about again.
		hour(7.5)
		put(Vector3(0, 0, -150))
		await wait(1.5)
		var still: Array = []
		for v: Villager in res:
			put(Villager.doors[v._home_door_index()] + Vector3(2.0, 0, 0))
			await wait(1.0)
			if v.routine == "home" or (v.indoors and not v.walking):
				still.append(v.display_name)   # (walking out of the door is fine)
		check(still.is_empty(), "in the morning they're out again %s" % [still])
	if tf.cottages.size() > 0:
		check(not tf.cottages[0].is_open, "the fishers shut their door behind them")

	# A keep townsperson has no home in Brickton (it's too far): no night walk across the map.
	var far := 0
	for v: Villager in world.story.villagers:
		if v.town != null and v._home_door_index() >= 0 and (Villager.doors[v._home_door_index()] as Vector3).distance_to(v.home * Vector3(1, 0, 1)) > Villager.HOME_REACH:
			far += 1
	check(far == 0, "nobody's home door is far from where they live")

	Villager.door_use = Callable()
	Villager.door_hooks.clear()
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
