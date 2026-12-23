extends SceneTree
## World events only where they make sense (run: godot --headless --path game -s res://tests/integration/event_context_test.gd).
## Farmers never argue over a fence in or at the edge of the Ember Wastes (the
## old check only looked at which zone was most of the ground, so ground up to
## half ash and lava passed as meadow), and only near fields; a footbridge breaks only
## where a road meets water; bay events need water; nothing ordinary happens in
## the lava; town events need people about; every event can still happen
## somewhere; and an event family rests after one of its kind (a bandit attack
## on a merchant rests the director's ambushes).

var world: Node
var fails := 0
var dir: WorldDirector


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func fits(id: String, p: Vector3) -> bool:
	return dir.spot_fits(dir.events[id], Vector3(p.x, world.data.height(p.x, p.z), p.z))


func _init() -> void:
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/skip_steps.json")
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.5)
	dir = WorldDirector.instance
	var data: WorldData = world.data
	Villager.hour = 12.0
	world.sky.time_of_day = 12.0

	# The edge of the Ember Wastes: most of the ground is still meadow, but lava is within 25 m.
	var edges := []
	for x in range(150, 420, 6):
		for z in range(-300, 300, 6):
			var w := data.zone(x, z)
			if data.dominant_zone(x, z) == 0 and float(w[2]) > 0.2:
				edges.append(Vector3(x, 0, z))   # still mostly meadow, but the ground is turning to ash
	check(edges.size() > 10, "found the meadow at the edge of the Wastes (%d spots)" % edges.size())
	var old_rule := edges.filter(func(p: Vector3) -> bool: return dir.zone_at(p) in dir.events.farmers_fence.zones)
	check(not old_rule.is_empty(), "the old rule (the zone most of the ground is) would have let the fence argument happen there (%d spots)" % old_rule.size())
	check(edges.all(func(p: Vector3) -> bool: return not fits("farmers_fence", p)), "farmers never argue over a fence at the edge of the lava")
	var lava := Vector3(360, 0, 0)
	var ordinary: Array = dir.events.values().filter(func(e: Dictionary) -> bool: return not str(e.get("category", "")) in ["supernatural", "legendary"] and str(e.get("kind", "")) != "feature" and not "lava" in e.get("zones", []))
	check(ordinary.all(func(e: Dictionary) -> bool: return not fits(e.id, lava)), "nothing ordinary happens in the Ember Wastes (%d events checked)" % ordinary.size())

	# Farms, water, roads, towns.
	# Only where there really is a farm: the ground beside each circle in "farmland".
	var by_farm := []
	for f in dir.cfg.farmland:
		for k in 12:
			by_farm.append(Vector3(f[0] + cos(k * TAU / 12.0) * (f[2] - 2.0), 0, f[1] + sin(k * TAU / 12.0) * (f[2] - 2.0)))
			by_farm.append(Vector3(f[0] + cos(k * TAU / 12.0) * f[2] * 0.4, 0, f[1] + sin(k * TAU / 12.0) * f[2] * 0.4))
	check(by_farm.any(func(p: Vector3) -> bool: return fits("farmers_fence", p)), "the fence argument fits Hollow Farm (%d of %d spots)" % [by_farm.filter(func(p: Vector3) -> bool: return fits("farmers_fence", p)).size(), by_farm.size()])
	check(not fits("farmers_fence", Vector3(-320, 0, -128)) and not fits("farmers_fence", Vector3(-300, 0, -140)), "not on Brickton's empty ground, where nobody farms")
	check(not fits("farmers_fence", Vector3(-100, 0, 0)), "but not open meadow far from any farm")
	var bridge_ok := false
	for pts in world.data.water.rivers:
		for q in pts.points:
			for k in 8:
				var p := Vector3(q[0] + cos(k) * 6.0, 0, q[1] + sin(k) * 6.0)
				if data.on_path(p.x, p.z) > 0.3 and fits("broken_bridge", p):
					bridge_ok = true
	check(bridge_ok, "a footbridge breaks where a road crosses water")
	check(not fits("broken_bridge", Vector3(-100, 0, 0)), "and never on dry meadow")
	check(fits("otters", Vector3(-62, 0, 138)) and not fits("otters", Vector3(-300, 0, -20)), "otters play by the bay, not in Brickton's square")
	var square := Vector3(-311, 0, -50)
	world.player.global_position = square + Vector3(0, data.height(square.x, square.z) + 0.3, 0)
	await wait(1.5)
	check(fits("merchant_argument", square), "merchants argue in Brickton's market, among people")
	check(not fits("merchant_argument", Vector3(-100, 0, 0)), "not out in an empty meadow")

	# Every event can still happen somewhere.
	var spots := [square, Vector3(-62, 0, 138), Vector3(-320, 0, -128), Vector3(-150, 0, -150), Vector3(-380, 0, 200), Vector3(45, 0, -300),
		Vector3(-65, 0, 220), Vector3(360, 0, 0), Vector3(-235, 0, 192), Vector3(-166, 0, -300), Vector3(-130, 0, 145)]
	for x in range(-500, 501, 50):
		spots.append(Vector3(x, 0, -60))
		spots.append(Vector3(x, 0, 240))
	var road: Vector2 = world.economy.road_path(Vector2(-380, 200), Vector2(-380, 200))[1]
	spots.append(Vector3(road.x, 0, road.y))
	for r in world.data.water.rivers:
		for q in r.points:
			spots.append(Vector3(q[0] + 4.0, 0, q[1]))
	spots.append_array(by_farm)
	var never := []
	for id in dir.events:
		var e: Dictionary = dir.events[id]
		if e.get("requires", []).has("night") or e.get("requires", []).has("danger"):
			continue
		if not spots.any(func(p: Vector3) -> bool: return fits(id, p)):
			never.append(id)
	check(never.is_empty(), "every event still has somewhere to happen %s" % [never])

	# Families rest.
	dir._cooldown.clear()
	dir.note_family("bandits")
	check(dir._cooldown.has("caravan_ambush") and dir._cooldown.has("encounter_bandits") and dir._cooldown.has("hostage"), "after bandits attack a merchant, the director's ambushes rest a while")

	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
