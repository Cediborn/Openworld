extends SceneTree
## Makes the light figures that stand in the ranks of the Last Muster (scripts/roll_call.gd): one
## suit of the old king's guard over its sword, and the same down on one knee, as one mesh that
## can go from the first to the second. Run again after changing the armour or the clips "Vigil"
## and "Vigil_Rest":
##   godot --headless --path game -s res://tools/bake_ranks.gd
## with BPY=<a python that has bpy>. Writes assets/creatures/oathless_rank.res and, for phones and
## from far off, oathless_rank_lite.res. CUSTOM0 holds where each point goes when it kneels.

const OUT := "res://assets/creatures/oathless_rank%s.res"
const TRIS := {"": 9000, "_lite": 2600}


func _init() -> void:
	var b := ExplorerBody.new()
	b.outfit = {"model": "male", "kit": "ranger", "hair_style": "none", "accessories": ["sword"], "seed": 5, "jacket": Color(0.1, 0.09, 0.09), "pants": Color(0.08, 0.08, 0.08), "boots": Color(0.06, 0.05, 0.05)}
	b.empty = true
	var pieces := []
	for s in Armour.SLOTS:
		pieces.append({"set": "crown", "slot": s, "level": 0, "wear": 0.5})
	b.armour = pieces
	b.armour_extra = ["visor", "light"]
	b.sword_model = "crown_sword"
	root.add_child(b)
	b.set_sword_drawn(true)
	b.set_process(false)
	await process_frame
	var stand: Array = await _pose(b, "Vigil", 0.1)
	var kneel: Array = await _pose(b, "Vigil_Rest", 0.1)
	for kind in TRIS:
		_write(stand, kneel, int(TRIS[kind]), OUT % kind)
	quit()


## Every visible part of the body in this pose, as [material key, arrays with positions in the body's space].
func _pose(b: ExplorerBody, clip: String, at: float) -> Array:
	b.anim.play(clip, 0.0)
	b.anim.seek(at, true)
	b.anim.pause()
	for i in 6:
		await process_frame
	var out := []
	var inv := b.global_transform.affine_inverse()
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var mesh := mi.mesh
		var xf := inv * mi.global_transform
		for s in mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			var which := "light" if mat == Armour.light() else "steel" if mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.ends_with("spatial_armour.gdshader") else ("blade" if mat == WeaponModels.painted() or mat == WeaponModels.accent() or mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture == WeaponModels.painted().albedo_texture else "none")
			if which == "none" and clip == "Vigil":
				print("left out: ", mi.name, " ", mat)
			var a := mesh.surface_get_arrays(s)
			if mi.skin != null and which != "none":
				a = _bent(a, mi.skin, b.skeleton)
				xf = inv * b.skeleton.global_transform
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in v.size():
				v[i] = xf * v[i]
				n[i] = (xf.basis * n[i]).normalized()
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			if clip == "Vigil":
				print("%-26s %-6s %6d points %6d triangles  %s" % [mi.name, which, v.size(), a[Mesh.ARRAY_INDEX].size() / 3, mat])
			if which != "none":
				out.append([which, a])
	return out


## The points of a skinned part where the skeleton has them now (there is no graphics card to ask here).
func _bent(a: Array, skin: Skin, sk: Skeleton3D) -> Array:
	var joints: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = sk.find_bone(skin.get_bind_name(i))
		joints.append(sk.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	for i in v.size():
		var p := Vector3.ZERO
		var q := Vector3.ZERO
		for k in per:
			var f := w[i * per + k]
			if f > 0.0:
				p += (joints[bones[i * per + k]] * v[i]) * f
				q += (joints[bones[i * per + k]].basis * n[i]) * f
		v[i] = p
		n[i] = q.normalized()
	var out := a.duplicate()
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	return out


## One surface: UV as the parts have it; UV2.x = 1 for the blade (another picture), UV2.y = 1 for what
## looks out of the helm; CUSTOM0 = kneeling.
func _write(stand: Array, kneel: Array, most: int, path: String) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedFloat32Array()
	var idx := PackedInt32Array()
	for k in stand.size():
		var a: Array = stand[k][1]
		var b: Array = kneel[k][1]
		var from := v.size()
		v.append_array(a[Mesh.ARRAY_VERTEX])
		n.append_array(a[Mesh.ARRAY_NORMAL])
		if a[Mesh.ARRAY_TEX_UV] != null:
			u.append_array(a[Mesh.ARRAY_TEX_UV])
		u.resize(v.size())
		for p: Vector3 in b[Mesh.ARRAY_VERTEX]:
			c.append_array([p.x, p.y, p.z])
			u2.append(Vector2(1.0 if stand[k][0] == "blade" else 0.0, 1.0 if stand[k][0] == "light" else 0.0))
		for i in a[Mesh.ARRAY_INDEX]:
			idx.append(from + i)
	# Blender takes the triangles down (tools/blender/thin_rank.py): it keeps the seams and carries
	# the second pose along.
	var raw := FileAccess.open("user://rank.bin", FileAccess.WRITE)
	raw.store_32(v.size())
	raw.store_32(idx.size())
	raw.store_32(most)
	for bytes: PackedByteArray in [v.to_byte_array(), u.to_byte_array(), u2.to_byte_array(), c.to_byte_array(), idx.to_byte_array()]:
		raw.store_buffer(bytes)
	raw.close()
	var file := ProjectSettings.globalize_path("user://rank.bin")
	var said := []
	OS.execute(OS.get_environment("BPY") if OS.has_environment("BPY") else "python3", [ProjectSettings.globalize_path("res://tools/blender/thin_rank.py"), file], said, true)
	var back := FileAccess.open(file, FileAccess.READ)
	var nv := back.get_32()
	var ni := back.get_32()
	back.get_32()
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var ov := back.get_buffer(nv * 12).to_vector3_array()
	var on := back.get_buffer(nv * 12).to_vector3_array()
	var ou := back.get_buffer(nv * 8).to_vector2_array()
	var ou2 := back.get_buffer(nv * 8).to_vector2_array()
	var oc := back.get_buffer(nv * 12).to_float32_array()
	var oi := back.get_buffer(ni * 4).to_int32_array()
	print("".join(said).strip_edges().right(200))
	o[Mesh.ARRAY_VERTEX] = ov
	o[Mesh.ARRAY_NORMAL] = on
	o[Mesh.ARRAY_TEX_UV] = ou
	o[Mesh.ARRAY_TEX_UV2] = ou2
	o[Mesh.ARRAY_CUSTOM0] = oc
	o[Mesh.ARRAY_INDEX] = oi
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.custom_aabb = AABB(Vector3(-0.7, -0.1, -0.7), Vector3(1.4, 2.2, 1.4))
	ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d triangles, %d points (from %d)" % [path, oi.size() / 3, ov.size(), idx.size() / 3])
