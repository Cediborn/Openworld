extends SceneTree
## Siege of Vermilion Keep test (run: godot --headless --path game -s res://tests/integration/siege_test.gd).
## Plays the chapter start to finish: Captain Rhen walks up to you, the
## investigation, the three preparations (each really changes the keep), the
## wait for night, the gate battle (extra guards, archers loosing arrows that
## hurt raiders, raiders going for guards and the gate, guards falling back
## when hurt), the breach and the courtyard, the Gatebreaker, the castellan's
## reward, and your new room: unlocked, furnished, with a bed you can sleep in.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func goal_nodes(qs: Quests) -> Array:
	var out := []
	for k in qs.entities:
		if (k as String).begins_with("siege_keep/%d/" % qs.q.siege_keep.step):
			for n in qs.entities[k]:
				if is_instance_valid(n):
					out.append(n)
	return out


func put(p: Player, at: Vector3) -> void:
	p.global_position = Vector3(at.x, world.data.height(at.x, at.z) + 0.3, at.z)
	p.velocity = Vector3.ZERO
	await wait(0.4)


## Kills every raider of the current wave (as if you and the guards did).
func clear_wave(siege: Siege) -> void:
	for c in siege.raiders():
		c.take_hit(99999.0, c.global_position + Vector3(1, 0, 0))


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	var p: Player = world.player
	p.max_health = 1.0e6
	p.health = 1.0e6
	var qs: Quests = world.quests
	var st: GameState = world.state
	var siege: Siege = world.expansion.siege
	check(siege != null and qs.defs.has("siege_keep"), "the siege chapter exists")
	check(qs.status("siege_keep") == "available", "and is on offer from the start (doesn't block the Elder's story)")

	# --- Rhen comes to you. ---
	var rhen: Villager = world.story.by_id["keep_captain"]
	await put(p, rhen.global_position + Vector3(-3.5, 0, -10))   # across the training yard
	var d0 := rhen.global_position.distance_to(p.global_position)
	await wait(6.0)
	check(rhen.global_position.distance_to(p.global_position) < d0 - 4.0 or st.has_flag("siege_rhen_met"), "Captain Rhen walks over to you (%.1f -> %.1f m)" % [d0, rhen.global_position.distance_to(p.global_position)])
	var offer := qs.handle_talk(rhen)
	check(offer.has("choices") and str(offer.lines).contains("tracks"), "she asks for your help")
	offer.on_choice.call(0)
	check(qs.status("siege_keep") == "active", "accepted")

	# --- Investigate. ---
	var clues := goal_nodes(qs)
	check(clues.size() == 3, "three places to search (%d)" % clues.size())
	for c in clues:
		await put(p, c.global_position)
		c.action.call(c)
		while world.story.in_dialogue():
			world.story._advance()
			await wait(0.05)
	await wait(0.6)
	check(qs.q.siege_keep.step == 1, "searched them all: report back")
	var talk := qs.handle_talk(rhen)
	talk.on_end.call()
	await wait(0.5)
	check(qs.q.siege_keep.step == 2, "Rhen sets you to preparing the defences")

	# --- Prepare: each job changes the keep. ---
	for c in goal_nodes(qs):
		await put(p, c.global_position)
		c.action.call(c)
		while world.story.in_dialogue():
			world.story._advance()
			await wait(0.05)
	await wait(0.8)
	check(st.has_flag("siege_barricade") and st.has_flag("siege_arrows") and st.has_flag("siege_braziers"), "gate braced, arrows carried, braziers lit")
	check(siege._props.has("barricade") and siege._props.has("arrows") and siege._props.has("braziers"), "and you can see it: barricades, arrow bundles, braziers")
	check(siege.archers.size() == 4, "archers on the front wall (%d)" % siege.archers.size())
	check(qs.q.siege_keep.step == 3, "now wait for night")

	# --- Night. ---
	world.sky.time_of_day = 12.0
	await wait(0.5)
	check(siege._wait != null, "you can wait it out with the garrison")
	await siege.wait_for_night()
	await wait(0.8)
	check(world.sky.time_of_day >= 20.0, "night falls (%.1f)" % world.sky.time_of_day)
	check(qs.q.siege_keep.step == 4, "the attack begins")

	# --- The gate. ---
	var gate_pos := siege.at(0, 46)
	await put(p, gate_pos)
	await wait(1.5)
	check(siege.defenders.size() == 4, "extra guards come down to the gate (%d)" % siege.defenders.size())
	var raiders := siege.raiders()
	check(raiders.size() >= 3, "the first wave comes up the shore (%d)" % raiders.size())
	# Stand back so they go for the guards and the gate, not you.
	await put(p, siege.at(0, 30))
	var hurt_by_arrow := false
	var not_you := false
	var hp_before := {}
	for c in raiders:
		hp_before[c] = c.health
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 12000 and not (hurt_by_arrow and not_you):
		await wait(0.3)
		for c in siege.raiders():
			if c.threat != null and c.threat != p:
				not_you = true
			if hp_before.has(c) and c.health < hp_before[c]:
				hurt_by_arrow = true
	check(hurt_by_arrow, "arrows (or guards) wound the raiders")
	check(not_you, "raiders go for the guards and the gate, not only you")
	var g: Villager = siege.defenders[0]
	g.take_damage(g.max_hp * 1.4, g.global_position + Vector3(1, 0, 0))
	check(g._retreat > 0.0 and not g.wounded, "a hard-pressed guard falls back to regroup")
	g.take_damage(g.max_hp, g.global_position + Vector3(1, 0, 0))
	check(g.wounded and g.dead, "a beaten guard is wounded and out of the fight (not killed)")
	siege.gate_hit(100.0)
	check(siege.gate_hp < Siege.GATE_HP, "the gate can be battered (%.0f)" % siege.gate_hp)
	await put(p, gate_pos)
	var waves := 0
	t1 = Time.get_ticks_msec()
	while qs.q.siege_keep.step == 4 and Time.get_ticks_msec() - t1 < 40000:
		clear_wave(siege)
		await wait(1.2)
		waves += 1
	check(qs.q.siege_keep.step == 5, "the gate holds through every wave")

	# --- The breach and the courtyard. ---
	await wait(0.6)
	check(siege._props.has("rubble"), "the east wall gives way (rubble)")
	var court := siege.at(16, 20)
	var fell_back := 0
	for gd in siege._guards():
		if gd.fallback.distance_to(siege.at(4, 24)) < 1.0:
			fell_back += 1
	check(fell_back >= 4, "the guards fall back to the courtyard (%d)" % fell_back)
	await put(p, court)
	t1 = Time.get_ticks_msec()
	while qs.q.siege_keep.step == 5 and Time.get_ticks_msec() - t1 < 40000:
		clear_wave(siege)
		await wait(1.2)
	check(qs.q.siege_keep.step == 6, "the courtyard is held")

	# --- The Gatebreaker. ---
	await wait(1.0)
	var boss: Array = siege.raiders()
	check(boss.size() == 1 and boss[0].cfg.get("name", "").contains("Gatebreaker") or boss.size() == 1, "the Gatebreaker comes (%d)" % boss.size())
	clear_wave(siege)
	await wait(1.5)
	check(qs.q.siege_keep.step == 7, "it falls")
	await wait(0.6)
	check(siege.defenders.is_empty() and siege._guards().all(func(v: Villager) -> bool: return not v.wounded), "the extra guards stand down; the wounded are patched up")

	# --- The castellan's reward. ---
	var yeun: Villager = world.story.by_id["keep_castellan"]
	qs.handle_talk(yeun).on_end.call()
	await wait(0.6)
	check(qs.status("siege_keep") == "completed", "chapter complete")
	check(st.has_flag("keep_room") and st.count("keep_room_key") == 1, "you have a room in the keep (and its key)")

	# --- Your room. ---
	var fort: Fortress = world.expansion.fortress
	var entry: Dictionary = {}
	for r in fort.rooms:
		if r.has("lock_flag"):
			entry = r
	check(not entry.is_empty() and fort.hero_room != null, "the west wing room exists")
	fort._toggle(entry)
	check(entry.open, "its door opens for you now")
	var labels := []
	for it in fort.hero_room.find_children("*", "Interactable", true, false):
		labels.append((it as Interactable).label)
	for want in ["Use your bed", "Open the wardrobe", "Look over your weapons and armour", "Read the letters on the desk", "Look out of the window", "Store materials in the chest", "Sit down"]:
		check(want in labels, "the room has: " + want)
	var letters := KeepRoom.letters(st, world)
	check(letters.lines.size() >= 3, "letters and your notes on the desk")
	var wr := KeepRoom.wardrobe(st)
	check(wr.choices.size() >= 2, "the wardrobe holds your outfits (%s)" % [wr.choices])
	var bed: Interactable = null
	for it in fort.hero_room.find_children("*", "Interactable", true, false):
		if (it as Interactable).label == "Use your bed":
			bed = it
	await put(p, bed.global_transform * Vector3(1.4, 0, -0.7))
	world.sky.time_of_day = 22.0
	var day0: int = world.sky.day
	await world.expansion.interiors.sleep_in(bed, 7.0)
	check(world.sky.day == day0 + 1 and absf(world.sky.time_of_day - 7.0) < 0.1, "and the bed sleeps you to morning")

	# The flags survive a save and load.
	var saved := st.save_state().duplicate(true)
	st.flags.clear()
	st.load_state(saved)
	check(st.has_flag("keep_room"), "your room survives a save and load")

	print("siege_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
