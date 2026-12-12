extends SceneTree
## Evidence: Whitecrest Downs mid-race (camera beside the track, ahead of the
## pack) and the results screen. Run with a display:
## godot --path game -s res://tools/race_shot.gd -- <prefix>
func _init() -> void:
	var world: Node = load("res://main.tscn").instantiate()
	root.add_child(world)
	while not world.booted:
		await process_frame
	world._new_game("Race shot")
	for i in 10:
		await physics_frame
	var race: HorseRace = world.expansion.race
	var p: Player = world.player
	var h: Horse = world.stable.horses[1]
	var g := race._grid(0)
	h.global_position = Vector3(g.x, world.data.height(g.x, g.y), g.y)
	p.respawn(h.global_position + Vector3(0.8, 0.3, 0))
	for i in 3:
		await physics_frame
	p.mount(h)
	race.start(6)
	var prefix: String = OS.get_cmdline_user_args()[0]
	var cam := Camera3D.new()
	root.add_child(cam)
	var shot := 0
	var t := 0
	while race.phase != "results":
		var a := race.at(float(race.you.get("idx", 0)) + 14.0)
		var tg: Vector2 = a[0] + a[2] * 1.0
		var d := tg - Vector2(p.global_position.x, p.global_position.z)
		p.yaw = atan2(-d.x, -d.y)
		p.move_input = Vector2(0, -1)
		p.sprint_held = true
		await physics_frame
		t += 1
		if t == 60 * 9 or t == 60 * 40:
			# Beside the outside rail, a little ahead of you, looking back at the field.
			var ahead := race.at(float(race.you.idx) + 18.0)
			var pos: Vector2 = ahead[0] + ahead[2] * (race.half_w + 6.0)
			cam.global_position = Vector3(pos.x, world.data.height(pos.x, pos.y) + 2.2, pos.y)
			cam.look_at(p.global_position + Vector3(0, 1.2, 0))
			cam.fov = 55
			cam.current = true
			for i in 2:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s_race_%d.png" % [prefix, shot])
			shot += 1
			p.camera.current = true
	p.move_input = Vector2.ZERO
	for i in 20:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(prefix + "_results.png")
	quit()
