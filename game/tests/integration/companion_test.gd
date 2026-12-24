extends SceneTree
## Elara on the road with you, in the real world: she keeps up on foot, through a town and after
## a long jump over the map, rides behind you, keeps out of a fight, looks after you in it, makes
## something of the herbs, talks, goes home when you ask, and is where she was after a load.
## Run: godot --headless --path game -s res://tests/integration/companion_test.gd

var world: Node
var c: Companion
var p: Player
var v: Villager
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	fails += 0 if ok else 1


func wait(secs: float) -> void:
	await create_timer(secs).timeout


func until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000):
		if cond.call():
			return true
		await process_frame
	return cond.call()


func go(x: float, z: float) -> void:
	p.respawn(Vector3(x, world.data.height(x, z) + 0.2, z))
	await wait(0.3)
	await world.streamer.load_around(p.global_position)
	await wait(0.4)


func far() -> float:
	return v.global_position.distance_to(p.global_position)


## Walks the player through these points (x, z) with the stick. The furthest she ever was.
func walk(points: Array, sprint := false) -> float:
	var worst := 0.0
	p.sprint_held = sprint
	for q: Array in points:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 30000:
			var to := Vector3(q[0] - p.global_position.x, 0, q[1] - p.global_position.z)
			if to.length() < 0.8:
				break
			var d := to.normalized().rotated(Vector3.UP, -p.yaw)
			p.move_input = Vector2(d.x, d.z)
			worst = maxf(worst, far())
			await physics_frame
	p.move_input = Vector2.ZERO
	p.sprint_held = false
	return worst


