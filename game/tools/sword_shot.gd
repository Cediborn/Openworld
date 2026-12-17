extends SceneTree
# Screenshots of the hero's sword in hand (guard up), mid-swing, at the hip, and
# with a weapon glow (only the inlay and stones light). Args: <out_prefix>
# Run with a GPU (or lavapipe): godot --path game -s res://tools/sword_shot.gd -- /tmp/sword

var player: Player
var cam: Camera3D


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "/tmp/sword"
	var root3 := Node3D.new()
	root.add_child(root3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.56, 0.62)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.57, 0.6)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 200, 0)
	sun.light_energy = 1.5
	root3.add_child(sun)
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	col.shape = box
	col.position.y = -0.5
	floor_body.add_child(col)
	root3.add_child(floor_body)
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	player = Player.new()
	player.setup(cfg)
	root3.add_child(player)
	cam = Camera3D.new()
	root3.add_child(cam)
	cam.current = true
	await process_frame
	player.set_process(false)          # the body animates on its own; the hero's logic would sheathe the blade
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	cam.make_current()
	player.body.set_sword_drawn(true)
	player.body.play("Sword_Idle")
	await _shot(Vector3(0.9, 1.3, 1.1), Vector3(0.15, 1.05, 0.3), out + "_guard.png")
	player.body.play_once("Sword_Slash2", 0.05)
	for k in 14:
		await process_frame
	await _shot(Vector3(0.0, 1.6, 2.6), Vector3(0, 1.1, 0), out + "_swing.png")
	player.body.set_sword_drawn(false)
	player.body.play("Idle")
	await _shot(Vector3(0.9, 1.0, -0.3), Vector3(0.1, 0.9, 0.0), out + "_hip.png")
	player.body.set_sword_drawn(true)
	player.body.play("Sword_Idle")
	player.body.set_blade_glow(Color(1.0, 0.45, 0.1))
	await _shot(Vector3(0.9, 1.3, 1.1), Vector3(0.15, 1.05, 0.3), out + "_glow.png")
	quit()


func _shot(at: Vector3, look: Vector3, path: String) -> void:
	cam.global_position = at
	cam.look_at(look)
	for k in 8:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
