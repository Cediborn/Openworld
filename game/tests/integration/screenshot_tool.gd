extends SceneTree
## Saves screenshots of the real game for QA evidence (needs a display, not --headless):
##   xvfb-run -s "-screen 0 1600x900x24" godot --path game --rendering-method gl_compatibility \
##     -s res://tests/integration/screenshot_tool.gd -- <shot> [<shot> ...]
## Shots: dialogue, pit, rest, siege, keep_room, fishing, festival, activities, mira_look, world_map, climb.
## Files go to ../production/qa/evidence/.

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


## Sitting on a chair and lying in your own bed (your house in Brickton).
func _shot_rest() -> void:
	var p: Player = world.player
	var ins: Interiors = world.expansion.interiors
	var i: int = world.expansion.house_index
	world.sky.time_of_day = 12.0
	ins.toggle_door(i)
	p.global_position = ins.inside_point(i) + Vector3(0, 0.2, 0)
	await create_timer(1.5).timeout
	var chair: Interactable = null
	var bed: Interactable = null
	for it in get_nodes_in_group("interactables"):
		if it.is_inside_tree() and it.global_position.distance_to(p.global_position) < 12.0:
			if it.label == "Sit down" and chair == null:
				chair = it
			elif it.label == "Use your bed":
				bed = it
	var cam := Camera3D.new()
	world.add_child(cam)
	if chair:
		p.global_position = chair.global_transform * Vector3(0.0, 0.1, 0.8)
		await create_timer(0.3).timeout
		chair.action.call(chair)
		await create_timer(1.2).timeout
		cam.global_position = chair.global_transform * Vector3(1.6, 1.2, 1.4)
		cam.look_at(chair.global_position + Vector3(0, 0.7, 0))
		cam.current = true
		await _save("rest_chair")
		p.stand_up(true)
	if bed:
		p.global_position = bed.global_transform * Vector3(1.3, 0.1, -0.7)
		await create_timer(0.3).timeout
		p.lie_on(bed)
		await create_timer(2.0).timeout
		cam.global_position = bed.global_transform * Vector3(2.0, 1.4, -0.4)
		cam.look_at(bed.global_transform * Vector3(0, 0.6, -0.9))
		cam.current = true
		await _save("rest_bed")
	cam.queue_free()


## The siege at night: guards and raiders at the gate, archers on the wall.
func _shot_siege() -> void:
	var p: Player = world.player
	var qs: Quests = world.quests
	var siege: Siege = world.expansion.siege
	p.max_health = 1.0e6
	p.health = 1.0e6
	qs.start("siege_keep")
	for f in ["siege_barricade", "siege_arrows", "siege_braziers", "siege_rhen_met"]:
		world.state.set_flag(f)
	qs.q.siege_keep.step = 4
	qs._enter_step("siege_keep")
	world.sky.time_of_day = 22.0
	p.global_position = siege.at(0, 46) + Vector3(0, 0.5, 0)
	await create_timer(5.0).timeout
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = siege.fortress.to_global(Vector3(-14, 9, 62))
	cam.look_at(siege.at(0, 42, 1.5))
	cam.current = true
	await create_timer(0.5).timeout
	await _save("siege_gate")
	cam.queue_free()


## Your room in the keep after the siege.
func _shot_keep_room() -> void:
	var p: Player = world.player
	var fort: Fortress = world.expansion.fortress
	world.state.set_flag("keep_room")
	world.sky.time_of_day = 11.0
	var room := fort.hero_room
	p.global_position = room.to_global(Vector3(0, 0.2, 1.0))
	world.hud.hide_boss()
	await create_timer(1.5).timeout
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = room.to_global(Vector3(2.9, 2.7, 2.1))
	cam.look_at(room.to_global(Vector3(-1.2, 0.7, -0.8)))
	cam.fov = 75.0
	cam.current = true
	await create_timer(0.4).timeout
	await _save("keep_room")
	cam.queue_free()


