extends SceneTree
## How much a phone is given to draw, at the places that ask for most (run with --mobile: godot
## --headless --path game -s res://tests/integration/phone_load_test.gd -- --mobile). Counted, not
## measured, since nothing is drawn here: the pieces in view of the player's camera (each is a call
## to the graphics chip) and the triangles in the batches among them (grass, plants, rocks, woods,
## crops: batches have no lighter versions for the distance). A phone keeps up with about a
## thousand and a half of the first and a million of the second, shadows included.

## name, where you stand (x, z), what you look at (x, z), hour, most pieces, most triangles (thousands).
const PLACES := [
	["the market of Brickton", -318, -40, -300, 0, 10.0, 880, 450],
	["Hollow Farm", -372, 150, -372, 100, 9.5, 850, 500],
	["the wood by the wolves' den", -371, 208, -384, 230, 11.0, 330, 640],
	["the Hart's Ring", -745, -311, -790, -320, 9.2, 220, 540],
	["the Old Mews", -612, -682, -630, -706, 9.6, 340, 470],
	["Valcourt's front", -690, -112, -632, -112, 17.0, 900, 380],
	["Swanmere", -90, -20, -90, -80, 11.0, 450, 420],
	["the Ember Wastes", 150, 330, 200, 300, 12.0, 200, 460],
	["Glow Hollow", -150, 330, -116, 311, 20.5, 320, 440],
	["the square of Hanakawa", -424.3, 424.3, -408.7, 408.7, 11.0, 900, 540],
	["Hanakawa's main street at night", -444.1, 446.9, -424.3, 424.3, 21.0, 900, 560],
	["the tea hill over Hanakawa", -534.6, 342.2, -502.0, 417.2, 9.0, 900, 560],
	["Tsukimi's street", -792.3, 799.4, -780, 822.4, 11.0, 700, 450],
	["the lake of Tsukimi from the pass", -746, 750.2, -824.5, 830.2, 9.0, 700, 600],
]

var w: Node
var fails := 0
var _each := {}      # Mesh -> triangles


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	fails += 0 if ok else 1


func _init() -> void:
	if not "--mobile" in OS.get_cmdline_user_args():
		print("FAIL run it with -- --mobile")
		quit(1)
		return
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	w._new_game("load", {"origin": "western_crowns", "class": "knight", "sex": "male", "name": "Rowan"})
	await create_timer(0.6).timeout
	if w.opening and is_instance_valid(w.opening):
		w.opening.queue_free()
	if w.expansion.director:
		w.expansion.director.set_process(false)
	w.weather.set_weather("clear", 1000.0)
	var p: Player = w.player
	for s: Array in PLACES:
		w.sky.time_of_day = s[5]
		p.respawn(Vector3(s[1], w.data.height(s[1], s[2]) + 0.2, s[2]))
		p.yaw = atan2(float(s[1] - s[3]), float(s[2] - s[4]))
		p.body.rotation.y = p.yaw + PI
		await create_timer(0.3).timeout
		await w.streamer.load_around(p.global_position)
		await create_timer(3.0).timeout
		var cam := root.get_viewport().get_camera_3d()
		check(cam.global_position.distance_to(p.global_position) < 8.0, "%s: looking over your shoulder (%.0f m)" % [s[0], cam.global_position.distance_to(p.global_position)])
		var got := _count(cam)
		check(got[0] <= s[6], "%s: %d pieces in view (at most %d)" % [s[0], got[0], s[6]])
		check(got[1] <= s[7] * 1000, "%s: %d thousand triangles in batches (at most %d)" % [s[0], got[1] / 1000, s[7]])
		if "--list" in OS.get_cmdline_user_args():
			print(got[2])
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)


## [pieces, triangles in batches, the five heaviest batches]
func _count(cam: Camera3D) -> Array:
	var planes := cam.get_frustum()
	var pieces := 0
	var tris := 0
	var heavy := []
	for g: GeometryInstance3D in w.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree():
			continue
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh if g is MultiMeshInstance3D else null
		var mesh: Mesh = mm.mesh if mm else ((g as MeshInstance3D).mesh if g is MeshInstance3D else null)
		if mesh == null:
			continue
		# (Without a screen a batch doesn't know its own size: what it was given, or 12 m round its middle.)
		var own := g.get_aabb() if mm == null else (g.custom_aabb if g.custom_aabb.has_volume() else AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0))
		var box: AABB = g.global_transform * own
		var d := box.get_center().distance_to(cam.global_position)
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin or d < g.visibility_range_begin:
			continue
		if planes.any(func(pl: Plane) -> bool: return pl.distance_to(box.get_support(-pl.normal)) > 0.0):
			continue
		pieces += mesh.get_surface_count()
		if mm:
			if not _each.has(mesh):
				_each[mesh] = _triangles(mesh)
			var n: int = _each[mesh] * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
			tris += n
			heavy.append([n / 1000, str(w.get_path_to(g.get_parent())).right(40), _each[mesh]])
	heavy.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return [pieces, tris, heavy.slice(0, 5)]


static func _triangles(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n
