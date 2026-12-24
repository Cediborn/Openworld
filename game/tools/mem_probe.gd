extends SceneTree
## Where the memory goes: prints CPU, texture and buffer memory as each loading step
## ends, then the biggest textures and meshes. Needs a display (the real renderer).
## godot --path game -s res://tools/mem_probe.gd -- --mobile [x,z ...]
func _line(what: String) -> void:
	var rss := 0
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f:
		while not f.eof_reached():
			var l := f.get_line()
			if l.begins_with("VmRSS"):
				rss = int(l.split(":")[1].strip_edges().split(" ")[0]) / 1024
				break
	print("%-40s cpu %4d  textures %4d  buffers %4d  video %4d  whole process %5d MB" % [what,
		OS.get_static_memory_usage() / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, rss])


func _init() -> void:
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	var last := ""
	while not w.booted:
		await process_frame
		var s := ""
		if w.opening and is_instance_valid(w.opening):
			s = w.opening.step_label.text.split("  ·")[0]
		if s != last:
			_line(last)
			last = s
	_line("booted")
	w._new_game("probe")
	for i in 20:
		await process_frame
	_line("playing")
	for a in OS.get_cmdline_user_args():
		if a.contains(",") and not a.begins_with("--"):
			var p := a.split(",")
			w.player.global_position = Vector3(float(p[0]), w.data.height(float(p[0]), float(p[1])) + 0.5, float(p[1]))
			var t := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t < 8000:
				await process_frame
			_line("at " + a)
	print("--- biggest textures")
	var by := {}
	_scan(w, by)
	var keys := by.keys()
	keys.sort_custom(func(a, b): return by[a][0] > by[b][0])
	var tot := 0
	for k in keys:
		tot += by[k][0]
	print("textures reached from nodes: %d, %d MB" % [keys.size(), tot / 1048576])
	for k in keys.slice(0, 70):
		print("%7.2f MB  %s  %s" % [by[k][0] / 1048576.0, by[k][1], k])
	quit()


var _seen := {}

func _tex(t: Variant, by: Dictionary) -> void:
	if not t is Texture2D and not t is TextureLayered:
		return
	if _seen.has(t):
		return
	_seen[t] = true
	var key := str(t.resource_path) if str(t.resource_path) != "" else str(t)
	var bytes := 0
	var info := ""
	if t is Texture2D:
		var img: Image = (t as Texture2D).get_image() if not t is ViewportTexture else null
		if img:
			bytes = img.get_data_size()
			info = "%dx%d fmt %d" % [img.get_width(), img.get_height(), img.get_format()]
	by[key] = [bytes, info]


func _mat(m: Variant, by: Dictionary) -> void:
	if not m is Material or _seen.has(m):
		return
	_seen[m] = true
	if m is ShaderMaterial and m.shader:
		for p in m.shader.get_shader_uniform_list():
			_tex(m.get_shader_parameter(p.name), by)
	elif m is BaseMaterial3D:
		for i: int in BaseMaterial3D.TEXTURE_MAX:
			_tex(m.get_texture(i), by)
	_mat(m.next_pass, by)


func _scan(n: Node, by: Dictionary) -> void:
	if n is GeometryInstance3D:
		_mat(n.material_override, by)
		_mat(n.material_overlay, by)
	var mesh: Mesh = null
	if n is MeshInstance3D:
		mesh = n.mesh
		if mesh:
			for i in mesh.get_surface_count():
				_mat(n.get_surface_override_material(i), by)
	elif n is MultiMeshInstance3D and n.multimesh:
		mesh = n.multimesh.mesh
	if mesh and not _seen.has(mesh):
		_seen[mesh] = true
		for i in mesh.get_surface_count():
			_mat(mesh.surface_get_material(i), by)
	if n is TextureRect:
		_tex(n.texture, by)
	for c in n.get_children(true):
		_scan(c, by)
