extends SceneTree
## Fight club test (run: godot --headless --path game -s res://tests/integration/fight_club_test.gd).
## The Pit in the Vermilion Keep: Master Gao offers fights, the ring locks,
## the hero fights with fists and feet (real hit detection on the limbs), a
## knockout wins the purse, reputation and the next fighter, a loss costs the
## entry and patches you up, rewards unlock, the champion waits for
## reputation, and the sword works again afterwards. The district is peopled.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func seconds(s: float) -> void:
	await create_timer(s).timeout


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game()
	await frames(5)
	var club: FightClub = FightClub.instance
	check(club != null and club.player != null, "the Pit is built and wired")
	if club == null:
		quit(1)
		return
	var p: Player = world.player
	var st: GameState = world.state
	st.add_coins(500)

	# The district is peopled: soldiers, guards, nobles, the crowd, Master Gao.
	var roles := {}
	var cheer := 0
	for v: Villager in world.story.villagers:
		if v.cfg.get("district", false):
			roles[v.role] = roles.get(v.role, 0) + 1
			if v.cfg.get("cheer", false):
				cheer += 1
	check(roles.get("guard", 0) >= 4 and roles.get("soldier", 0) >= 5, "guards and soldiers in the second court (%s)" % roles)
	check(roles.has("fight_master") and roles.has("merchant") and roles.has("captain"), "fight master, quartermaster and captain")
	check(cheer >= 6, "a crowd around the ring (%d)" % cheer)
	var gao: Villager = world.story.by_id.get("pit_gao")
	check(gao != null and absf(gao.global_position.y - (club.global_position.y)) < 0.3, "Master Gao stands on the hall floor")

	# Gao's menu: the first fighter, no champion yet.
	var menu := club.menu(gao)
	check(str(menu.choices[0]).begins_with("Fight Rook"), "Gao offers the first fighter: %s" % menu.choices[0])
	check(not str(menu.choices).contains("Iron Lotus"), "the champion is not offered yet")
	var offer: Dictionary = menu.on_choice.call(0)
	check(offer.choices.size() == 3, "accept, bet or decline")
	check((offer.on_choice.call(2) as Dictionary).has("lines"), "declining just ends the talk")

	# --- Match 1: win, with a bet ---
	var coins0 := st.coins
	offer.on_choice.call(1)   # fight and bet on myself
	await frames(3)
	check(FightClub.match_on and club.opponent != null, "the match starts")
	check(not club._gates[0].disabled, "the ring gates are locked")
	check(not p.brawl.is_empty() and not p.body.sword_hand.visible and not p.body.sword_hip.visible, "fists only: the sword is put away")
	check(st.coins == coins0 - 10 - 25, "entry and bet paid")
	var opp := club.opponent
	await seconds(3.0)
	check(opp.state == "fight", "the opponent makes his entrance, then fights")
	# Make the opponent stand and take it, so the test is deterministic.
	opp.cfg.block = 0.0
	opp.cfg.slip = 0.0
	opp.cfg.aggression = 0.0
	opp.cfg.speed = 0.0
	opp.velocity = Vector3.ZERO
	var dir := (opp.global_position - p.global_position)
	dir.y = 0
	p.global_position = opp.global_position - dir.normalized() * 1.0
	await frames(10)
	var hp0 := opp.hp
	p.attack_pressed = true   # jab with the lead hand
	await seconds(0.6)
	check(opp.hp < hp0, "a jab lands on the opponent (%.0f -> %.0f)" % [hp0, opp.hp])
	p.global_position = opp.global_position - dir.normalized() * 1.5
	await frames(5)
	var hp1 := opp.hp
	p.kick_pressed = true     # front kick
	await seconds(1.0)
	check(opp.hp < hp1, "a kick lands (%.0f -> %.0f)" % [hp1, opp.hp])
	check(p.body.anim.has_animation("Kick_Round") and p.body.anim.has_animation("Punch_Uppercut"), "kicks and punches are real animations")
	# Finish him.
	opp.hp = 1.0
	p.global_position = opp.global_position - dir.normalized() * 1.0
	await frames(10)
	p.attack_pressed = true
	await seconds(0.8)
	check(opp.state == "out", "knockout")
	await seconds(4.0)
	var r := club.record()
	check(r.wins == 1 and "rook" in r.beaten and int(r.rep) == 5, "the win is on the record (%s)" % r)
	check(st.coins == coins0 - 35 + 30 + 50, "purse and the bet paid out (%d)" % st.coins)
	check(not FightClub.match_on and club._gates[0].disabled and p.brawl.is_empty(), "the ring unlocks and brawl mode ends")
	check(p.body.sword_hip.visible, "the sword is back on the hip")

	# --- Match 2: lose ---
	menu = club.menu(gao)
	check(str(menu.choices[0]).contains("Corporal Ansel Varo"), "the next fighter is unlocked")
	club.start_match(club.next_fighter(), 0)
	await seconds(3.0)
	var coins1 := st.coins
	p.brawl_hit(500.0, club.opponent.global_position, "cross")
	check(p.floored and not p.dead, "knocked down, not killed")
	await seconds(5.0)
	r = club.record()
	check(r.losses == 1 and int(r.rep) == 3, "the loss is on the record, a little reputation lost")
	check(not p.floored and p.health > 0.0 and p.health <= p.max_health * 0.45, "patched up at a fraction of health (%.0f)" % p.health)
	check(st.coins == coins1 and p.brawl.is_empty() and not FightClub.match_on, "no further cost, the match is over")

	# --- Rewards: beat the corporal for the fighter's garb ---
	club.start_match(club.next_fighter(), 0)
	await seconds(3.0)
	club.opponent.take_strike(1000.0, p.global_position, club.rules.moves.uppercut, true)
	await seconds(4.0)
	check(st.count("pit_fighter_garb") == 1, "won the Pit Fighter's Garb")
	st.equip("pit_fighter_garb")
	check(p.body.outfit == ExplorerBody.PIT_FIGHTER, "and can wear it")
	# The champion needs reputation: still locked with three wins short.
	check(not str(club.menu(gao).choices).contains("Iron Lotus"), "champion still locked at %d reputation" % club.record().rep)
	club.record().rep = 40
	club.record().beaten = ["rook", "varo", "mei", "brannoc"]
	check(str(club.menu(gao).choices[0]).contains("Iron Lotus"), "with enough reputation, the champion")
	check(str(club.menu(gao).choices).contains("Grudge match"), "and grudge rematches for double purse")

	# The sword works again outside the ring.
	p.global_position = club.to_global(Vector3(0, 0.2, 5.0))
	await frames(5)
	p.attack_pressed = true
	await frames(4)
	check(p.swing >= 0, "sword combat is back to normal")

	print("fight_club_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
