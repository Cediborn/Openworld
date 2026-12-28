extends SceneTree
## Makes the rocks and plants of the wild fit to be drawn by the hundred: from each scanned model
## named in data/vegetation.json (up to 100,000 triangles) one light mesh for phones and laptops and
## one for PCs, all its parts in one piece, with its picture and tint on it.
## Writes assets/vegetation/scatter/<id>_lite.tres and <id>_near.tres.
## godot --headless --path game -s res://tools/make_scatter_models.gd [-- id ...]

const OUT := "res://assets/vegetation/scatter/"
## How many triangles each may have: [phones and laptops, PC].
const BUDGET := {
	"dead_tree": [1100, 4400], "stump": [1550, 3050], "rock_small": [310, 1250], "rock_mid": [370, 1480],
	"boulder": [1060, 4250], "mossy_rocks": [2300, 8300], "basalt_a": [240, 960], "basalt_b": [256, 1030],
	"fern": [3800, 3800], "shrub_a": [2950, 5850], "shrub_b": [7950, 15800], "nettle": [4600, 9100],
	"dandelion": [4000, 16200], "wildflower_a": [1850, 3100], "wildflower_b": [5400, 10800],
	"periwinkle": [5100, 10200], "quiver_tree": [800, 3200],
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var only := OS.get_cmdline_user_args()
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vegetation.json"))
	for item: Dictionary in cfg["items"]:
		if item.kind != "model" or not only.is_empty() and not item.id in only:
			continue
		var parts := _parts("%s%s/%s.gltf" % [Vegetation.PH_MODELS, item.model, item.model])
		var full := 0
		for p: Array in parts:
			full += (p[0][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var line := "%-13s %6d" % [item.id, full]
		for k in 2:
			var mesh := _light(parts, float(BUDGET[item.id][k]) / full)
			var mat: Material = (parts[0][1] as Material).duplicate()
			if item.has("tint") and mat is BaseMaterial3D:
				(mat as BaseMaterial3D).albedo_color = Color(item.tint[0], item.tint[1], item.tint[2])
			if k == 0 and mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				# (Clean holes instead of soft edges: a phone draws them once, not twice.)
				(mat as BaseMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				(mat as BaseMaterial3D).alpha_scissor_threshold = 0.4
			mesh.surface_set_material(0, mat)
			var path: String = OUT + item.id + ["_lite", "_near"][k] + ".tres"
			ResourceSaver.save(mesh, path)
			_plain_paths(path)
			line += "  %s %5d (%d kB)" % [["lite", "near"][k], mesh.surface_get_array_index_len(0) / 3, FileAccess.get_file_as_bytes(path).size() / 1024]
		print(line)
	quit()


## The pictures are fetched and imported afresh on every machine, and get another uid on each: only
## their paths are the same everywhere.
func _plain_paths(path: String) -> void:
	var uid := RegEx.create_from_string("(\\[ext_resource[^\\]]*?) uid=\"[^\"]*\"")
	var text := uid.sub(FileAccess.get_file_as_string(path), "$1", true)
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


## [arrays, material] of every part of a scanned model, where it stands in the model. Some come
## with their own lighter versions lying in the same place (_LOD1 and on): those are left out.
func _parts(path: String) -> Array:
	var scene: Node3D = load(path).instantiate()
	var out := []
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if "_LOD" in str(mi.name) and not str(mi.name).ends_with("_LOD0"):
			continue
		var xf := Transform3D()
		var n: Node = mi
		while n != scene:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			for i in v.size():
				v[i] = xf * v[i]
				nr[i] = (xf.basis * nr[i]).normalized()
				var t := (xf.basis * Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])).normalized()
				tg[i * 4] = t.x
				tg[i * 4 + 1] = t.y
				tg[i * 4 + 2] = t.z
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = nr
			a[Mesh.ARRAY_TANGENT] = tg
			out.append([a, mi.get_active_material(s)])
	scene.free()
	return out


## Every part at about this share of its triangles, as one mesh.
func _light(parts: Array, share: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for p: Array in parts:
		var a: Array = p[0]
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		im.generate_lods(25.0, 60.0, [])
		var full: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var best := full
		for l in im.get_surface_lod_count(0):
			if best.size() <= full.size() * share * 1.12:
				break
			best = im.get_surface_lod_indices(0, l)
		# Only the points that are still used.
		var at := {}
		for i in best:
			if not at.has(i):
				at[i] = v.size()
				v.append(a[Mesh.ARRAY_VERTEX][i])
				nr.append(a[Mesh.ARRAY_NORMAL][i])
				uv.append(a[Mesh.ARRAY_TEX_UV][i])
				for k in 4:
					tg.append(a[Mesh.ARRAY_TANGENT][i * 4 + k])
			ix.append(at[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = nr
	out[Mesh.ARRAY_TANGENT] = tg
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return mesh
