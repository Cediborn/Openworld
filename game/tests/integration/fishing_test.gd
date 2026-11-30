extends SceneTree
## Fishing, boats and Lantern Bay test (run: godot --headless --path game -s res://tests/integration/fishing_test.gd).
## From the pier landing: no rod, no fishing; with one you cast, wait, strike
## and reel a fish in by keeping the line's tension in the green band; hold
## on too hard and the line snaps. What bites depends on where and when. Fish
## sell for more at the castle kitchen. The boatman rents a boat: you board,
## row it out (it floats and won't run aground or through an island), fish
## from it (deep water), and climb out at the pier. The islands: Heron Rock's
## rare spot, the smugglers' cache (beetles first, then the cache) and the
## grotto shrine.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func face(p: Player, dir: Vector3) -> void:
	p.body.rotation.y = atan2(dir.x, dir.z)


## Plays a hooked fish to the end, holding when the line is slack.
func reel_in(fi: Fishing, smart := true) -> String:
	var t0 := Time.get_ticks_msec()
	while fi.phase == "reel" and Time.get_ticks_msec() - t0 < 30000:
		fi.reel_override = (fi.tension < 0.48) if smart else true
		await process_frame
	fi.reel_override = null
	return fi.phase


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	var p: Player = world.player
	var st: GameState = world.state
	var fi: Fishing = world.expansion.fishing
	check(fi != null and fi.cfg.species.size() >= 8, "fishing is set up (%d species)" % fi.cfg.species.size())

	# --- On the pier landing, facing open water. ---
	var land := fi.landing
	p.global_position = Vector3(land.x + 3.0, -2.5, land.z - 2.5)   # (away from the boatman, who gets the prompt near him)
	await wait(0.6)
	face(p, Vector3(1, 0, 0))
	check(p.is_on_floor() and p.global_position.y > -3.0, "you can stand on the landing (%.2f)" % p.global_position.y)
	check(not fi.can_fish(), "no rod, no fishing")
	st.add_item("fishing_rod")
	await wait(0.4)
	check(fi.can_fish() and fi.cast_it.enabled, "with a rod and water ahead: 'Cast your line'")
	fi.start()
	check(fi.phase == "cast" and p.controller == fi and p.body.held_kind == "rod", "you cast, rod in hand")
	await wait(0.8)
	check(fi.phase == "wait" and fi._float.visible, "the float sits on the water")
	check(absf(fi._float.global_position.y - fi.bay_level) < 0.2, "on the surface (%.2f)" % fi._float.global_position.y)
	fi._t = 0.0
	await wait(0.1)
	check(fi.phase == "bite", "a bite")
	await wait(1.4)
	check(fi.phase == "wait", "too slow to strike and it's gone")
	fi._t = 0.0
	await wait(0.1)
	p.attack_pressed = true
	await wait(0.1)
	check(fi.phase == "reel" and not fi.fish.is_empty(), "strike and it's hooked: %s" % fi.fish.get("id", "?"))
	var before := st.count(fi.fish.id)
	var id: String = fi.fish.id
	var end := await reel_in(fi)
	check(end == "done" and st.count(id) == before + 1, "kept the line in the band and landed it")
	await wait(2.0)
	check(fi.phase == "" and p.controller == null and p.body.held_kind == "", "rod away, free to move")

	# --- Hold on too hard: the line snaps. ---
	fi.start()
	await wait(0.8)
	fi._t = 0.0
	await wait(0.1)
	fi.reel_override = true
	await wait(0.1)
	var snapped := await reel_in(fi, false)
	check(snapped == "" and fi.phase == "", "reel without letting up and the line snaps")

	# --- What bites where and when. ---
	var night_spot := {}
	var day_shore := {}
	for k in 400:
		night_spot[fi.pick_fish("spot", "night", 2.0).id] = true
		day_shore[fi.pick_fish("shore", "day").id] = true
	check(night_spot.has("fish_old_whiskers"), "Old Whiskers lurks at the rare spot at night")
	check(not day_shore.has("fish_old_whiskers") and not day_shore.has("fish_moon_trout") and not day_shore.has("fish_eel"), "but not off the shore by day (%s)" % [day_shore.keys()])

	# --- Selling: the kitchen pays best. ---
	var sv: Services = world.services
	check(Fishing.buys_fish("kitchen") and Fishing.buys_fish("quartermaster"), "the kitchen and the quartermaster buy fish")
	sv.shop_kind = "kitchen"
	var at_kitchen := sv.sell_price("fish_vermilion_koi")
	sv.shop_kind = "merchant"
	var at_merchant := sv.sell_price("fish_vermilion_koi")
	check(at_kitchen > at_merchant, "a koi fetches more at the castle kitchen (%d vs %d)" % [at_kitchen, at_merchant])

	# --- The boat. ---
	st.add_coins(100)
	var pell: Villager = world.story.by_id["bay_boatman"]
	check(pell != null and absf(pell.global_position.y - (-2.7)) < 0.4, "the boatman stands on the landing (%.2f)" % pell.global_position.y)
	var coins := st.coins
	fi.rent_boat()
	check(st.coins == coins - 10 and fi.boat != null, "rent a boat for 10 coins")
	await wait(0.3)
	var b := fi.boat
	b.board()
	check(p.controller == b, "you get in")
	b.rotation.y = -PI * 0.5   # bow towards the open bay (+x)
	var start := b.global_position
	p.move_input = Vector2(0, -1)
	await wait(3.0)
	p.move_input = Vector2.ZERO
	check(b.global_position.distance_to(start) > 4.0, "rowing moves you out (%.1f m)" % b.global_position.distance_to(start))
	check(absf(b.global_position.y - fi.bay_level) < 0.1 and p.global_position.distance_to(b.global_position) < 0.5, "the boat floats and you stay in it")
	# Row hard at the far shore: you stop at the shallows, never on land.
	p.move_input = Vector2(0, -1)
	await wait(14.0)
	p.move_input = Vector2.ZERO
	var depth: float = fi.bay_level - world.data.height(b.global_position.x, b.global_position.z)
	check(depth > 0.4, "it runs into the shallows and stops, never on to land (%.2f m of water)" % depth)
	# Back to the middle and fish from it: deep water.
	b.place(fi.bay_centre + Vector3(0, 0, 2), 0.0)
	await wait(0.3)
	var tgt := fi.cast_target()
	check(tgt[1] == "deep", "from the boat over the middle of the bay you fish deep water (%s)" % tgt[1])
	p.attack_pressed = true
	await wait(0.2)
	check(fi.phase == "cast" and b.anchored, "fishing from the boat (it holds still)")
	p.dodge_pressed = true
	await wait(0.2)
	check(fi.phase == "" and p.controller == b, "reel in and you're still in the boat")
	# Out at the landing.
	b.place(fi.landing + Vector3(5.4, 0, 0), 0.0)
	await wait(0.3)
	b.leave()
	await wait(0.6)
	check(p.controller == null and p.global_position.y > -3.0 and p.is_on_floor(), "you climb out on to the landing (%.2f)" % p.global_position.y)
	# Out in the middle of the bay there's nowhere to step.
	b.place(fi.bay_centre, 0.0)
	b.board()
	await wait(0.2)
	b.leave()
	check(p.controller == b, "no getting out in deep water")
	b.place(fi.landing + Vector3(5.4, 0, 0), 0.0)
	await wait(0.2)
	b.leave()
	await wait(0.4)

	# --- The islands. ---
	var cache: Interactable = null
	var shrine: Interactable = null
	for it in fi.get_children():
		if it is Interactable:
			if it.label.contains("loose boards"):
				cache = it
			elif it.label.contains("shrine"):
				shrine = it
	check(cache != null and shrine != null, "Smugglers' Islet and the Lantern Grotto have something to find")
	p.global_position = cache.global_position + Vector3(0, 0.5, 0)
	await wait(0.6)
	check(p.is_on_floor() and p.global_position.y > fi.bay_level, "you can stand on the islet")
	cache.action.call(cache)
	await wait(0.3)
	var beetles := get_nodes_in_group("creatures").filter(func(c: Node) -> bool: return c is Creature and str(c.quest_tag) == "bay:beetle")
	check(beetles.size() == 2, "beetles boil out from under the shack (%d)" % beetles.size())
	for c in beetles:
		c.take_hit(9999.0, p.global_position)
	cache.action.call(cache)
	while world.story.in_dialogue():
		world.story._advance()
		await wait(0.05)
	check(st.count("smugglers_compass") == 1 and st.has_flag("smugglers_cache"), "the smugglers' cache: coins and a strange compass")
	shrine.action.call(shrine)
	while world.story.in_dialogue():
		world.story._advance()
		await wait(0.05)
	check(st.count("lantern_of_the_bay") == 1, "the grotto shrine keeps a red glass lantern")

	print("fishing_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
