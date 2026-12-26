class_name WeaponModels
extends RefCounted
## Weapons built in code: katana, twin sabres, mace, spear, staff, gauntlets
## and the knight's shield. Same frame as the modelled swords: the blade runs
## along local +Y, the grip sits in the hand at the origin and the cutting edge
## faces +X. Meshes and materials are made once and shared.

## model id -> how it is carried. blade: the part that can cut or strike,
## metres along +Y. carry: where it rides when put away ("hip", "back" or
## "worn"). off: what the left hand holds ("" / "shield" / "twin").
const INFO := {
	"katana": {"blade": [0.12, 0.92], "carry": "hip", "off": ""},
	"twin_sabres": {"blade": [0.1, 0.68], "carry": "hip", "off": "twin"},
	"mace": {"blade": [0.38, 0.72], "carry": "back", "off": ""},
	"spear": {"blade": [0.75, 1.5], "carry": "back", "off": ""},
	"staff": {"blade": [0.35, 1.15], "carry": "back", "off": ""},
	"gauntlets": {"blade": [0.0, 0.16], "carry": "worn", "off": ""},
	"crown_sword": {"blade": [0.14, 0.9], "carry": "hip", "off": ""},
	"longsword": {"blade": [0.15, 1.07], "carry": "back", "off": ""},
	"kingsblade": {"blade": [0.15, 1.07], "carry": "back", "off": ""},
	"dawnbreaker": {"blade": [0.16, 1.05], "carry": "back", "off": ""},
	"falchion": {"blade": [0.12, 0.78], "carry": "hip", "off": ""},
	"cutlass": {"blade": [0.12, 0.74], "carry": "hip", "off": ""},
	"cinder_edge": {"blade": [0.13, 0.89], "carry": "hip", "off": ""},
	"frostbite": {"blade": [0.12, 0.86], "carry": "hip", "off": ""},
	"gloomfang": {"blade": [0.12, 0.8], "carry": "hip", "off": ""},
	"scholar_staff": {"blade": [0.35, 0.55], "carry": "back", "off": ""},
}
## Modelled in Blender (tools/blender/weapons.py), all in one painted material.
const MODELLED := ["crown_sword", "longsword", "kingsblade", "dawnbreaker", "falchion", "cutlass", "cinder_edge", "frostbite", "gloomfang", "bow", "arrow", "snare"]
## Modelled with pictures of their own (tools/blender/act1_props.py): <name>_albedo.png, <name>_normal.png.
const OWN := ["scholar_staff", "broom"]
const DEFAULT_INFO := {"blade": [0.15, 0.8], "carry": "hip", "off": ""}

static var _mats := {}
static var _meshes := {}


static func info(id: String) -> Dictionary:
	return INFO.get(id, DEFAULT_INFO)


static func has(id: String) -> bool:
	return INFO.has(id)


## A blade that needs both hands: no shield beside it.
static func two_handed(id: String) -> bool:
	return float(info(id).blade[1]) > 1.0


## A fresh copy of the weapon (its meshes are shared).
static func build(id: String) -> Node3D:
	if id in MODELLED or id in OWN:
		return _modelled(id)
	var n := Node3D.new()
	match id:
		"katana":
			_katana(n)
		"twin_sabres":
			_sabre(n)
		"mace":
			_mace(n)
		"spear":
			_spear(n)
		"staff":
			_staff(n)
	return n


static func _modelled(id: String) -> Node3D:
	var path := "res://assets/weapons/%s.glb" % id
	if not ResourceLoader.exists(path):
		return Node3D.new()
	var n: Node3D = (load(path) as PackedScene).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if id in OWN:
			mi.material_override = own("res://assets/weapons/" + id)
			continue
		for k in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(k)
			mi.set_surface_override_material(k, accent() if m and m.resource_name == "Accent" else painted())
	return n


## The material of a model that brought its own two pictures.
static func own(base: String, rough := 0.88) -> StandardMaterial3D:
	if not _mats.has(base):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(base + "_albedo.png")
		m.normal_enabled = true
		m.normal_texture = load(base + "_normal.png")
		m.roughness = rough
		_mats[base] = m
	return _mats[base]


# ---------- Materials ----------

