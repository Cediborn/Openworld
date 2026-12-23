class_name Cottage
extends Node3D
## A half-timbered cottage, modelled in Blender (tools/blender/mira_cottage.py),
## walk-in: solid walls with a real doorway, a plank door on a hinge (open and
## shut from either side), a floor you and townsfolk stand on, stone steps if
## the ground falls away at the door, and a furnished room round a hearth fire.
## Mira Vale lives in one; Lantern Bay's fisherfolk in others.
## Local frame: +z is the front (the door), x across, y up from the ground stone.

const MODEL := "res://assets/village/mira_cottage.glb"
const W := 6.4
const D := 5.0
const T := 0.24
const FLOOR := 0.15
const TOP := 2.85
const DOOR_X := -1.3
const DOOR_W := 1.1

## Outside the door (at the foot of any steps), just inside it, and the chair by the fire (world points).
var door_out := Vector3.ZERO
var door_in := Vector3.ZERO
var seat := Vector3.ZERO
## A spot in the room away from the fire (world), for a second person living here.
var spot := Vector3.ZERO
var is_open := false
## play_sfx(name, db): the owner decides whether you're near enough to hear.
var play_sfx: Callable = Callable()
var _hinge: Node3D
var _prompts: Array[Interactable] = []


## Shared photo materials for the model's slots (one material per slot for every cottage).
static func material(slot: String) -> Material:
	match slot:
		"Plaster":
			return Structures.tex_mat_any(["white_plaster_rough_01", "plastered_stone_wall"], Color(1.3, 1.25, 1.12) if not ResourceLoader.exists(Structures.TEX + "white_plaster_rough_01/albedo.jpg") else Color(1.05, 1.0, 0.92), 0.5)
		"Timber":
			return Structures.tex_mat_any(["dark_wooden_planks", "weathered_brown_planks"], Color(0.5, 0.38, 0.28), 0.9)
		"Stone":
			return Structures.tex_mat_any(["castle_wall_slates", "castle_brick_07"], Color(0.82, 0.8, 0.76), 0.6)
		"Roof":
			return Structures.tex_mat("clay_roof_tiles_02", Color(0.95, 0.72, 0.6), 0.55)
		"Floor":
			return Structures.tex_mat_any(["wood_planks", "weathered_brown_planks"], Color(0.7, 0.55, 0.4), 0.8)
		"Glass":
			return Structures.glow_mat(Color(1.0, 0.78, 0.45), 0.6)
		"Iron":
			return Structures.plain(Color(0.1, 0.1, 0.11), 0.5, 0.6)
		"Flowers":
			return Structures.plain(Color(0.85, 0.3, 0.35), 0.8)
		"Leaves":
			return Structures.plain(Color(0.25, 0.45, 0.2), 0.9)
	return Structures.plain(Color(0.6, 0.6, 0.6))


