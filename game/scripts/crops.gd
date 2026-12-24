class_name Crops
extends RefCounted
## Meshes for what grows on farms, and a field of them that grows.

static var _meshes := {}


static func mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		_meshes[kind] = {"wheat": _wheat, "cabbage": _cabbage, "herbs": _herbs}[kind].call()
	return _meshes[kind]


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	for e in [[a, ca], [b, cb], [c, cc]]:
		st.set_color(e[1])
		st.add_vertex(e[0])


## A tuft of stalks with drooping ears.
static func _wheat() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.012
		var base := out * rng.randf_range(0.02, 0.16)
		var h := rng.randf_range(0.82, 1.02)
		var mid := base + out * 0.05 + Vector3.UP * h * 0.6
		var top := base + out * rng.randf_range(0.12, 0.22) + Vector3.UP * h
		var g0 := Color(0.12, 0.22, 0.06, 0.55)
		var g1 := Color(0.24, 0.38, 0.1, 0.95)
		_tri(st, base - side, base + side, mid + side, g0, g0, g1)
		_tri(st, base - side, mid + side, mid - side, g0, g1, g1)
		_tri(st, mid - side, mid + side, top, g1, g1, g1)
		# The ear: a fat little spindle, nodding over.
		var tip := top + out * 0.07 + Vector3.UP * 0.05
		var belly := (top + tip) * 0.5 + Vector3.UP * 0.012
		var e := Color(0.34, 0.44, 0.14, 1.0)
		for k in 3:
			var b0 := TAU * k / 3.0
			var b1 := TAU * (k + 1) / 3.0
			var p0 := belly + (side.normalized() * cos(b0) + Vector3.UP * sin(b0)) * 0.02
			var p1 := belly + (side.normalized() * cos(b1) + Vector3.UP * sin(b1)) * 0.02
			_tri(st, top, p0, p1, e, e, e)
			_tri(st, tip, p1, p0, e, e, e)
		# One leaf on every other stalk.
		if i % 2 == 0:
			var l := base + Vector3.UP * h * 0.35
			_tri(st, l - side, l + side, l + out.rotated(Vector3.UP, 0.7) * 0.2 + Vector3.UP * 0.12, g0, g0, g1)
	st.generate_normals()
	return st.commit()


## A head of cabbage: cupped leaves in two rings round a tight heart.
static func _cabbage() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.13, 0.27, 0.15, 0.1)
	var light := Color(0.42, 0.56, 0.36, 0.15)
	for ring in 2:
		var n := 6 if ring == 0 else 5
		var r: float = [0.3, 0.19][ring]
		var lift: float = [0.12, 0.22][ring]
		for i in n:
			var a := TAU * i / n + ring * 0.5
			var o := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-o.z, 0, o.x)
			var p0 := o * 0.04 + Vector3.UP * 0.03
			var pl := o * r * 0.62 + s * r * 0.55 + Vector3.UP * lift
			var pr := o * r * 0.62 - s * r * 0.55 + Vector3.UP * lift
			var pm := o * r * 0.66 + Vector3.UP * lift * 0.55
			var pt := o * r + Vector3.UP * lift * 1.15
			_tri(st, p0, pl, pm, dark, light, dark)
			_tri(st, p0, pm, pr, dark, dark, light)
			_tri(st, pl, pt, pm, light, light, dark)
			_tri(st, pm, pt, pr, dark, light, light)
	var c := Vector3(0, 0.15, 0)
	for i in 7:
		for j in 3:
			var q := []
			for e in [[i, j], [i + 1, j], [i, j + 1], [i + 1, j + 1]]:
				var th: float = TAU * float(e[0]) / 7.0
				var ph: float = PI * 0.5 * float(e[1]) / 3.0
				q.append(c + Vector3(cos(th) * cos(ph), sin(ph) * 0.9, sin(th) * cos(ph)) * 0.115)
			_tri(st, q[0], q[2], q[1], light, light, light)
			_tri(st, q[1], q[2], q[3], light, light, light)
	st.generate_normals()
	return st.commit()


## A low bush of herbs with small pale flower heads.
static func _herbs() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 14:
		var a := TAU * i / 14.0 + rng.randf_range(-0.2, 0.2)
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x) * 0.02
		var h := rng.randf_range(0.2, 0.42)
		var top := o * rng.randf_range(0.08, 0.22) + Vector3.UP * h
		var g := Color(0.2, 0.33, 0.15, 0.0)
		var g2 := Color(0.36, 0.5, 0.27, 0.0)
		_tri(st, -s, s, top, g, g, g2)
		var l := top * 0.6
		_tri(st, l, l + o.rotated(Vector3.UP, 0.8) * 0.1 + Vector3.UP * 0.05, l + o * 0.05 + Vector3.UP * 0.07, g, g2, g2)
		if i % 2 == 0:
			var f := Color(0.85, 0.82, 0.92, 0.0) if i % 4 == 0 else Color(0.62, 0.5, 0.78, 0.0)
			for k in 4:
				var b0 := TAU * k / 4.0
				var b1 := TAU * (k + 1) / 4.0
				_tri(st, top + Vector3.UP * 0.02, top + Vector3(cos(b0), 0, sin(b0)) * 0.035, top + Vector3(cos(b1), 0, sin(b1)) * 0.035, f, f, f)
	st.generate_normals()
	return st.commit()


