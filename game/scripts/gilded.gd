class_name Gilded
extends RefCounted
## Turns somebody (or something) to gold, and back. The gold is a second skin that climbs from their feet; when it has
## reached the top it takes the place of what they were painted with, and they cost no more than before.
##   Gilded.turn(body)          at once
##   Gilded.climb(body, 1.6)    from the feet up, in so many seconds; the pose they have then is the one they keep
##   Gilded.back(body, 1.2)     the other way
##   Gilded.half(body)          only one side of them (the Paid)
## shaders/spatial_gold.gdshader.

const SHADER := preload("res://shaders/spatial_gold.gdshader")
const TALL := 2.1

static var _mats := {}


## The gold for one material: its picture, seen in gold.
static func material(was: Material, more := {}) -> ShaderMaterial:
	var key := [was, more.get("side", 0.0), more.get("own", false)]
	if _mats.has(key) and not more.get("own", false):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var look: Texture2D
	var bumps: Texture2D
	if was is BaseMaterial3D:
		look = was.albedo_texture
		bumps = was.normal_texture if was.normal_enabled else null
	elif was is ShaderMaterial:
		for n: String in ["look", "albedo_tex", "albedo"]:
			var t = was.get_shader_parameter(n)
			if look == null and t is Texture2D:
				look = t
		for n: String in ["bumps", "normal_tex", "normal"]:
			var t = was.get_shader_parameter(n)
			if bumps == null and t is Texture2D:
				bumps = t
	if look:
		m.set_shader_parameter("look", look)
	if bumps:
		m.set_shader_parameter("bumps", bumps)
	for k: String in more:
		if k != "own":
			m.set_shader_parameter(k, more[k])
	if not more.get("own", false):
		_mats[key] = m
	return m


## Everything of theirs that is drawn. (Strands and lashes are single hairs: gold has none.)
static func _parts(of: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.visible or mi.has_meta("was_seen"):
			out.append(mi)
	return out


static func _hair(mi: MeshInstance3D) -> bool:
	var m := mi.get_active_material(0)
	return m is ShaderMaterial and m.shader and m.shader.resource_path.ends_with("strands.gdshader")


static func is_gold(of: Node) -> bool:
	return of.has_meta("gold")


static func turn(of: Node) -> void:
	hold_still(of, true)
	of.set_meta("gold", true)
	for mi in _parts(of):
		mi.material_overlay = null
		if mi.has_meta("was_painted"):
			continue
		if _hair(mi):
			mi.set_meta("was_seen", true)
			mi.visible = false
			continue
		var was := []
		var whole := mi.material_override
		mi.set_meta("whole", whole)
		mi.material_override = null
		for s in mi.mesh.get_surface_count():
			was.append(mi.get_surface_override_material(s))
			mi.set_surface_override_material(s, material(whole if whole else mi.get_active_material(s)))
		mi.set_meta("was_painted", was)


## What they were, at once.
static func undo(of: Node) -> void:
	if of.has_meta("gold"):
		of.remove_meta("gold")
	for mi in _parts(of):
		mi.material_overlay = null
		if mi.has_meta("was_seen"):
			mi.remove_meta("was_seen")
			mi.visible = true
		if mi.has_meta("was_painted"):
			var was: Array = mi.get_meta("was_painted")
			for s in was.size():
				mi.set_surface_override_material(s, was[s])
			mi.material_override = mi.get_meta("whole")
			mi.remove_meta("was_painted")
			mi.remove_meta("whole")
	hold_still(of, false)


## In the pose they are in.
static func hold_still(of: Node, still: bool) -> void:
	if of is ExplorerBody and of.anim:
		of.set_process(not still)
		if still:
			of.anim.pause()
		else:
			of.anim.play()
		if of._head_mod:
			of._head_mod.active = false


## The second skin over each piece, up to a height.
static func _skin(of: Node, level: float) -> Array:
	var out := []
	for mi in _parts(of):
		if _hair(mi):
			continue
		var m := material(mi.material_override if mi.material_override else mi.get_active_material(0), {"own": true, "level": level})
		mi.material_overlay = m
		out.append([mi, m])
	return out


static func climb(of: Node3D, secs := 1.6, tall := TALL) -> Tween:
	hold_still(of, true)
	of.set_meta("gold", true)
	var skins := _skin(of, 0.0)
	var tw := of.create_tween()
	tw.tween_method(func(y: float) -> void:
		for s: Array in skins:
			(s[1] as ShaderMaterial).set_shader_parameter("level", y), 0.0, tall, secs).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(turn.bind(of))
	return tw


static func back(of: Node3D, secs := 1.4, tall := TALL) -> Tween:
	undo(of)
	hold_still(of, true)
	var skins := _skin(of, tall)
	var tw := of.create_tween()
	tw.tween_method(func(y: float) -> void:
		for s: Array in skins:
			(s[1] as ShaderMaterial).set_shader_parameter("level", y), tall, 0.0, secs).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		for s: Array in skins:
			if is_instance_valid(s[0]):
				s[0].material_overlay = null
		hold_still(of, false))
	return tw


