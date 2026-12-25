extends SceneTree
## Pictures of people: godot --path game -s res://tools/cast_shot.gd -- out.png cast|classes|weapons|who:<id,id> [anim] [face]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var r := Node3D.new(); root.add_child(r)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5, 0.52, 0.55)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.42, 0.43, 0.47)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	r.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 25, 0); sun.light_energy = 0.75; sun.shadow_enabled = true; r.add_child(sun)
	var list := []   # [outfit, weapon, shield, yaw]
	match a[1]:
		"rowan", "elara":
			for y in [0.0, PI, -PI * 0.5]:
				list.append([Cast.ROWAN if a[1] == "rowan" else Cast.ELARA, "", {}, y])
		"cast":
			for o in [Cast.ROWAN, Cast.ELARA]:
				for y in [0.0, PI, PI * 0.5, 0.6]:
					list.append([o, "", {}, y])
		"weapons":
			for w in ["hero_sword", "katana", "twin_sabres", "mace", "spear", "staff", "gauntlets"]:
				var o: Dictionary = Cast.ROWAN.duplicate(true)
				o.accessories = o.accessories + ["sword"]
				list.append([o, w, {"face": Color(0.35, 0.1, 0.08), "trim": Color(0.7, 0.6, 0.35)} if w in ["hero_sword", "mace"] else {}, 0.35])
		"classes":
			for org in Hero.origins():
				for sex in ["male", "female"]:
					var h := {"origin": org, "class": ["knight", "duelist", "hunter", "brawler"][list.size() % 4], "sex": sex}
					list.append([Hero.look(h), Hero.weapon_model(h), Hero.shield(h), 0.3])
	if a[1].begins_with("town:"):     # town:hanakawa : its people, side by side, as they are dressed
		for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/townsfolk.json"))[a[1].substr(5)]:
			var o := {"seed": hash(p.id)}
			for k: String in p.outfit:
				var c = p.outfit[k]
				o[k] = Color(c[0], c[1], c[2]) if c is Array and c.size() == 3 and c[0] is float else c
			list.append([o, "", {}, [0.0, 0.5, PI, -0.6][list.size() % 4]])
	if a[1].begins_with("who:"):      # who:kaizen,kage : somebody of the cast from every side
		for id: String in a[1].substr(4).split(","):
			for y in [0.0, 0.7, PI * 0.5, PI, -PI * 0.5]:
				list.append([Cast.ALL[id], "", {}, y])
	var face := a.has("face")
	var anim: String = a[2] if a.size() > 2 and a[2] != "face" else "Idle"
	var gap := 1.05 if not face else 0.55
	for i in list.size():
		var b := ExplorerBody.new()
		b.outfit = list[i][0]
		b.sword_model = list[i][1]
		b.shield_look = list[i][2]
		r.add_child(b)
		b.position.x = (i - (list.size() - 1) * 0.5) * gap
		b.rotation.y = list[i][3]
		b.ready.connect(func() -> void:
			b.play(anim, 0.0)
			b.set_sword_drawn(list[i][1] != "" and not a.has("away")))
	var cam := Camera3D.new(); r.add_child(cam); cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.2 if not face else 0.6
	cam.near = 0.05
	if list.size() * gap > cam.size * 16.0 / 9.0:
		cam.size = list.size() * gap * 9.0 / 16.0
	cam.position = Vector3(0, 0.95 if not face else 1.58, 6)
	for i in 24:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[0])
	quit()
