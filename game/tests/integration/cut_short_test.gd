extends "res://tests/integration/act_base.gd"
## What you are in the middle of ends with the adventure you leave (another one loaded, or the title
## and a new game) and when you fall: the words close, the scene is cut, and a boat, a rod or a
## contest lets go of you. Nothing that would have come of it happens, least of all in the other
## adventure, and you can move. Nor can you travel over the map while somebody is talking to you.
## Run: godot --headless --path game -s res://tests/integration/cut_short_test.gd [-- only=chest]

var first := ""
var second := ""


func _init() -> void:
	await begin("first")
	first = world.current_slot
	world.save_game()
	world._new_game("second", {"origin": "western_crowns", "class": "hunter", "sex": "female", "name": "Wren"})
	await wait(0.6)
	second = world.current_slot
	check(first != second, "two adventures")
	var parts := {"talk": _somebody_talks, "scene": _a_scene_plays, "shard": _the_shard, "boat": _boat_rod_and_mug, "title": _title_and_a_new_game,
		"asked": _you_fall_asked, "chest": _you_fall_over_a_chest, "held": _you_fall_in_a_scene, "hand": _you_fall_at_the_shard}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			for k: String in parts.keys():
				if k != a.trim_prefix("only="):
					parts.erase(k)
	for k: String in parts:
		await parts[k].call()
	finish()


## Off to the other adventure, by way of the pause menu.
func _load(slot: String) -> void:
	world._pause()
	await wait(0.2)
	world._load_slot(slot)
	await wait(0.6)


## Nothing on the screen, nobody talking, your own eyes, and you can walk.
func _free(when: String) -> void:
	check(not story.in_dialogue() and not world.hud.dialogue.visible, "%s: nobody's words are left on the screen" % when)
	check(not p.in_conversation and p.controller == null, "%s: you can move" % when)
	check(p.camera.current, "%s: you see through your own eyes" % when)


## Is there anything with these words to be seen on the screen?
func _seen(words: String) -> bool:
	var h: Hud = world.hud
	for l: Label in [h.subtitle, h.banner, h.notice]:
		if words in l.text and l.modulate.a > 0.01:
			return true
	return h.toasts.get_children().any(func(t: Node) -> bool: return not t.is_queued_for_deletion() and words in (t.get_child(1) as Label).text)


## Somebody's words with two answers, that would leave a mark if they were answered or heard out.
func _words(v: Villager) -> void:
	st.flags.erase("cut:answered")
	st.flags.erase("cut:heard_out")
	story.open({"speaker": v.display_name, "lines": ["Will you do it?"], "choices": ["Yes", "No"], "on_choice": func(_i: int) -> Dictionary:
		st.set_flag("cut:answered")
		return {},
		"on_end": func() -> void: st.set_flag("cut:heard_out")}, v)


func _nothing_agreed() -> bool:
	return not st.has_flag("cut:answered") and not st.has_flag("cut:heard_out")


## A scene that holds you still and looks at you from outside; lines: what is said in it.
func _hold(lines: Array) -> void:
	st.flags.erase("cut:went_on")
	act.play("try", func(t: int) -> void:
		p.in_conversation = true
		act.cam.shot(p.global_position + Vector3(3, 2, 3), p.global_position + Vector3.UP, 0.2, 40.0)
		if not lines.is_empty() and not await act.talk(t, lines):
			return
		if not await act.wait(t, 1.0 if not lines.is_empty() else 60.0):
			return
		st.set_flag("cut:went_on"))
	await wait(0.6)


func _somebody_talks() -> void:
	print("--- Another adventure loaded while somebody talks")
	var v: Villager = story.by_id["elder"]
	await go(v.global_position + Vector3(1.4, 0, 0))
	check(world.expansion.travel_block() == "", "you may travel (%s)" % world.expansion.travel_block())
	_words(v)
	await wait(0.4)
	check(story.in_dialogue() and p.in_conversation and world.hud.has_choices(), "he waits for an answer")
	check(world.expansion.travel_block() != "", "no travelling over the map while he does")
	world.hud.say("Tobin", "Left over.", 7.0)
	world.hud.show_banner("Left over", "")
	world.hud.show_notice("Left over.")
	world.hud.toast("Left over")
	await _load(first)
	_free("in the other adventure")
	check(not _seen("Left over"), "nor anything that was called out or announced")
	world.hud.choice_made.emit(0)      # a finger that was still on the answer
	story._advance()
	await wait(0.3)
	check(_nothing_agreed(), "and nothing comes of them there")