## Builds it at `at` (world xz) turned by `yaw`, standing on the highest ground
## under it. `kind`: "lanterns" (Mira's: her lantern bench) or "fisher" (nets,
## rods, a barrel of salt fish).
func build(data: WorldData, at: Vector2, yaw: float, kind: String) -> void:
	var c := Vector3(at.x, 0, at.y)
	var basis := Basis(Vector3.UP, yaw)
	var top := -INF
	for sx in [-0.5, 0.0, 0.5]:
		for sz in [-0.5, 0.0, 0.5]:
			var q := c + basis * Vector3(sx * W, 0, sz * D)
			top = maxf(top, data.terrain_height(q.x, q.z))
	c.y = top - FLOOR + 0.12
	global_transform = Transform3D(basis, c)
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var slot := m.surface_get_material(i).resource_name if m.surface_get_material(i) else ""
			(mi as MeshInstance3D).set_surface_override_material(i, material(slot))
	var front := D * 0.5
	var foot := to_global(Vector3(DOOR_X, 0, front + 0.9))
	# Evenly spaced steps from the ground up to the floor, none higher than 0.12 m (you can walk up them).
	var rise := c.y + FLOOR - data.terrain_height(foot.x, foot.z)
	var steps := clampi(ceili(rise / 0.12) - 1, 0, 10)
	var stone := material("Stone")
	for k in steps:
		var h := FLOOR - rise * (k + 1) / (steps + 1)
		Structures.box(self, Vector3(1.5, h + 1.0, 0.36), Vector3(DOOR_X, (h - 1.0) * 0.5, front + 0.3 + k * 0.36), stone, Vector3.ZERO, true)
	# Solid walls (a gap for the door), the chimney, the hearth and the plinth (which is the floor).
	var wall_h := TOP - FLOOR
	var wy := FLOOR + wall_h * 0.5
	var dl := DOOR_X - DOOR_W * 0.5
	var dr := DOOR_X + DOOR_W * 0.5
	Structures.collider(self, Vector3(dl + W * 0.5, wall_h, T), Vector3((dl - W * 0.5) * 0.5, wy, front - T * 0.5))
	Structures.collider(self, Vector3(W * 0.5 - dr, wall_h, T), Vector3((dr + W * 0.5) * 0.5, wy, front - T * 0.5))
	Structures.collider(self, Vector3(dr - dl, TOP - 2.25, T), Vector3(DOOR_X, (2.25 + TOP) * 0.5, front - T * 0.5))
	Structures.collider(self, Vector3(W, wall_h, T), Vector3(0, wy, -front + T * 0.5))
	for sx in [-1.0, 1.0]:
		Structures.collider(self, Vector3(T, wall_h, D), Vector3(sx * (W * 0.5 - T * 0.5), wy, 0))
	Structures.collider(self, Vector3(0.9, 7.0, 1.1), Vector3(W * 0.5 + 0.35, 2.6, -0.9))
	Structures.collider(self, Vector3(0.45, 1.3, 1.5), Vector3(W * 0.5 - T - 0.22, FLOOR + 0.65, -0.9))
	Structures.collider(self, Vector3(W + 0.24, 1.0, D + 0.24), Vector3(0, FLOOR - 0.5, 0))
	data.add_floor(Vector2(c.x, c.z), yaw, Vector2(W, D), c.y + FLOOR)
	# The door: a plank leaf on a hinge at the left of the doorway, swinging in.
	_hinge = Node3D.new()
	add_child(_hinge)
	_hinge.position = Vector3(dl + 0.04, FLOOR, front - T * 0.5)
	var leaf := Structures.box(_hinge, Vector3(DOOR_W - 0.1, 2.05, 0.07), Vector3((DOOR_W - 0.1) * 0.5, 1.03, 0), Structures.wood(Color(0.42, 0.28, 0.18)))
	Structures.box(leaf, Vector3(0.9, 0.08, 0.02), Vector3(0, 0.6, 0.045), material("Iron"))
	Structures.box(leaf, Vector3(0.9, 0.08, 0.02), Vector3(0, -0.6, 0.045), material("Iron"))
	Structures.collider(_hinge, Vector3(DOOR_W - 0.1, 2.05, 0.07), Vector3((DOOR_W - 0.1) * 0.5, 1.03, 0))
	for z in [front + 0.35, front - 0.7]:
		var it := Interactable.new("Open the door", 2.0 if z > front else 1.6, func(_n: Interactable) -> void: set_door(not is_open))
		add_child(it)
		it.position = Vector3(DOOR_X, FLOOR + 1.0, z)
		_prompts.append(it)
	set_door(false, true)
	_furnish(kind, hash(Vector2i(int(at.x), int(at.y))))
	door_out = to_global(Vector3(DOOR_X, 0, front + 1.0 + steps * 0.36))
	door_in = to_global(Vector3(DOOR_X, FLOOR, front - 1.0))
	seat = to_global(Vector3(1.75, FLOOR, 0.35))
	spot = to_global(Vector3(-0.6, FLOOR, 0.2))


