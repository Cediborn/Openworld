extends SceneTree
## Pit stability test (run: godot --headless --path game -s res://tests/integration/pit_stability_test.gd [-- --mobile]).
## Replays the reported Android crash path: save at the Brickton Arms (the bar),
## load that checkpoint, walk to the Pit, talk to Master Gao through the real
## interact path, open and close the talk, step into the ring and out, repeat,
## go back to the title, load again. Fails if nodes, objects or memory keep
## growing (duplicated NPCs, leaked dialogue or match objects) or any step errors.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func stats(tag: String) -> Dictionary:
	var s := {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"villagers": world.story.villagers.size() if world.story else -1}
	print("STAT %-28s %s" % [tag, s])
	return s


## Talks to Gao the way a player does: stand in front of him, interact, read, pick.
func talk_to_gao(gao: Villager, pick_last: bool) -> void:
	var p: Player = world.player
	p.global_position = gao.global_position + gao.global_basis.z * 1.4 + Vector3(0, 0.2, 0)
	p.velocity = Vector3.ZERO
	var st: Story = world.story
	var guard0 := 0
	while st.focus != gao and guard0 < 120:   # rendered runs are slow: wait for the prompt
		await frames(5)
		guard0 += 1
	check(st.focus == gao, "Gao is in focus (prompt '%s')" % world.hud.prompt.text)
	st.interact()
	await frames(5)
	check(world.hud.dialogue.visible, "Gao's talk opens")
	var guard := 0
	while st.line_i >= 0 and not world.hud.has_choices() and guard < 10:
		st._advance()
		await frames(2)
		guard += 1
	check(world.hud.has_choices(), "Gao offers choices")
	var n := 0
	for b: Button in world.hud.choice_buttons:
		n += 1 if b.visible else 0
	world.hud.choice_made.emit(n - 1 if pick_last else 0)
	await frames(5)
	guard = 0
	while st.line_i >= 0 and guard < 10:
		if world.hud.has_choices():
			world.hud.choice_made.emit(0)   # "Fight" when a match is offered
		else:
			st._advance()
		await frames(3)
		guard += 1
	check(st.line_i < 0 and not world.hud.dialogue.visible, "the talk closes")


func gao_lib() -> AnimationLibrary:
	var g: Villager = world.story.by_id.get("pit_gao")
	if g == null:
		return null
	g.body.wake()   # far from you he has no body to look at
	return g.body.anim.get_animation_library("")


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted in %d ms" % (Time.get_ticks_msec() - t0))
	var boot := stats("boot")
	# Phones kill apps around 1-1.5 GB; each person once carried ~12 MB of private animations.
	# The PC run (twice the villagers, full grass, every tree) has more headroom: the 2 km
	# world's maps and ground collision added ~45 MB there (~20 MB with phone settings).
	var phone := "--mobile" in OS.get_cmdline_user_args()
	# 24 Dec 2026: 560 MB on a phone, 675 on a PC (it was 780 and 865). The limit is kept just above
	# that, so that what is added is noticed; raise it on purpose for a new realm, never past 800.
	# 26 Dec 2026: 641 and 782 with the realm of act 3 (its trees 10, the Bearer 15, the rest shared out).
	var limit := 660.0 if phone else 800.0
	check(boot.mem_mb < limit, "the world fits in %s memory (%.0f MB, limit %.0f)" % ["phone" if phone else "PC", boot.mem_mb, limit])
	# Graphics presets: a preset sets its values, never the sound volume ("effects").
	var low := Quality.resolve_preset({"graphics_preset": "low", "effects": 0.9, "shadows": "high"}, true, true)
	check(low.shadows == "low" and low.fx_level == "low" and is_equal_approx(float(low.effects), 0.9), "the Low preset applies and keeps the volume")
	var mine := Quality.resolve_preset({"graphics_preset": "custom", "effects": 0.5, "shadows": "high"}, false, false)
	check(mine.shadows == "high" and mine.fx_level == "high", "Custom keeps your own choices")
	check(Quality.auto_preset(false, false) == "high" and Quality.auto_preset(false, true) == "medium", "Auto: High with a graphics card, Medium on laptop graphics")
	check(ExplorerBody._library != null and world.player.body.anim.get_animation_library("") == gao_lib(), "every person shares one animation library")
	world._new_game("Pit test")
	await frames(10)
	var club: FightClub = FightClub.instance
	var gao: Villager = world.story.by_id.get("pit_gao")
	check(club != null and gao != null, "the Pit and Master Gao exist")
	if club == null or gao == null:
		quit(1)
		return
	world.state.add_coins(500)
	# The bar checkpoint: the Brickton Arms' front door, saved and loaded back.
	var bar: Vector3 = Villager.places.get("tavern", Vector3.ZERO)
	world.player.respawn(bar + Vector3(0, world.data.height(bar.x, bar.z) + 0.3, 0))
	await frames(10)
	world.save_game()
	var slot: String = world.current_slot
	world._load_slot(slot)
	await frames(30)
	check(world.player.global_position.distance_to(bar) < 6.0, "loaded at the bar checkpoint")
	var base := stats("loaded at the bar")
	var villagers0: int = base.villagers
	for round in 4:
		await talk_to_gao(gao, true)          # "Not tonight": open and close only
		await talk_to_gao(gao, false)         # fight the next man on the ladder
		await frames(30)
		check(FightClub.match_on, "round %d: the match starts" % round)
		await create_timer(2.0).timeout
		club.abandon()
		await frames(30)
		check(not FightClub.match_on and world.player.brawl.is_empty(), "round %d: leaving the ring ends it cleanly" % round)
		stats("after round %d" % round)
	# Back to the title and load the same save again (the reported reopen).
	world._pause()
	await frames(5)
	world._load_slot(slot)
	await frames(30)
	await talk_to_gao(gao, true)
	var end := stats("reloaded and talked again")
	check(end.villagers == villagers0, "no NPC is spawned twice (%d -> %d)" % [villagers0, end.villagers])
	check(end.nodes - base.nodes < 400, "nodes stay flat (%d -> %d)" % [base.nodes, end.nodes])
	check(end.orphans - base.orphans < 50, "no orphaned nodes pile up (%d -> %d)" % [base.orphans, end.orphans])
	check(end.mem_mb - base.mem_mb < 40.0, "memory stays flat (%.1f -> %.1f MB)" % [base.mem_mb, end.mem_mb])
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
