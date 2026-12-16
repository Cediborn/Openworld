extends SceneTree
## On-screen controls test, in the running game with real touch events
## (run: godot --headless --path game -s res://tests/integration/touch_controls_test.gd -- --mobile).
## In every situation (on foot, shotgun, talking, saddle, climbing, water, boat,
## the Pit's ring) the right buttons are on screen, apart from each other and
## from the HUD, big enough for a thumb, and do what they show; places without a
## button do nothing; nothing sticks after a pause. Ends with the PC keys.
## With a screen and `--shots=<folder>/<prefix>` it also photographs each one.

var world: Node
var p: Player
var tc: TouchControls
var fails := 0
var shots := ""


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func wait(secs: float) -> void:
	await create_timer(secs).timeout


func shot(name: String) -> void:
	if shots == "" or DisplayServer.get_name() == "headless":
		return
	await wait(0.35)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s_%s.jpg" % [shots, name], 0.92)


func touch(at: Vector2, down: bool, finger := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func drag(at: Vector2, finger := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = at
	root.push_input(e, true)


func spot(place: String) -> Vector2:
	var q: Array = TouchControls.PLACES[place]
	var s := tc.get_viewport_rect().size
	var u := s.y / 720.0
	return Vector2(s.x + q[0] * u, q[1] * u + (s.y if q[1] < 0 else 0.0))


func down(place: String, finger := 1) -> void:
	touch(spot(place), true, finger)


func up(place: String, finger := 1) -> void:
	touch(spot(place), false, finger)


func tap(place: String) -> void:
	down(place)
	await frames(2)
	up(place)


func key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	Input.parse_input_event(e)


func tap_key(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(1)


## Reads a conversation (or a discovery's description) to its end.
func end_talk() -> void:
	for i in 30:
		if not p.in_conversation:
			return
		if world.hud.has_choices():
			world.hud.choice_made.emit(1)
		else:
			world.hud.dialogue_advanced.emit()
		await frames(2)


## The buttons on screen are exactly these, big enough, whole, apart, and clear of the HUD.
func expect(name: String, want: Array) -> void:
	await frames(2)
	await wait(0.25)
	var have := tc.buttons.keys()
	have.sort()
	want.sort()
	check(have == want, "%s: shows %s" % [name, have if have == want else "%s, wanted %s" % [have, want]])
	var s := tc.get_viewport_rect().size
	var u := s.y / 720.0
	var bad := []
	var hud: Array = [["quest", world.hud.quest_box], ["messages", world.hud.toasts], ["prompt", world.hud.prompt], ["health", world.hud.bar_bg], ["stats", world.hud.stat_bg],
		["talk", world.hud.dialogue]]
	for k in have:
		var r: Rect2 = tc.buttons[k].rect
		if tc.buttons[k].shown < 1.0:
			bad.append("%s still fading" % k)
		# A 720-unit phone screen is about 68 mm high: 7 mm is 74 units.
		if r.size.x * TouchControls.REACH < 69.0 * u:
			bad.append("%s too small" % k)
		if r.position.x < s.x * 0.55 or r.position.y < 0 or r.end.x > s.x or r.end.y > s.y:
			bad.append("%s off its side of the screen" % k)
		for j in have:
			if j > k and r.get_center().distance_to(tc.buttons[j].rect.get_center()) < (r.size.x + tc.buttons[j].rect.size.x) * 0.5 + 6.0 * u:
				bad.append("%s too close to %s" % [k, j])
		for h in hud:
			if h[1].is_visible_in_tree() and h[1].get_global_rect().grow(-2).intersects(r):
				bad.append("%s covers the %s" % [k, h[0]])
	if world.hud.toasts.get_global_rect().end.y > tc.stick_center.y - TouchControls.STICK_R * u and tc._mode != "still":
		bad.append("messages run into the stick")
	check(bad.is_empty(), "%s: sizes, spacing and HUD %s" % [name, "clear" if bad.is_empty() else str(bad)])
	await shot(name.replace(" ", "_"))


func _init() -> void:
	SaveGame.save_dir = "user://test_touch_saves"
	SaveGame.legacy_path = "user://test_touch_none.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(2400, 1080)   # a landscape phone
	world._new_game("Touch test")
	p = world.player
	tc = world.touch_controls
	check(tc != null, "phones get on-screen controls")
	root.scaling_3d_scale = 0.5
	await frames(20)
	world.hud.toast("+50 coins", "coins")
	world.hud.toast("Quest updated", "quest")

	# --- On foot ---
	var foot := ["main", "left", "guard", "evade", "upper", "corner", "pause", "journal", "belt_1", "belt_3"]
	var gun_too := p.gun.owned()
	if gun_too:
		foot.append("belt_2")
	await expect("on foot", foot.duplicate())
	await tap("main")
	check(p.swing >= 0, "the sword strikes")
	await wait(1.4)
	p._end_swing()
	await tap("left")
	check(p.swing >= 0 and p.move.get("kind", "") == "heavy", "the heavy strike is heavy (%s)" % p.move.get("kind", ""))
	await wait(1.8)
	p._end_swing()
	down("guard")
	await frames(4)
	check(p.blocking, "holding the shield guards")
	await shot("guarding")
	up("guard")
	await frames(3)
	check(not p.blocking, "and letting go drops it")
	await tap("evade")
	check(p.dodge_t >= 0.0, "the roll rolls")
	await wait(1.0)
	var y := p.global_position.y
	down("upper")
	var top := y
	for i in 40:
		await physics_frame
		top = maxf(top, p.global_position.y)
	up("upper")
	check(top > y + 0.2, "jump jumps (%.1f m)" % (top - y))
	await wait(0.6)
	await tap("corner")
	check(p.sprint_held and tc.state_of("sprint") == "on", "sprint switches on, and shows it")
	await tap("corner")
	check(not p.sprint_held, "and off")
	# The old dead red button: the healing draught.
	var said := []
	p.said.connect(func(t: String) -> void: said.append(t))
	p.health = p.max_health
	var had: int = world.state.healing_left()
	check(had > 0 and tc.badge_of(tc.buttons["belt_1"]) == str(had) and tc.state_of("potion") == "off", "the draught shows how many you carry (%d) and is dimmed in full health" % had)
	await tap("belt_1")
	await frames(2)
	check(world.state.healing_left() == had and said.size() == 1, "in full health it keeps, and says so %s" % str(said))
	p.health = 25.0
	p.since_damage = 0.0
	check(tc.state_of("potion") == "call", "badly hurt, it calls for you")
	await shot("hurt")
	await tap("belt_1")
	await wait(1.4)
	check(world.state.healing_left() == had - 1 and p.health > 60.0, "and one draught heals (%.0f)" % p.health)
	var whistles := [0]
	p.whistled.connect(func() -> void: whistles[0] += 1)
	await tap("belt_3")
	await frames(2)
	check(whistles[0] == 1, "the horse button whistles")

	# The stick, and a pause with the thumb still on it.
	var at: Vector2 = tc.stick_center
	touch(at, true, 0)
	drag(at + Vector2(0, -200), 0)
	await frames(10)
	check(p.move_input.y < -0.95 and Vector2(p.velocity.x, p.velocity.z).length() > 1.0, "the stick walks you")
	await tap("pause")
	await frames(2)
	check(paused and world.menu.showing == "pause", "pause pauses")
	world._resume()
	await wait(0.6)
	check(p.move_input == Vector2.ZERO and Vector2(p.velocity.x, p.velocity.z).length() < 0.3, "back from it you stand still: nothing sticks")
	touch(Vector2(300, 300), true, 0)
	drag(Vector2(300, 260), 0)
	check(tc.stick_center == Vector2(300, 300) and p.move_input.y < 0.0 and p.move_input.length() < 0.99, "away from its ring the stick comes to your thumb")
	touch(Vector2(300, 260), false, 0)
	var yaw := p.yaw
	var mid := tc.get_viewport_rect().size.x * 0.5
	touch(Vector2(mid, 300), true, 3)
	var dr := InputEventScreenDrag.new()
	dr.index = 3
	dr.position = Vector2(mid + 60, 300)
	dr.relative = Vector2(60, 0)
	root.push_input(dr, true)
	await frames(2)
	check(absf(p.yaw - yaw) > 0.05, "dragging the right side looks round")
	touch(dr.position, false, 3)
	await tap("journal")
	await frames(2)
	check(world.journal.visible and paused, "the journal opens")
	world.journal.close_journal()
	await frames(2)

	# --- Shotgun ---
	if gun_too:
		await tap("belt_2")
		await wait(0.5)
		check(p.gun.drawn, "the shotgun comes out")
		p.gun.shells = 5
		var gun := foot.duplicate()
		gun.erase("guard")
		await expect("shotgun", gun)
		check(tc.buttons["main"].icon == "fire" and tc.badge_of(tc.buttons["main"]) == "5", "the big button fires, and counts shells")
		await tap("main")
		await frames(2)
		check(p.gun.shells == 4 and p.swing < 0, "and it does (4 left, no sword)")
		await wait(1.2)
		await tap("left")
		await wait(2.5)
		check(p.gun.shells >= 5, "the button beside it loads (%d)" % p.gun.shells)
		await tap("belt_2")
		await wait(0.5)
		check(not p.gun.drawn, "put away again")

	# --- Talking ---
	world.story._start_dialogue(world.story.by_id["elder"])
	await expect("talking", ["pause"])
	await tap("main")
	await frames(2)
	check(p.swing < 0, "no sword swings behind the conversation")
	await end_talk()
	check(not p.in_conversation, "the conversation ends")
	await expect("after talking", foot.duplicate())

	# --- The saddle ---
	var h: Horse = world.stable.horses[0]
	p.mount(h)
	await expect("riding", ["upper", "corner", "belt_1", "pause", "journal"])
	await tap("corner")
	touch(tc.stick_center, true, 0)
	drag(tc.stick_center + Vector2(0, -200), 0)
	await wait(1.5)
	check(p.sprint_held and p.ride_speed > 6.0, "gallop gallops (%.1f m/s)" % p.ride_speed)
	touch(tc.stick_center, false, 0)
	await tap("corner")
	p.dismount()
	await wait(0.5)

	# --- Climbing: the two buttons it needs, both drawn and both working ---
	p.climbing = true
	p.touch_labels = {"dodge": "LET GO"}
	tc._sync()
	var climb := tc.buttons.keys()
	climb.sort()
	check(climb == ["belt_1", "evade", "journal", "pause", "upper"] and tc.buttons["evade"].caption == "LET GO", "climbing: leap and let go are on screen %s" % str(climb))
	p.climbing = false
	p.touch_labels = {}

	# --- A boat on Lantern Bay ---
	var fi = world.expansion.fishing
	world.state.add_coins(100)
	p.global_position = world.story.by_id["bay_boatman"].global_position + Vector3(0.8, 0.3, 0)
	await wait(0.8)
	await end_talk()   # arriving at the pier describes it
	fi.rent_boat()
	fi.boat.board()
	await expect("boat", ["main", "evade", "corner", "pause"])
	check(tc.buttons["corner"].caption == "ROW HARD" and tc.buttons["evade"].caption == "GET OUT", "fish, row hard and get out, by name")
	var potions: int = world.state.healing_left()
	p.health = 50.0
	await tap("belt_1")
	await tap("guard")
	await tap("corner")
	check(p.sprint_held, "rowing hard works")
	await tap("corner")
	p.dodge_pressed = true
	await wait(0.5)
	check(p.controller == null, "out of the boat")
	await frames(5)
	check(world.state.healing_left() == potions and not p.blocking, "places with no button did nothing, then or now")
	await wait(0.3)

	# --- The water ---
	p.swim_state = "swim"
	tc._sync()
	var swim := tc.buttons.keys()
	swim.sort()
	check(swim == ["belt_1", "corner", "evade", "journal", "pause", "upper"] and tc.buttons["evade"].icon == "dive" and tc.buttons["upper"].icon == "surface", "swimming: dive, up, fast %s" % str(swim))
	p.swim_state = "dry"

	# --- The Pit ---
	var club: FightClub = FightClub.instance
	p.global_position = club.ring_world() + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	p.health = p.max_health
	await frames(10)
	tc._set_sprint(true)
	if gun_too:
		p.gun.set_drawn(true)
	club.start_match(club.next_fighter(), 0)
	var ring := ["main", "left", "guard", "evade", "upper", "pause"]
	await expect("ring", ring.duplicate())   # nobody touched the screen: they change by themselves
	check(not p.sprint_held and not p.gun.drawn and not world.hud.quest_box.visible and not world.hud.marker.visible, "the sprint, the shotgun and the quest wait outside the ropes")
	check(world.hud.prompt.visible == false, "nobody asks to talk in the middle of a fight")
	await wait(3.2)
	var before: int = world.state.healing_left()
	p.health = 60.0
	for k in ["belt_1", "belt_2", "belt_3", "journal"]:
		await tap(k)
	check(world.state.healing_left() == before and not world.journal.visible and not paused, "where the everyday buttons were, nothing happens")
	for e in [["main", "punch"], ["left", "heavy"], ["upper", "kick"]]:
		p.strike = ""
		p.strike_queued = ""
		p.stamina = p.max_stamina
		p.floored = false
		p._strike_chain = 0.0
		var ground := p.global_position.y
		await tap(e[0])
		var kicks: Array = p.brawl.player.kicks
		var punches: Array = p.brawl.player.punches
		var ok: bool = {"punch": p.strike in punches, "heavy": p.strike == str(p.brawl.player.heavy), "kick": p.strike in kicks}[e[1]]
		check(ok and p.global_position.y < ground + 0.15, "ring: %s throws a %s (%s)" % [e[0], e[1], p.strike])
		if e[1] == "kick":
			await shot("ring_kick")
		await wait(1.0)
	p.strike = ""
	p.floored = false
	down("guard")
	await frames(3)
	check(p.guarding, "ring: hold to guard")
	up("guard")
	await frames(3)
	check(not p.guarding, "and let go")
	p.stamina = p.max_stamina
	p.strike = ""
	await tap("evade")
	check(p.slip_t >= 0.0, "ring: dodge slips a punch")
	await wait(0.8)
	var g := p.global_position.y
	p.floored = false
	await tap_key(KEY_SPACE)
	await frames(5)
	check(p.global_position.y < g + 0.15, "no leaping over the ropes (PC too)")
	club.abandon()
	await expect("after the fight", foot.duplicate())
	check(p.body.sword_hip == null or p.body.sword_hip.visible, "your sword is back at your side")
	await tap("main")
	check(p.swing >= 0, "and it swings again")
	await wait(1.2)
	# Other phones and tablets: 16:9, 4:3.
	if DisplayServer.get_name() == "headless":
		for size in [Vector2i(1280, 720), Vector2i(1600, 1200)]:
			root.size = size
			await expect("on foot at %d x %d" % [size.x, size.y], foot.duplicate())
		root.size = Vector2i(2400, 1080)
	# Between the bouts of a tournament: no sword to swing, no buttons that lie.
	club._tour = {"round": 0, "bouts": [1, 2]}
	await frames(2)
	check(tc._mode == "still" and tc.buttons.keys() == ["pause"], "between tournament bouts the buttons step back")
	club._tour = {}
	p.dead = true
	await frames(2)
	check(tc.buttons.keys() == ["pause"], "defeated: only pause")
	p.dead = false
	await wait(0.3)

	# --- PC keys still do what they did ---
	p.global_position = Vector3(0, world.data.height(0, 40) + 0.3, 40)
	p.health = p.max_health
	await wait(0.6)
	p._end_swing()
	await tap_key(KEY_A)
	check(p.swing >= 0 and p.move.get("kind", "") != "heavy", "A strikes")
	await wait(1.3)
	p._end_swing()
	await tap_key(KEY_X)
	check(p.swing >= 0 and p.move.get("kind", "") == "heavy", "X strikes hard")
	await wait(1.8)
	p._end_swing()
	key(KEY_D, true)
	await frames(4)
	check(p.blocking, "D guards")
	key(KEY_D, false)
	await frames(3)
	await tap_key(KEY_Q)
	check(p.dodge_t >= 0.0, "Q rolls")
	await wait(1.0)
	p.health = 40.0
	p.since_damage = 0.0
	before = world.state.healing_left()
	await tap_key(KEY_H)
	check(world.state.healing_left() == before - 1, "H drinks")
	key(KEY_UP, true)
	await wait(0.4)
	check(Vector2(p.velocity.x, p.velocity.z).length() > 1.0, "the arrows walk")
	key(KEY_UP, false)
	if gun_too:
		await tap_key(KEY_G)
		await wait(0.4)
		check(p.gun.drawn, "G draws the shotgun")
		await tap_key(KEY_G)
		await wait(0.4)
	await tap_key(KEY_ESCAPE)
	await frames(2)
	check(paused and world.menu.showing == "pause", "Esc pauses")
	await shot("pause")
	for f in DirAccess.get_files_at(SaveGame.save_dir):
		DirAccess.remove_absolute(SaveGame.save_dir + "/" + f)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