func _init() -> void:
	seed(5)
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await until(func() -> bool: return world.booted, 300)
	world._new_game("companion", {"origin": "western_crowns", "class": "knight", "sex": "male", "name": "Rowan"})
	await wait(0.6)
	p = world.player
	c = Companion.instance
	v = c.v
	world.sky.time_of_day = 10.0
	world.weather.set_weather("clear")
	if world.expansion.director:
		world.expansion.director.set_process(false)
	check(not Companion.with_you() and world.expansion.farm.place_of.elara != "away", "at first she has her own day")

	# --- Along the lane and into town ---
	await go(-337, 152)
	check(far() < 60.0, "she is about her cottage (%.0f m)" % far())
	c.join()
	await wait(2.5)
	check(Companion.with_you() and far() < 8.0, "asked along, she comes (%.1f m)" % far())
	check(world.hud.saying(), "and has something to say: %s" % world.hud.subtitle.text)
	var worst := await walk([[-345, 130], [-352, 112], [-358, 96], [-363, 80]])
	check(worst < 9.0, "at a jog she keeps up (never further than %.1f m)" % worst)
	await wait(1.5)
	check(far() < 4.5 and c._speed < 0.3, "you stop, she stops (%.1f m)" % far())
	worst = await walk([[-350, 70], [-330, 62]], true)
	check(worst < 13.0, "at a run too (%.1f m)" % worst)
	await go(-672, -106)
	check(await until(func() -> bool: return far() < 14.0, 4.0), "over the mountains to Valcourt, and there she is (%.1f m)" % far())
	await go(-318, -40)
	check(far() < 14.0, "over the map to the market, and there she is (%.1f m)" % far())
	worst = await walk([[-311, -30], [-305, -12], [-300, 6]])
	check(worst < 12.0, "through the streets of Brickton (%.1f m)" % worst)
	var gy: float = world.data.height(v.global_position.x, v.global_position.z)
	check(absf(v.global_position.y - gy) < 1.2, "her feet are on the ground (%.2f m off)" % (v.global_position.y - gy))

	# --- Talking to somebody who is always there ---
	check(await until(func() -> bool: return far() < 3.1 and c._speed < 0.1, 10.0), "you stop, and she comes up (%.1f m)" % far())
	p.body.rotation.y = atan2(v.global_position.x - p.global_position.x, v.global_position.z - p.global_position.z) + PI
	p.yaw = p.body.rotation.y + PI      # (and look the same way: she must not be in the middle of the view)
	await wait(0.4)
	world.story._find_focus()
	check(world.story.focus != v, "she is not in the way of everything you want to use")
	p.body.rotation.y = atan2(v.global_position.x - p.global_position.x, v.global_position.z - p.global_position.z)
	p.move_input = Vector2.ZERO
	await wait(0.1)
	check(world.story._turned_to(v), "turn to her, and you can talk")
	world.story._start_dialogue(v)
	await wait(0.8)
	check(world.story.in_dialogue() and world.story.talk_cam.current, "the view goes to her face")
	var cam: Camera3D = world.story.talk_cam
	check(cam.global_position.distance_to(TalkCamera._head(v)) < 2.2, "from near by (%.2f m)" % cam.global_position.distance_to(TalkCamera._head(v)))
	check(not cam.get_cull_mask_value(Villager.MARKER_LAYER) and not p.camera.get_cull_mask_value(Villager.MARKER_LAYER), "and no marks over people's heads meanwhile")
	while world.story.in_dialogue() and not world.hud.has_choices():
		world.story._advance()
		await process_frame
	world.story._choose(1)
	await wait(0.8)
	check(p.camera.current and p.camera.get_cull_mask_value(Villager.MARKER_LAYER) and Companion.with_you(), "and comes back to you")

	# --- On a horse ---
	await go(-340, 60)
	var h: Horse = null
	for x in get_nodes_in_group("horses"):
		if x is Horse and x.rider == null and not (x as Horse).get("racing"):
			h = x
			break
	if h:
		h.global_position = p.global_position + Vector3(1.5, 0, 0)
		p.mount(h)
		check(await until(func() -> bool: return c.behind and c._hop >= 1.0, 9.0), "you mount, and she gets up behind you")
		p.move_input = Vector2(0, -1)
		await wait(2.5)
		p.move_input = Vector2.ZERO
		check(v.global_position.distance_to(h.global_position) < 0.8 and v.body.position.y > 0.4, "she rides with you (%.2f m, %.2f up)" % [v.global_position.distance_to(h.global_position), v.body.position.y])
		p.dismount()
		await wait(1.0)
		check(not c.behind and far() < 6.0 and absf(v.body.position.y) < 0.1, "and gets down when you do (%.1f m)" % far())
	else:
		check(false, "a horse to ride")

	# --- In a fight ---
	await go(-352, 40)
	await wait(1.0)
	var feat: Node = world.features
	var wolf: Creature = feat.spawn_creature("blighted_wolf", p.global_position + Vector3(4, 0, 0), "test")
	wolf.health = 1e6
	wolf.threat = p
	wolf.state = Creature.State.CHASE
	wolf.timer = 60.0
	check(await until(func() -> bool: return c.fighting, 4.0), "a blighted wolf comes, and she knows it")
	await wait(2.5)
	var dw := v.global_position.distance_to(wolf.global_position)
	check(dw > 3.0 and far() < 11.0, "she keeps back (%.1f m from it, %.1f from you)" % [dw, far()])
	p.max_health = 100.0
	p.health = 30.0
	p.since_damage = 0.0
	check(await until(func() -> bool: return c._ring_t > 0.0, 5.0), "badly hurt, you find a green circle under your feet")
	var hp := p.health
	p.saver = Callable()
	wolf.global_position = p.global_position + Vector3(14, 0, 0)
	wolf.state = Creature.State.IDLE
	wolf.home = wolf.global_position
	await wait(1.5)
	check(p.health > hp + 3.0, "and your wounds close in it (%.0f, then %.0f)" % [hp, p.health])
	await until(func() -> bool: return c._ring_t <= 0.0, 12.0)
	p.saver = c.last_breath
	p.sick_t = 0.0
	c.cds.purify = 0.0
	c._busy = 0.0
	p.take_damage(1.0, wolf.global_position, false, "blight")
	check(p.sick_t > 5.0, "blight gets into a wound")
	check(await until(func() -> bool: return p.sick_t <= 0.0, 4.0), "and she takes it out")
	p.health = 4.0
	p.take_damage(60.0, wolf.global_position)
	check(not p.dead and p.health > 20.0, "the blow that would have killed you does not (%.0f left)" % p.health)
	p.health = 4.0
	p.dodge_t = -1.0
	p.take_damage(60.0, wolf.global_position)
	check(p.dead, "but not twice")
	wolf.queue_free()
	await until(func() -> bool: return not p.dead, 20.0)
	await wait(1.0)

	# --- Herbs, and a rest ---
	var st: GameState = world.state
	var had := st.count("potion")
	st.add_item("wild_herbs", 2)
	world.sky.skip_to(7.0)
	check(st.count("potion") == had + 1 and st.count("wild_herbs") == 0, "two bunches of yarrow and a night's rest make a draught")

	# --- Saved, loaded, sent home ---
	world.save_game()
	world._load_slot(SaveGame.latest_slot())
	await wait(2.0)
	check(Companion.with_you() and far() < 45.0, "after a load she is still with you (%.0f m)" % far())
	c.leave()
	await wait(1.5)
	check(not Companion.with_you() and not v.driver.is_valid() and world.expansion.farm.place_of.elara != "away", "sent home, she goes: %s" % world.expansion.farm.place_of.elara)
	world.save_game()
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