## Fishing from the pier landing and rowing on Lantern Bay at evening.
func _shot_fishing() -> void:
	var p: Player = world.player
	var fi: Fishing = world.expansion.fishing
	world.sky.time_of_day = 17.5
	world.state.add_item("fishing_rod")
	world.state.add_coins(50)
	p.global_position = Vector3(fi.landing.x + 3.0, -2.5, fi.landing.z - 2.5)
	await create_timer(1.0).timeout
	p.body.rotation.y = PI * 0.5
	fi.start()
	await create_timer(1.5).timeout
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = p.global_position + Vector3(-3.2, 1.8, -3.0)
	cam.look_at(p.global_position + Vector3(3.0, 0.6, 0.0))
	cam.current = true
	await _save("fishing_pier")
	fi.stop()
	fi.rent_boat()
	await create_timer(0.3).timeout
	fi.boat.board()
	fi.boat.place(fi.bay_centre + Vector3(8, 0, -6), 0.6)
	p.move_input = Vector2(0, -1)
	await create_timer(1.5).timeout
	cam.global_position = fi.boat.global_position + Vector3(5.0, 2.4, 4.0)
	cam.look_at(fi.boat.global_position + Vector3(0, 0.6, 0))
	await _save("boat_bay")
	p.move_input = Vector2.ZERO
	cam.global_position = Vector3(-30, 6.0, 140)
	cam.look_at(Vector3(-45, -3.0, 150))
	await _save("bay_islands")
	cam.queue_free()


## The Lantern Festival at night, the archery range, arm-wrestling and the travel map.
func _shot_festival() -> void:
	var p: Player = world.player
	var fe: Festival = world.expansion.festival
	var sky: SkyCycle = world.sky
	sky.day = fe.days_until(sky.day) + sky.day
	sky.time_of_day = 20.8
	await create_timer(1.5).timeout
	p.global_position = fe.at(-6, 26, 0.5)
	await create_timer(4.0).timeout
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = fe.at(6, 38, 5.5)
	cam.look_at(fe.at(-10, 22, 1.5))
	cam.current = true
	await create_timer(1.5).timeout
	await _save("festival_court")
	cam.queue_free()
	p.camera.current = true
	fe.start_archery()
	await create_timer(1.2).timeout
	await _save("festival_archery")
	(p.controller as Festival.Archery).finish()
	await create_timer(0.3).timeout
	fe.start_wrestle(fe._next_wrestler())
	await create_timer(2.0).timeout
	await _save("festival_wrestle")
	(p.controller as Festival.Wrestle)._done(false, "")
	world.features.discovered["d_vermilion_keep"] = true
	world.features.discovered["d_lantern_pier"] = true
	world.journal.open_journal("map")
	await create_timer(0.8).timeout
	world.journal.map_zoom = 2.6
	world.journal.map_pan = Vector2.ZERO
	world.journal.map_view.queue_redraw()
	await create_timer(0.2).timeout
	var keep_pt: Array = []
	for pt in world.features.map_points():
		if pt[0] == "The Vermilion Keep":
			keep_pt = pt
	world.journal.map_pan = world.journal.map_view.size * 0.5 - world.journal._to_map(keep_pt[1]) + world.journal.map_pan
	world.journal.map_sel = keep_pt
	world.journal._show_place()
	world.journal.map_view.queue_redraw()
	await create_timer(0.5).timeout
	await _save("map_travel")
	world.journal.close_journal()


func _shot_activities() -> void:
	var p: Player = world.player
	var ex: Expansion = world.expansion
	ex.encounters.set_process(false)
	# Bandits on the road ahead.
	var g := p.global_position + Vector3(0, 0, -6)
	g.y = world.data.height(g.x, g.z)
	ex.encounters.start("bandits", g)
	for b in ex.encounters.active.nodes:
		b.cfg.aggression = 0.0
	p.yaw = 0.0
	await create_timer(2.5).timeout
	await _save("road_bandits")
	ex.encounters.clear()
	# The drinking contest at the Brickton Arms.
	var rowan: Villager = world.story.by_id["rowan"]
	var to_bar := Vector3(sin(rowan.rotation.y), 0, cos(rowan.rotation.y))
	p.global_position = rowan.global_position + to_bar * 1.6 + Vector3(0, 0.3, 0)
	p.body.rotation.y = atan2(-to_bar.x, -to_bar.z)
	await create_timer(1.0).timeout
	var con: Tavern.Contest = ex.tavern.start_contest(Tavern.REGULARS[0])
	con.sway_override = 0.1
	await create_timer(1.6).timeout
	p.attack_pressed = true
	await create_timer(0.5).timeout
	await _save("tavern_drinking")
	con._end(false, "")
	# Your standing, in the journal.
	ex.rep.add("keep", 27)
	ex.rep.add("bay", 12)
	world.journal.open_journal("discoveries")
	await create_timer(0.8).timeout
	await _save("journal_standing")
	world.journal.visible = false
	get_root().get_tree().paused = false


