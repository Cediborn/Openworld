extends SceneTree
## Pit combat test (run: godot --headless --path game -s res://tests/integration/fight_club_combat_test.gd).
## In the real ring (its room is turned 90 degrees inside the keep): the
## opponent faces the hero and his punches travel towards the hero; both keep
## a fighting distance; strikes cost stamina and an exhausted fighter hits
## softer; a strike right after a block or a slip is a counter; heavy hits
## stop time for a moment and shake the camera; the combat camera keeps both
## fighters in view; the phone layout has light, heavy, kick, block and dodge
## buttons clear of the middle of the screen.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.2)
	var club: FightClub = FightClub.instance
	var p: Player = world.player
	world.state.add_coins(500)
	check(absf(fposmod(club.global_rotation.y, PI)) > 0.3, "the Pit's room is turned in the world (%.0f deg)" % rad_to_deg(club.global_rotation.y))

	club.start_match(club.next_fighter(), 0)
	await wait(3.5)
	var o: Brawler = club.opponent
	check(o != null and o.state == "fight", "the fight is on")

	# --- Facing: sample a second and a half of real fighting. ---
	var worst := 1.0
	var worst_p := 1.0
	for i in 30:
		await wait(0.05)
		var to := flat(p.global_position - o.global_position).normalized()
		var fwd := flat(o.body.global_transform.basis.z).normalized()
		if o.state == "fight" and o.strike == "":
			worst = minf(worst, fwd.dot(to))
		var pf := flat(p.body.global_transform.basis.z).normalized()
		worst_p = minf(worst_p, pf.dot(-to))
	check(worst > 0.8, "the opponent faces the hero all the time (worst %.2f)" % worst)
	check(worst_p > 0.8, "the hero faces the opponent (worst %.2f)" % worst_p)

	# --- His punch travels at the hero. ---
	o.cfg.aggression = 0.0
	o.velocity = Vector3.ZERO
	var dir := flat(o.global_position - p.global_position).normalized()
	p.global_position = o.global_position - dir * 1.2
	await wait(0.4)
	var sk := o.body.skeleton
	var hand := sk.find_bone("LeftHand")
	o._throw("jab")
	var f0: Vector3 = sk.global_transform * sk.get_bone_global_pose(hand).origin
	var chest := p.global_position + Vector3(0, 1.3, 0)
	var f1 := f0
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 400:
		await process_frame
		var f: Vector3 = sk.global_transform * sk.get_bone_global_pose(hand).origin
		if f.distance_to(chest) < f1.distance_to(chest):
			f1 = f
	var closer := f0.distance_to(chest) - f1.distance_to(chest)
	var away := flat(f1 - f0).normalized().dot(flat(o.global_position - p.global_position).normalized())
	check(closer > 0.15 and away < 0.0, "his jab travels at the hero (%.2f m closer to the chest)" % closer)
	await wait(0.6)

	# --- Fighting distance: he doesn't stand inside you or wander off. ---
	o.cfg.aggression = 0.6
	var near := 9.0
	var far := 0.0
	for i in 40:
		await wait(0.05)
		var d := flat(p.global_position - o.global_position).length()
		near = minf(near, d)
		far = maxf(far, d)
	check(near > 0.75, "never closer than arm's length (%.2f m)" % near)
	check(far < 3.2, "never drifts out of the fight (%.2f m)" % far)

	# --- Stamina. ---
	check(p.stamina > 0.0 and p.max_stamina > 0.0, "the hero has stamina (%.0f)" % p.stamina)
	var st0 := p.stamina
	o.cfg.aggression = 0.0
	o.cfg.block = 0.0
	o.cfg.slip = 0.0
	p.attack_pressed = true
	await wait(0.1)
	check(p.stamina < st0, "a punch costs stamina (%.0f -> %.0f)" % [st0, p.stamina])
	await wait(1.5)
	check(p.stamina > st0 - 4.0, "and it comes back when you breathe")
	p.stamina = 0.0
	var dmg_tired := p.strike_damage("jab")
	p.stamina = p.max_stamina
	check(dmg_tired < p.strike_damage("jab") * 0.8, "an exhausted fighter hits softer (%.1f vs %.1f)" % [dmg_tired, p.strike_damage("jab")])
	check(o.stamina > 0.0, "so does the opponent: he has stamina too")

	# --- Counter: a strike just after blocking. ---
	p.block_held = true
	await wait(0.1)
	p.brawl_hit(6.0, o.global_position, "jab", false)
	check(p.counter_t > 0.0, "a blocked punch opens a counter window")
	p.block_held = false
	await wait(0.05)
	check(p.strike_damage("cross") > p.brawl.moves.cross.damage * 1.2, "a counter hits harder (%.1f)" % p.strike_damage("cross"))
	await wait(0.6)

	# --- Heavy hits: hit-stop and camera shake. ---
	club._on_player_landed(o, "uppercut", 15.0)
	check(Engine.time_scale < 0.5, "a heavy hit stops time for a moment (%.2f)" % Engine.time_scale)
	check(p.shake > 0.0, "and shakes the camera")
	await wait(0.4)
	check(is_equal_approx(Engine.time_scale, 1.0), "then time runs on")

	# --- Combat camera keeps both in view. ---
	var cam := p.camera
	var seen := 0
	for i in 20:
		await wait(0.05)
		if cam.is_position_in_frustum(o.global_position + Vector3(0, 1.2, 0)) and cam.is_position_in_frustum(p.global_position + Vector3(0, 1.2, 0)):
			seen += 1
	check(seen >= 18, "the combat camera keeps both fighters in view (%d/20)" % seen)

	# --- Phone layout for the ring. ---
	root.size = Vector2i(1600, 720)   # a landscape phone
	await wait(0.1)
	var tc := TouchControls.new()
	tc.player = p
	root.add_child(tc)
	tc._layout()
	var rects := {"light": tc.attack_btn, "heavy": tc.reload_btn, "kick": tc.gun_btn, "block": tc.block_btn, "dodge": tc.dodge_btn}
	var vs := tc.get_viewport_rect().size
	var ok := true
	var names := rects.keys()
	for i in names.size():
		var r: Rect2 = rects[names[i]]
		if r.get_center().x < vs.x * 0.55 or r.get_center().y < vs.y * 0.35:
			ok = false
			print("   %s sits in the middle of the screen: %s" % [names[i], r])
		for j in range(i + 1, names.size()):
			if r.grow(-4).intersects((rects[names[j]] as Rect2).grow(-4)):
				ok = false
				print("   %s overlaps %s" % [names[i], names[j]])
	check(ok, "in the ring the phone buttons (light, heavy, kick, block, dodge) sit bottom-right, apart")
	tc.queue_free()

	print("fight_club_combat_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
