class_name HillsBetween
extends Node
## Leaves houses undrawn while there is a hill between you and them. A town of forty houses is
## hundreds of things to draw, and from most of the country you can't see one roof of it. Lines are
## followed over the ground from your eye to the roofs, a few every frame: one clear line and the
## house is there, and when you come near it always is.

## Nearer to its walls than this (m) a house is always drawn.
const NEAR := 100.0
## How deep under the ground (m) a line must run to count as blocked, and the length of its steps.
const DEEP := 1.5
const STEP := 9.0
const LINES_PER_FRAME := 3

var data: WorldData
var places: Array[Dictionary] = []     # {"root", "at", "r", "roofs": [Vector3], "seen", "line"}
var _next := 0


## Everything under this node is one place. Its size is measured now.
func add_place(root: Node3D) -> void:
	var box := AABB()
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if g is Label3D or g is GPUParticles3D or g is CPUParticles3D:
			continue
		var b := g.global_transform * g.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	if box.size == Vector3.ZERO:
		return
	var c := box.get_center()
	var top := box.end.y
	var roofs := [Vector3(c.x, top, c.z)]
	if maxf(box.size.x, box.size.z) > 20.0:       # (a castle: its corners too, a little way in)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			roofs.append(Vector3(c.x + q.x * box.size.x * 0.42, top, c.z + q.y * box.size.z * 0.42))
	places.append({"root": root, "at": Vector2(c.x, c.z), "r": Vector2(box.size.x, box.size.z).length() * 0.5, "roofs": roofs, "seen": true, "line": 0, "blocked": 0})


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		step(cam.global_position)


## A frame's work, looking from here.
func step(eye: Vector3) -> void:
	var here := Vector2(eye.x, eye.z)
	var lines := LINES_PER_FRAME
	var first := _next
	for i in places.size():
		var p := places[(first + i) % places.size()]
		if here.distance_to(p.at) < float(p.r) + NEAR:
			_show(p, true)
		elif lines > 0:
			lines -= 1
			_next = (first + i + 1) % places.size()
			_look(p, eye)


## One line towards one of its roofs. (Next time the same one first, if it was clear.)
func _look(p: Dictionary, eye: Vector3) -> void:
	if clear(eye, p.roofs[p.line]):
		p.blocked = 0
		_show(p, true)
		return
	p.line = (int(p.line) + 1) % (p.roofs as Array).size()
	p.blocked += 1
	if p.blocked >= (p.roofs as Array).size():
		_show(p, false)


## Does this line run over the ground all the way?
func clear(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / STEP)
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		if data.terrain_height(q.x, q.z) > q.y + DEEP:
			return false
	return true


func _show(p: Dictionary, on: bool) -> void:
	if p.seen != on and is_instance_valid(p.root):
		p.seen = on
		(p.root as Node3D).visible = on
