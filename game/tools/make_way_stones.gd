extends SceneTree
## Makes the marker stones along the desert's ring road: a post of red sandstone as high as your hip,
## its corners worn round. Writes assets/vegetation/scatter/way_stone_lite.tres and _near.tres.
## godot --headless --path game -s res://tools/make_way_stones.gd   (picture: production/qa/reference/act3/desert.jpg)

func _init() -> void:
	for lite: bool in [true, false]:
		var sides := 8 if lite else 16
		var rows := [[-0.5, 0.175], [0.0, 0.175], [0.55, 0.162], [0.98, 0.150], [1.10, 0.128], [1.16, 0.080], [1.175, 0.0]]
		if not lite:
			rows = [[-0.5, 0.175], [0.0, 0.178], [0.10, 0.172], [0.34, 0.170], [0.36, 0.158], [0.60, 0.160], [0.85, 0.153], [0.97, 0.152], [1.06, 0.140], [1.12, 0.112], [1.16, 0.070], [1.175, 0.0]]
		var noise := FastNoiseLite.new()
		noise.frequency = 1.9
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in rows.size():
			for i in sides + 1:
				var a := TAU * float(i % sides) / sides
				# (between a square and a circle)
				var d := Vector2(cos(a), sin(a))
				d *= pow(pow(absf(d.x), 5.0) + pow(absf(d.y), 5.0), -0.2)
				var p := Vector3(d.x * 1.0, 0, d.y * 0.82) * float(rows[j][1])
				p.y = rows[j][0]
				p += Vector3(d.x, 0.4 * signf(p.y - 0.6), d.y) * noise.get_noise_3d(p.x * 3.0 + 7.0, p.y * 2.0, p.z * 3.0) * 0.045 * (1.0 if p.y > 0.0 else 0.0)
				st.set_uv(Vector2(float(i) / sides * 0.62, -p.y * 0.55))
				st.add_vertex(p)
		for j in rows.size() - 1:
			for i in sides:
				var k := j * (sides + 1) + i
				for q in [k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1]:
					st.add_index(q)
		st.generate_normals()
		st.generate_tangents()
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/ground/sandstone_rough.jpg")
		m.normal_enabled = true
		m.normal_texture = load("res://assets/ground/sandstone_rough_normal.jpg")
		m.roughness = 0.93
		m.albedo_color = Color(0.98, 0.86, 0.76)
		var mesh := st.commit()
		mesh.surface_set_material(0, m)
		var path := "res://assets/vegetation/scatter/way_stone_%s.tres" % ("lite" if lite else "near")
		ResourceSaver.save(mesh, path)
		var uid := RegEx.create_from_string("(\\[ext_resource[^\\]]*?) uid=\"[^\"]*\"")
		var text := uid.sub(FileAccess.get_file_as_string(path), "$1", true)
		FileAccess.open(path, FileAccess.WRITE).store_string(text)
		print(path, " ", mesh.surface_get_array_index_len(0) / 3, " triangles, ", mesh.get_aabb())
	quit()
