extends SceneTree
## World map test (run: godot --headless --path game -s res://tests/integration/world_map_test.gd).
## The map's places come from the real world data (nothing invented); Lantern
## Bay and Mira Vale's stall are where the game builds them and Mira exists
## once; searching "Mira" finds her first, centres on Lantern Bay and can set
## a waypoint the HUD follows; labels never overlap at any zoom; filters hide
## a category; zoom, pinch and "Me" work.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func overlaps(j: Journal) -> int:
	var rs: Array = j.label_rects.values()
	var n := 0
	for a in rs.size():
		for b in range(a + 1, rs.size()):
			if (rs[a] as Rect2).intersects(rs[b]):
				n += 1
	return n


func redraw(j: Journal) -> void:
	j.map_view.queue_redraw()
	await frames(2)


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game("Map test")
	world.weather.set_weather("clear")    # (a storm would send Mira home from her stall)
	world.weather.set_process(false)
	await frames(10)
	var j: Journal = world.journal
	j.open_journal("map")
	await frames(5)
	check(j.map_tex != null and j.map_view.size.x > 1200, "the map opens nearly full-screen (%s)" % j.map_view.size)

	# The location database is the world's own data.
	var locs := j.map_locations()
	var bad := locs.filter(func(e: Dictionary) -> bool: return absf(e.pos.x) > WorldData.SIZE * 0.5 or absf(e.pos.y) > WorldData.SIZE * 0.5)
	check(bad.is_empty(), "every place lies on the island (%d entries)" % locs.size())
	var feats: Array = world.features.map_points()
	var unmatched := feats.filter(func(pt) -> bool: return not locs.any(func(e: Dictionary) -> bool: return e.name == pt[0] and e.pos == pt[1]))
	check(unmatched.is_empty(), "every discovery and shrine is on the map at its real spot")
	var bay: Dictionary = j._bay()
	var lb: Array = locs.filter(func(e: Dictionary) -> bool: return e.name == "Lantern Bay")
	check(lb.size() == 1 and lb[0].pos == Vector2(bay.center[0], bay.center[1]) and lb[0].tier == 1, "Lantern Bay is a town on the map at the bay's real centre %s" % [bay.center])
	var miras: Array = world.story.villagers.filter(func(v: Villager) -> bool: return v.id == "mira_vale")
	check(miras.size() == 1, "Mira Vale exists exactly once")
	check(world.story.by_id.get("mira") != null and world.story.by_id.mira.display_name == "Mira Vane", "Mira Vane keeps her own id (her quests find her, not Mira Vale)")
	var mcfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/mira.json"))
	var stall := Vector2(mcfg.stall[0], mcfg.stall[1])
	check(Vector2(miras[0].home.x, miras[0].home.z).distance_to(stall) < 0.5, "her place is her stall from mira.json %s" % stall)
	check(stall.distance_to(lb[0].pos) < 60.0, "her stall is on Lantern Bay's shore (%.0f m from its centre)" % stall.distance_to(lb[0].pos))
	var pell: Villager = world.story.by_id.get("bay_boatman")
	check(pell != null and Vector2(pell.home.x, pell.home.z).distance_to(lb[0].pos) < 60.0, "Old Pell the Boatman works on the same shore")

	# Search for Mira: her first, Lantern Bay named, a waypoint.
	var hits := j.search_map("mira")
	check(not hits.is_empty() and hits[0].name == "Mira Vale", "searching 'mira' finds Mira Vale first (%s)" % [hits.map(func(e): return e.name)])
	check(hits.any(func(e: Dictionary) -> bool: return e.name == "Mira Vane"), "and lists Mira Vane of Brickton separately")
	j.map_search.text = "mira"
	j._on_search("mira")
	check(j.map_results.visible and j.map_results.item_count == hits.size(), "the results list shows")
	j._pick_result(0)
	await redraw(j)
	check(j.map_sel[0] == "Mira Vale", "picking her selects her")
	check(j.travel_info.text.contains("Lantern Bay"), "she is described at Lantern Bay: %s" % j.travel_info.text.replace("\n", " | "))
	var centre: Vector2 = j._to_map(Vector2(miras[0].home.x, miras[0].home.z))
	check(centre.distance_to(j.map_view.size * 0.5) < 2.0 and j.map_zoom >= 6.0, "the map centres on her stall, zoomed in")
	check(j.label_rects.has("Mira Vale") and j.label_rects.has("Lantern Bay"), "her name and Lantern Bay are drawn")
	j.toggle_waypoint()
	check(world.state.flags.get("waypoint", {}).get("name", "") == "Mira Vale", "a waypoint is set on her")
	j.close_journal()
	await frames(3)
	check(world.hud.waypoint_pos != Vector3.INF and Vector2(world.hud.waypoint_pos.x, world.hud.waypoint_pos.z).distance_to(stall) < 1.0, "the HUD points to her stall")
	j.open_journal("map")
	await frames(3)
	j.toggle_waypoint()
	check(not world.state.flags.has("waypoint"), "and the waypoint can be removed")
	j.map_sel = []

	# Search finds a place and a shop too; nothing that doesn't exist.
	check(j.search_map("lantern bay")[0].name == "Lantern Bay", "searching 'lantern bay' finds the bay")
	check(j.search_map("blacksmith").any(func(e: Dictionary) -> bool: return e.name.contains("Bram")), "searching 'blacksmith' finds Bram")
	check(j.search_map("zzqx").is_empty(), "nonsense finds nothing")

	# Labels never overlap, whatever the zoom.
	for z in [2.0, 3.2, 4.8, 8.0, 14.0, 24.0]:   # zoom 2 = the island fills the map
		j.center_map_on(lb[0].pos, z)
		await redraw(j)
		check(overlaps(j) == 0, "zoom %.1f: %d labels, none overlapping" % [z, j.label_rects.size()])
		check(j.label_rects.has("Lantern Bay"), "zoom %.1f: Lantern Bay is labelled" % z)
	j.center_map_on(Vector2.ZERO, 2.0)
	await redraw(j)
	check(j.label_rects.has("Brickton") and j.label_rects.has("The Vermilion Keep"), "the whole island: the towns are named")
	check(not j.label_rects.keys().any(func(k: String) -> bool: return k.contains("the Shopkeeper")), "shops wait for more zoom")

	# Filters.
	j.center_map_on(WorldData.VILLAGE_CENTER, 12.0)
	await redraw(j)
	var shops_before: int = j.label_rects.keys().filter(func(k: String) -> bool: return k.contains("Tilly") or k.contains("Bram")).size()
	j.map_filters.service = false
	await redraw(j)
	var shops_after: int = j.label_rects.keys().filter(func(k: String) -> bool: return k.contains("Tilly") or k.contains("Bram")).size()
	check(shops_before > 0 and shops_after == 0, "the Services filter hides the shops (%d -> %d)" % [shops_before, shops_after])
	j.map_filters.service = true

	# Zoom, "Me", pinch.
	j.center_map_on(Vector2(world.player.global_position.x, world.player.global_position.z), 6.0)
	check(j._to_map(Vector2(world.player.global_position.x, world.player.global_position.z)).distance_to(j.map_view.size * 0.5) < 2.0, "'Me' centres on you")
	var z0 := j.map_zoom
	var a := InputEventScreenTouch.new()
	a.index = 0
	a.pressed = true
	a.position = Vector2(500, 300)
	j._map_input(a)
	var b := InputEventScreenTouch.new()
	b.index = 1
	b.pressed = true
	b.position = Vector2(600, 300)
	j._map_input(b)
	for k in 5:
		var d := InputEventScreenDrag.new()
		d.index = 1
		d.position = Vector2(600 + 20 * (k + 1), 300)
		j._map_input(d)
	check(j.map_zoom > z0 * 1.5, "pinching out zooms in (%.2f -> %.2f)" % [z0, j.map_zoom])
	j.close_journal()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
