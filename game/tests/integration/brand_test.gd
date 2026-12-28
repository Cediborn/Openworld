extends SceneTree
## Identity test (run: godot --headless --path game -s res://tests/integration/brand_test.gd).
## The game is NAMAROTH wherever a player can see it, the rename did not move
## anyone's saves or change the app's id, the loading screen knows every loading
## step, the intro ends on the title screen and can be skipped, credits open and close.

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _press(key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	root.push_input(e)


func _init() -> void:
	SaveGame.save_dir = "user://test_brand_saves"
	SaveGame.legacy_path = "user://test_brand_none.json"
	_clean()

	# Names and ids.
	check(ProjectSettings.get_setting("application/config/name") == Brand.NAME, "the window and app are called %s" % Brand.NAME)
	check(OS.get_user_data_dir().ends_with("godot/app_userdata/Openworld"), "saves stay in the folder they were always in (%s)" % OS.get_user_data_dir())
	var ex := ConfigFile.new()
	check(ex.load("res://export_presets.cfg") == OK, "export settings read")
	check(ex.get_value("preset.1.options", "package/unique_name") == "com.cediborn.openworld2", "the Android app id is unchanged, so it updates in place")
	check(ex.get_value("preset.1.options", "package/name") == Brand.NAME and ex.get_value("preset.0.options", "application/product_name") == Brand.NAME, "both apps carry the name")
	for k in ["preset.0.options|application/icon", "preset.1.options|launcher_icons/main_192x192", "preset.1.options|launcher_icons/adaptive_foreground_432x432",
			"preset.1.options|launcher_icons/adaptive_background_432x432", "preset.1.options|launcher_icons/adaptive_monochrome_432x432"]:
		check(FileAccess.file_exists(ex.get_value(k.get_slice("|", 0), k.get_slice("|", 1), "")), "icon exists: " + k.get_slice("/", 1))
	var old := []
	for dir in ["res://scripts", "res://data"]:
		for f in DirAccess.get_files_at(dir):
			if f.get_extension() in ["gd", "json"] and FileAccess.get_file_as_string(dir + "/" + f).to_lower().contains("openworld"):
				old.append(f)
	check(old.is_empty(), "the old name is gone from scripts and data %s" % str(old))

	# Loading: every step the world marks has its share of the bar.
	var w = load("res://main.tscn").instantiate()
	var steps := RegEx.create_from_string("_(?:step|mark)\\(\"([^\"]+)\"\\)")
	var unknown := []
	for m in steps.search_all(FileAccess.get_file_as_string("res://scripts/world.gd")):
		if m.get_string(1) != "done" and not w.STEPS.has(m.get_string(1)):
			unknown.append(m.get_string(1))
	check(unknown.is_empty(), "the loading bar knows every step %s" % str(unknown))
	root.add_child(w)
	var seen := 0.0
	var back := false
	while w.opening == null:   # _ready runs a frame later
		await process_frame
	while not w.booted:
		back = back or w.opening.progress < seen
		seen = w.opening.progress
		await process_frame
	check(seen > 0.85 and not back, "progress only goes forward, to the end (%.2f)" % seen)

	# Intro: over the title screen, skipped with a key that does nothing else.
	await process_frame
	var o: Opening = w.opening
	check(o.playing and w.menu.showing == "title" and w.in_title and paused, "the intro plays over the title screen")
	check(w.menu.title_logo.modulate.a == 0.0, "the title's own logo waits for it")
	_press(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(not is_instance_valid(o) and w.menu.showing == "title" and paused, "any key skips to the title screen")
	check(w.menu.title_logo.modulate.a == 1.0, "where the name is in its place")

	# Left alone, it ends there by itself.
	o = Opening.new()
	w.add_child(o)
	o.play(w.menu.title_logo, true)
	var t := 0.0
	while is_instance_valid(o) and not o.is_queued_for_deletion() and t < 30.0:
		o._tween.custom_step(0.1)
		t += 0.1
	await process_frame
	check(t > 8.0 and t < 25.0 and not is_instance_valid(o) and w.menu.title_logo.modulate.a == 1.0, "left alone, the long one ends on the title screen too (%.1f s)" % t)
	UiTheme.reduced_motion = true
	o = Opening.new()
	w.add_child(o)
	o.play(w.menu.title_logo, false)
	check(o.is_queued_for_deletion(), "reduced motion goes straight to the title screen")
	UiTheme.reduced_motion = false

	# Credits.
	w.menu._show("credits")
	check(w.menu.credits_box.visible and not w.menu.title_box.visible, "credits open")
	_press(KEY_ESCAPE)
	await process_frame
	check(w.menu.title_box.visible and w.menu.credits_box == null, "Esc goes back to the title, and the credits are put away")
	w.menu._open_settings("title")
	check(w.menu.settings_box.visible and w.menu.settings_box.get_index() < w.menu.confirm_box.get_index() and w.menu.apply_btn.disabled, "the settings open, under any question they may ask")
	_press(KEY_ESCAPE)
	await process_frame
	check(w.menu.title_box.visible and w.menu.settings_box == null and w.menu.title_logo.get_child(1).texture != null, "and are put away when you go back")
	w.menu._open_settings("title")
	w.menu.draft["reduced_motion"] = not w.menu.draft["reduced_motion"]
	w.menu._sync()
	check(not w.menu.apply_btn.disabled, "opened again they work as before")
	w.menu._cancel_settings()

	# Starting a game during the intro ends it.
	w.opening = Opening.new()
	w.add_child(w.opening)
	w.opening.play(w.menu.title_logo, false)
	w._new_game("Oath")
	await process_frame
	await process_frame
	check(not is_instance_valid(w.opening) and not paused and w.hud.visible, "starting a game ends the intro")
	check(w.menu.title_logo.get_child(1).texture == null and w.menu.settings_box == null and w.menu.credits_box == null, "and the title's pictures don't stay in memory")
	check(w.state.items_cfg["book_oath"].pages.size() == 4, "The First Oath can be read")
	_clean()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _clean() -> void:
	if DirAccess.dir_exists_absolute(SaveGame.save_dir):
		for f in DirAccess.get_files_at(SaveGame.save_dir):
			DirAccess.remove_absolute(SaveGame.save_dir + "/" + f)
