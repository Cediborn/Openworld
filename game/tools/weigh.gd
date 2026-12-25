extends SceneTree
## Weighs what the running world holds in memory, kind by kind: pictures, models, animations,
## sounds, colliders, crowds of instances. Counts every loaded file of the project (whoever holds
## it) and everything the nodes hold that was made by code. For finding memory to save.
## godot --headless --path game -s res://tools/weigh.gd -- --mobile [top=30] [at=x,z]

var seen := {}
var kinds := {}          # kind -> bytes
var items := {}          # kind -> [[bytes, what]]


func add(kind: String, bytes: int, what: String) -> void:
	kinds[kind] = int(kinds.get(kind, 0)) + bytes
	if not items.has(kind):
		items[kind] = []
	items[kind].append([bytes, what])


func name_of(r: Resource, by: String) -> String:
	return r.resource_path if r.resource_path != "" else "<%s> %s" % [r.get_class(), by]


func texture(t: Variant, by: String) -> void:
	if not t is Texture or seen.has(t):
		return
	seen[t] = true
	if t is ViewportTexture or t is AtlasTexture:
		if t is AtlasTexture:
			texture(t.atlas, by)
		return
	if t is Texture2D:
		var img: Image = t.get_image()
		if img:
			add("pictures from files" if t.resource_path != "" else "pictures made by code", img.get_data_size(), "%s %dx%d format %d" % [name_of(t, by), img.get_width(), img.get_height(), img.get_format()])
	elif t is TextureLayered:
		var n := 0
		for i: int in t.get_layers():
			var img: Image = t.get_layer_data(i)
			n += img.get_data_size() if img else 0
		add("pictures made by code" if t.resource_path == "" else "pictures from files", n, "%s %d layers %dx%d" % [name_of(t, by), t.get_layers(), t.get_width(), t.get_height()])


func material(m: Variant, by: String) -> void:
	if not m is Material or seen.has(m):
		return
	seen[m] = true
	add("materials", 0, name_of(m, by))
	if m is ShaderMaterial and m.shader:
		for u in m.shader.get_shader_uniform_list():
			var v: Variant = m.get_shader_parameter(u.name)
			if v is Array:
				for x in v:
					texture(x, by)
			texture(v, by)
	elif m is BaseMaterial3D:
		for i: int in BaseMaterial3D.TEXTURE_MAX:
			texture(m.get_texture(i), by)
	material(m.next_pass, by)


func mesh(m: Variant, by: String) -> void:
	if not m is Mesh or seen.has(m):
		return
	seen[m] = true
	var n := 0
	var tris := 0
	for i: int in m.get_surface_count():
		material(m.surface_get_material(i), by)
		var s: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), i)
		for k in ["vertex_data", "attribute_data", "skin_data", "index_data", "blend_shape_data"]:
			n += (s.get(k, PackedByteArray()) as PackedByteArray).size()
		for l in s.get("lods", []):
			for x in (l.values() if l is Dictionary else l):
				n += x.size() if x is PackedByteArray else 0
		tris += int(s.get("index_count", 0)) / 3 if int(s.get("index_count", 0)) else int(s.get("vertex_count", 0)) / 3
	add("models from files" if m.resource_path != "" else "models made by code", n, "%s (%d k triangles)" % [name_of(m, by), tris / 1000])


func animation(a: Variant, by: String) -> void:
	if not a is Animation or seen.has(a):
		return
	seen[a] = true
	var n := 0
	for t: int in a.get_track_count():
		if a.track_is_compressed(t):
			continue
		var each: int = {Animation.TYPE_POSITION_3D: 32, Animation.TYPE_ROTATION_3D: 40, Animation.TYPE_SCALE_3D: 32, Animation.TYPE_BLEND_SHAPE: 24}.get(a.track_get_type(t), 48)
		n += 96 + a.track_get_key_count(t) * each
	add("animations", n, "%s %s (%d tracks, %.1f s)" % [by, a.resource_name, a.get_track_count(), a.length])


func library(l: Variant, by: String) -> void:
	if not l is AnimationLibrary or seen.has(l):
		return
	seen[l] = true
	for k in l.get_animation_list():
		animation(l.get_animation(k), by)


func sound(s: Variant, by: String) -> void:
	if not s is AudioStream or seen.has(s):
		return
	seen[s] = true
	var n := 0
	if s is AudioStreamWAV:
		n = s.data.size()
	elif s is AudioStreamMP3:
		n = s.data.size()
	elif s is AudioStreamOggVorbis and s.packet_sequence:
		for page in s.packet_sequence.packet_data:
			for p in page:
				n += (p as PackedByteArray).size()
	elif s is AudioStreamRandomizer:
		for i: int in s.streams_count:
			sound(s.get_stream(i), by)
	add("sounds", n, name_of(s, by))