func _a_scene_plays() -> void:
	print("--- Another adventure loaded in the middle of a scene")
	await _hold(["One.", "Two."])
	check(act.scene == "try" and story.in_dialogue(), "a scene is being played")
	await _load(second)
	check(act.scene == "", "it is over")
	_free("in the other adventure")
	story._advance()
	story._advance()
	await wait(1.6)
	check(not st.has_flag("cut:went_on"), "and it does not go on there")


## The Stone Hart, on the ground with the last shard in its brow, and you in front of it.
func _the_hart_down() -> bool:
	var ring := HartRing.instance
	RegionStore.put("western_crowns", "ring.free", false)
	RegionStore.put("western_crowns", "ring.stage", 0)
	st.flags.erase("hart_free")
	st.flags.erase("boss:stone_hart")
	ring.stream_out()
	await go(ring.middle + Vector3(6, 0, 6))
	if not await until(func() -> bool: return ring.is_streamed_in() and is_instance_valid(ring.hart), 20.0):
		check(false, "the Hart is there")
		return false
	ring.hart.wake()
	for k: String in ["leg", "shoulder", "neck"]:
		ring.hart.hit_crystal(ring.hart.crystals[k], 9999.0)
	await wait(0.6)
	var at := ring.hart.shard_node().global_position + Vector3(2.0, 0, 0)
	p.global_position = Vector3(at.x, world.data.height(at.x, at.z), at.z)
	check(ring.hart.mode == "fallen", "the Hart is down (%s)" % ring.hart.mode)
	return true


func _the_shard() -> void:
	print("--- Another adventure loaded with your hand on the shard")
	var ring := HartRing.instance
	if not await _the_hart_down():
		return
	ring.pull_shard()
	await wait(1.0)
	check(p.in_conversation and not st.has_flag("hart_free"), "you have hold of it")
	var to: String = first if world.current_slot == second else second
	var back: String = world.current_slot
	var data: Dictionary = SaveGame.load_save(to)
	data.progress.flags.erase("hart_free")
	data.progress.flags.erase("boss:stone_hart")
	SaveGame.save(to, data)
	await _load(to)
	RegionStore.put("western_crowns", "ring.free", false)
	await wait(6.0)
	check(not st.has_flag("hart_free") and not st.has_flag("boss:stone_hart") and not HartRing.is_free(), "it is not free in the other adventure")
	_free("in the other adventure")
	print("--- And once the shard is out")
	await _load(back)
	if not await _the_hart_down():
		return
	var coins: int = st.coins
	ring.pull_shard()
	check(await until(func() -> bool: return st.has_flag("hart_free"), 9.0) and st.coins == coins, "it is out, and the scene still goes on")
	await _load(to)
	check(st.coins != coins + int(ring.cfg.coins) or not HartRing.is_free(), "nobody is thanked for it in the other adventure")
	_free("in the other adventure")
	await _load(back)
	check(HartRing.is_free() and st.has_flag("hart_free"), "back again, the Hart is free")
	await go(ring.middle + Vector3(9, 0, 9))
	check(await until(func() -> bool: return st.coins == coins + int(ring.cfg.coins), 12.0) and st.count("starsteel") >= 1, "and what it is worth is yours (%d coins, then %d)" % [coins, st.coins])
	ring.stream_out()
	check(await until(func() -> bool: return ring.is_streamed_in() and is_instance_valid(ring.hart), 12.0), "(you go and come back)")
	await wait(0.4)
	check(st.coins == coins + int(ring.cfg.coins) and ring.standing() == 9, "once, and all its stones stand (%d)" % ring.standing())


