class_name Glow
extends RefCounted
## Giant fungi and crystal clusters for Glow Hollow (Oath light soaked into the land: gold).
## Each returns a list of [mesh, material] parts.


static func _mat(albedo: Color, emission: Color, energy: float, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = energy > 0.0
	m.emission = emission
	m.emission_energy_multiplier = energy
	m.roughness = rough
	return m


## A giant fungus (the user's tree D): a thick trunk that flares into roots, one
## great cap and several smaller ones on arms of their own, folded gills that
## glow gold underneath, a torn collar, and spore threads hanging from the rims.
## detail 1 = close up, 0 = the far version. Returns [[mesh, material], ...].
static func mushroom(rng: RandomNumberGenerator, detail := 1.0) -> Array:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flesh := SurfaceTool.new()
	flesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near := detail > 0.5
	var sides := 18 if near else 8
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var top := Vector3(lean.x, 6.3, lean.z)
	var roots := rng.randi_range(6, 8)
	# Everything both versions share is drawn first, so near and far match.
	var trunk_phase := rng.randf() * TAU
	var turn := rng.randf() * TAU
	var arm_r: Array = range(4).map(func(_i): return [rng.randf_range(-0.25, 0.25), rng.randf_range(-0.3, 0.3), rng.randf_range(0.9, 1.1)])
	var caps: Array = range(5).map(func(_i): return rng.randi())
	var cap_rng := func(i: int) -> RandomNumberGenerator:
		var q := RandomNumberGenerator.new()
		q.seed = caps[i]
		return q
	_trunk(bark, [Vector3(0, -0.5, 0), Vector3(0, 0.25, 0), lean * 0.1 + Vector3(0, 1.1, 0), lean * 0.35 + Vector3(0, 2.6, 0), lean * 0.7 + Vector3(0, 4.4, 0), top],
		[2.0, 1.5, 1.02, 0.74, 0.62, 0.74], sides, roots, trunk_phase)
	if near:
		# Roots running out over the ground.
		for i in roots:
			var a := TAU * i / roots + rng.randf_range(-0.2, 0.2)
			var o := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-o.z, 0, o.x) * rng.randf_range(-0.7, 0.7)
			_trunk(bark, [o * 1.0 + Vector3(0, 0.55, 0), o * 1.9 + side * 0.3 + Vector3(0, 0.18, 0), o * 2.8 + side + Vector3(0, -0.05, 0), o * 3.5 + side * 1.6 + Vector3(0, -0.3, 0)],
				[0.36, 0.25, 0.15, 0.06], 7, 0, 0.0)
	_cap(flesh, cap_rng.call(0), top, 4.0, 1.7, 0.78, near)
	# Smaller caps on arms from the lower trunk, each lower and smaller than the last.
	var arms := [[3.3, 4.1, 2.35], [2.7, 3.2, 1.35], [2.3, 2.1, 0.95], [1.7, 2.7, 0.8]]
	for i in arms.size() if near else 2:
		var e: Array = arms[i]
		var a: float = turn + [0.0, 2.7, 4.1, 1.5][i] + float(arm_r[i][0])
		var o := Vector3(cos(a), 0, sin(a))
		var end: Vector3 = o * float(e[0]) + Vector3(0, float(e[1]) + float(arm_r[i][1]), 0)
		var r: float = float(e[2]) * float(arm_r[i][2])
		var thick: float = 0.17 + r * 0.13
		_trunk(bark, [o * 0.45 + Vector3(0, 1.0, 0), o * float(e[0]) * 0.55 + Vector3(0, 1.5, 0), o * float(e[0]) * 0.92 + Vector3(0, end.y * 0.72, 0), end],
			[thick * 1.7, thick * 1.25, thick, thick * 1.1], 10 if near else 6, 0, 0.0)
		_cap(flesh, cap_rng.call(i + 1), end, r, r * 0.46, thick * 1.1, near)
	bark.generate_normals()
	bark.generate_tangents()
	flesh.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/spatial_veg_fungus.gdshader")
	return [[bark.commit(), Structures.tex_mat_any(["bark_brown_02", "mossy_rock"], Color(1.0, 0.9, 0.78), 0.4)], [flesh.commit(), m]]


