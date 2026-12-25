extends "res://tests/integration/act_base.gd"
## Kaizen on the road with you and Elara, in the real world: he keeps up on the side she isn't on, turns up again after a
## ride and a jump over the map, is in among whoever is after you (cuts, Wind Blade, Lightning Draw), stays out of every
## foe's mind, talks, and is with you after a load, once.
## Run: godot --headless --path game -s res://tests/integration/ronin_test.gd

var r: Ronin


func far() -> float:
	return r.v.global_position.distance_to(p.global_position)


func _walk(points: Array) -> float:
	var worst := 0.0
	for at: Array in points:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 30000:
			var to := Vector3(at[0] - p.global_position.x, 0, at[1] - p.global_position.z)
			if to.length() < 0.8:
				break
			var d := to.normalized().rotated(Vector3.UP, -p.yaw)
			p.move_input = Vector2(d.x, d.z)
			worst = maxf(worst, far())
			await physics_frame
	p.move_input = Vector2.ZERO
	return worst


func _init() -> void:
	await begin("ronin")
	r = Ronin.ronin
	check(r != null and not Ronin.with_us() and not story.by_id.has("kaizen"), "before Act 2 there is no Kaizen on the road")
	st.set_flag("companion_ready")
	Companion.instance.join(true)
	await go(ground(-345.0, 130.0), 10.0)
	await play_until(func() -> bool: return false, 2.0)      # (whatever there is to say on the way)
	print("  ", [story.in_dialogue(), p.in_conversation, p.controller, act.scene, p.dead, p.velocity, p.horse])
	st.flags["ronin"] = "with"
	r._sync()
	check(Ronin.with_us(), "he is with you")
	check(await until(func() -> bool: return far() < 7.0, 8.0), "and near by (%.1f m)" % far())
	var worst := await _walk([[-352, 112], [-358, 96], [-363, 80]])
	check(p.global_position.distance_to(ground(-363.0, 80.0)) < 3.0, "you walk down the lane %s" % p.global_position)
	check(worst < 11.0, "at a jog he keeps up (never further than %.1f m)" % worst)
	await wait(2.0)
	check(far() < 5.5 and r._speed < 0.4, "you stop, he stops (%.1f m)" % far())
	check(r.v.global_position.distance_to(Companion.instance.v.global_position) > 0.7, "he and Elara don't stand in one another (%.1f m)" % r.v.global_position.distance_to(Companion.instance.v.global_position))
	check(r.v.body.sword_hand != null and not r.v.body.sword_hand.visible, "his sword is in its sheath")
	await go(ground(-672.0, -106.0), 10.0)
	check(await until(func() -> bool: return far() < 14.0, 5.0), "over the mountains, and there he is (%.1f m)" % far())

	# On a horse he can't follow; he is there again when you get off.
	await go(ground(-340.0, 60.0), 10.0)
	var h: Horse
	for x in get_nodes_in_group("horses"):
		if x is Horse and x.rider == null and not (x as Horse).get("racing"):
			h = x
			break
	h.global_position = p.global_position + Vector3(1.5, 0, 0)
	p.mount(h)
	await until(func() -> bool: return p.horse != null, 6.0)
	await wait(1.0)
	h.global_position = ground(-440.0, 80.0) + Vector3.UP * 0.2
	await wait(2.0)
	p.dismount()
	check(await until(func() -> bool: return p.horse == null and far() < 12.0, 12.0), "you ride off and get down, and he turns up (%.1f m)" % far())

	# In a fight.
	await go(ground(-352.0, 40.0), 10.0)
	await wait(1.0)
	var wolf: Creature = world.features.spawn_creature("blighted_wolf", p.global_position + Vector3(6, 0, 0), "test")
	wolf.health = 1e6
	wolf.threat = p
	wolf.state = Creature.State.CHASE
	wolf.timer = 99.0
	check(await until(func() -> bool: return r.fighting and r.v.body.sword_hand.visible, 6.0), "a blighted wolf comes, and his sword is out")
	var seen := {}
	var hp := wolf.health
	var minded := false
	var t0 := Time.get_ticks_msec()
	Engine.time_scale = 1.5
	while Time.get_ticks_msec() - t0 < 60000 and seen.size() < 3:
		if wolf.health < hp:
			if r._dash.is_empty() and hp - wolf.health < r._blow(0.6):
				seen["cut"] = true
			hp = wolf.health
		if not r.find_children("*", "WindBlade", false, false).is_empty() or r.get_children().any(func(c: Node) -> bool: return c is WindBlade):
			seen["wind"] = true
		if not r._dash.is_empty():
			seen["draw"] = true
		if is_same(wolf.threat, r.v):
			minded = true
		wolf.state = Creature.State.CHASE if wolf.state == Creature.State.IDLE else wolf.state
		wolf.threat = p
		# (it circles: he gets room for a run-up now and then)
		if fmod((Time.get_ticks_msec() - t0) * 0.001, 6.0) < 0.05:
			wolf.global_position = p.global_position + Vector3(7, 0, 2)
		await physics_frame
	Engine.time_scale = 1.0
	check(seen.has("cut"), "he cuts it (%.0f in all)" % (1e6 - hp))
	check(seen.has("wind"), "he sends the wind")
	check(seen.has("draw"), "and he is on the far side of it (Lightning Draw)")
	check(not minded and r.v.visible, "it never turns on him")
	wolf.queue_free()
	check(await until(func() -> bool: return not r.fighting and not r.v.body.sword_hand.visible, 12.0), "when it is over the sword goes back")

	# A word with him, and a load.
	p.respawn(r.v.global_position + Vector3(1.4, 0.1, 0))
	await wait(0.4)
	story._start_dialogue(r.v)
	await play_until(func() -> bool: return not story.in_dialogue(), 20.0, ["Let's go on"])
	check(Ronin.with_us(), "a word, and you go on")
	world.save_game()
	world._load_slot(SaveGame.latest_slot())
	await wait(2.0)
	p = world.player
	st = world.state
	check(Ronin.with_us() and far() < 45.0, "after a load he is still with you (%.0f m)" % far())
	check(story.villagers.filter(func(v: Villager) -> bool: return is_instance_valid(v) and v.id == "kaizen").size() == 1, "and there is one of him")
	finish()