## The painted sheet every modelled weapon wears (steel, leather, horn, ice ...).
static func painted() -> StandardMaterial3D:
	if not _mats.has("painted"):
		var m := StandardMaterial3D.new()
		m.resource_name = "Weapon"
		m.albedo_texture = load("res://assets/weapons/weapons_albedo.png")
		m.albedo_color = Color(1.24, 1.24, 1.24)   # the tints are kept at 1/1.6 of their strength
		m.vertex_color_use_as_albedo = true
		m.normal_enabled = true
		m.normal_texture = load("res://assets/weapons/weapons_normal.png")
		m.roughness_texture = load("res://assets/weapons/weapons_orm.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = m.roughness_texture
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.ao_enabled = true
		m.ao_texture = m.roughness_texture
		m.emission_enabled = true
		m.emission_texture = load("res://assets/weapons/weapons_glow.png")
		m.emission_energy_multiplier = 1.6
		_mats["painted"] = m
	return _mats["painted"]


## Inlay and stones: gold until the weapon's own glow lights them (ExplorerBody.set_blade_glow).
static func accent() -> StandardMaterial3D:
	if not _mats.has("accent"):
		var m := StandardMaterial3D.new()
		m.resource_name = "Accent"
		m.albedo_color = Color(0.86, 0.66, 0.3)
		m.metallic = 0.9
		m.roughness = 0.32
		_mats["accent"] = m
	return _mats["accent"]


static func _mat(key: String, c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


static func steel() -> StandardMaterial3D:
	return _mat("steel", Color(0.74, 0.76, 0.8), 0.24, 0.95)


static func iron() -> StandardMaterial3D:
	return _mat("iron", Color(0.34, 0.34, 0.36), 0.5, 0.85)


static func brass() -> StandardMaterial3D:
	return _mat("brass", Color(0.66, 0.5, 0.24), 0.38, 0.85)


static func leather() -> StandardMaterial3D:
	return _mat("leather", Color(0.24, 0.15, 0.09), 0.75)


static func ash() -> StandardMaterial3D:
	return _mat("ash", Color(0.5, 0.38, 0.25), 0.8)


static func lacquer() -> StandardMaterial3D:
	return _mat("lacquer", Color(0.05, 0.045, 0.05), 0.22)


# ---------- Parts ----------

static func _put(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _rod(r0: float, r1: float, h: float, sides := 12) -> CylinderMesh:
	var key := "rod:%.4f:%.4f:%.4f:%d" % [r0, r1, h, sides]
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.top_radius = r1
		c.bottom_radius = r0
		c.height = h
		c.radial_segments = sides
		c.rings = 1
		_meshes[key] = c
	return _meshes[key]


static func _ball(r: float, squash := 1.0) -> SphereMesh:
	var key := "ball:%.4f:%.3f" % [r, squash]
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0 * squash
		s.radial_segments = 14
		s.rings = 8
		_meshes[key] = s
	return _meshes[key]


## A blade: a diamond-section strip along a gently curved line. y0..y1 along
## +Y, `width` at the guard, `tip` of it left at the point's shoulder, `bow` =
## how far the point is swept back (-X), `thick` at the spine.
static func _blade(key: String, y0: float, y1: float, width: float, tip: float, bow: float, thick: float) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := 14
	var rows := []
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(y0, y1, t)
		var x := -bow * t * t
		var w := width * lerpf(1.0, tip, t)
		if t > 0.88:
			w *= maxf(0.02, 1.0 - (t - 0.88) / 0.12)
		var h := thick * lerpf(1.0, 0.7, t) * (1.0 if t < 0.97 else 0.2)
		# edge (+X), left flat, spine (-X), right flat: the ridge sits nearer the spine.
		var back := x - width * 0.42 * lerpf(1.0, tip, t)
		rows.append([Vector3(back + w, y, 0), Vector3(back + w * 0.32, y, h * 0.5), Vector3(back, y, 0), Vector3(back + w * 0.32, y, -h * 0.5)])
	for i in n:
		for k in 4:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i][(k + 1) % 4]
			var c: Vector3 = rows[i + 1][(k + 1) % 4]
			var d: Vector3 = rows[i + 1][k]
			for v in [a, d, b, b, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	_meshes[key] = st.commit()
	return _meshes[key]


static func _katana(n: Node3D) -> void:
	_put(n, _blade("katana", 0.1, 0.92, 0.032, 0.78, 0.07, 0.009), steel())
	_put(n, _rod(0.042, 0.042, 0.008, 18), iron(), Vector3(0, 0.095, 0))
	_put(n, _rod(0.02, 0.018, 0.022), brass(), Vector3(-0.002, 0.112, 0))
	_put(n, _rod(0.0165, 0.0155, 0.27), lacquer(), Vector3(0, -0.045, 0))
	# The cord wrap: crossed turns up the grip.
	for i in 9:
		for s in [-1.0, 1.0]:
			_put(n, _rod(0.0178, 0.0178, 0.009, 10), leather(), Vector3(0, -0.16 + i * 0.029, 0), Vector3(0, 0, s * 0.42))
	_put(n, _rod(0.018, 0.0175, 0.016), iron(), Vector3(0, -0.186, 0))


static func _sabre(n: Node3D) -> void:
	_put(n, _blade("sabre", 0.06, 0.68, 0.036, 0.7, 0.1, 0.008), steel())
	_put(n, _rod(0.016, 0.0145, 0.15), leather(), Vector3(0, -0.015, 0))
	_put(n, _ball(0.02, 0.8), brass(), Vector3(0, -0.1, 0))
	# The knuckle bow, from the guard round to the pommel.
	var prev := Vector3(0.05, 0.055, 0)
	for i in range(1, 9):
		var a := PI * i / 8.0
		var p := Vector3(0.012 + 0.058 * sin(a) + 0.038 * (1.0 - i / 8.0), 0.055 - 0.155 * i / 8.0, 0)
		var d := p - prev
		_put(n, _rod(0.0045, 0.0045, d.length() + 0.004, 6), brass(), (p + prev) * 0.5, Vector3(0, 0, atan2(-d.x, d.y)))
		prev = p
	_put(n, _rod(0.0055, 0.0055, 0.1, 8), brass(), Vector3(0, 0.057, 0), Vector3(0, 0, PI * 0.5))


static func _mace(n: Node3D) -> void:
	_put(n, _rod(0.0145, 0.013, 0.6), iron(), Vector3(0, 0.24, 0))
	_put(n, _rod(0.018, 0.017, 0.2), leather(), Vector3(0, 0.0, 0))
	for y in [-0.1, 0.1]:
		_put(n, _rod(0.021, 0.021, 0.014), brass(), Vector3(0, y, 0))
	_put(n, _ball(0.024, 0.9), brass(), Vector3(0, -0.122, 0))
	_put(n, _rod(0.03, 0.022, 0.17), steel(), Vector3(0, 0.6, 0))
	if not _meshes.has("flange"):
		# One flange: a kite that juts out from the core, bevelled.
		_meshes["flange"] = ExplorerBody._extrude(PackedVector2Array([Vector2(-0.085, 0.018), Vector2(-0.035, 0.062),
			Vector2(0.02, 0.078), Vector2(0.06, 0.05), Vector2(0.085, 0.016)]), 0.014, 0.004)
	for k in 7:
		_put(n, _meshes["flange"], steel(), Vector3(0, 0.6, 0), Vector3(0, TAU * k / 7.0, 0))
	_put(n, _rod(0.02, 0.002, 0.06), steel(), Vector3(0, 0.71, 0))


static func _spear(n: Node3D) -> void:
	_put(n, _rod(0.0165, 0.0145, 1.95), ash(), Vector3(0, 0.25, 0))
	_put(n, _rod(0.004, 0.017, 0.07), iron(), Vector3(0, -0.75, 0))
	for y in [-0.02, 0.05]:
		_put(n, _rod(0.0185, 0.0185, 0.05), leather(), Vector3(0, y, 0))
	_put(n, _rod(0.02, 0.013, 0.13), iron(), Vector3(0, 1.22, 0))
	if not _meshes.has("leaf"):
		_meshes["leaf"] = _leaf(0.27, 0.034, 0.012)
	_put(n, _meshes["leaf"], steel(), Vector3(0, 1.27, 0))
	# Cord whipping under the head, with two loose ends.
	for i in 5:
		_put(n, _rod(0.0175, 0.0175, 0.007), _mat("cord", Color(0.55, 0.2, 0.14), 0.9), Vector3(0, 1.1 + i * 0.011, 0))
	for s in [-1.0, 1.0]:
		_put(n, _rod(0.002, 0.004, 0.09, 5), _mat("cord", Color(0.55, 0.2, 0.14), 0.9), Vector3(0.012 * s, 1.055, 0.012), Vector3(0.1, 0, 0.16 * s))


## A leaf-shaped spearhead with a raised middle rib.
static func _leaf(length: float, half_w: float, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := 10
	var rows := []
	for i in n + 1:
		var t := float(i) / n
		var w := half_w * maxf(0.03, sin(PI * pow(t * 0.86 + 0.14, 0.72)))
		var h := thick * lerpf(1.0, 0.25, t)
		rows.append([Vector3(w, length * t, 0), Vector3(0, length * t, h), Vector3(-w, length * t, 0), Vector3(0, length * t, -h)])
	for i in n:
		for k in 4:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i][(k + 1) % 4]
			var c: Vector3 = rows[i + 1][(k + 1) % 4]
			var d: Vector3 = rows[i + 1][k]
			for v in [a, d, b, b, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _staff(n: Node3D) -> void:
	_put(n, _rod(0.0185, 0.0175, 1.9), ash(), Vector3(0, 0.2, 0))
	for e in [-0.72, 1.12]:
		_put(n, _rod(0.0225, 0.0225, 0.08), iron(), Vector3(0, e, 0))
	for y in [-0.05, 0.0, 0.05, 0.42, 0.47]:
		_put(n, _rod(0.0205, 0.0205, 0.035), leather(), Vector3(0, y, 0))


## A heater shield: painted face, iron rim and boss. Face towards +Z, top +Y.
static func shield(face: Color, trim: Color) -> Node3D:
	var n := Node3D.new()
	if not _meshes.has("shield"):
		_meshes["shield"] = _shield_mesh(0.27, 0.62, 0.075, 0.0)
		_meshes["shield_rim"] = _shield_rim(0.27, 0.62, 0.075)
	_put(n, _meshes["shield"], _mat("shield:" + face.to_html(false), face, 0.6))
	_put(n, _meshes["shield_rim"], iron())
	_put(n, _ball(0.05, 0.7), _mat("boss:" + trim.to_html(false), trim, 0.35, 0.8), Vector3(0, 0.05, 0.078))
	_put(n, _rod(0.066, 0.066, 0.008, 18), iron(), Vector3(0, 0.05, 0.073), Vector3(PI * 0.5, 0, 0))
	for p in [Vector2(-0.19, 0.24), Vector2(0.19, 0.24), Vector2(-0.17, -0.02), Vector2(0.17, -0.02), Vector2(0, -0.24)]:
		_put(n, _ball(0.011, 0.8), iron(), Vector3(p.x, p.y, _bulge(p.x, 0.27, 0.075) + 0.004))
	return n


static func _bulge(x: float, hw: float, deep: float) -> float:
	return deep * (1.0 - pow(absf(x) / hw, 2.0) * 0.85)


## The shield's outline: half its width at height v (0 = point, 1 = top edge).
static func _shield_half(hw: float, v: float) -> float:
	return hw * (1.0 if v > 0.55 else sin(PI * 0.5 * clampf(v / 0.55, 0.0, 1.0)) * 0.96 + 0.04 * v)


static func _shield_mesh(hw: float, height: float, deep: float, _x: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var cols := 12
	for side in [1.0, -1.0]:
		for r in rows:
			for c in cols:
				var q := []
				for e in [[r, c], [r, c + 1], [r + 1, c], [r + 1, c + 1]]:
					var v := float(e[0]) / rows
					var u := float(e[1]) / cols * 2.0 - 1.0
					var x := u * _shield_half(hw, v)
					q.append(Vector3(x, (v - 0.55) * height, _bulge(x, hw, deep) - (0.0 if side > 0.0 else 0.014)))
				var order := [0, 2, 1, 1, 2, 3] if side > 0.0 else [0, 1, 2, 1, 3, 2]
				for k in order:
					st.set_smooth_group(0 if side > 0.0 else 1)
					st.set_uv(Vector2(q[k].x, q[k].y))
					st.add_vertex(q[k])
	st.index()
	st.generate_normals()
	return st.commit()


static func _shield_rim(hw: float, height: float, deep: float) -> ArrayMesh:
	var pts := []
	for i in 15:
		var v := i / 14.0
		var x := _shield_half(hw, v)
		pts.append(Vector3(x, (v - 0.55) * height, _bulge(x, hw, deep) - 0.006))
	for i in range(1, 9):
		var x := lerpf(hw, -hw, i / 8.0)
		pts.append(Vector3(x, 0.45 * height, _bulge(x, hw, deep) - 0.006))
	for i in range(13, 0, -1):
		var v := i / 14.0
		var x := -_shield_half(hw, v)
		pts.append(Vector3(x, (v - 0.55) * height, _bulge(x, hw, deep) - 0.006))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		var f := (b - a).normalized()
		var s := f.cross(Vector3(0, 0, 1)).normalized()
		var u := s.cross(f)
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var o0 := (s * cos(a0) + u * sin(a0)) * 0.011
			var o1 := (s * cos(a1) + u * sin(a1)) * 0.011
			for v in [a + o0, b + o0, a + o1, a + o1, b + o0, b + o1]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	return st.commit()
