extends SceneTree
## The Stone Hart in each of its poses, with a man beside it for size.
## godot --path game -s res://tools/hart_shot.gd -- <outdir> pose[:side|front|q] ...
var stage: Node3D
var hart: StoneHart
var cam: Camera3D
var man: Player

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	stage = Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.3, 0.38, 0.5)
	sky.sky_horizon_color = Color(0.62, 0.62, 0.62)
	sky.ground_bottom_color = Color(0.12, 0.13, 0.1)
	sky.ground_horizon_color = Color(0.45, 0.45, 0.42)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 60, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	stage.add_child(sun)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	col.shape = box
	col.position.y = -0.5
	body.add_child(col)
	stage.add_child(body)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.24, 0.13)
	gm.roughness = 1.0
	ground.material_override = gm
	stage.add_child(ground)
	man = Player.new()
	man.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json")))
	stage.add_child(man)
	hart = StoneHart.new()
	stage.add_child(hart)
	hart.setup_hart(man, Vector3.ZERO)
	hart.height_at = func(_x: float, _z: float) -> float: return 0.0
	cam = Camera3D.new()
	cam.fov = 40
	stage.add_child(cam)
	await process_frame
	man.set_physics_process(false)
	man.global_position = Vector3(2.6, 0, -1.6)
	man.body.rotation.y = -PI * 0.5
	for s in a.slice(1):
		var n := s.get_slice(":", 0)
		var view := s.get_slice(":", 1) if ":" in s else "q"
		hart.mode = "fallen"
		hart._pose_to("" if n in ["stand", "walk", "freed"] else "fallen" if n == "pull" else n, 60.0)
		if n == "freed":
			hart.gold = 1.0
			hart.mode = "peace"
			for k in hart.crystals.keys():
				hart.crystals[k].visible = false
			hart._wounds = Vector3.ZERO
			hart.mat.set_shader_parameter("wounds", Vector3.ZERO)
			hart._pose_to("proud", 60.0)
		for i in 14:
			await process_frame
		if n == "pull":
			# Both hands on the shard, as in the last scene (HartRing.pull_shard).
			var sh := hart.shard_node().global_position
			man.global_position = Vector3(sh.x, 0, sh.z - HartRing.PULL_STAND)
			man.body.rotation.y = 0.0
			man.rotation.y = 0.0
			man.body.play_once("Pull_Free", 0.05)
			for i in 200:
				await process_frame
				if man.body.anim.current_animation_position > 1.05:
					break
			man.body.anim.pause()
			var tip := hart.shard_node().global_transform * (StoneHart.BROW_WAY.normalized() * 1.0)
			print("shard base ", sh, " 1 m up it ", tip)
			for h in ["hand_l", "hand_r", "Hand_L", "Hand_R", "LeftHand", "RightHand", "hand.L", "hand.R"]:
				var bi: int = man.body.skeleton.find_bone(h)
				if bi >= 0:
					print(h, " ", man.body.skeleton.global_transform * man.body.skeleton.get_bone_global_pose(bi).origin)
		var at: Vector3 = {"side": Vector3(-15, 4.0, 0.3), "other": Vector3(15, 3.4, 0.3), "front": Vector3(2.0, 3.2, -15), "q": Vector3(10.5, 3.6, -10.5), "near": Vector3(6.5, 2.0, -4.5), "hands": Vector3(4.6, 1.7, -4.6)}[view]
		cam.global_position = at
		cam.look_at(Vector3(0, 3.7 if view != "near" else 2.2, 0) if view != "hands" else Vector3(0, 1.3, -3.4))
		cam.make_current()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(a[0] + "/" + n + "_" + view + ".png")
		var x := hart.skeleton.global_transform
		var hs := ""
		for k in hart.crystals:
			var ax: Array = hart.crystals[k].body_axis()
			hs += "%s %.1f-%.1f  " % [k, ax[1].y, ax[0].y]
		print("shot ", n, " ", view, "  ", hs, " head ", snappedf((x * hart.skeleton.get_bone_global_pose(hart.bone["Head"]).origin).y, 0.1))
	quit()
