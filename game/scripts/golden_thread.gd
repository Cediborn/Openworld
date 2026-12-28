class_name GoldenThread
extends RefCounted
## Thread spun by the Weaver of Kwaeso: single strands and whole webs, as meshes for
## shaders/spatial_golden_thread.gdshader. Give the points in the space the mesh will stand in.

const SHADER := "res://shaders/spatial_golden_thread.gdshader"


static func material(thick := 0.006, glow := 0.55) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("thick", thick)
	m.set_shader_parameter("glow", glow)
	return m


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## One strand through these points. first, last: when it appears as `shown` goes from 0 to 1.
static func line(st: SurfaceTool, pts: PackedVector3Array, first := 0.0, last := 0.0) -> void:
	var run := 0.0
	var number := fposmod(pts[0].x * 0.37 + pts[0].z * 0.71, 1.0)
	var corners := []
	for i in pts.size():
		var way := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i:
			run += pts[i].distance_to(pts[i - 1])
		var when := lerpf(first, last, float(i) / maxf(pts.size() - 1, 1))
		corners.append([pts[i], way, run, when])
	for i in pts.size() - 1:
		for q: Array in [[i, 0.0], [i, 1.0], [i + 1, 1.0], [i, 0.0], [i + 1, 1.0], [i + 1, 0.0]]:
			var c: Array = corners[q[0]]
			st.set_normal(c[1])
			st.set_uv(Vector2(q[1], c[2]))
			st.set_uv2(Vector2(number, c[3]))
			st.add_vertex(c[0])


## A strand hanging from a to b, `sag` metres deep in the middle.
static func strand(st: SurfaceTool, a: Vector3, b: Vector3, sag := 0.3, steps := 8, first := 0.0, last := 0.0) -> void:
	var pts := PackedVector3Array()
	for i in steps + 1:
		var t := float(i) / steps
		pts.append(a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t))
	line(st, pts, first, last)


## A web hung between two lines (each a few points, the same way round): `across` strands from one to
## the other, `along` strands that tie them together, all of it hanging `sag` deep.
static func web(st: SurfaceTool, one: PackedVector3Array, two: PackedVector3Array, across := 12, along := 7, sag := 1.2, seed_value := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows := []
	for i in across + 1:
		var t := clampf((float(i) + rng.randf_range(-0.28, 0.28)) / across, 0.0, 1.0)
		var a := _on(one, t)
		var b := _on(two, t)
		var deep := sag * rng.randf_range(0.7, 1.2) * a.distance_to(b) / 8.0
		var row := PackedVector3Array()
		for k in 11:
			var q := k / 10.0
			row.append(a.lerp(b, q) - Vector3.UP * deep * 4.0 * q * (1.0 - q))
		rows.append(row)
		line(st, row)
	for j in along:
		var q := (j + 0.7) / (along + 0.4) + rng.randf_range(-0.03, 0.03)
		var pts := PackedVector3Array()
		var from := rng.randi_range(0, 2)
		for i in range(from, rows.size() - rng.randi_range(0, 2)):
			var p := _on(rows[i], q + 0.03 * sin(i * 1.9 + j))
			if not pts.is_empty():      # (it hangs a little between two strands)
				pts.append(pts[-1].lerp(p, 0.5) - Vector3.UP * 0.05 * pts[-1].distance_to(p))
			pts.append(p)
		if pts.size() > 2:
			line(st, pts)


static func _on(pts: PackedVector3Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)
