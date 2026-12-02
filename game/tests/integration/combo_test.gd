extends SceneTree
## Sword combo test (run: godot --headless --path game -s res://tests/integration/combo_test.gd).
## The combo trees (data/game_config.json "moves" / "tree"): light and heavy
## sequences lead to different moves (L-L-H overhead finisher, L-H-L spin,
## H-H breaking smash), context moves override the tree (sprint + light lunge,
## airborne heavy leap, light out of a roll back-step, light when surrounded
## spin, any attack at a staggered foe finisher), weapon styles change speed,
## the combat state machine goes windup -> attacking -> recovering, quick taps
## buffer into the next move, the spin really turns the body, heavy moves
## stagger and the finisher hits hard, and a heavy blow staggers the explorer.

var fails := 0
var player: Player
var config: Dictionary


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Presses a sequence of inputs ("L" / "H") as quick taps and returns the moves started.
func press(seq: String, gap := 9) -> Array:
	var seen: Array = []
	var last := ""
	for c in seq:
		if c == "L":
			player.attack_pressed = true
		else:
			player.heavy_pressed = true
		for i in gap:
			await physics_frame
			if player.swing >= 0 and player.move_id != last:
				last = player.move_id
				seen.append(last)
	for i in 90:
		await physics_frame
		if player.swing >= 0 and player.move_id != last:
			last = player.move_id
			seen.append(last)
		if player.swing < 0 and i > 10:
			break
	await frames(40)   # let the combo window close
	return seen


func troll(at: Vector3, still := true) -> Creature:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json"))
	var tc: Dictionary = cfg.species.ice_troll.duplicate()
	if still:
		tc.aggro_radius = 0.0
	var c := Creature.new()
	root.add_child(c)
	c.setup(tc, randi())
	c.global_position = at
	return c


