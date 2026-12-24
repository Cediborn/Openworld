extends SceneTree
## Bakes data/grass_clear.png: where something flat lies on the ground (paving,
## steps, plazas, decks, footings), so that the grass doesn't poke up through it.
## Run after building or moving anything with a floor (about a minute):
##   godot --headless --path game -s res://tools/bake_grass_clear.gd
## Or only add what some classes of place have laid down, keeping the rest of
## the map as it is (quick; they are streamed in first):
##   ... -s res://tools/bake_grass_clear.gd -- add BricktonFarm OldBarrow Cottage HartRing LastMuster
## Looks at the finished world's own meshes: every triangle that faces up and lies
## from just under the ground to LOW metres above it marks its cells of the map.

const OUT := "res://data/grass_clear.png"
const LOW := 0.75         ## metres: higher than this and the grass may stand under it
const UNDER := 0.12
const SKIP := ["Terrain", "Vegetation", "GrassField", "Water", "Player", "Wildlife", "SkyCycle", "Weather"]

var data: WorldData
var img: Image


func _init() -> void:
	var w: Node = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	# Nothing that comes and goes: no carts, camps or stages set up while this looks round.
	for n in w.find_children("*", "Node", true, false):
		if n is WorldDirector or n is Travellers or n is Encounters:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	data = w.data
	var res := int(WorldData.SIZE)
	img = Image.create(res, res, false, Image.FORMAT_L8)
	var used := {}
	var only: PackedStringArray = OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().has("add") else PackedStringArray()
	if not only.is_empty():
		img = Image.load_from_file(ProjectSettings.globalize_path(OUT))
		img.convert(Image.FORMAT_L8)
	# Places that only stand while you are near are called up one after the other. (Not the sick
	# ground: that comes and goes, and clears its own grass.)
	var done := {}
	for p: Node in w.find_children("*", "Node3D", true, false):
		var kind := str(p.get_script().get_global_name()) if p.get_script() else ""
		if not (kind in only if not only.is_empty() else p is AncientSite or p.is_in_group("streamed") and not p is BlightScar):
			continue
		if p is AncientSite:
			p.load_now()
			await create_timer(0.2).timeout
		if p.has_method("stream_in"):
			p.stream_in()
			while p.has_method("is_streamed_in") and not p.is_streamed_in():
				await process_frame
			await create_timer(3.0).timeout
		_mark_all(p.find_children("*", "GeometryInstance3D", true, false), w, used, done)
	if only.is_empty():
		_mark_all(w.find_children("*", "GeometryInstance3D", true, false), w, used, done)
	img.save_png(ProjectSettings.globalize_path(OUT))
	var cells := 0
	for b in img.get_data():
		cells += 1 if b > 0 else 0
	print("grass_clear: %d m2 kept clear; marks by owner %s" % [cells, used])
	quit()


func _mark_all(all: Array, w: Node, used: Dictionary, done: Dictionary) -> void:
	for n: Node in all:
		if done.has(n):
			continue
		done[n] = true
		if not (n is MeshInstance3D or n is MultiMeshInstance3D) or _skipped(n, w):
			continue
		var marks := 0
		if n is MeshInstance3D and n.mesh:
			marks = _mark(n.mesh, n.global_transform, n.has_meta("soft"))
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			for k in n.multimesh.instance_count:
				marks += _mark(n.multimesh.mesh, n.global_transform * n.multimesh.get_instance_transform(k))
		if marks > 0:
			var top: Node = n
			while top.get_parent() != w:
				top = top.get_parent()
			var kind := str(top.get_script().get_global_name()) if top.get_script() else str(top.name)
			used[kind] = int(used.get(kind, 0)) + marks


func _skipped(n: Node, w: Node) -> bool:
	if not (n as Node3D).is_visible_in_tree():
		return true
	while n != w and n != null:
		var s: Script = n.get_script()
		if n is CharacterBody3D or (s and str(s.get_global_name()) in SKIP):
			return true
		n = n.get_parent()
	return false


## soft: worn earth (Structures.earth) thins out at its edge, and the grass comes in there.
func _mark(mesh: Mesh, xf: Transform3D, soft := false) -> int:
	var box := xf * mesh.get_aabb()
	var ground := data.terrain_height(box.get_center().x, box.get_center().z)
	if box.position.y > ground + 60.0 or box.size.x > 400.0:
		return 0
	var marks := 0
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var worn: Variant = a[Mesh.ARRAY_COLOR] if soft else null
		for k in range(0, idx.size() - 2, 3):
			var p := xf * v[idx[k]]
			var q := xf * v[idx[k + 1]]
			var r := xf * v[idx[k + 2]]
			var n := (q - p).cross(r - p)
			if n.length_squared() < 0.0004 or absf(n.y) < n.length() * 0.9:
				continue
			marks += _fill(p, q, r, Vector3(worn[idx[k]].a, worn[idx[k + 1]].a, worn[idx[k + 2]].a) if worn != null else Vector3.ONE)
	return marks


## Marks the cells under a triangle that lies on the ground.
func _fill(p: Vector3, q: Vector3, r: Vector3, worn: Vector3) -> int:
	var half := WorldData.SIZE * 0.5
	var marks := 0
	var x0 := floori(minf(p.x, minf(q.x, r.x)))
	var x1 := floori(maxf(p.x, maxf(q.x, r.x)))
	var z0 := floori(minf(p.z, minf(q.z, r.z)))
	var z1 := floori(maxf(p.z, maxf(q.z, r.z)))
	var a := Vector2(p.x, p.z)
	var b := Vector2(q.x, q.z)
	var c := Vector2(r.x, r.z)
	var area := (b - a).cross(c - a)
	if absf(area) < 0.0001:
		return 0
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			if absf(x) >= half - 1 or absf(z) >= half - 1:
				continue
			var m := Vector2(x + 0.5, z + 0.5)
			var u := (b - m).cross(c - m) / area
			var w := (c - m).cross(a - m) / area
			if u < -0.02 or w < -0.02 or u + w > 1.02 or worn.x * u + worn.y * w + worn.z * (1.0 - u - w) < 0.55:
				continue
			var y := p.y * u + q.y * w + r.y * (1.0 - u - w)
			var g := data.terrain_height(m.x, m.y)
			if y > g - UNDER and y < g + LOW:
				img.set_pixel(x + int(half), z + int(half), Color.WHITE)
				marks += 1
	return marks
