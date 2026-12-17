extends SceneTree
## The meadow (run: godot --headless --path game -s res://tests/unit/grass_test.gd).
## One even carpet at every density setting, laid only where the camera looks,
## and kept off floors and paving.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	await process_frame
	var data := WorldData.new()
	check(data.load_data(), "world data loads")
	# Even cover: every quarter metre of a piece of near grass has blades in it.
	var mesh := GrassField.piece(4.0, 260.0, 2, 0.0, 5)
	var at := {}
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		at[Vector2i(floori((v.x + 2.0) / 0.25), floori((v.z + 2.0) / 0.25))] = true
	check(at.size() == 256, "no bare patches in a piece (%d of 256 quarter-metre squares have blades)" % at.size())
	var cam := Camera3D.new()
	root.add_child(cam)
	for lite in [false, true]:
		var g := GrassField.new()
		root.add_child(g)
		g.setup(data, null, lite)
		var eye := Vector3(20, data.terrain_height(20, 50) + 1.7, 50)
		cam.global_position = eye
		cam.look_at(eye + Vector3(0, -0.2, -1))
		cam.make_current()
		g._lay(cam)
		var near: Dictionary = g._rings[0]
		var shown := 0
		var total := 0
		for r: Dictionary in g._rings:
			shown += r.mm.visible_instance_count
			total += r.cells.size()
		check(not g.is_physics_interpolated(), "lite %s: pieces never slide between physics steps (that left black holes as the camera turned)" % lite)
		check(shown > 0 and shown < total * 0.6, "lite %s: only the pieces in view are drawn (%d of %d)" % [lite, shown, total])
		# The ground right in front of the camera is covered.
		var covered := false
		for k in near.mm.visible_instance_count:
			var p := Vector3(near.buffer[k * 12 + 3], 0.0, near.buffer[k * 12 + 11])   # (a headless run draws nothing to read back)
			covered = covered or (absf(p.x - eye.x) <= 2.0 and absf(p.z - (eye.z - 4.0)) <= 2.0)
		check(covered, "lite %s: there is grass just ahead" % lite)
		cam.look_at(eye + Vector3(0, -0.2, 1))
		g._lay(cam)
		var behind := false
		for k in near.mm.visible_instance_count:
			behind = behind or near.buffer[k * 12 + 11] < eye.z - 8.0
		check(not behind, "lite %s: none is drawn behind you when you turn" % lite)
		# The rings overlap, so there is no bare ring between them.
		for k in g._rings.size() - 1:
			check(g._rings[k].def.reach.w > g._rings[k + 1].def.reach.y - 0.01, "lite %s: ring %d hands over to the next" % [lite, k])
		# Thinner settings have fewer but broader blades.
		var full: int = near.mm.mesh.surface_get_array_len(0)
		var w: float = g.materials[0].get_shader_parameter("blade_width")
		g.set_density(0.4)
		check(near.mm.mesh.surface_get_array_len(0) < full * 0.6 and float(g.materials[0].get_shader_parameter("blade_width")) > w * 1.5, "lite %s: the low setting has fewer, broader blades" % lite)
		g.queue_free()
	var clear := (load("res://data/grass_clear.png") as Texture2D).get_image()
	check(clear.get_width() == int(WorldData.SIZE), "the paving mask covers the world")
	print("grass_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
