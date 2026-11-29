extends SceneTree
## Saves screenshots of the real game for QA evidence (needs a display, not --headless):
##   xvfb-run -s "-screen 0 1600x900x24" godot --path game --rendering-method gl_compatibility \
##     -s res://tests/integration/screenshot_tool.gd -- <shot> [<shot> ...]
## Shots: dialogue, pit. Files go to ../production/qa/evidence/.

const OUT := "res://../production/qa/evidence/"

var world: Node


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 240000:
		await process_frame
	world._new_game()
	await frames(30)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for shot in OS.get_cmdline_user_args():
		if has_method("_shot_" + shot):
			await call("_shot_" + shot)
		else:
			print("unknown shot: ", shot)
	quit(0)


func _save(name: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT + name + ".png")
	img.save_png(path)
	print("saved ", path)


func _shot_dialogue() -> void:
	var qs: Quests = world.quests
	for id in qs.defs:
		var d: Dictionary = qs.defs[id]
		if qs.status(id) == "available" and d.has("giver") and not d.has("trigger") and world.story.by_id.has(d.giver):
			var v: Villager = world.story.by_id[d.giver]
			world.story.open(qs.handle_talk(v), v)
			while not world.hud.has_choices():
				world.hud.dialogue_advanced.emit()
				await frames(2)
			break
	await _save("dialogue_accept_later_deny")
	world.story._choose(1)
	await frames(4)
	while world.story.in_dialogue():
		world.hud.dialogue_advanced.emit()
		await frames(2)



## The Pit in the Vermilion Keep: Master Gao's offer, a punch
## landing mid-match with the fight bar up, the crowd, and the drilling
## soldiers of the second court.
func _shot_pit() -> void:
	var club: FightClub = FightClub.instance
	var p: Player = world.player
	var gao: Villager = world.story.by_id["pit_gao"]
	world.state.add_coins(200)
	world.sky.time_of_day = 21.0
	# Stand inside the hall, facing Gao across his desk (camera behind you, not against the door wall).
	p.global_position = club.to_global(Vector3(-4.6, 0.2, 1.0))
	var tg := gao.global_position - p.global_position
	p.yaw = atan2(-tg.x, -tg.z)
	p.pitch = -0.15
	await frames(40)
	world.story.open(club.menu(gao), gao)
	await frames(6)
	await _save("pit_gao")
	world.story._finish({})
	club.start_match(club.next_fighter(), 25)
	await create_timer(3.2).timeout
	var opp := club.opponent
	opp.cfg.aggression = 0.15
	# Camera from the side of the two fighters.
	var to := opp.global_position - p.global_position
	p.yaw = atan2(-to.x, -to.z) + 1.0   # camera looks along -Z: behind and to the side
	p.pitch = -0.12
	p.global_position = opp.global_position - to.normalized() * 1.6
	await frames(20)
	p.kick_pressed = true
	await create_timer(0.24).timeout
	await create_timer(1.0).timeout
	p.attack_pressed = true
	await create_timer(0.1).timeout
	p.attack_pressed = true
	await create_timer(0.3).timeout
	await _save("pit_punch")
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = club.to_global(Vector3(-9.5, 3.4, 5.2))
	cam.look_at(club.to_global(club.ring_c + Vector3(0, 0.8, 0)))
	cam.current = true
	club.excite(1.0)
	await create_timer(0.35).timeout
	await _save("pit_crowd")
	# Outside: recruits drilling at the dummies in the second court.
	var yard := world.expansion.fortress as Fortress
	cam.global_position = yard.to_global(Vector3(10, 7, 9))
	cam.look_at(yard.to_global(Vector3(22, 1.5, -6)))
	world.sky.time_of_day = 10.0
	await frames(30)
	await _save("keep_district")
	cam.queue_free()
