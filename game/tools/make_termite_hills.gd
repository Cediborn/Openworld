extends SceneTree
## Makes the termite hills of the savanna: towers of baked red earth, fluted by the rain, with smaller
## spires growing out of them. Writes assets/vegetation/scatter/termite_a_*.tres and termite_b_*.tres.
## godot --headless --path game -s res://tools/make_termite_hills.gd   (picture: production/qa/reference/act4/savanna_river.jpg)

const HILLS := {
	"termite_a": {"seed": 3, "high": 3.1, "wide": 1.15, "spires": [[0.46, 0.62, 1.75, 0.46], [-0.62, 0.22, 1.25, 0.50], [0.12, -0.58, 2.25, 0.42], [0.75, -0.25, 0.95, 0.40]]},
	"termite_b": {"seed": 9, "high": 2.0, "wide": 1.0, "spires": [[-0.45, 0.42, 1.45, 0.42], [0.60, -0.1, 1.05, 0.44], [0.05, -0.62, 0.75, 0.40]]}}


func _init() -> void:
	for id: String in HILLS:
		for lite: bool in [true, false]:
			_hill(id, HILLS[id], lite)
	quit()


func _hill(id: String, h: Dictionary, lite: bool) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = h.seed
	noise.frequency = 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := 0
	from = _tower(st, noise, Vector2.ZERO, h.high, h.wide, 14 if lite else 30, 8 if lite else 18, from, true)
	for s: Array in h.spires:
		from = _tower(st, noise, Vector2(s[0], s[1]), s[2], s[3], 7 if lite else 14, 5 if lite else 10, from, false)
	st.generate_normals()
	st.generate_tangents()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/vendor/polyhaven/textures/rocky_trail/albedo.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/vendor/polyhaven/textures/rocky_trail/normal.jpg")
	m.roughness = 0.96
	m.albedo_color = Color(1.75, 0.84, 0.50)
	m.vertex_color_use_as_albedo = true
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	var path := "res://assets/vegetation/scatter/%s_%s.tres" % [id, "lite" if lite else "near"]
	ResourceSaver.save(mesh, path)
	var uid := RegEx.create_from_string("(\\[ext_resource[^\\]]*?) uid=\"[^\"]*\"")
	var text := uid.sub(FileAccess.get_file_as_string(path), "$1", true)
	FileAccess.open(path, FileAccess.WRITE).store_string(text)
	print(path, " ", mesh.surface_get_array_index_len(0) / 3, " triangles, ", mesh.get_aabb())


## One spire: broad where it stands, waisted, its flanks run into gutters.
func _tower(st: SurfaceTool, noise: FastNoiseLite, at: Vector2, high: float, wide: float, sides: int, rows: int, from: int, skirt: bool) -> int:
	for j in rows + 1:
		var t := float(j) / rows
		var y := high * pow(t, 0.9) - (0.35 if j == 0 else 0.0)
		var r := wide * (0.60 * pow(1.0 - t, 0.5) + (0.85 * pow(1.0 - t, 6.0) if skirt else 0.25 * pow(1.0 - t, 4.0)))
		if j == rows:
			r = 0.0
		var lean := Vector2(noise.get_noise_2d(at.x * 7.0 + 3.0, t * 1.3), noise.get_noise_2d(t * 1.3, at.y * 7.0 + 9.0)) * 0.42 * t * high * 0.4
		for i in sides + 1:
			var a := TAU * float(i % sides) / sides
			var d := Vector2(cos(a), sin(a))
			var gutter := absf(noise.get_noise_3d(d.x * 1.7 + at.x * 5.0, d.y * 1.7 + at.y * 5.0, t * 0.5)) * 1.5
			var lump := noise.get_noise_3d(d.x * r * 2.6 + 5.0, y * 1.9, d.y * r * 2.6)
			var q := r * (0.72 + 0.80 * gutter + 0.85 * lump * minf(1.0, t * 4.0 + 0.3))
			var p := Vector3(at.x + lean.x + d.x * q, y + lump * 0.08 * high * (1.0 - t) * minf(1.0, t * 5.0), at.y + lean.y + d.y * q)
			var shade := clampf(0.60 + 0.55 * gutter + 0.25 * t, 0.45, 1.05)
			st.set_color(Color(shade, shade * lerpf(0.95, 1.05, t), shade))
			st.set_uv(Vector2(float(i) / sides * roundf(wide * 2.4 + 0.6), -y * 0.75))
			st.add_vertex(p)
	for j in rows:
		for i in sides:
			var k := from + j * (sides + 1) + i
			for q in [k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1]:
				st.add_index(q)
	return from + (rows + 1) * (sides + 1)
