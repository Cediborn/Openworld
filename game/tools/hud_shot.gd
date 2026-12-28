extends SceneTree
## What the player sees, with the HUD: pictures through the game's own camera.
## godot --path game -s res://tools/hud_shot.gd -- <outdir> [--mobile] name:x,z:lookx,lookz:hour[:journal section] ...
## ("start" alone is the first moment of a new game.)
func _init() -> void:
	var out := ""
	var shots := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			continue
		if out == "":
			out = a
		else:
			shots.append(a)
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	w._new_game("shots")
	w.weather.set_weather("clear", 1000.0)
	for s: String in shots:
		var p := s.split(":")
		var hour := 8.0
		if p.size() > 2:
			var at := p[1].split(",")
			var to := p[2].split(",")
			w.player.respawn(Vector3(float(at[0]), w.data.height(float(at[0]), float(at[1])) + 0.3, float(at[1])))
			w.player.yaw = atan2(float(at[0]) - float(to[0]), float(at[1]) - float(to[1]))
			hour = float(p[3])
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 7000:
			w.sky.time_of_day = hour
			await process_frame
		if p.size() > 4:
			w.journal.open_journal(p[4])
			await create_timer(1.0).timeout
		root.get_viewport().get_texture().get_image().save_png(out + "/" + p[0] + ".png")
		print("shot ", p[0])
		if p.size() > 4:
			w.journal.close_journal()
	quit()
