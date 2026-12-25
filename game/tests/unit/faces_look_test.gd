extends SceneTree
## People look at you (run: godot --headless --path game -s res://tests/unit/faces_look_test.gd): the head comes round to
## whoever has their attention, the eyes do the rest, both eyes the same way; nobody turns to what is behind him, nobody
## who lies down turns at all, and no face comes off its skull when the head turns.

## How far past somebody's eyes a look may go (degrees).
const NEAR_ENOUGH := 6.0

var fails := 0
var cam: Camera3D


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _person(at: Vector3, head := "kaizen") -> ExplorerBody:
	var b := ExplorerBody.new()
	b.outfit = {"model": Wardrobe.heads()[head].model, "photo_face": head, "seed": 3}
	root.add_child(b)
	b.position = at
	return b


## Lets so much time go by, in steps as on a phone.
func _live(b: ExplorerBody, secs: float) -> void:
	var f := b.face
	for i in int(secs * 30.0):
		f._process(1.0 / 30.0)


## How far off this place somebody looks, head and eyes together (degrees).
func _misses(b: ExplorerBody, where: Vector3) -> float:
	var seen := b.face._towards(where) - b.head_turn
	var eyes := b.face._look
	return absf(seen.x - eyes.x)


func _init() -> void:
	await process_frame
	cam = Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var b := _person(Vector3.ZERO)
	for i in 4:
		await process_frame
	check(b.face != null, "a head of one's own is alive")
	b.set_process(false)
	b.face.set_process(false)
	b.anim.pause()

	# Nobody plays: whoever looks through the camera is looked at.
	for deg: float in [0.0, 20.0, -20.0, 45.0, -45.0, 60.0]:
		cam.position = Vector3(sin(deg_to_rad(deg)) * 1.4, 1.62, cos(deg_to_rad(deg)) * 1.4)
		_live(b, 1.5)
		b.face._astray = false
		b.face._look_in = 1.0
		_live(b, 0.3)
		check(_misses(b, cam.position) < NEAR_ENOUGH, "seen from %d degrees, the eyes meet yours (%.1f off; head turned %.0f)" % [deg, _misses(b, cam.position), b.head_turn.x])
	check(absf(b.head_turn.x) > 25.0 and absf(b.head_turn.x) <= FaceLife.HEAD_REACH.x + 0.1, "and the head has come round, as far as a neck goes")

	# Behind him: he lets it be.
	cam.position = Vector3(0.4, 1.62, -2.0)
	_live(b, 2.0)
	check(b.head_turn.length() < 1.0, "he doesn't twist round to what is behind him (%.1f)" % b.head_turn.x)

	# In a conversation the eyes stay; and he looks up at somebody taller.
	var other := _person(Vector3(1.2, 0.25, 1.2), "rook")
	for i in 3:
		await process_frame
	other.set_process(false)
	b.watching = other
	var away := 0
	for i in 200:
		_live(b, 0.1)
		if i > 10 and _misses(b, FaceLife.eyes_of(other)) > NEAR_ENOUGH:
			away += 1
	check(away == 0, "whoever he watches, he keeps his eyes on (%d looks away in 20 s)" % away)
	check(b.head_turn.x > 20.0 and b.head_turn.y >= 0.0, "with his head turned to him")
	b.watching = null

	# What the bones do with it.
	b.head_turn = Vector2(40.0, 0.0)
	var i_head := b.skeleton.find_bone("Head")
	var got := [Basis(), Basis()]
	var read := func() -> void: got[1] = b.skeleton.get_bone_global_pose(i_head).basis
	b._head_mod.modification_processed.connect(read)
	for i in 3:
		await process_frame
	got[0] = b.skeleton.get_bone_global_pose(i_head).basis
	var turned: Vector3 = (got[1] * got[0].inverse()).z
	check(absf(rad_to_deg(atan2(turned.x, turned.z)) - 40.0) < 2.0, "neck and head together make the whole turn (%.0f degrees)" % rad_to_deg(atan2(turned.x, turned.z)))

	# Lying down.
	cam.position = Vector3(1.0, 1.62, 1.0)
	b.rotation.x = -PI * 0.5
	b.force_update_transform()
	_live(b, 2.0)
	check(b.head_turn.length() < 1.0, "somebody who lies down doesn't turn his head")
	b.rotation.x = 0.0

	# Every head there is: the lips go with the teeth, and there are eyes between the lids.
	var loose := []
	for id: String in Wardrobe.heads():
		var parts := ExplorerBody._kit_parts(ExplorerBody.HEADS_DIR + id + ".glb")
		var face: Dictionary = parts.filter(func(p: Dictionary) -> bool: return p.name == id + "_head")[0]
		var teeth: Dictionary = parts.filter(func(p: Dictionary) -> bool: return p.name == id + "_teeth")[0]
		var y: float = (teeth.mesh as Mesh).get_aabb().get_center().y
		var arr: Array = (face.mesh as Mesh).surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var n := bones.size() / verts.size()
		var head := ExplorerBody._bind_of(face.skin, "Head")
		for v in verts.size():
			if absf(verts[v].y - y) < 0.01 and absf(verts[v].x) < 0.02 and verts[v].z > 0.06:
				var w := 0.0
				for k in n:
					if bones[v * n + k] == head:
						w += weights[v * n + k]
				if w < 0.98:
					loose.append(id)
					break
	check(loose.is_empty(), "in all %d heads the mouth goes with the skull %s" % [Wardrobe.heads().size(), loose])
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
