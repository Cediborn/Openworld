extends SceneTree
## Makes the cheap far version of a Blender site for the region streamer:
##   godot --headless --path game -s res://tools/make_far_site.gd -- red_fort white_castle
## Reads assets/sites/<site>.glb, leaves out the interiors (meshes named *_inside),
## groups the outside by colour (each material's albedo times its texture's average),
## simplifies each group with the engine's mesh simplifier (meshoptimizer, editor
## binary only), keeps only the vertices still used, and writes
## assets/sites/<site>_far.res: one ArrayMesh, a flat-shaded plain colour per surface.
## Seen from a few hundred metres it reads as the castle at a fraction of the memory.

## Target share of the triangles kept (per colour group), and a floor.
const KEEP := 0.35
## (a well full of small steps can do with less)
const KEEP_OF := {"jharna": 0.12, "bazaar": 0.10, "weighing_court": 0.10, "foundry": 0.06, "old_town": 0.05}
const MIN_TRIS := 400
## Colours closer than this (per channel, 0..1) share a surface.
const COLOUR_STEP := 0.08
## Corners closer than this (metres) are welded before simplifying.
const WELD := 0.02
## Flat-shaded plain colour (faces lit like the full model's).
const FLAT := preload("res://shaders/spatial_far_flat.gdshader")


func _init() -> void:
	var sites := OS.get_cmdline_user_args()
	if sites.is_empty():
		push_error("name the sites, e.g. -- red_fort white_castle")
		quit(1)
		return
	await process_frame   # (code-built places need the tree to be running)
	for site in sites:
		_make(site)
		await process_frame
	quit()


func _make(site: String) -> void:
	var root: Node3D
	var meshes: Array = []
	if ResourceLoader.exists("res://assets/sites/%s.glb" % site):
		root = (load("res://assets/sites/%s.glb" % site) as PackedScene).instantiate()
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if not mi.name.ends_with("_inside"):
				meshes.append(mi)
	else:
		# A place built in code (Fortress family): build it, take its batched meshes.
		root = _build_coded(site)
		if root == null:
			push_error("unknown site " + site)
			return
		meshes = root._visuals
	var groups := {}   # colour key -> {colour, verts, normals, indices}
	var tris_in := 0
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var xf := _to_root(mi, root)
		var nb := xf.basis.inverse().transposed()
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n = arr[Mesh.ARRAY_NORMAL]
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx == null or (idx as PackedInt32Array).is_empty():
				idx = PackedInt32Array(range(v.size()))
			var mat := mi.get_active_material(s)
			var col := _colour(mat)
			var key := Vector3i(roundi(col.r / COLOUR_STEP), roundi(col.g / COLOUR_STEP), roundi(col.b / COLOUR_STEP))
			var g: Dictionary = groups.get_or_add(key, {"colour": col, "verts": PackedVector3Array(), "normals": PackedVector3Array(), "indices": PackedInt32Array()})
			var base: int = (g.verts as PackedVector3Array).size()
			for i in v.size():
				g.verts.append(xf * v[i])
				g.normals.append((nb * (n[i] if n != null else Vector3.UP)).normalized())
			for i in idx:
				g.indices.append(base + i)
			tris_in += (idx as PackedInt32Array).size() / 3
	root.queue_free()

	var out := ArrayMesh.new()
	var tris_out := 0
	for key in groups:
		var g: Dictionary = groups[key]
		# Weld corners that share a spot (the models are flat-shaded: every face has
		# its own corners, which leaves the simplifier nothing it may merge).
		var welded := _weld(g.verts, g.indices)
		g.verts = welded[0]
		g.indices = welded[1]
		g.normals = _smooth_normals(g.verts, g.indices)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.verts
		arrays[Mesh.ARRAY_NORMAL] = g.normals
		arrays[Mesh.ARRAY_INDEX] = g.indices
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		im.generate_lods(25.0, 60.0, [])
		var want := maxi(MIN_TRIS, int((g.indices as PackedInt32Array).size() / 3 * float(KEEP_OF.get(site, KEEP))))
		var best: PackedInt32Array = g.indices
		for l in im.get_surface_lod_count(0):
			var li := im.get_surface_lod_indices(0, l)
			if li.size() / 3 >= want or best.size() / 3 > want * 4:
				best = li
		var compact := _compact(g.verts, g.normals, best)
		var mat := ShaderMaterial.new()
		mat.shader = FLAT
		mat.set_shader_parameter("albedo", g.colour)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, compact)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		tris_out += (compact[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var dst := "res://assets/sites/%s_far.res" % site
	ResourceSaver.save(out, dst, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d -> %d triangles in %d colour groups, %s (%.2f MB)" % [site, tris_in, tris_out, groups.size(), dst, FileAccess.get_file_as_bytes(dst).size() / 1e6])


## Builds a code-made place standalone, as its unit test does (landmarks.json entry by id).
func _build_coded(id: String) -> Node3D:
	var data := WorldData.new()
	data.load_data()
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var entry := {}
	for e: Dictionary in lm.landmarks:
		if str(e.get("id", "")) == id:
			entry = e.duplicate()
	if entry.is_empty():
		return null
	entry["y"] = data.terrain_height(float(entry.x), float(entry.z))
	match str(entry.kind):
		"edo_town":
			var village := Village.new()
			root.add_child(village)
			var t := Hanakawa.new()
			root.add_child(t)
			t.setup_town(data, entry, village)
			return t
		"fortress":
			var f := Fortress.new()
			root.add_child(f)
			f.setup(data, entry)
			return f
	return null


## The node's transform relative to the scene root (the scene is not in a tree).
func _to_root(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


## What a material looks like from far away: albedo colour times its texture's average.
func _colour(mat: Material) -> Color:
	if not mat is BaseMaterial3D:
		return Color(0.6, 0.6, 0.6)
	var m := mat as BaseMaterial3D
	var c := m.albedo_color
	if m.albedo_texture:
		var img := m.albedo_texture.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
			c *= img.get_pixel(0, 0)
	return Color(c.r, c.g, c.b, 1.0)


## One vertex per spot (to WELD metres), triangles renumbered; degenerate ones dropped.
func _weld(verts: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var at := {}
	var v := PackedVector3Array()
	var map := PackedInt32Array()
	map.resize(verts.size())
	for i in verts.size():
		var k := Vector3i((verts[i] / WELD).round())
		if not at.has(k):
			at[k] = v.size()
			v.append(verts[i])
		map[i] = at[k]
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := map[idx[t]]
		var b := map[idx[t + 1]]
		var c := map[idx[t + 2]]
		if a != b and b != c and a != c:
			out.append_array([a, b, c])
	return [v, out]


## Area-weighted vertex normals.
func _smooth_normals(verts: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var f := (verts[idx[t + 1]] - verts[idx[t]]).cross(verts[idx[t + 2]] - verts[idx[t]])
		for k in 3:
			n[idx[t + k]] += f
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 0.0 else Vector3.UP
	return n


## Arrays holding only the vertices `idx` uses, renumbered.
func _compact(verts: PackedVector3Array, normals: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var remap := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var out_i := PackedInt32Array()
	for i in idx:
		if not remap.has(i):
			remap[i] = v.size()
			v.append(verts[i])
			n.append(normals[i])
		out_i.append(remap[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = out_i
	return arrays
