extends SceneTree
## A row of the hero frozen at moments of a move, one picture per move.
## godot --path game -s res://tools/pose_sheet.gd -- <outdir> <class> <Anim:t1,t2,t3> [<Anim:...> ...] [--view=q|side|front|back]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var hero := {"origin": "western_crowns", "class": args[1], "sex": "male"}
	var view := "q"
	var stage := Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.5, 0.56, 0.62)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.6, 0.62, 0.66)
	we.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	stage.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	stage.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 38
	stage.add_child(cam)
	for a in args.slice(2):
		if a.begins_with("--view="):
			view = a.trim_prefix("--view=")
			continue
		var anim := a.get_slice(":", 0)
		var times := a.get_slice(":", 1).split(",")
		var n := times.size()
		var bodies := []
		for i in n:
			var b := ExplorerBody.new()
			b.outfit = Hero.look(hero)
			b.sword_model = Hero.weapon_model(hero)
			b.shield_look = Hero.shield(hero)
			stage.add_child(b)
			b.position.x = (i - (n - 1) * 0.5) * 1.9
			b.rotation.y = {"front": 0.0, "side": PI * 0.5, "back": PI, "q": PI * 0.28}[view]
			bodies.append(b)
		cam.position = Vector3(0, 1.4, 2.4 + n * 1.35)
		cam.look_at(Vector3(0, 1.05, 0))
		cam.make_current()
		for f in 16:
			for i in n:
				var b: ExplorerBody = bodies[i]
				if b.anim:
					b.set_sword_drawn(true)
					b.set_process(false)
					b.anim.play(anim, 0.0)
					b.anim.seek(float(times[i]), true)
					b.anim.pause()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, anim])
		print("shot ", anim)
		for b in bodies:
			b.free()
	quit()