## One side of them is gold, and they walk about like that.
static func half(of: Node3D) -> void:
	for mi in _parts(of):
		if not _hair(mi):
			mi.material_overlay = material(mi.material_override if mi.material_override else mi.get_active_material(0), {"side": 1.0})


# ---------- One hand ----------

static var _hands := {}

## Only the left hand (and as much of the wrist as belongs to it): a thin skin of gold over whatever is worn there.
## Answers with its material (set "level"), or null.
static func hand_of(b: ExplorerBody, level: float) -> ShaderMaterial:
	if b.skeleton == null:
		return null
	drop_hand(b)
	var m := material(null, {"own": true, "level": level})
	var out := []
	for mi: MeshInstance3D in b.skeleton.find_children("*", "MeshInstance3D", false, false):
		if mi.skin == null or mi.mesh == null or not mi.visible or mi.has_meta("golden"):
			continue
		var key := [mi.mesh, mi.skin]
		if not _hands.has(key):
			_hands[key] = _hand_mesh(mi.mesh, mi.skin, b.skeleton)
		if _hands[key] == null:
			continue
		var g := MeshInstance3D.new()
		g.mesh = _hands[key]
		g.skin = mi.skin
		g.material_override = m
		g.set_meta("golden", true)
		b.skeleton.add_child(g)
		g.skeleton = NodePath("..")
		out.append(g)
	b.set_meta("golden_hand", out)
	return m if not out.is_empty() else null


static func drop_hand(b: ExplorerBody) -> void:
	for g in b.get_meta("golden_hand", []):
		if is_instance_valid(g):
			g.queue_free()
	if b.has_meta("golden_hand"):
		b.remove_meta("golden_hand")


static func _hand_mesh(mesh: Mesh, skin: Skin, sk: Skeleton3D) -> ArrayMesh:
	return part(mesh, skin, sk, func(n: String) -> bool:
		return n.begins_with("Left") and ("Hand" in n or "Thumb" in n or "Index" in n or "Middle" in n or "Ring" in n or "Little" in n), 0.0022)


## The part of something worn that hangs on certain bones (mine: a bone's name -> bool), as a mesh of its own, out
## metres further from the skin. null: next to nothing of it does. A triangle belongs to the bones that have most of it,
## so two parts whose bones are different never share one, and together they are the whole.
static func part(mesh: Mesh, skin: Skin, sk: Skeleton3D, mine: Callable, out := 0.0) -> ArrayMesh:
	var of_part := {}
	for i in skin.get_bind_count():
		var n := str(skin.get_bind_name(i))
		if n == "":
			n = sk.get_bone_name(skin.get_bind_bone(i))
		if mine.call(n):
			of_part[i] = true
	if of_part.is_empty():
		return null
	var made: ArrayMesh = null
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_INDEX] == null:
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bones = a[Mesh.ARRAY_BONES]
		var weights = a[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / maxi(1, v.size())
		var share := PackedFloat32Array()
		share.resize(v.size())
		for k in v.size():
			var w := 0.0
			for j in per:
				if of_part.has(bones[k * per + j]):
					w += weights[k * per + j]
			share[k] = w
		var to := {}
		var from: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		var ni := PackedInt32Array()
		for k in range(0, from.size(), 3):
			if share[from[k]] + share[from[k + 1]] + share[from[k + 2]] <= 1.5:
				continue
			for q in 3:
				var i := from[k + q]
				if not to.has(i):
					to[i] = keep.size()
					keep.append(i)
				ni.append(to[i])
		if ni.size() < 60:
			continue
		var uv = a[Mesh.ARRAY_TEX_UV]
		var tan = a[Mesh.ARRAY_TANGENT]
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nu := PackedVector2Array()
		var nt := PackedFloat32Array()
		var nb := PackedInt32Array()
		var nw := PackedFloat32Array()
		for i in keep:
			nv.append(v[i] + n[i] * out)
			nn.append(n[i])
			if uv != null:
				nu.append(uv[i])
			if tan != null:
				for j in 4:
					nt.append(tan[i * 4 + j])
			for j in per:
				nb.append(bones[i * per + j])
				nw.append(weights[i * per + j])
		var q := []
		q.resize(Mesh.ARRAY_MAX)
		q[Mesh.ARRAY_VERTEX] = nv
		q[Mesh.ARRAY_NORMAL] = nn
		if uv != null:
			q[Mesh.ARRAY_TEX_UV] = nu
		if tan != null:
			q[Mesh.ARRAY_TANGENT] = nt
		q[Mesh.ARRAY_BONES] = nb
		q[Mesh.ARRAY_WEIGHTS] = nw
		q[Mesh.ARRAY_INDEX] = ni
		if made == null:
			made = ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return made
