extends SceneTree
## Activities and reputation test (run: godot --headless --path game -s res://tests/integration/activities_test.gd).
## Weapons differ (speed, reach, element, stagger), gear wears and the smith
## repairs, reinforces and forges (some only for the keep's friends);
## reputation tiers with the keep, Brickton, the bay and the Pit, and what they
## unlock (prices, sparring, rumours, the drinking contest, free boats); road
## encounters (bandits who fight with swords and yield, a traveller saved
## from wolves); sparring with the garrison; the tavern's rumours and
## drinking contest; a horse left somewhere it can't stand is led out, and a
## whistle never takes forever.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func pick(convo: Dictionary, text: String) -> Dictionary:
	var ch: Array = convo.get("choices", [])
	for i in ch.size():
		if str(ch[i]).contains(text):
			return convo.on_choice.call(i)
	return {"missing": text}


## Bram makes one thing. "" when it is done, otherwise why not.
func forge(gear: Gear, id: String) -> String:
	for r: Dictionary in gear.state.forge:
		if r.item == id:
			return gear.forge(r)
	return "no such recipe"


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
	var ex: Expansion = world.expansion
	var rep: Reputation = ex.rep
	var gear: Gear = ex.gear
	var enc: Encounters = ex.encounters
	var sv: Services = world.services
	enc.set_process(false)   # no random encounters during the test

	# ---- Weapons that differ ----
	st.add_item("hunter_blade")
	st.equip("hunter_blade")
	check(p.weapon_speed > 1.15 and p.weapon_reach < 1.0, "the hunter blade is quick and short (speed %.2f)" % p.weapon_speed)
	st.add_item("frostbite")
	st.equip("frostbite")
	check(p.weapon_element == "frost", "Frostbite chills")
	var wolf: Creature = world.features.spawn_creature("wolf", p.global_position + Vector3(30, 0, 0), "test")
	p._weapon_effect(wolf, 10.0)
	check(wolf._chill > 0.0, "a frost blade slows what it cuts")
	var hp0 := wolf.health
	p.weapon_element = "fire"
	p._weapon_effect(wolf, 50.0)
	await wait(1.2)
	check(wolf.health < hp0 - 2.0, "a fire blade burns over time (%.1f -> %.1f)" % [hp0, wolf.health])
	wolf.queue_free()
	st.equip("iron_sword")
	var base_dmg := p.damage_mult

	# ---- Wear, repair, reinforce, forge ----
	gear.wear_down("iron_sword", 70.0)
	check(gear.condition("iron_sword") < Gear.WORN and p.damage_mult < base_dmg * 0.9, "a worn sword cuts less (%.2f vs %.2f)" % [p.damage_mult, base_dmg])
	var smith: Villager = world.story.by_id["smith"]
	st.add_coins(1000)
	var c0 := st.coins
	var r := pick(sv.for_villager(smith), "Repair")
	check(gear.condition("iron_sword") >= 100.0 and st.coins < c0 and is_equal_approx(p.damage_mult, base_dmg), "Bram repairs it for coins (%d)" % (c0 - st.coins))
	st.add_item("iron_ore", 10)
	st.add_item("obsidian", 2)
	st.add_item("beetle_chitin", 4)
	st.add_item("hunter_leathers")
	st.equip("hunter_leathers")
	pick(sv.for_villager(smith), "Forge and improve")
	await wait(0.2)
	var bench: Smithy = get_first_node_in_group("smithy")
	check(bench != null and paused, "Bram's forge opens, and the world waits")
	if bench:
		bench.close()
	await wait(0.2)
	check(not paused, "and goes on again when you leave")
	var am := p.armor_mult
	var cost := gear.next_level("hunter_leathers")
	for m in cost.materials:
		st.add_item(m, int(cost.materials[m]))
	check(gear.improve("hunter_leathers") == "" and p.armor_mult < am - 0.01, "improved armour takes less damage (%.2f -> %.2f)" % [am, p.armor_mult])
	check(forge(gear, "bay_cutlass") == "" and st.count("bay_cutlass") == 1, "Bram forges a cutlass from ore")
	check(forge(gear, "keep_longsword").contains("reputation") and st.count("keep_longsword") == 0, "the keep's longsword needs the keep's trust")

	# ---- Reputation ----
	check(rep.tier("keep") == "Stranger", "a stranger to the keep at first")
	rep.add("keep", 26, "test")
	check(rep.tier("keep") == "Trusted" and rep.value("keep") == 26, "standing rises to Trusted")
	check(forge(gear, "keep_longsword") == "" and st.count("keep_longsword") == 1, "and the longsword can be forged")
	st.equip("keep_longsword")
	check(p.weapon_reach > 1.2 and p.weapon_stagger, "the longsword reaches far and staggers")
	st.equip("iron_sword")
	sv.shop_kind = "quartermaster"
	check(sv.buy_price("healing_potion") < st.price("healing_potion"), "the quartermaster gives the keep's friends a discount")
	sv.shop_kind = "merchant"
	check(is_equal_approx(sv.discount(), 0.0), "Brickton's shops don't, yet")
	var br0 := st.reputation
	rep.add("brickton", 2)
	check(st.reputation == br0 + 2, "Brickton's standing is the village reputation")
	rep.add("pit", 3)
	check(int(world.expansion.fortress.fight_club.record().rep) == 3, "the Pit's standing is the fight record")
	check(rep.report().contains("Vermilion Keep") and rep.report().contains("Lantern Bay"), "the journal shows your standing")
	check(world.journal._progress_text().contains("Your standing"), "in the journal")

	# ---- Bandits ----
	var g := Vector3(p.global_position.x + 5.0, 0, p.global_position.z)
	g.y = world.data.height(g.x, g.z)
	enc.rng.seed = 7   # Encounters randomizes its rng: fixed here so the bandits fight the same way every run
	check(enc.start("bandits", g), "bandits ambush on the road")
	var bandits: Array = enc.active.nodes
	check(bandits.size() >= 2 and bandits.all(func(b) -> bool: return b.is_in_group("foes")), "two or three armed bandits")
	var ph := p.health
	var t_cut := Time.get_ticks_msec()
	while p.health >= ph and Time.get_ticks_msec() - t_cut < 12000:
		await wait(0.25)
	check(p.health < ph, "they cut you with their swords (%.0f -> %.0f)" % [ph, p.health])
	p.health = p.max_health
	# Your sword cuts them (the blade's real path).
	var b0: Encounters.Bandit = bandits[0]
	b0.cfg.block = 0.0
	b0.cfg.slip = 0.0
	b0.cfg.aggression = 0.0
	var hb := b0.hp
	var t1 := Time.get_ticks_msec()
	while b0.hp >= hb and Time.get_ticks_msec() - t1 < 6000:
		var to := b0.global_position - p.global_position
		p.yaw = atan2(-to.x, -to.z)
		p.attack_pressed = true
		await wait(0.3)
	check(b0.hp < hb, "your sword cuts a bandit (%.0f -> %.0f)" % [hb, b0.hp])
	var coins := st.coins
	for b in bandits:
		while is_instance_valid(b) and not b.fled:
			b.take_hit(40.0, p.global_position)
	check(st.coins > coins, "beaten bandits drop their purses (+%d)" % (st.coins - coins))
	enc._update_active(0.1)
	check(enc.active.done, "the ambush is over")
	enc.clear()
	await wait(6.0)
	check(bandits.all(func(b) -> bool: return not is_instance_valid(b)), "they run off")

	# ---- A traveller in need ----
	var br1 := rep.value("brickton")
	coins = st.coins
	check(enc.start("traveller", g), "a traveller shouts for help")
	await wait(0.5)
	for w in enc.active.get("wolves", []):
		if is_instance_valid(w):
			w.take_hit(999.0, p.global_position)
	await wait(1.0)
	enc._update_active(0.1)
	check(st.coins >= coins + int(enc.cfg.traveller_reward) and rep.value("brickton") > br1, "save her: coins and Brickton's gratitude")
	enc.clear()
	check(not world.story.by_id.has("road_traveller"), "the encounter clears once over")
	check(enc.spot_ahead(22.0) != Vector3.INF, "encounters find clear ground ahead")

	# ---- Sparring with the garrison ----
	var mak: Villager = world.story.by_id["keep_sergeant"]
	var spar := sv.for_villager(mak)
	check(str(spar.choices).contains("Corporal Wenn") and str(spar.choices).contains("Drill Sergeant Mak") and not str(spar.choices).contains("Rhen"),
		"Mak offers bouts by rank (%s)" % str(spar.choices))
	p.global_position = mak.global_position + Vector3(3, 0.3, 0)
	await wait(0.3)
	var k0 := rep.value("keep")
	pick(spar, "Corporal Wenn")
	await wait(0.5)
	var wenn: Villager = world.story.by_id["keep_spar_a"]
	var foe: Encounters.Bandit = enc.active.nodes[0]
	check(not wenn.visible and foe != null, "Corporal Wenn steps out to spar")
	while not foe.fled:
		foe.take_hit(40.0, p.global_position)
	check(rep.value("keep") > k0, "winning raises your standing with the keep (%d -> %d)" % [k0, rep.value("keep")])
	await wait(3.6)
	check(wenn.visible and enc.active.is_empty(), "and Wenn goes back to the yard")

	# ---- The tavern ----
	var rowan: Villager = world.story.by_id["rowan"]
	r = pick(sv.for_villager(rowan), "drinking contest")
	check(str(r.lines).contains("regulars"), "the contest is for regulars")
	check(str(r.lines).contains("Needs Brickton standing of 10"), "and it says what standing unlocks it")
	rep.add("brickton", 30)
	r = pick(sv.for_villager(rowan), "rumours")
	var heard := st.flags.keys().filter(func(k: String) -> bool: return k.begins_with("rumour:"))
	check(heard.size() == 1 and str(r.lines).contains("map"), "a trusted friend hears where a hidden place is")
	var hid: String = heard[0].trim_prefix("rumour:")
	var name := ""
	for d in world.features.cfg.discoveries:
		if d.id == hid:
			name = d.name
	check(world.features.map_points().any(func(pt) -> bool: return pt[0] == name), "and it shows on the map (%s)" % name)
	coins = st.coins
	pick(pick(sv.for_villager(rowan), "drinking contest"), "I'm in")
	await wait(0.3)
	var con := p.controller as Tavern.Contest
	check(con != null and p.body.held_kind == "mug", "a mug in hand")
	check(con.tutorial.visible and con.tutorial.text == "Tap DRINK only while the marker is in the green.", "the first contest explains the tap")
	check(con.head_label.text.begins_with("Drunkenness") and con.foe_label.text.contains("mugs"), "drunkenness is labelled and the regular's mugs are counted")
	con.sway_override = 0.0
	await wait(1.1)
	check(con.marker.color.g > 0.9, "the marker lights green while it's safe to drink")
	var t2 := Time.get_ticks_msec()
	var mug_seen := 0.0
	var blur_seen := 0.0
	while p.controller == con and Time.get_ticks_msec() - t2 < 12000:
		p.attack_pressed = true
		await wait(0.12)
		if is_instance_valid(con) and p.controller == con:
			mug_seen = maxf(mug_seen, con.mug_bar.value)
			blur_seen = maxf(blur_seen, float((con.blur.material as ShaderMaterial).get_shader_parameter("amount")))
	check(mug_seen > 0.4 and blur_seen > 0.05 and blur_seen <= 0.75, "the mug fills as you drink and the room blurs a little (mug %.2f, blur %.2f)" % [mug_seen, blur_seen])
	check(absf(p.camera.rotation.z) < 0.001, "the room stops wobbling when the contest ends (roll %.4f)" % p.camera.rotation.z)
	check(p.controller == null and st.coins == coins - 10 + 45, "drinking steadily wins the pot (%+d)" % (st.coins - coins))
	pick(pick(sv.for_villager(rowan), "drinking contest"), "I'm in")
	await wait(0.3)
	con = p.controller as Tavern.Contest
	check(not con.tutorial.visible, "the tutorial only shows the first time")
	con.sway_override = 0.9
	await wait(1.1)
	var spilled := false
	while p.controller == con and Time.get_ticks_msec() - t2 < 30000:
		p.attack_pressed = true
		await wait(0.12)
		if is_instance_valid(con) and con.spills > 0 and p.body.current == "Spill":
			spilled = true
	check(spilled, "a tap outside the green spills (the spill animation plays)")
	check(p.controller == null and int(st.flags.get("drink_wins", 0)) == 1, "drinking while the room spins ends on the floor")

	# ---- Bay reputation: fish and boats ----
	check(not sv.for_villager(world.story.by_id["bay_boatman"]).choices[0].contains("free"), "boats cost ten coins to a landlubber")
	rep.add("bay", 26)
	check(sv.for_villager(world.story.by_id["bay_boatman"]).choices[0].contains("free"), "free to a fisher")
	sv.shop_kind = "boatman"
	sv._fill()
	check(sv.buy_ids.has("fine_rod"), "and Pell sells the fine rod")
	sv.close_shop()

	# ---- The horse ----
	var stable: Stable = world.stable
	var h := stable.owned()
	stable._ensure_nav()
	var lava := Vector2.INF
	for x in range(150, 450, 6):
		for z in range(-250, 50, 6):
			if world.data.is_lava(x, z):
				lava = Vector2(x, z)
				break
		if lava != Vector2.INF:
			break
	h.global_position = Vector3(lava.x, world.data.height(lava.x, lava.y), lava.y)
	stable._check_t = 0.0
	await wait(0.3)
	check(lava != Vector2.INF and stable.unsafe(h) == "", "a horse left in the lava is led out (%s)" % stable.unsafe(h))
	h.summon(PackedVector2Array([Vector2(h.global_position.x, h.global_position.z), Vector2(p.global_position.x + 40.0, p.global_position.z)]), p)
	h._summon_left = 0.05
	await wait(0.3)
	check(not h.is_coming(), "a whistle never takes forever")

	# ---- Save and load keep it all ----
	var before := [rep.value("keep"), rep.value("bay"), st.level_of("hunter_leathers"), gear.condition("hunter_leathers")]
	world.save_game()
	world._load_slot(world.current_slot)
	await wait(0.5)
	var after := [rep.value("keep"), rep.value("bay"), st.level_of("hunter_leathers"), gear.condition("hunter_leathers")]
	check(before == after and int(after[2]) == 1, "standing, the smith's work and wear survive a save (%s)" % str(after))
	check(p.armor_mult < am, "and the better armour still protects after loading")

	print("activities_test: %d failure(s)" % fails)
	quit(1 if fails else 0)