## One field: tilled rows, and plants whose size and colour follow grow (0..1).
class Field extends Node3D:
	var def: Dictionary
	var grow := 0.5
	var _mms: Array[MultiMeshInstance3D] = []
	var _mat: ShaderMaterial
	var _base: Array = []      # per chunk: [Transform3D, ...]

	func build(d: Dictionary, data: WorldData, mobile: bool) -> void:
		def = d
		var r: Array = d.rect
		_soil(r, data, float(d.row))
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/spatial_veg_crop.gdshader")
		_mat.set_shader_parameter("sway", {"wheat": 0.09, "herbs": 0.05}.get(d.crop, 0.0))
		_mat.set_shader_parameter("ripe_color", Color(0.78, 0.6, 0.27) if d.crop == "wheat" else Color(0.5, 0.62, 0.36))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(d.id)
		var step := float(d.step) * (1.5 if mobile else 1.0)
		var chunks := {}
		var z := float(r[1]) + 0.5
		while z < float(r[3]) - 0.3:
			var x := float(r[0]) + 0.4
			while x < float(r[2]) - 0.3:
				var px := x + rng.randf_range(-0.12, 0.12)
				var pz := z + rng.randf_range(-0.09, 0.09)
				var s := rng.randf_range(0.85, 1.15) * (1.15 if mobile and d.crop == "wheat" else 1.0)
				var key := Vector2i(int((x - r[0]) / 14.0), int((z - r[1]) / 14.0))
				(chunks.get_or_add(key, []) as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s), Vector3(px, data.terrain_height(px, pz) + 0.05, pz)))
				x += step
			z += float(d.row)
		for key in chunks:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Crops.mesh(d.crop)
			mm.instance_count = chunks[key].size()
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = _mat
			mi.visibility_range_end = 95.0 if mobile else 150.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_mms.append(mi)
			_base.append(chunks[key])
		set_grow(float(d.start))

	## Grows everything to `g` (0 = just sown, 1 = ready). flat: [Vector2 centre, radius] trampled ground.
	func set_grow(g: float, flat: Array = []) -> void:
		grow = clampf(g, 0.0, 1.0)
		var h := lerpf(0.12, 1.0, smoothstep(0.0, 0.8, grow))
		var w := lerpf(0.35, 1.0, smoothstep(0.0, 0.6, grow))
		_mat.set_shader_parameter("ripe", smoothstep(0.55, 1.0, grow))
		for c in _mms.size():
			var list: Array = _base[c]
			for i in list.size():
				var xf: Transform3D = list[i]
				var hh := h
				if flat.size() == 2 and Vector2(xf.origin.x, xf.origin.z).distance_to(flat[0]) < float(flat[1]) * (0.7 + 0.3 * sin(i * 1.7)):
					hh = 0.1   # flattened
				_mms[c].multimesh.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(Vector3(w, hh, w)), xf.origin))

	func plants() -> int:
		return _base.reduce(func(n: int, l: Array) -> int: return n + l.size(), 0)

	## Tilled earth following the ground, ridged along the rows, running out into the turf
	## over a metre all round.
	func _soil(r: Array, data: WorldData, row: float) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nx := int((r[2] - r[0]) / 2.0)
		var nz := int((r[3] - r[1]) / (row * 0.5))
		var out := ceili(1.0 / (row * 0.5))       # rows of it beyond the last furrow
		for j in range(-out, nz + out + 1):
			for i in range(-1, nx + 2):
				var x: float = lerpf(r[0], r[2], float(i) / nx) if i >= 0 and i <= nx else (r[0] - 1.0 if i < 0 else r[2] + 1.0)
				var z: float = r[1] + (r[3] - r[1]) * float(j) / nz
				var edge := minf(minf(x - r[0], r[2] - x), minf(z - r[1], r[3] - z))
				var y := data.terrain_height(x, z) + 0.03 + (0.06 if posmod(j, 2) == 1 else 0.0) * clampf(edge / 0.4, 0.0, 1.0)
				st.set_uv(Vector2(x, z) * 0.3)
				st.set_color(Color(1, 1, 1, smoothstep(-1.0, 0.3, edge)))
				st.add_vertex(Vector3(x, y, z))
		var w := nx + 3
		for j in nz + 2 * out:
			for i in w - 1:
				var a := j * w + i
				for k in [a, a + 1, a + w, a + 1, a + w + 1, a + w]:
					st.add_index(k)
		st.generate_normals()
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.set_meta("soft", true)
		mi.material_override = Structures.earth(Color(0.52, 0.47, 0.43), 0.5, ["dirt_floor", "forest_floor", "rocky_trail"])
		add_child(mi)
