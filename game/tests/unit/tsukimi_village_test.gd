extends SceneTree
## Tsukimi's village and temple (tools/blender/tsukimi_village.py, scripts/tsukimi.gd): somebody the size of the
## player walks the street from the foot of the pass to the last house, into the house with the hearth, out on a
## jetty, up the temple stair and into the hall; no wall is one you can walk through, the houses are there from afar
## and near, and nothing that was planted stands in them.
## godot --headless --path game -s res://tests/unit/tsukimi_village_test.gd

var fails := 0
var data := WorldData.new()
var tsu := Tsukimi.new()
var body := CharacterBody3D.new()


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	fails += 0 if ok else 1


func _init() -> void:
	data.load_data()
	_ground()
	root.add_child(tsu)
	tsu.setup(data, true)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	body.add_child(col)
	body.floor_snap_length = 0.6
	body.floor_max_angle = deg_to_rad(58)
	root.add_child(body)
	await physics_frame
	await physics_frame

	await _walk("down the street, from the foot of the pass to the last house", [[-7, 62], [-8, 50], [-24, 47.2], [-40, 43.5], [-51, 36.5], [-58, 28], [-60, 10]])
	var door := _spot("hearth_door")
	var fire := _spot("hearth")
	await _walk("into the house with the hearth", [[-42, 43], [door.x, door.y], _between(door, fire, 0.72)])
	check(absf(body.global_position.y - (tsu.spot("hearth").y)) < 0.25, "and stands on its floor (%.2f m off)" % (body.global_position.y - tsu.spot("hearth").y))
	var j: Array = Tsukimi.config().jetties[1]
	await _walk("out on a jetty", [[-8, 38], [j[0], j[1] + 1.6], [j[0] + sin(j[2]) * (j[3] - 1.0), j[1] + cos(j[2]) * (j[3] - 1.0)]])
	check(body.global_position.y > float(Tsukimi.config().level) + 0.4, "over the water, not in it")
	var hall := _spot("hall")
	await _walk("up the temple stair, across the court and into the hall", [[22, -40], [22, -47], [22, -66], [22, -85], [22, -92], [hall.x, hall.y + 6.5], [hall.x, hall.y + 1.0]])
	check(absf(body.global_position.y - tsu.spot("hall").y) < 0.25, "and stands on its floor (%.2f m off)" % (body.global_position.y - tsu.spot("hall").y))

	# Walls: nobody gets through the side of a house.
	var open := []
	for w: Array in [["Hearth", -3.64, 3.0], ["Porch", -2.73, 2.73], ["Halfburnt", -3.64, 2.73], ["ShedMid", -1.67, 1.85]]:      # name, a bay of its front, half its depth
		for h: Array in Tsukimi.config().houses:
			if h[0] == w[0]:
				var turn := Transform3D(Basis(Vector3.UP, float(h[3])), Vector3(h[1], data.height(Tsukimi.out_there(h[1], h[2]).x, Tsukimi.out_there(h[1], h[2]).y) + 1.3, h[2]))
				var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(tsu.global_transform * turn * Vector3(w[1], 0, w[2] + 1.0), tsu.global_transform * turn * Vector3(w[1], 0, w[2] - 1.0)))
				if hit.is_empty():
					open.append(h[0])
	check(open.is_empty(), "its houses have walls %s" % str(open))

	# What was planted keeps out of the houses.
	var badly := []
	var planted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planted.json")).kinds
	for kind: String in planted:
		for r: Array in planted[kind]:
			var p := Tsukimi.in_here(r[0], r[1])
			for h: Array in Tsukimi.config().houses:
				var d := (p - Vector2(h[1], h[2])).rotated(float(h[3]))
				if absf(d.x) < 4.6 and absf(d.y) < 3.2:
					badly.append("%s in %s" % [kind, h[0]])
	check(badly.is_empty(), "no tree and no rock stands in a house %s" % str(badly.slice(0, 4)))

	# Seen from afar and from near, and gone again.
	await tsu.stream_in()
	var near := {}
	var far := {}
	for m: MeshInstance3D in tsu.find_children("*_*_*", "MeshInstance3D", true, false):
		var part := str(m.name).split("_")
		(near if part[1] == "near" else far)[part[0]] = true
	var bare := []
	for h: Array in Tsukimi.config().houses:
		if not near.has(h[0]) or not far.has(h[0]):
			bare.append(h[0])
	check(bare.is_empty() and near.has("Hall") and far.has("Hall") and far.has("Stair"), "every house, the hall and the stair can be seen from afar and from near %s" % str(bare))
	tsu.stream_out()
	check(not tsu.is_streamed_in(), "and the models go when you are far away")
	print("tsukimi_village_test: %d fails" % fails)
	quit(1 if fails else 0)


func _ground() -> void:
	var t := Terrain.new()
	root.add_child(t)
	t.data = data
	t.mobile = true
	t._build_collision()


func _spot(n: String) -> Vector2:
	var s: Array = tsu.site.spots[n]
	return Vector2(s[0], s[2])


func _between(a: Vector2, b: Vector2, t: float) -> Array:
	var p := a.lerp(b, t)
	return [p.x, p.y]


func _at(x: float, z: float, up: float) -> Vector3:
	var p := Tsukimi.out_there(x, z)
	return Vector3(p.x, data.height(p.x, p.y) + up, p.y)


## Walks from the first point to the last, three metres a second, straight from one to the next.
func _walk(what: String, way: Array) -> void:
	body.global_position = _at(way[0][0], way[0][1], 0.3)
	body.velocity = Vector3.ZERO
	var step := 1.0 / Engine.physics_ticks_per_second
	for i in range(1, way.size()):
		var to := Tsukimi.out_there(way[i][0], way[i][1])
		var here := Vector2(body.global_position.x, body.global_position.z)
		var left := here.distance_to(to) / 3.0 * 1.6 + 1.0
		while here.distance_to(to) > 0.35 and left > 0.0:
			var d := (to - here).normalized() * 3.0
			body.velocity = Vector3(d.x, -1.0 if body.is_on_floor() else body.velocity.y - 18.0 * step, d.y)
			body.move_and_slide()
			await physics_frame
			left -= step
			here = Vector2(body.global_position.x, body.global_position.z)
		if left <= 0.0:
			var p := Tsukimi.in_here(here.x, here.y)
			check(false, "%s: stuck at %.1f, %.1f on the way to %s" % [what, p.x, p.y, str(way[i])])
			return
	check(true, what)
