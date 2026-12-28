extends SceneTree
## Pictures of the gear, skills and smithy screens as the player sees them, for a hero with
## something to show. godot --path game -s res://tools/gear_shot.gd -- <outdir> [class] [sex]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	var hero := {"origin": "western_crowns", "class": a[1] if a.size() > 1 else "knight", "sex": a[2] if a.size() > 2 else "male", "name": "Rowan"}
	w._new_game("shots", hero)
	await _wait(3.0)
	var st: GameState = w.state
	st.level = 9
	st.coins = 640
	for id in ["iron_ore", "deer_hide", "wolf_pelt", "crown_steel", "blight_crystal"]:
		st.add_item(id, 7, true)
	for id in ["watch_helm", "watch_coat", "watch_gloves", "watch_greaves", "hunt_hood", "hunt_jerkin", "crown_gauntlets", "crown_sword"]:
		st.add_item(id, 1, true)
	for s in ["head", "chest", "hands", "legs"]:
		st.equip({"head": "watch_helm", "chest": "watch_coat", "hands": "watch_gloves", "legs": "watch_greaves"}[s])
	st.levels["watch_coat"] = 2
	st.levels["crown_sword"] = 3
	for b: Dictionary in Skills.branches(st.hero):
		for i in 2 if b != Skills.branches(st.hero)[0] else 4:
			Skills.learn(st, b.skills[i].id)
	st.apply_stats()
	await _wait(1.0)
	for page in ["inventory", "skills"]:
		w.journal.open_journal(page)
		await _shot(out, page)
		w.journal.close_journal()
	var sm := Smithy.open(w.expansion.gear)
	await _shot(out, "improve")
	sm.show_tab("forge")
	sm.pick(12)
	await _shot(out, "forge")
	sm.close()
	await _wait(1.0)
	await _shot(out, "hud")
	quit()


func _wait(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame


func _shot(out: String, name: String) -> void:
	await _wait(2.5)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("shot ", name)