## Inside: a bed, a chest, table and chairs, a rug, the fire in the hearth and
## a chair by it; then the trade of whoever lives here.
func _furnish(kind: String, g: int) -> void:
	var room := Node3D.new()
	add_child(room)
	room.position.y = FLOOR
	var wood := Structures.wood(Color(0.55, 0.4, 0.28))
	var cloth: Array[Color] = [Color(0.62, 0.14, 0.1), Color(0.2, 0.3, 0.5), Color(0.35, 0.45, 0.3), Color(0.55, 0.45, 0.25)]
	Furniture.bed(room, Vector3(-2.25, 0, -1.15), 0.0, cloth[0] if kind == "lanterns" else cloth[1 + absi(g) % 3], wood, 1.0, "private")
	Furniture.chest(room, Vector3(-2.25, 0, 0.3), 0.0, wood)
	Furniture.table(room, Vector3(-0.2, 0, -1.35), 0.0, wood, 2)
	Furniture.rug(room, Vector3(0.6, 0, 0.3), Vector2(2.2, 1.6), Color(0.6, 0.22, 0.12) if kind == "lanterns" else Color(0.3, 0.35, 0.45))
	Furniture.chair(room, Vector3(1.75, 0, 0.35), -PI * 0.5 + 0.5, wood)
	Furniture.fire(room, Vector3(W * 0.5 - T - 0.25, 0.2, -0.9), 0.75)
	Structures.flame_light(room, Vector3(0.6, 2.3, 0.2), Color(1.0, 0.72, 0.42), 0.7, 5.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = g
	match kind:
		"lanterns":
			# Her bench of lanterns.
			Furniture.workbench(room, Vector3(1.4, 0, 1.75), PI, wood)
			var lcols := [Color(1.0, 0.45, 0.2), Color(1.0, 0.8, 0.3), Color(0.5, 0.8, 1.0), Color(0.9, 0.35, 0.55)]
			for k in 4:
				var b := Structures.sphere(room, 0.1, Vector3(0.75 + k * 0.42, 1.02, 1.7), Structures.glow_mat(lcols[k], 1.2), Vector3(1, 1.3, 1))
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Furniture.shelf(room, Vector3(-2.8, 0, 1.4), PI * 0.5, wood, rng, "jars")
		"fisher":
			# A net hung to dry on the front wall, rods by the door, a salt-fish barrel, floats.
			var net := Structures.plain(Color(0.55, 0.5, 0.38), 0.95)
			for k in 6:
				Structures.box(room, Vector3(1.6, 0.02, 0.02), Vector3(1.4, 0.9 + k * 0.18, D * 0.5 - T - 0.05), net)
				Structures.box(room, Vector3(0.02, 1.0, 0.02), Vector3(0.7 + k * 0.28, 1.35, D * 0.5 - T - 0.05), net)
			for k in 3:
				Structures.cyl(room, 0.015, 0.02, 2.2, Vector3(-2.75 + k * 0.12, 1.1, 1.6), Structures.wood(Color(0.6, 0.45, 0.3)), Vector3(0.0, 0, 0.12), false, 5)
			Structures.cyl(room, 0.32, 0.3, 0.8, Vector3(-2.6, 0.4, 0.95), wood, Vector3.ZERO, true, 10)
			for k in 4:
				var f := Structures.sphere(room, 0.08, Vector3(1.0 + k * 0.25, 0.35, D * 0.5 - T - 0.12), Structures.plain([Color(0.8, 0.2, 0.15), Color(0.9, 0.85, 0.7)][k % 2], 0.6))
				f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Furniture.shelf(room, Vector3(-2.8, 0, -0.1), PI * 0.5, wood, rng, "jars")
		"farm":
			# Seed sacks, a spare yoke on the wall, a shelf of crocks, a child's cot.
			for k in 3:
				Structures.sphere(room, 0.26, Vector3(-2.65 + k * 0.12, 0.24, 1.0 + k * 0.42), Structures.plain(Color(0.6, 0.5, 0.36), 1.0), Vector3(1.0, 1.15, 0.9))
			Structures.cyl(room, 0.045, 0.045, 1.3, Vector3(1.4, 1.75, D * 0.5 - T - 0.08), wood, Vector3(0, 0, PI * 0.5), false, 8)
			Furniture.shelf(room, Vector3(1.2, 0, 1.95), PI, wood, rng, "jars")
			Structures.box(room, Vector3(0.7, 0.3, 1.2), Vector3(-1.15, 0.2, -1.55), wood)
			Structures.box(room, Vector3(0.62, 0.12, 1.1), Vector3(-1.15, 0.38, -1.55), Structures.plain(Color(0.55, 0.35, 0.4), 1.0))
		"herbs":
			# A herbalist's bench, jars to the ceiling, bunches hung to dry, her grandmother's books.
			Furniture.workbench(room, Vector3(1.4, 0, 1.75), PI, wood)
			Furniture.shelf(room, Vector3(-2.8, 0, 1.4), PI * 0.5, wood, rng, "jars")
			Furniture.shelf(room, Vector3(-2.8, 0, -0.1), PI * 0.5, wood, rng, "books")
			for k in 9:
				var bunch := Structures.cyl(room, 0.07, 0.015, 0.3, Vector3(-1.8 + k * 0.42, 2.35, 0.9 + 0.5 * (k % 2)), Structures.plain([Color(0.3, 0.4, 0.2), Color(0.5, 0.42, 0.6), Color(0.62, 0.55, 0.3)][k % 3], 1.0), Vector3.ZERO, false, 7)
				bunch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for k in 4:
				Structures.cyl(room, 0.05, 0.05, 0.16, Vector3(0.85 + k * 0.3, 1.0, 1.72), Structures.glow_mat([Color(0.5, 0.8, 0.4), Color(0.8, 0.6, 0.3), Color(0.55, 0.45, 0.8), Color(0.4, 0.7, 0.75)][k], 0.25), Vector3.ZERO, false, 9)


## Opens (true) or shuts the door (it swings into the room).
func set_door(open: bool, instant := false) -> void:
	is_open = open
	var angle := deg_to_rad(-100.0) if open else 0.0
	if instant or not is_inside_tree():
		_hinge.rotation.y = angle
	else:
		create_tween().tween_property(_hinge, "rotation:y", angle, 0.6).set_trans(Tween.TRANS_SINE)
		if play_sfx.is_valid():
			play_sfx.call("door", -8.0)
	for it in _prompts:
		it.label = "Close the door" if open else "Open the door"