func shape(s: Variant, by: String) -> void:
	if not s is Shape3D or seen.has(s):
		return
	seen[s] = true
	var n := 64
	var what: String = s.get_class()
	if s is ConcavePolygonShape3D:
		var f: int = s.get_faces().size()
		n = f * 12
		what += " %d triangles" % (f / 3)
	elif s is ConvexPolygonShape3D:
		n = s.points.size() * 12
	elif s is HeightMapShape3D:
		n = s.map_data.size() * 4
		what += " %dx%d" % [s.map_width, s.map_depth]
	add("colliders (faces only)", n, "%s %s" % [what, by])


func resource(r: Variant, by: String) -> void:
	if r is Texture:
		texture(r, by)
	elif r is Mesh:
		mesh(r, by)
	elif r is Material:
		material(r, by)
	elif r is Animation:
		animation(r, by)
	elif r is AnimationLibrary:
		library(r, by)
	elif r is AudioStream:
		sound(r, by)
	elif r is Shape3D:
		shape(r, by)
	elif r is PackedScene and not seen.has(r):
		seen[r] = true
		var st: SceneState = r.get_state()
		for i: int in st.get_node_count():
			for j: int in st.get_node_property_count(i):
				var v: Variant = st.get_node_property_value(i, j)
				resource(v, by)
				if v is Array:
					for x in v:
						resource(x, by)
				elif v is Dictionary:
					for x in v.values():
						resource(x, by)


func files(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			files(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		var p := dir.path_join(f)
		if f.ends_with(".import") or f.ends_with(".gd") or f.ends_with(".uid") or f.ends_with(".json"):
			continue
		if ResourceLoader.has_cached(p):
			resource(load(p), p.trim_prefix("res://assets/"))


func branch(n: Node) -> String:
	var out := ""
	var at := n
	while at and at.get_parent() != root and out.count("/") < 6:
		var s: Script = at.get_script()
		if s and s.get_global_name() != &"":
			out = str(s.get_global_name()) + ("/" + out if out != "" else "")
		at = at.get_parent()
	return out


func node(n: Node) -> void:
	var by := branch(n)
	if n is GeometryInstance3D:
		material(n.material_override, by)
		material(n.material_overlay, by)
	if n is MeshInstance3D:
		mesh(n.mesh, by)
		if n.mesh:
			for i: int in n.mesh.get_surface_count():
				material(n.get_surface_override_material(i), by)
	elif n is MultiMeshInstance3D and n.multimesh and not seen.has(n.multimesh):
		seen[n.multimesh] = true
		var mm: MultiMesh = n.multimesh
		add("crowds of instances", mm.instance_count * 4 * (12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)), "%s %d" % [by, mm.instance_count])
		mesh(mm.mesh, by)
	elif n is GPUParticles3D:
		material(n.process_material, by)
		for i: int in n.draw_passes:
			mesh(n.get_draw_pass_mesh(i), by)
	elif n is AnimationPlayer:
		for l in n.get_animation_library_list():
			library(n.get_animation_library(l), by)
	elif n is AudioStreamPlayer or n is AudioStreamPlayer3D:
		sound(n.stream, by)
	elif n is CollisionObject3D:
		for o: int in n.get_shape_owners():
			for i in n.shape_owner_get_shape_count(o):
				shape(n.shape_owner_get_shape(o, i), by)
	elif n is TextureRect:
		texture(n.texture, by)
	elif n is Sprite3D:
		texture(n.texture, by)
	elif n is Decal:
		for i in 4:
			texture(n.get_texture(i), by)
	for c in n.get_children(true):
		node(c)


func _init() -> void:
	var top := 30
	var at := Vector2.INF
	for a in OS.get_cmdline_user_args():
		if a.begins_with("top="):
			top = int(a.trim_prefix("top="))
		elif a.begins_with("at="):
			var xy := a.trim_prefix("at=").split_floats(",")
			at = Vector2(xy[0], xy[1])
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	print("at the title: %.1f MB" % (OS.get_static_memory_usage() / 1048576.0))
	w._new_game("weigh")
	if at != Vector2.INF:
		w.player.respawn(Vector3(at.x, w.data.height(at.x, at.y) + 0.4, at.y))
	for i in 240:
		await process_frame
	var total := OS.get_static_memory_usage()
	print("playing: %.1f MB, %d objects, %d nodes, %d resources" % [total / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	files("res://assets")
	files("res://shaders")
	node(w)
	var sum := 0
	var keys: Array = kinds.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return kinds[a] > kinds[b])
	for k: String in keys:
		sum += kinds[k]
		print("%8.1f MB  %5d  %s" % [kinds[k] / 1048576.0, items[k].size(), k])
	print("%8.1f MB  weighed; the rest is nodes, scripts, data, colliders' search trees" % (sum / 1048576.0))
	for k: String in keys:
		if kinds[k] < 262144:
			continue
		print("=== ", k)
		var l: Array = items[k]
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for e in l.slice(0, top):
			print("%9.2f MB  %s" % [e[0] / 1048576.0, e[1]])
	quit()
