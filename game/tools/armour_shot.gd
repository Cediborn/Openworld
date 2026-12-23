extends SceneTree
## Pictures of armour on the game's own bodies, in plain daylight.
## godot --path game -s res://tools/armour_shot.gd -- <out.png> <who>[,<who>...] [--close] [--back] [--anim=Idle]
## who: set:level[:sex[:wear[:empty]]] ("crown:0:male", "crown:0:male:0.45:empty" is one of the Oathless)
func _init() -> void:
	var out := ""
	var who := []
	var close := false
	var back := false
	var anim := "Idle"
	for a in OS.get_cmdline_user_args():
		if a == "--close":
			close = true
		elif a == "--back":
			back = true
		elif a.begins_with("--anim="):
			anim = a.trim_prefix("--anim=")
		elif out == "":
			out = a
		else:
			who = a.split(",")
	var stage := Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.36, 0.5, 0.72)
	sky.sky_horizon_color = Color(0.72, 0.76, 0.8)
	sky.ground_bottom_color = Color(0.2, 0.22, 0.18)
	sky.ground_horizon_color = Color(0.6, 0.62, 0.6)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28 if not back else 208, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.33, 0.24)
	gm.roughness = 1.0
	ground.material_override = gm
	stage.add_child(ground)
	var n := who.size()
	var bodies := []
	for i in n:
		var w: PackedStringArray = who[i].split(":")
		var b := ExplorerBody.new()
		var look := Hero.look({"origin": "western_crowns", "class": "knight", "sex": w[2] if w.size() > 2 else "male"})
		look.accessories = ["explorer", "sword"]
		var pieces := []
		if w[0] != "none":
			for s in Armour.SLOTS:
				var p := {"set": w[0], "slot": s, "level": int(w[1])}
				if w.size() > 3 and w[3] != "":
					p["wear"] = float(w[3])
				pieces.append(p)
		b.outfit = look
		b.armour = pieces
		if w.size() > 4 and w[4] == "empty":
			b.armour_extra = ["visor", "light"]
			b.empty = true
		stage.add_child(b)
		b.position.x = (i - (n - 1) * 0.5) * 1.15
		b.rotation.y = PI if back else 0.0
		bodies.append(b)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.fov = 34
	for i in 4:
		await process_frame
	for b in bodies:
		b.play(anim)
	var wide := maxf(n * 1.15, 1.2)
	cam.position = Vector3(0, 1.25, maxf(3.3, wide * 1.12 + 0.9)) if not close else Vector3(0.35, 1.6, 1.5)
	cam.look_at(Vector3(0, 0.95 if not close else 1.42, 0))
	cam.make_current()
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 1600:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out)
	print("shot ", out)
	quit()
