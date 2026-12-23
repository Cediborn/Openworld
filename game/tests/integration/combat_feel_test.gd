extends SceneTree
## Phase 2 combat: each weapon family fights its own way, blows hold both
## fighters for a moment, a well-timed guard parries and opens a riposte,
## knights' shields stop more, and foes take turns, circle, feint and spring back.
## Run: godot --headless --path game -s res://tests/integration/combat_feel_test.gd

var fails := 0
var player: Player
var config: Dictionary
var species: Dictionary


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	fails += 0 if ok else 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func foe(sp: String, at: Vector3, over := {}) -> Creature:
	var c := Creature.new()
	root.add_child(c)
	var sc: Dictionary = species[sp].duplicate(true)
	sc.merge(over, true)
	c.setup(sc, 3)
	c.global_position = at
	c.home = at
	return c


func arm(style: String, model: String) -> void:
	player.weapon_style = style
	player.body.set_sword_model(model)
	player.since_dodge = 99.0
	player.combo_reset = 0.0
	player.riposte_t = 0.0


func _init() -> void:
	await process_frame
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	species = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json")).species
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	col.shape = box
	col.position.y = -0.5
	ground.add_child(col)
	root.add_child(ground)
	player = Player.new()
	player.setup(config)
	root.add_child(player)
	player.position = Vector3(0, 0.05, 0)
	player.yaw = PI
	await frames(20)

	# --- Every family lands its own blows ---
	var seen := {}
	var hits_of := {}
	for e in [["normal", "hero_sword"], ["katana", "katana"], ["twin", "twin_sabres"], ["mace", "mace"], ["spear", "spear"], ["staff", "staff"], ["fists", "gauntlets"]]:
		arm(e[0], e[1])
		var dist := 2.4 if e[0] in ["spear", "staff"] else 1.75
		var dummy := foe("ice_troll", Vector3(0, 0, dist), {"aggro_radius": 0.0, "health": 100000, "mass": 1000.0})
		await frames(4)
		player.global_position = Vector3(0, 0.05, 0)
		player.body.rotation.y = 0.0
		var anims := {}
		var blows := [0]
		var on_hit := func(_t: Node3D, _p: Vector3) -> void: blows[0] += 1
		player.struck.connect(on_hit)
		for n in 4:
			player.attack_pressed = true
			for i in 30:
				await physics_frame
				if player.swing >= 0:
					anims[player.body.current] = true
		player.struck.disconnect(on_hit)
		check(blows[0] >= 2, "%s: blows land (%d in four presses, %s)" % [e[0], blows[0], anims.keys()])
		seen[e[0]] = anims.keys()
		hits_of[e[0]] = blows[0]
		dummy.queue_free()
		await frames(50)
	check(int(hits_of.twin) >= int(hits_of.normal) * 2 - 1, "twin blades cut twice (%d against %d)" % [hits_of.twin, hits_of.normal])
	check(seen.fists.all(func(a): return "Punch" in a or "Kick" in a or "Idle" in a), "fists punch and kick")
	check(not seen.spear.has("Sword_Slash1"), "a spear is not swung like a sword")
	check(player.body.off_blade_segment().is_empty(), "nothing in the left hand but a fist")

	# --- Hit-stop ---
	arm("normal", "hero_sword")
	var d := foe("ice_troll", Vector3(0, 0, 1.8), {"aggro_radius": 0.0, "health": 100000, "mass": 1000.0})
	await frames(5)
	player.global_position = Vector3(0, 0.05, 0)
	var held := 0.0
	var held_foe := 0.0
	player.attack_pressed = true
	for i in 50:
		await physics_frame
		held = maxf(held, player._hold_t)
		held_foe = maxf(held_foe, d.hold_t)
	check(held > 0.01 and held_foe > 0.0 and held < 0.2, "a blow holds both for a moment (%.3f s, %.3f s)" % [held, held_foe])
	check(is_equal_approx(player.body.anim.speed_scale, 1.0), "and lets go again")
	d.queue_free()
	await frames(40)

	# --- Guard: a late one blocks, a timely one parries ---
	var wolf := foe("wolf", Vector3(0, 0, 1.6), {"temper": "threaten", "aggro_radius": 0.0, "health": 100000})
	await frames(5)
	player.body.rotation.y = 0.0
	player.block_held = true
	await frames(30)
	player.health = 100.0
	player.take_damage(20.0, wolf.global_position)
	check(absf(100.0 - player.health - 20.0 * float(config.combat.block_factor)) < 0.01, "a guard held up blocks (%.1f taken)" % (100.0 - player.health))
	player.has_shield = true
	player.perks = {"block": 0.12, "parry": 0.2}
	player.health = 100.0
	player.take_damage(20.0, wolf.global_position)
	check(absf(100.0 - player.health - 2.4) < 0.01, "behind a shield far less gets through (%.1f)" % (100.0 - player.health))
	player.block_held = false
	await frames(12)
	var parries := [0]
	player.parried.connect(func(_b: Node3D) -> void: parries[0] += 1)
	player.block_held = true
	await frames(4)
	player.health = 100.0
	player.take_damage(20.0, wolf.global_position)
	check(player.health == 100.0 and parries[0] == 1, "a guard raised just in time parries: no harm done")
	check(wolf.is_staggered(), "the attacker is thrown off balance")
	check(player.riposte_t > 0.5, "and a riposte is open")
	player.block_held = false
	await frames(8)
	var hp := wolf.health
	player.attack_pressed = true
	await frames(3)
	check(player.move_id == "riposte", "the next attack is the riposte (%s)" % player.move_id)
	await frames(45)
	check(hp - wolf.health > 34.0 * 2.0, "which hits hard (%.0f)" % (hp - wolf.health))
	wolf.queue_free()
	await frames(5)

	# --- Tactics: a pack takes turns ---
	player.max_health = 1.0e6
	player.health = 1.0e6
	var pack: Array[Creature] = []
	for i in 5:
		var a := TAU * i / 5.0
		var w := foe("wolf", Vector3(cos(a) * 6.0, 0, sin(a) * 6.0), {"temper": "threaten", "aggro_radius": 30.0, "chase_time": 60.0, "leash": 80.0, "health": 100000})
		w.threat = player
		w.state = Creature.State.CHASE
		w.timer = 60.0
		pack.append(w)
	var kinds := {}
	var most := 0
	var hits := [0]
	var feints := 0
	for w in pack:
		w.attack_landed.connect(func(h: bool, _m: String) -> void: hits[0] += 1 if h else 0)
	var all_sides := {}
	for i in 60 * 14:
		await physics_frame
		var attacking := 0
		for w in pack:
			kinds[w.tactic] = true
			if w.state == Creature.State.ATTACK:
				attacking += 1
				if w.atk.get("feint", false) and w.atk_t < 0.03:
					feints += 1
			var to := w.global_position - player.global_position
			all_sides[int(fposmod(atan2(to.z, to.x), TAU) / (TAU / 6.0))] = true
		most = maxi(most, attacking)
	check(most <= Creature.MAX_ATTACKERS + 1, "never more than a couple press in at once (%d of 5)" % most)
	check(kinds.has("circle") and kinds.has("back") and kinds.has("close"), "they close in, circle and spring back %s" % [kinds.keys()])
	check(all_sides.size() >= 5, "they come from all sides (%d of 6)" % all_sides.size())
	check(hits[0] >= 4, "and they are still dangerous (%d blows landed in 14 s)" % hits[0])
	print("  feints seen: ", feints)
	var near := pack.filter(func(w): return w.global_position.distance_to(player.global_position) < 14.0).size()
	check(near == 5, "nobody wanders off from the fight (%d of 5)" % near)
	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
