extends SceneTree
## What is drawn only round you (run: godot --headless --path game -s res://tests/unit/near_field_test.gd):
## everything within reach is there wherever you walk, ride or jump to, next to nothing of the rest
## is, and what lies behind you is in batches of its own.

const REACH := 40.0
## Kinds in the field: as many as the wild has, since they take turns to be brought up to date.
const KINDS := 17

var fails := 0
var field: NearField
var spots := PackedVector2Array()


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	await process_frame
	# Arrange: a plain of 6,400 bushes, one in every five metres square, over gentle hills.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	field = NearField.new()
	root.add_child(field)
	var bush := ArrayMesh.new()
	bush.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	for i in KINDS:
		field.add_kind("bush%d" % i, bush, REACH, 1.2, false, i % 2 == 0)
	for i in 80:
		for j in 80:
			var at := Vector2(i * 5.0 - 200.0 + rng.randf() * 4.0, j * 5.0 - 200.0 + rng.randf() * 4.0)
			spots.append(at)
			for k in KINDS:
				field.plant("bush%d" % k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.1), Vector3(at.x, _hill(at), at.y)), Color(0.2, 0.4, 3.0, 1.0))

	# Act and assert: standing still.
	field.look(Vector3(10, 2, -20))
	check(_missing(Vector2(10, -20), REACH) == 0, "everything within reach is drawn, at once")
	var n := field.count("bush0")
	check(n > 150 and n < 520, "and little more than that (%d of %d)" % [n, spots.size()])
	check(_furthest(Vector2(10, -20)) < REACH + NearField.STEP + NearField.CELL * 1.42, "nothing further off than the next cell")
	check(field.triangles() == n * KINDS * 12, "it can say how many triangles that is (%d)" % field.triangles())
	field.look(Vector3(12, 2, -18))
	check(field.count("bush0") == n, "a step or two changes nothing")

	# On a horse, at 14 m/s and 30 frames a second, round a bend.
	var gone := 0
	var p := Vector2(-90, -90)
	field.look(Vector3(p.x, 2, p.y))
	for f in 400:
		p += Vector2.from_angle(0.5 + f * 0.004) * 14.0 / 30.0
		field.look(Vector3(p.x, 2, p.y))
		gone += _missing(p, REACH - 3.0)
	check(gone == 0, "riding, nothing is missing on the way (%d)" % gone)
	field.look(Vector3(150, 2, 140))
	check(_missing(Vector2(150, 140), REACH) == 0, "after a jump over the map it is all there in the same frame")

	# Batches: each holds what its box says, and few of them reach behind you.
	field.look(Vector3(0, 2, 0))
	var cam := Camera3D.new()
	cam.fov = 62
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 8, 0), Vector3(0, 6, -20))
	var planes := cam.get_frustum()
	var k: NearField.Kind = field._kinds.bush1
	var outside := 0
	var ahead := 0
	var all := 0
	for i in k.fans.size():
		if k.fans[i] == null or not k.fans[i].visible:
			continue
		var box: AABB = k.fans[i].custom_aabb
		var here: int = k.fans[i].multimesh.visible_instance_count
		all += here
		if planes.all(func(pl: Plane) -> bool: return pl.distance_to(box.get_support(-pl.normal)) <= 0.0):
			ahead += here
		for r in here:
			if not box.has_point(Vector3(k.rows[i][r * 12 + 3], k.rows[i][r * 12 + 7], k.rows[i][r * 12 + 11])):
				outside += 1
	check(outside == 0, "every copy is inside its batch's box (%d are not)" % outside)
	check(ahead > 0 and ahead < all * 0.75, "looking one way, what lies behind is not worked on (%d of %d are)" % [ahead, all])
	cam.free()

	# Nothing grows out there: nothing is drawn.
	field.look(Vector3(5000, 2, 5000))
	check(field.count("bush0") == 0 and field.triangles() == 0, "where nothing grows nothing is drawn")
	field.queue_free()
	await process_frame
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)


func _hill(at: Vector2) -> float:
	return sin(at.x * 0.03) * 6.0 + cos(at.y * 0.02) * 4.0


## Which bushes are drawn, by the numbers handed to the renderer (a kind that comes late in the turn).
func _drawn() -> Dictionary:
	var out := {}
	var k: NearField.Kind = field._kinds["bush%d" % (KINDS - 2)]
	var wide := 20 if k.custom else 12
	for i in k.rows.size():
		if i < k.fans.size() and k.fans[i] != null and k.fans[i].visible:
			for r in k.fans[i].multimesh.visible_instance_count:
				out[Vector2(k.rows[i][r * wide + 3], k.rows[i][r * wide + 11])] = true
	return out


func _missing(p: Vector2, reach: float) -> int:
	var d := _drawn()
	var n := 0
	for s in spots:
		if s.distance_to(p) < reach and not d.has(s):
			n += 1
	return n


func _furthest(p: Vector2) -> float:
	var far := 0.0
	for s: Vector2 in _drawn():
		far = maxf(far, s.distance_to(p))
	return far
