extends SceneTree
## A fight on open ground, pictured moment by moment: the hero against one of the Oathless.
## godot --path game -s res://tools/duel_shot.gd -- <outdir> [class]
var p: Player
var o: Oathless
var cam: Camera3D

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var stage := Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.2, 0.26, 0.36)
	sky.sky_horizon_color = Color(0.55, 0.5, 0.48)
	sky.ground_bottom_color = Color(0.12, 0.13, 0.1)
	sky.ground_horizon_color = Color(0.4, 0.38, 0.36)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 40, 0)
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	col.shape = box
	col.position.y = -0.5
	floor_body.add_child(col)
	stage.add_child(floor_body)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.22, 0.15)
	gm.roughness = 1.0
	ground.material_override = gm
	stage.add_child(ground)
	p = Player.new()
	p.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json")))
	stage.add_child(p)
	await process_frame
	var hero := {"origin": "western_crowns", "class": a[1] if a.size() > 1 else "knight", "sex": "male"}
	p.body.set_outfit(Hero.look(hero))
	p.body.set_shield(Hero.shield(hero))
	p.has_shield = true
	p.body.set_armour([{"set": "watch", "slot": "head", "level": 1}, {"set": "watch", "slot": "chest", "level": 1}, {"set": "watch", "slot": "hands", "level": 1}, {"set": "watch", "slot": "legs", "level": 1}])
	p.global_position = Vector3(0, 0, 9.4)
	p.yaw = 0.0
	o = Oathless.new()
	o.setup("guard", p, Vector3(0, 0, 0), 0.0, 5)
	stage.add_child(o)
	cam = Camera3D.new()
	cam.fov = 42
	stage.add_child(cam)
	await _to(0.8)
	await _shot(out, "1_still")
	p.global_position = Vector3(0, 0, 6.5)
	await _to(1.35)
	await _shot(out, "2_awake")
	await _until(func() -> bool: return o.state == "fight" and o.global_position.distance_to(p.global_position) < 3.2, 6.0)
	await _to(0.4)
	await _shot(out, "3_guard")
	o._begin("cleave")
	await _to(0.62)
	await _shot(out, "4_cleave_tell")
	await _to(0.34)
	await _shot(out, "5_cleave")
	p.health = 100.0
	o._begin("bash")
	await _to(0.42)
	await _shot(out, "6_bash")
	o._open()
	await _to(0.7)
	await _shot(out, "7_open")
	p._start_move("finisher", Vector3.ZERO)
	await _to(0.5)
	await _shot(out, "8_finisher")
	o.health = 1.0
	o.guard_t = 0.0
	o.take_hit(50.0, p.global_position)
	await _to(1.6)
	await _shot(out, "9_fallen")
	quit()

func _to(s: float) -> void:
	var t := 0.0
	while t < s:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second

func _until(f: Callable, s: float) -> void:
	var t := 0.0
	while t < s and not f.call():
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second

func _shot(out: String, name: String) -> void:
	var mid := (p.global_position + o.global_position) * 0.5 if name != "1_still" else o.global_position
	var side := Vector3(3.6, 1.5, 1.3) if name != "1_still" else Vector3(1.3, 1.5, 3.4)
	cam.global_position = mid + side
	cam.look_at(mid + Vector3.UP * 0.95)
	cam.make_current()
	paused = true
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("shot ", name, " state ", o.state, " d ", snappedf(o.global_position.distance_to(p.global_position), 0.01), " hp ", p.health)
	paused = false