## Mira Vale's new look: blonde with a red-tied side braid, rust tunic, dark trousers, belt, boots, satchel.
func _shot_mira_look() -> void:
	var mv: Villager = world.expansion.mira.v
	var p: Player = world.player
	world.sky.time_of_day = 11.0
	var front := mv.body.global_basis.z
	p.respawn(mv.global_position + front * 6.0 + Vector3(0, 0.3, 0))
	await create_timer(1.0).timeout
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 35.0
	cam.global_position = mv.global_position + front * 2.6 + Vector3(0, 1.25, 0) + mv.body.global_basis.x * 0.6
	cam.look_at(mv.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	cam.current = true
	world.hud.visible = false
	await create_timer(0.6).timeout
	await _save("mira_vale_new_look")
	cam.global_position = mv.global_position - front * 2.2 + Vector3(0, 1.5, 0) + mv.body.global_basis.x * 0.8
	cam.look_at(mv.global_position + Vector3(0, 1.2, 0), Vector3.UP)
	await create_timer(0.4).timeout
	await _save("mira_vale_back_braid")
	cam.queue_free()
	world.hud.visible = true


## The new world map: the whole island, then a search for Mira.
func _shot_world_map() -> void:
	var j: Journal = world.journal
	world.features.discovered["d_lantern_pier"] = true
	j.open_journal("map")
	await create_timer(0.8).timeout
	j.center_map_on(Vector2.ZERO, 1.0)
	await create_timer(0.3).timeout
	await _save("map_whole_island")
	j.center_map_on(Vector2(-60, 140), 4.0)
	await create_timer(0.3).timeout
	await _save("map_lantern_bay_zoomed")
	j.map_search.text = "mira"
	j._on_search("mira")
	await create_timer(0.3).timeout
	await _save("map_search_mira")
	j._pick_result(0)
	j.toggle_waypoint()
	await create_timer(0.4).timeout
	await _save("map_mira_selected_waypoint")
	j.close_journal()
	await create_timer(0.5).timeout
	await _save("hud_waypoint_to_mira")
	world.state.flags.erase("waypoint")


## Climbing a rock face (the first steep face the climbing test finds).
func _shot_climb() -> void:
	var p: Player = world.player
	var d: WorldData = world.data
	var spot := Vector3.INF
	for r in range(300, 420, 4):
		for k in 90:
			var a := k * TAU / 90.0
			var n := d.normal(cos(a) * r, sin(a) * r)
			if rad_to_deg(acos(n.y)) > 66.0 and d.zone(cos(a) * r, sin(a) * r)[1] > 0.4:
				spot = Vector3(cos(a) * r, d.height(cos(a) * r, sin(a) * r), sin(a) * r)
				break
		if spot != Vector3.INF:
			break
	var n := d.normal(spot.x, spot.z)
	var flat := Vector3(n.x, 0, n.z).normalized()
	p.respawn(Vector3(spot.x, d.height(spot.x + flat.x, spot.z + flat.z), spot.z) + flat * 0.9 + Vector3(0, 0.2, 0))
	p.yaw = atan2(flat.x, flat.z)
	world.sky.time_of_day = 12.0
	p.move_input = Vector2(0, -1)
	await create_timer(2.5).timeout
	p.move_input = Vector2(0.4, -0.6)
	await create_timer(0.6).timeout
	await _save("climbing_rock_face")
	p.move_input = Vector2.ZERO
	await create_timer(0.5).timeout
	await _save("climbing_rest_stamina")
