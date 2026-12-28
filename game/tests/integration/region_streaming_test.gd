extends SceneTree
## Region streaming (run: godot --headless --path game -s res://tests/integration/region_streaming_test.gd).
## Kesargarh and Whitecrest boot as their far forms (no full model in memory), with
## all their colliders in. Arriving at one loads its full model within a few seconds
## (the far form hides), and riding away frees it again, giving the memory back.
## Hanakawa and the Vermilion Keep stream their batched meshes the same way.

var world: Node
var fails := 0


## How many colliders the site's own file has.
func _colliders(site: String) -> int:
	return (JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s.json" % site)).colliders as Array).size()


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func mem() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0


func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Streaming test")
	for i in 20:
		await process_frame
	var p: Player = world.player
	check(world.streamer != null and RegionStreamer.instance == world.streamer, "the region streamer runs")
	var by_id := {}
	for s: BlenderSite in world.expansion.sites:
		by_id[s.name] = s
	var fort: BlenderSite = by_id.get("red_fort")
	var castle: BlenderSite = by_id.get("white_castle")
	check(fort != null and castle != null, "both sites exist")
	if fort == null or castle == null:
		quit(1)
		return

	# At the start (Brickton) both are far away: far forms only, colliders in.
	for s in [fort, castle]:
		check(not s.is_streamed_in() and s.far != null and s.far.visible, "%s starts as its far form" % s.info.name)
		check(SolidParts.count(s.get_node("Colliders")) == _colliders(s.info.site), "%s has all its colliders even unloaded" % s.info.name)

	# Arrive at Kesargarh: its full model loads, the far form hides.
	var before := mem()
	p.respawn(fort.spot("gate_out") + Vector3(0, 0.3, 0))
	check(await wait_until(func(): return fort.is_streamed_in(), 15.0), "arriving at Kesargarh loads its full model")
	check(not fort.far.visible, "and its far form hides")
	check(not castle.is_streamed_in(), "Whitecrest, far away, stays unloaded")
	for i in 10:
		await process_frame
	var loaded := mem()
	var stones: WeakRef = weakref((fort.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh)
	print("  memory: %.1f MB before, %.1f MB with Kesargarh loaded" % [before, loaded])

	# Ride away (back to Brickton): it unloads and the memory comes back.
	p.respawn(Vector3(0, world.data.height(0, 40) + 0.3, 40))
	var all_out := func() -> bool: return world.expansion.sites.all(func(t: BlenderSite) -> bool: return not t.is_streamed_in())
	check(await wait_until(func(): return not fort.is_streamed_in(), 5.0), "leaving Kesargarh unloads it")
	check(await wait_until(all_out, 10.0), "and the bazaar before its gate, and Jharna")
	check(fort.far.visible, "and its far form is back")
	for i in 30:
		await process_frame
	check(stones.get_ref() == null, "and nothing holds on to its walls")
	var after := mem()
	print("  memory after leaving: %.1f MB" % after)
	# A second visit leaves nothing more behind. (The first one also fills
	# caches everyone shares, and wakes and sleeps the townsfolk and animals on the way.)
	p.respawn(fort.spot("gate_out") + Vector3(0, 0.3, 0))
	await wait_until(func(): return world.expansion.sites.filter(func(t: BlenderSite) -> bool: return t.is_streamed_in()).size() >= 2, 15.0)
	for i in 30:
		await process_frame
	p.respawn(Vector3(0, world.data.height(0, 40) + 0.3, 40))
	await wait_until(all_out, 10.0)
	for i in 30:
		await process_frame
	var after2 := mem()
	# (seven visits in a row, 25 Dec 2026: one step of 8 MB on the way, then level; a site that stayed would be more)
	check(after2 <= after + 10.0, "a second visit leaves nothing more behind (%.1f after one, %.1f after two)" % [after, after2])

	# Hanakawa and the Vermilion Keep (built in code): their meshes stream through a cache.
	var hk: Hanakawa = world.expansion.hanakawa
	var keep: Fortress = world.expansion.fortress
	for t: Fortress in [hk, keep]:
		check(t.is_in_group(RegionStreamer.GROUP) and t.far != null, "%s streams (far form made)" % t.info.get("id", t.name))
	world.streamer.update_now()
	for i in 30:
		await process_frame
	check(not hk.is_streamed_in() and hk.far.visible, "far from Brickton, Hanakawa is streamed out (far form up)")
	check(hk._visuals.all(func(mi): return mi.mesh == null), "and its %d batched meshes are freed" % hk._visuals.size())
	var shapes := SolidParts.count(hk)
	check(shapes > 100, "its colliders stay (%d)" % shapes)
	p.respawn(hk.global_position + Vector3(0, 0.3, 0))
	check(await wait_until(func(): return hk.is_streamed_in(), 15.0), "arriving at Hanakawa brings its meshes back")
	check(hk._visuals.all(func(mi): return mi.mesh != null) and not hk.far.visible, "every batched mesh is back and the far form hides")

	# Fast travel waits for the place to load behind the fade.
	await world.streamer.load_around(castle.global_position)
	check(castle.is_streamed_in(), "load_around() loads Whitecrest straight away")

	print("region streaming: %d failures" % fails)
	quit(1 if fails else 0)