## A bending tube through `pts`; lobes > 0 swells its foot into that many roots.
static func _trunk(st: SurfaceTool, pts: Array, radii: Array, sides: int, lobes: int, phase: float) -> void:
	var rows := []
	var up := Vector3.UP
	for i in pts.size():
		var dir: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var x := dir.cross(Vector3(0.13, 0.05, 1.0)).normalized()
		var z := x.cross(dir).normalized()
		var row := []
		for s in sides + 1:
			var a := TAU * s / sides
			var r: float = radii[i]
			if lobes > 0:
				var foot := clampf(1.0 - float(i) / 3.0, 0.0, 1.0)
				r *= 1.0 + foot * 0.55 * pow(0.5 + 0.5 * cos(a * lobes + phase), 2.0) - foot * 0.12
				r *= 1.0 + 0.05 * sin(a * 11.0 + i)    # ridged flesh
			row.append((pts[i] as Vector3) + (x * cos(a) + z * sin(a)) * r)
		rows.append(row)
	for i in rows.size() - 1:
		for s in sides:
			for e in [[i, s], [i + 1, s], [i, s + 1], [i, s + 1], [i + 1, s], [i + 1, s + 1]]:
				st.set_smooth_group(0)
				st.set_uv(Vector2(float(e[1]) / sides * 2.0, float(e[0])))
				st.add_vertex(rows[e[0]][e[1]])


static func _face(st: SurfaceTool, vs: Array, cs: Array, smooth := 0, hang := [0.0, 0.0, 0.0]) -> void:
	for k in 3:
		st.set_smooth_group(smooth)
		st.set_color(cs[k])
		st.set_uv2(Vector2(hang[k], 0))
		st.add_vertex(vs[k])


## One cap on a stalk ending at `at`: r wide, `rise` tall, over a stalk `neck` thick.
static func _cap(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, r: float, rise: float, neck: float, near: bool) -> void:
	var segs := 32 if near else 14
	var rings := 7 if near else 4
	var phase := rng.randf() * TAU
	var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.1))
	# The rim droops and wavers.
	var rim := func(a: float) -> float: return -0.09 * r + 0.035 * r * sin(a * 3.0 + phase) + 0.02 * r * sin(a * 7.0 + phase * 2.0)
	var wide := func(a: float) -> float: return r * (1.0 + 0.045 * sin(a * 4.0 + phase) + 0.02 * sin(a * 9.0))
	var skin := func(ring: int, s: int) -> Vector3:
		var f := float(ring) / rings
		var a := TAU * s / segs
		var y: float = rise * (1.0 - pow(f, 2.3)) + float(rim.call(a)) * pow(f, 3.0)
		return at + tilt * Vector3(cos(a) * float(wide.call(a)) * pow(f, 0.85), y + 0.12 * r, sin(a) * float(wide.call(a)) * pow(f, 0.85))
	var tone := func(ring: int, s: int) -> Color:
		var f := float(ring) / rings
		var streak := 0.85 + 0.2 * sin(s * 2.4 + phase) + 0.1 * sin(s * 5.1)
		var c := Color(0.2, 0.115, 0.065).lerp(Color(0.44, 0.3, 0.19), f * f)
		c = c * streak
		c.a = 0.0 if f < 0.99 else 0.22   # light just showing through the thin rim
		return c
	for i in rings:
		for s in segs:
			var q := [skin.call(i, s), skin.call(i, s + 1), skin.call(i + 1, s), skin.call(i + 1, s + 1)]
			var c := [tone.call(i, s), tone.call(i, s + 1), tone.call(i + 1, s), tone.call(i + 1, s + 1)]
			_face(st, [q[0], q[1], q[2]], [c[0], c[1], c[2]])
			_face(st, [q[1], q[3], q[2]], [c[1], c[3], c[2]])
	if near:
		# Pale warts on the skin.
		for k in int(6 + r * 5):
			var s := rng.randi() % segs
			var i := rng.randi_range(1, rings - 2)
			var p: Vector3 = skin.call(i, s)
			var n := (p - at - Vector3(0, rise * 0.1, 0)).normalized()
			var u := n.cross(Vector3(0.3, 0.1, 1)).normalized() * r * rng.randf_range(0.012, 0.028)
			var v := n.cross(u.normalized()) * u.length()
			var w := Color(0.62, 0.52, 0.38, 0.15)
			for t in 5:
				var a0 := TAU * t / 5.0
				var a1 := TAU * (t + 1) / 5.0
				_face(st, [p + n * u.length() * 0.6, p + u * cos(a0) + v * sin(a0), p + u * cos(a1) + v * sin(a1)], [w, w, w], 1)
	# Gills: folded all the way round, brightest by the stalk.
	var folds := segs * 2 if near else segs
	var hot := Color(1.0, 0.74, 0.36, 1.15)
	var mid := Color(0.98, 0.62, 0.27, 0.75)
	var edge := Color(0.72, 0.46, 0.24, 0.3)
	var under := func(k: int, f: float) -> Vector3:
		var a := TAU * k / folds
		var d := (0.05 * r if k % 2 == 0 else -0.02 * r) * sin(clampf(f, 0.0, 1.0) * PI * 0.9 + 0.2)
		var y: float = lerpf(-0.1 * r, float(rim.call(a)) + 0.12 * r, pow(f, 1.4)) - d
		return at + tilt * Vector3(cos(a) * lerpf(neck * 0.9, float(wide.call(a)) * 0.985, f), y, sin(a) * lerpf(neck * 0.9, float(wide.call(a)) * 0.985, f))
	for k in folds:
		for e in [[0.0, 0.5, hot, mid], [0.5, 1.0, mid, edge]]:
			var a: Vector3 = under.call(k, e[0])
			var b: Vector3 = under.call(k + 1, e[0])
			var c: Vector3 = under.call(k, e[1])
			var d: Vector3 = under.call(k + 1, e[1])
			var c0: Color = e[2] * (1.0 if k % 2 == 0 else 0.7)
			var c1: Color = e[3] * (1.0 if k % 2 == 0 else 0.7)
			_face(st, [a, c, b], [c0, c1, c0], -1)
			_face(st, [b, c, d], [c0, c1, c1], -1)
	if not near:
		return
	# The torn collar round the stalk.
	var flap := Color(0.66, 0.5, 0.34, 0.12)
	var n_flap := 14
	for k in n_flap:
		var a0 := TAU * k / n_flap
		var a1 := TAU * (k + 1) / n_flap
		var y0 := at.y - 0.2 * r
		var out := neck * 1.35
		var tip := (a0 + a1) * 0.5
		var c0 := Vector3(at.x + cos(a0) * neck, y0, at.z + sin(a0) * neck)
		var c1 := Vector3(at.x + cos(a1) * neck, y0, at.z + sin(a1) * neck)
		_face(st, [c0, c1, Vector3(at.x + cos(tip) * out, y0 - neck * rng.randf_range(0.35, 0.8), at.z + sin(tip) * out)], [flap, flap, flap], -1)
	# Spore threads from the rim, each with a bright drop.
	for k in int(8 + r * 7):
		var a := rng.randf() * TAU
		var f := rng.randf_range(0.72, 0.97)
		var root := at + tilt * Vector3(cos(a) * r * f, float(rim.call(a)) + 0.04 * r, sin(a) * r * f)
		var l := rng.randf_range(0.18, 0.5) * (0.6 + r * 0.32)
		var thread := Color(1.0, 0.8, 0.46, 0.9)
		var drop := Color(1.0, 0.86, 0.55, 2.4)
		var w := 0.008 + r * 0.0022
		var end := root - Vector3(0, l, 0)
		for d in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
			_face(st, [root - d, root + d, end], [thread, thread, thread], -1, [0.0, 0.0, l])
		var b := w * 3.6
		for t in 4:
			var a0 := PI * 0.5 * t
			var a1 := PI * 0.5 * (t + 1)
			var p0 := end + Vector3(cos(a0) * b, 0, sin(a0) * b)
			var p1 := end + Vector3(cos(a1) * b, 0, sin(a1) * b)
			_face(st, [end + Vector3(0, b * 1.9, 0), p0, p1], [drop, drop, drop], -1, [l, l, l])
			_face(st, [end - Vector3(0, b * 1.1, 0), p1, p0], [drop, drop, drop], -1, [l, l, l])


