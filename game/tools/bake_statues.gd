extends SceneTree
## Makes the people who stand in the treasury of Kesargarh, as gold: one still mesh each, with light and dark in its
## corners (shaders/spatial_gold.gdshader, "painted"), and a second one with a tenth of the triangles for the crowd.
##   godot --headless --path game -s res://tools/bake_statues.gd        (editor binary: it simplifies meshes)
##   ~/bpyenv/bin/python tools/creatures/statues_far.py                 (then the light ones, out of what this leaves in /tmp)
## Writes assets/statues/paid_<n>.res; the second step paid_far.glb.   Author: Claude (NAMAROTH).
## With "-- kin" instead: assets/statues/kin_<n>.res, the row that gets up behind you (Ancestral Awakening).

const DIR := "res://assets/statues/"
const NEAR_TRIS := 9000
## [what they wear, how they stood when they were told, how far into it, scale]
var WHO := [
	[{"model": "male", "from": "desert", "seed": 11}, "Idle_Talking", 0.8, 1.0], [{"model": "female", "from": "desert", "seed": 12}, "Reach_Out", 0.5, 1.0],
	[{"model": "male", "from": "desert", "seed": 13}, "Arms_Folded", 0.4, 1.0], [{"model": "female", "from": "desert", "seed": 14}, "Hands_Behind", 0.2, 1.0],
	[{"model": "male", "from": "desert", "seed": 21}, "Yield_Up", 0.3, 1.0], [{"model": "female", "from": "desert", "seed": 22}, "Walk", 0.3, 1.0],
	[{"model": "male", "from": "desert", "seed": 23}, "Kneel_Pray", 0.3, 1.0], [{"model": "female", "from": "desert", "seed": 30}, "Idle_Talking", 2.1, 1.0],
	[{"model": "male", "from": "desert", "seed": 25}, "Jog_Fwd", 0.25, 1.0], [{"model": "male", "from": "desert", "seed": 35}, "Idle", 0.3, 0.66],
	[{"model": "female", "from": "desert", "seed": 36}, "Idle", 1.3, 0.70], [{"model": "male", "from": "desert", "seed": 41}, "Hit_Chest", 0.35, 1.0],
]

const KIN := [
	[{"model": "male", "from": "south", "seed": 7506, "skin": 4, "hair": Color(0.8, 0.8, 0.78)}, "Walk", 0.15, 1.0], [{"model": "female", "from": "south", "seed": 7514, "skin": 3}, "Walk", 0.55, 1.0],
	[{"model": "male", "from": "south", "seed": 7517, "skin": 3}, "Command", 0.45, 1.0], [{"model": "female", "from": "south", "seed": 7512, "skin": 3, "hair": Color(0.8, 0.8, 0.78)}, "Walk", 0.85, 1.0],
	[{"model": "male", "from": "south", "seed": 7508, "skin": 3}, "Walk", 0.40, 1.0]]


