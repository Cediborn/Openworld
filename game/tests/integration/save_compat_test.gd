extends SceneTree
## Old-save test (run: godot --headless --path game -s res://tests/integration/save_compat_test.gd -- <slot id>).
## Loads a save written by an earlier build (made by hand with that build) and
## checks that nothing was lost: where you were, coins, Mira Vale's friendship,
## the people you'd met, and that the Pit and the map still work with it.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("SKIP no slot given")
		quit(0)
		return
	var raw := SaveGame.load_save(args[0])
	check(not raw.is_empty(), "the old save reads")
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	w._load_slot(args[0])
	for i in 20:
		await physics_frame
	var p: Array = raw.player
	check(w.player.global_position.distance_to(Vector3(p[0], p[1], p[2])) < 1.5, "you are where you saved (the Brickton Arms)")
	check(w.state.coins == int(raw.progress.coins), "coins kept (%d)" % w.state.coins)
	var mira = w.expansion.mira
	check(mira.stage() == "friend" and mira.affection() == 40, "Mira Vale's friendship kept (%s, %d)" % [mira.stage(), mira.affection()])
	w.journal.open_journal("people")
	await process_frame
	check(w.journal.list_ids.has("mira_vale"), "Mira Vale is still among the people you know")
	w.journal.close_journal()
	var gao: Villager = w.story.by_id.get("pit_gao")
	var menu: Dictionary = FightClub.instance.menu(gao)
	check(menu.has("choices"), "Master Gao talks as before")
	check(w.journal.search_map("mira")[0].name == "Mira Vale", "the map finds her in this save")
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
