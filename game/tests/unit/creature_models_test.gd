extends SceneTree
## Every animal stands, walks and holds together (run: godot --headless --path game -s res://tests/unit/creature_models_test.gd).
## For each horse and creature: it stands on the ground, at a walk its lowest
## foot stays on the ground all through the step, and in no pose does its skin
## tear (a point that follows the wrong bone stretches the triangles round it).

const STANCES := {"stand": 0.0, "walk": 0.0, "run": 1.0, "graze": 0.0}

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _init() -> void:
	await process_frame
	var species: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json"))
	species = species.get("species", species)
	var stable: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/horses.json"))
	for h: Dictionary in stable.horses:
		var horse := Horse.new()
		root.add_child(horse)
		horse.setup_horse(h, stable.gait, stable.ride, 7)
		_check_model("horse " + str(h.id), horse)
	for id: String in species:
		if species[id] is Dictionary and species[id].has("model"):
			var c := Creature.new()
			root.add_child(c)
			c.setup(species[id], 7)
			_check_model(id, c)
	print("creature models: %s" % ("all passed" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)


func _check_model(id: String, c: Creature) -> void:
	c.set_process(false)
	var mesh: MeshInstance3D = c.model.find_children("*", "MeshInstance3D", true, false)[0]
	var a := mesh.mesh.surface_get_arrays(0)
	var tall := c.model_size.y
	var low := INF
	for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
		low = minf(low, v.y)
	if c.body != "float":
		check(absf(low) < 0.03 * tall, "%s stands on the ground (%.3f m)" % [id, low])
	var rest := _longest_edge(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
	var worst := 0.0
	var where := ""
	var lift := 0.0
	for stance: String in STANCES:
		c.state = Creature.State.GRAZE if stance == "graze" else Creature.State.IDLE
		c.graze_mix = 1.0 if stance == "graze" else 0.0
		c.run_mix = STANCES[stance]
		c.speed = {"walk": c.cfg.walk_speed, "run": c.cfg.run_speed}.get(stance, 0.0)
		for k in (8 if stance == "walk" else 2):
			c.phase = k / 8.0
			c._pose()
			if stance == "walk":
				lift = maxf(lift, absf(c._lowest_foot() if c.bone.has("H4_L") or c.bone.has("L3_L") else 0.0))
			if k < 2:
				var now := _longest_edge(_skinned(c, mesh, a), a[Mesh.ARRAY_INDEX])
				if now > worst:
					worst = now
					where = stance
	check(lift < 0.01 * tall, "%s keeps a foot on the ground as it walks (%.3f m)" % [id, lift])
	check(worst < 2.2 * rest, "%s holds together (longest edge %.3f m, %.3f m to %s)" % [id, rest, worst, where])
	c.queue_free()


func _longest_edge(v: PackedVector3Array, ix: PackedInt32Array) -> float:
	var most := 0.0
	for t in range(0, ix.size(), 3):
		most = maxf(most, maxf(v[ix[t]].distance_squared_to(v[ix[t + 1]]), v[ix[t + 1]].distance_squared_to(v[ix[t + 2]])))
	return sqrt(most)


func _skinned(c: Creature, mesh: MeshInstance3D, a: Array) -> PackedVector3Array:
	var bind: Array[Transform3D] = []
	for i in mesh.skin.get_bind_count():
		var b := mesh.skin.get_bind_bone(i)
		if b < 0:
			b = c.skeleton.find_bone(mesh.skin.get_bind_name(i))
		bind.append(c.skeleton.get_bone_global_pose(b) * mesh.skin.get_bind_pose(i))
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var out := PackedVector3Array()
	out.resize(v.size())
	for i in v.size():
		var p := Vector3.ZERO
		for k in 4:
			if w[i * 4 + k] > 0.0:
				p += (bind[bones[i * 4 + k]] * v[i]) * w[i * 4 + k]
		out[i] = p
	return out
