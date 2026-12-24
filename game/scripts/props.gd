class_name Props
extends RefCounted
## Rock and grass meshes, bark and noise made in code, so that they need no downloaded models.


static func _noise_tex(freq: float, seamless := true) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	t.noise = n
	t.seamless = seamless
	t.width = 256
	t.height = 256
	t.generate_mipmaps = true
	return t


static var noise_a: NoiseTexture2D = null


static func noise() -> NoiseTexture2D:
	if noise_a == null:
		noise_a = _noise_tex(0.02)
	return noise_a


# ---------- Bark and leaves (the willows by the lake) ----------

static var _bark: StandardMaterial3D


static func bark_material() -> StandardMaterial3D:
	if _bark:
		return _bark
	var m := StandardMaterial3D.new()
	_bark = m
	m.albedo_color = Color(0.27, 0.21, 0.16)
	m.roughness = 0.95
	m.albedo_texture = _noise_tex(0.08)
	m.uv1_scale = Vector3(2, 6, 1)
	m.normal_enabled = true
	var nt := _noise_tex(0.12)
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	m.normal_texture = nt
	return m


static func leaf_material(dark: Color, light: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/spatial_veg_foliage.gdshader")
	m.set_shader_parameter("noise_tex", noise())
	m.set_shader_parameter("leaf_dark", dark)
	m.set_shader_parameter("leaf_light", light)
	return m


# ---------- Rocks ----------

static func make_rock(rng: RandomNumberGenerator) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 7
	var arrays := sphere.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.seed = rng.randi()
	n.frequency = 1.6
	var stretch := Vector3(rng.randf_range(1.0, 1.8), rng.randf_range(0.5, 0.9), rng.randf_range(0.9, 1.4))
	for i in v.size():
		var p: Vector3 = v[i]
		p *= 1.0 + n.get_noise_3dv(p) * 0.35
		p = p * stretch
		p.y = maxf(p.y, -0.15)
		v[i] = p
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ind: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in ind.size():
		st.add_vertex(v[ind[i]])
	st.generate_normals()
	return st.commit()


static func rock_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.46, 0.45, 0.42)
	m.albedo_texture = _noise_tex(0.06)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.roughness = 0.9
	m.normal_enabled = true
	var nt := _noise_tex(0.1)
	nt.as_normal_map = true
	nt.bump_strength = 8.0
	m.normal_texture = nt
	return m


# ---------- Grass ----------

## Three crossed blades, each 2 segments tall. UV.y = 0 at root, 1 at tip.
static func make_grass_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Ten thin blades spread over a wider clump read as meadow grass, not as
	# a few strap-like leaves.
	for b in 10:
		var ang: float = b * TAU / 10.0 + 0.3 + 0.4 * sin(b * 2.7)
		var side := Vector3(cos(ang), 0, sin(ang)) * 0.02
		var lean := Vector3(-sin(ang), 0, cos(ang)) * (0.08 + 0.06 * float(b % 2))
		var off := Vector3(cos(ang * 2.3), 0, sin(ang * 1.7)) * (0.06 + 0.07 * float(b % 3) / 2.0)
		var h: float = 0.32 + 0.12 * float(b % 4)
		var p0 := off - side
		var p1 := off + side
		var p2 := off - side * 0.6 + Vector3(0, h * 0.55, 0) + lean * 0.35
		var p3 := off + side * 0.6 + Vector3(0, h * 0.55, 0) + lean * 0.35
		var p4 := off + Vector3(0, h, 0) + lean
		var pts := [[p0, 0.0], [p1, 0.0], [p2, 0.55], [p1, 0.0], [p3, 0.55], [p2, 0.55], [p2, 0.55], [p3, 0.55], [p4, 1.0]]
		for q in pts:
			st.set_uv(Vector2(0.5, q[1]))
			st.add_vertex(q[0])
	st.generate_normals()
	return st.commit()