func _init() -> void:
	await process_frame
	var name_ := "paid"
	var most := NEAR_TRIS
	if "kin" in OS.get_cmdline_user_args():
		WHO = KIN
		name_ = "kin"
		most = 4200
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for i in WHO.size():
		var b := ExplorerBody.new()
		var o: Dictionary = WHO[i][0].duplicate()
		if WHO[i][3] < 0.9:
			o["big_head"] = 1.25
		b.outfit = o
		root.add_child(b)
		for k in 3:
			await process_frame
		if not b.anim.has_animation(WHO[i][1]):
			print("no clip ", WHO[i][1])
		b.play(WHO[i][1], 0.0)
		b.anim.seek(float(WHO[i][2]), true)
		b.anim.pause()
		for k in 3:
			await process_frame
		var whole := _still(b, float(WHO[i][3]))
		b.queue_free()
		var near := _simpler(whole, most)
		var f := FileAccess.open("/tmp/statue_%s%d.bin" % ["" if name_ == "paid" else name_, i], FileAccess.WRITE)
		f.store_32(whole[Mesh.ARRAY_VERTEX].size())
		f.store_32(whole[Mesh.ARRAY_INDEX].size())
		f.store_buffer((whole[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
		f.store_buffer((whole[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array())
		f.store_buffer((whole[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
		f.close()
		ResourceSaver.save(near, DIR + "%s_%d.res" % [name_, i], ResourceSaver.FLAG_COMPRESS)
		print("%s_%d: %d -> %d triangles" % [name_, i, whole[Mesh.ARRAY_INDEX].size() / 3, _tris(near)])
	quit()


static func _tris(m: Mesh) -> int:
	return m.surface_get_array_index_len(0) / 3


## Everything they wear in one piece, as they stand.
func _still(b: ExplorerBody, scale: float) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or Gilded._hair(mi):
			continue
		var m: Mesh = mi.mesh
		var t := b.global_transform.affine_inverse() * (b.skeleton.global_transform if mi.skin else mi.global_transform)
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			if mi.skin:
				_posed(a, mi.skin, b.skeleton)
			var g: ShaderMaterial = Gilded.material(mi.get_active_material(s))
			var tex: Texture2D = g.get_shader_parameter("look")
			var img: Image
			if tex:
				img = tex.get_image()
				if img.is_compressed():
					img.decompress()
				while img.get_width() > 512:
					img.shrink_x2()
			var first := v.size()
			var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var an: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var uv = a[Mesh.ARRAY_TEX_UV]
			for k in av.size():
				v.append(t * av[k] * scale)
				n.append((t.basis * an[k]).normalized())
				var q := Color(0.5, 0.5, 0.5)
				if img and uv != null:
					q = img.get_pixel(clampi(int(fposmod(uv[k].x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(uv[k].y, 1.0) * img.get_height()), 0, img.get_height() - 1)).srgb_to_linear()
				c.append(q)
			if a[Mesh.ARRAY_INDEX] == null:
				for k in av.size():
					ix.append(first + k)
			else:
				for k: int in a[Mesh.ARRAY_INDEX]:
					ix.append(first + k)
	# (corners in the same place, looking nearly the same way, are one)
	var seen := {}
	var to := PackedInt32Array()
	var wv := PackedVector3Array()
	var wn := PackedVector3Array()
	var wc := PackedColorArray()
	for k in v.size():
		var key := Vector3i((v[k] * 1500.0).round())
		var hit := -1
		for j: int in seen.get(key, []):
			if wn[j].dot(n[k]) > 0.6:
				hit = j
				break
		if hit < 0:
			hit = wv.size()
			wv.append(v[k])
			wn.append(n[k])
			wc.append(c[k])
			if not seen.has(key):
				seen[key] = []
			seen[key].append(hit)
		to.append(hit)
	var out_ix := PackedInt32Array()
	for k in range(0, ix.size(), 3):
		var x := [to[ix[k]], to[ix[k + 1]], to[ix[k + 2]]]
		if x[0] != x[1] and x[1] != x[2] and x[0] != x[2]:
			out_ix.append_array(PackedInt32Array(x))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = wv
	out[Mesh.ARRAY_NORMAL] = wn
	out[Mesh.ARRAY_COLOR] = wc
	out[Mesh.ARRAY_INDEX] = out_ix
	return out


## Moves every point to where the bones have it.
static func _posed(a: Array, skin: Skin, sk: Skeleton3D) -> void:
	var x: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if skin.get_bind_name(i) != &"":
			bone = sk.find_bone(skin.get_bind_name(i))
		x.append(sk.get_bone_global_pose(maxi(bone, 0)) * skin.get_bind_pose(i))
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var per: int = a[Mesh.ARRAY_BONES].size() / v.size()
	for k in v.size():
		var p := Vector3.ZERO
		var d := Vector3.ZERO
		for j in per:
			var w: float = a[Mesh.ARRAY_WEIGHTS][k * per + j]
			if w > 0.0:
				var t: Transform3D = x[a[Mesh.ARRAY_BONES][k * per + j]]
				p += t * v[k] * w
				d += t.basis * n[k] * w
		v[k] = p
		n[k] = d
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n


## The same with about so many triangles (the nearest step the engine's simplifier gives), and lighter ones for afar.
func _simpler(a: Array, want: int) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var best: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		var q := im.get_surface_lod_indices(0, l)
		if absi(q.size() / 3 - want) < absi(best.size() / 3 - want):
			best = q
	var to := {}
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for k: int in best:
		if not to.has(k):
			to[k] = v.size()
			v.append(a[Mesh.ARRAY_VERTEX][k])
			n.append(a[Mesh.ARRAY_NORMAL][k])
			c.append(a[Mesh.ARRAY_COLOR][k])
		ix.append(to[k])
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_INDEX] = ix
	var lighter := ImporterMesh.new()
	lighter.add_surface(Mesh.PRIMITIVE_TRIANGLES, out)
	if want > 3000:
		lighter.generate_lods(60.0, 25.0, [])
	return lighter.get_mesh()