func _boat_rod_and_mug() -> void:
	print("--- Another adventure loaded from a boat, a rod and a mug")
	var fi: Fishing = world.expansion.fishing
	var land := fi.landing
	st.add_coins(100)
	fi.rent_boat()
	var moored := fi.boat.global_position
	await go(Vector3(land.x + 3.0, -2.6, land.z))
	fi.boat.board()
	fi.boat.global_position += Vector3(4, 0, 6)
	await wait(0.4)
	check(p.controller == fi.boat, "you sit in a boat")
	await _load(first if world.current_slot == second else second)
	var spot: Array = SaveGame.load_save(world.current_slot).player
	check(Vector2(p.global_position.x - spot[0], p.global_position.z - spot[2]).length() < 3.0, "you are where the other adventure left you")
	_free("on your own feet")
	check(fi.boat.global_position.distance_to(moored) < 0.5 and fi.boat._board.enabled and fi.boat.body.collision_layer == 1, "the boat is at its mooring again")
	st.add_item("fishing_rod")
	await go(Vector3(land.x + 3.0, -2.6, land.z - 2.5))
	p.body.rotation.y = PI * 0.5
	await wait(0.5)
	fi.start()
	await wait(0.4)
	check(p.controller == fi and p.body.held_kind == "rod", "you fish")
	await _load(first if world.current_slot == second else second)
	_free("without a rod")
	check(fi.phase == "" and p.body.held_kind == "", "and it is out of your hands")
	var wins := int(st.flags.get("drink_wins", 0))
	var g: Node = world.expansion.tavern.start_contest(Tavern.REGULARS[0])
	await wait(0.6)
	check(p.controller == g and p.body.held_kind == "mug", "you drink")
	await _load(first if world.current_slot == second else second)
	_free("without a mug")
	check(not is_instance_valid(g) and int(st.flags.get("drink_wins", 0)) <= wins, "and nobody has won")


func _title_and_a_new_game() -> void:
	print("--- The title, and a new game, while somebody talks")
	_words(story.by_id["smith"])
	await wait(0.4)
	world._pause()
	world._save_and_quit()
	await wait(0.4)
	world._new_game("third", {"origin": "western_crowns", "class": "knight", "sex": "male", "name": "Rowan"})
	await wait(0.6)
	_free("in the new game")
	story._choose(0)
	story._advance()
	await wait(0.3)
	check(_nothing_agreed(), "and nothing comes of them there")


## More than anybody can take.
func _strike() -> void:
	hale = false
	p.saver = Callable()
	p.dodge_t = -1.0
	p.health = 1.0
	p.take_damage(1e5, p.global_position + Vector3(1, 0, 0))


func _fall() -> void:
	_strike()
	check(p.dead, "you fall")
	await wait(0.6)


func _wake(when: String) -> void:
	check(await until(func() -> bool: return not p.dead, 12.0), "and wake at home")
	hale = true
	await wait(0.6)
	_free(when)


func _you_fall_asked() -> void:
	print("--- You fall while somebody asks you something")
	_words(story.by_id["smith"])
	await wait(0.4)
	await _fall()
	check(not story.in_dialogue() and not world.hud.dialogue.visible, "nobody goes on talking to you")
	await _wake("after a question")
	check(_nothing_agreed(), "nothing was agreed")
	# An answer that is the end of you (a drop of blood, on an altar, with none to spare).
	story.open({"speaker": "", "lines": ["What will you give?"], "choices": ["Blood", "Nothing"], "on_choice": func(_i: int) -> Dictionary:
		_strike()
		return {"lines": ["A sting."]}})
	await wait(0.4)
	story._choose(0)
	check(p.dead and not story.in_dialogue(), "an answer can be the end of you, and then nothing more is said")
	await _wake("after that")


func _you_fall_over_a_chest() -> void:
	print("--- You fall over an open chest")
	st.flags.erase("cut:heard_out")
	story.open({"speaker": "", "lines": ["It is full of gold.", "And a letter."], "on_end": func() -> void: st.set_flag("cut:heard_out")})
	await wait(0.4)
	await _fall()
	await _wake("after a chest")
	check(st.has_flag("cut:heard_out"), "what was in it is yours")


func _you_fall_in_a_scene() -> void:
	print("--- You fall while a scene holds you still")
	await _hold([])
	check(p.in_conversation and not story.in_dialogue(), "it holds you, and nobody speaks")
	await _fall()
	check(act.scene == "", "the scene is over")
	await _wake("after a scene")


func _you_fall_at_the_shard() -> void:
	print("--- You fall with your hand on the shard")
	if not await _the_hart_down():
		return
	var ring := HartRing.instance
	ring.pull_shard()
	await wait(1.0)
	await _fall()
	await _wake("after the shard")
	check(not st.has_flag("hart_free") and not HartRing.is_free(), "the Hart is not free")
	await go(ring.middle + Vector3(6, 0, 6))
	check(await until(func() -> bool: return ring.is_streamed_in() and is_instance_valid(ring.hart) and ring.hart.mode == "fallen" and is_instance_valid(ring._prompt), 15.0), "it still lies there, and waits for your hand")