static func crystals(rng: RandomNumberGenerator) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rng.randi_range(4, 7)
	for c in n:
		var h := rng.randf_range(0.8, 2.6)
		var rad := rng.randf_range(0.12, 0.3)
		var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.5))
		var base := Vector3(rng.randf_range(-0.5, 0.5), -0.2, rng.randf_range(-0.5, 0.5))
		for s in 6:
			var t0 := TAU * s / 6.0
			var t1 := TAU * (s + 1) / 6.0
			var a := tilt * Vector3(cos(t0) * rad, 0, sin(t0) * rad) + base
			var b := tilt * Vector3(cos(t1) * rad, 0, sin(t1) * rad) + base
			var a2 := tilt * Vector3(cos(t0) * rad, h, sin(t0) * rad) + base
			var b2 := tilt * Vector3(cos(t1) * rad, h, sin(t1) * rad) + base
			var tip := tilt * Vector3(0, h + rad * 2.2, 0) + base
			for v in [a, a2, b, b, a2, b2, a2, tip, b2]:
				st.add_vertex(v)
	st.generate_normals()
	var col := Color.from_hsv(rng.randf_range(0.48, 0.85), 0.6, 1.0)
	var m := _mat(col * 0.6, col, 2.2, 0.15)
	m.metallic_specular = 0.9
	return [[st.commit(), m]]