func _init() -> void:
	await process_frame
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	col.shape = box
	col.position.y = -0.5
	floor_body.add_child(col)
	root.add_child(floor_body)
	player = Player.new()
	player.setup(config)
	root.add_child(player)
	player.position = Vector3(0, 0.05, 0)
	player.yaw = PI
	await frames(20)

	# ---- Sequences ----
	var s := await press("LLH")
	check(s == ["light_a", "light_b", "overhead"], "L-L-H ends in the heavy overhead finisher %s" % [s])
	s = await press("LHL")
	check(s == ["light_a", "heavy", "spin"], "L-H-L is a spinning slash %s" % [s])
	s = await press("HH")
	check(s == ["heavy", "break"], "H-H is the breaking attack %s" % [s])
	s = await press("LLL")
	check(s == ["light_a", "light_b", "light_c"], "L-L-L stays light %s" % [s])

	# ---- Combat states ----
	var states := {}
	player.attack_pressed = true
	for i in 50:
		await physics_frame
		states[player.combat_state()] = true
	await frames(40)
	check(states.has("windup") and states.has("attacking") and states.has("recovering"), "a swing goes wind-up, attacking, recovering %s" % [states.keys()])
	player.block_held = true
	await frames(6)
	check(player.combat_state() == "blocking", "holding block is the blocking state")
	player.block_held = false
	await frames(6)

	# ---- The spin turns the body round ----
	player.combo_seq = ""
	await press("L")
	var yaws: Array = []
	player.attack_pressed = true
	await frames(8)
	player.heavy_pressed = true
	await frames(30)
	player.attack_pressed = true
	var turned := 0.0
	var prev := player.body.rotation.y
	for i in 60:
		await physics_frame
		if player.move_id == "spin":
			turned += absf(wrapf(player.body.rotation.y - prev, -PI, PI))
		prev = player.body.rotation.y
	await frames(60)
	check(turned > PI * 1.5, "the spin turns the explorer right round (%.0f degrees)" % rad_to_deg(turned))

	# ---- Context moves ----
	# Sprint + light: the running lunge.
	player.sprint_held = true
	player.move_input = Vector2(0, -1)
	await frames(45)
	player.attack_pressed = true
	await frames(3)
	check(player.move_id == "lunge", "sprinting into an attack is a running lunge (%s)" % player.move_id)
	player.sprint_held = false
	player.move_input = Vector2.ZERO
	await frames(80)
	# Jump + heavy: the leaping overhead.
	player.jump_pressed = true
	await frames(10)
	player.heavy_pressed = true
	await frames(3)
	check(player.move_id == "leap", "a heavy attack in the air is a leaping overhead (%s)" % player.move_id)
	await frames(90)
	# Dodge + light: the back-step slash out of the roll.
	player.dodge_pressed = true
	await frames(25)
	player.attack_pressed = true
	await frames(3)
	check(player.move_id == "backstep", "attacking out of a roll is a back-step slash (%s)" % player.move_id)
	await frames(80)
	# Surrounded: a light attack turns into the spin.
	var ring: Array = []
	for k in 3:
		var c := troll(player.global_position + Vector3(cos(k * TAU / 3.0), 0, sin(k * TAU / 3.0)) * 2.05, true)
		c.temper = "threaten"
		ring.append(c)
	await frames(5)
	player._spin_cd = 0.0
	player.combo_seq = ""
	player.combo_reset = 0.0
	player.attack_pressed = true
	await frames(3)
	check(player.move_id == "spin", "surrounded by three foes, a light attack is the contextual spin (%s)" % player.move_id)
	var hurt := 0
	await frames(70)
	for c in ring:
		if c.health < c.cfg.health:
			hurt += 1
	check(hurt >= 2, "the spin cut the foes all round (%d of 3 hit)" % hurt)
	for c in ring:
		c.queue_free()
	await frames(60)

	# ---- Stagger and the finisher ----
	var t := troll(player.global_position + Vector3(0, 0, 2.0), true)
	player.body.rotation.y = 0.0
	player.yaw = PI
	await frames(5)
	player.combo_seq = ""
	player.combo_reset = 0.0
	player.heavy_pressed = true   # heavy: staggers
	await frames(80)
	check(t.is_staggered() or t.stagger_t > 0.0 or t.health < t.cfg.health, "a heavy cut lands on the troll")
	t.stagger()
	var hp_before := t.health
	player.attack_pressed = true
	await frames(3)
	check(player.move_id == "finisher", "attacking a staggered foe is a finisher (%s)" % player.move_id)
	check(player.combat_state() == "finishing", "the finisher is its own combat state")
	await frames(70)
	var fin_dmg := hp_before - t.health
	check(fin_dmg > float(config.combat.sword_damage) * 2.5, "the finisher hits hard (%.0f damage)" % fin_dmg)
	t.queue_free()
	await frames(60)

	# ---- Weapon styles ----
	player.weapon_speed = 1.0
	player.weapon_style = "quick"
	player.combo_seq = ""
	player.combo_reset = 0.0
	player.attack_pressed = true
	await frames(3)
	var quick_len := player.swing_len
	await frames(90)
	player.weapon_style = "long"
	player.combo_seq = ""
	player.combo_reset = 0.0
	player.attack_pressed = true
	await frames(3)
	var long_len := player.swing_len
	await frames(90)
	check(quick_len < long_len * 0.85, "quick blades swing faster than longswords (%.2fs vs %.2fs)" % [quick_len, long_len])
	var l := player.move_def("overhead")
	player.weapon_style = "quick"
	var q := player.move_def("light_a")
	var q2 := player.move_def("overhead")
	check(float(l.damage) > float(q2.damage) and q.anim in ["Sword_Slash1", "Sword_Thrust"], "a longsword's finishers hit harder; quick blades thrust (%s)" % q.anim)
	player.weapon_style = "normal"

	# ---- A heavy blow staggers the explorer ----
	player.take_damage(30.0, player.global_position + Vector3(0, 0, 2))
	check(player.combat_state() == "staggered", "a heavy blow staggers the explorer")
	player.attack_pressed = true
	await frames(3)
	check(player.swing < 0, "no attacking while staggered")
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
