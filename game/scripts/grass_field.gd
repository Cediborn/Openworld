class_name GrassField
extends Node3D
## The meadow round the camera: one thick carpet of single blades that leans and
## rolls with the wind (shaders/spatial_veg_grass.gdshader), like the opening
## picture. Three rings of square pieces surround the camera: fine blades close
## by, then fewer and broader ones, then broad tufts far off; past the last ring
## the ground itself takes the meadow's colour (spatial_env_terrain.gdshader).
##
## Every piece in a ring is the same mesh; each blade finds its own height and
## colour from its place in the world. Only pieces the camera can see are drawn.

## Rings, near to far: piece size and how far blades reach (m: grow in from, full,
## thin out from, gone), blades per square metre, points up each blade's side,
## half a blade's width (m), height factor, how much they face the camera, flowers per m2.
const RINGS := [
	{"size": 4.0, "reach": Vector4(-2, -1, 12, 18), "blades": 420.0, "steps": 3, "width": 0.0085, "tall": 1.0, "facing": 0.3, "flowers": 2.2},
	{"size": 8.0, "reach": Vector4(11, 17, 38, 54), "blades": 110.0, "steps": 2, "width": 0.019, "tall": 1.02, "facing": 0.6, "flowers": 1.2},
	{"size": 20.0, "reach": Vector4(36, 52, 110, 150), "blades": 16.0, "steps": 1, "width": 0.065, "tall": 1.1, "facing": 1.0, "flowers": 0.0},
]
## Phones, and PCs with built-in graphics.
const RINGS_LITE := [
	{"size": 4.0, "reach": Vector4(-2, -1, 7, 11), "blades": 260.0, "steps": 2, "width": 0.0115, "tall": 1.0, "facing": 0.4, "flowers": 1.8},
	{"size": 8.0, "reach": Vector4(6.5, 10.5, 22, 32), "blades": 64.0, "steps": 1, "width": 0.029, "tall": 1.04, "facing": 0.8, "flowers": 0.6},
	{"size": 16.0, "reach": Vector4(21, 31, 62, 85), "blades": 9.0, "steps": 1, "width": 0.10, "tall": 1.12, "facing": 1.0, "flowers": 0.0},
]
const HEIGHT := 0.50        ## metres: a blade in the open meadow, before its own variation
const TURN := 0.02          ## how far the camera turns or moves before the pieces in view are picked again
const MOVE := 0.35

var data: WorldData
var target: Node3D
var materials: Array[ShaderMaterial] = []
## How far the last ring reaches, for the ground to take over from.
var reach := 0.0
var floors: ImageTexture
var _rings: Array = []      # {def, mm, cells: [offsets], buffer}
var _density := 1.0
var _seen := Transform3D()


func setup(world_data: WorldData, follow: Node3D, lite: bool) -> void:
	data = world_data
	target = follow
	process_priority = 1000     # after whatever moves the camera
	# Pieces are dealt out afresh each time the view turns. Smoothed between physics steps, they
	# slid across the field to their new places and left black holes behind them.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	floors = floor_mask(data)
	for def: Dictionary in (RINGS_LITE if lite else RINGS):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/spatial_veg_grass.gdshader")
		m.set_shader_parameter("world_size", WorldData.SIZE)
		m.set_shader_parameter("texel", WorldData.STEP)
		m.set_shader_parameter("height_map", data.height_texture())
		m.set_shader_parameter("biome_map", data.biome_texture())
		m.set_shader_parameter("path_map", data.mask_texture())
		m.set_shader_parameter("variation", Props.noise())
		m.set_shader_parameter("floor_mask", floors)
		Desert.tell(m)
		m.set_shader_parameter("reach", def.reach)
		m.set_shader_parameter("blade_height", HEIGHT * float(def.tall))
		m.set_shader_parameter("facing", def.facing)
		materials.append(m)
		var r: float = def.reach.w
		var n := ceili(r / float(def.size)) + 1
		var cells: Array[Vector2i] = []
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var far := Vector2(maxf(absf(i) - 1.0, 0.0), maxf(absf(j) - 1.0, 0.0)).length() * float(def.size)
				var near := Vector2(absf(i) + 1.0, absf(j) + 1.0).length() * float(def.size)
				if far < r and near > float(def.reach.x):
					cells.append(Vector2i(i, j))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = cells.size()
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-WorldData.SIZE, -200, -WorldData.SIZE), Vector3(WorldData.SIZE * 2.0, 900, WorldData.SIZE * 2.0))
		add_child(mmi)
		var buffer := PackedFloat32Array()
		buffer.resize(cells.size() * 12)
		_rings.append({"def": def, "mm": mm, "cells": cells, "buffer": buffer})
		reach = maxf(reach, r)
	_grow()


## Grass density setting (0.25..1): fewer blades, but broader ones, so that it
## stays one carpet and never breaks up into patches.
func set_density(d: float) -> void:
	d = clampf(d, 0.25, 1.0)
	if not is_equal_approx(d, _density):
		_density = d
		_grow()


func set_night(amount: float) -> void:
	for m in materials:
		m.set_shader_parameter("night", amount)


## (Re)builds each ring's piece of meadow for the density setting.
func _grow() -> void:
	for k in _rings.size():
		var def: Dictionary = _rings[k].def
		_rings[k].mm.mesh = piece(def.size, float(def.blades) * _density, def.steps, def.flowers, 11 + k)
		materials[k].set_shader_parameter("blade_width", float(def.width) * pow(1.0 / _density, 0.75))


## A square of blades: only where each one stands and how far up it each point is.
static func piece(size: float, per_m2: float, steps: int, flowers: float, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var extra := PackedFloat32Array()
	var idx := PackedInt32Array()
	var put := func(at: Vector3, side: float, up: float, r: Vector2, off := Vector3.ZERO, kind := 0.0) -> void:
		v.append(at)
		uv.append(Vector2(side, up))
		uv2.append(r)
		extra.append_array([off.x, off.y, off.z, kind])
	# One blade to each cell of a grid, anywhere in its cell: even cover, no pattern.
	var n := maxi(1, roundi(size * sqrt(per_m2)))
	for j in n:
		for i in n:
			var at := Vector3((i + rng.randf()) / n - 0.5, 0.0, (j + rng.randf()) / n - 0.5) * size
			_blade(put, idx, v.size(), at, steps, Vector2(rng.randf(), rng.randf()), 0.0)
	for k in roundi(size * size * flowers):
		var at := Vector3(rng.randf() - 0.5, 0.0, rng.randf() - 0.5) * size
		var r := Vector2(rng.randf(), rng.randf())
		_blade(put, idx, v.size(), at, steps, r, 1.0)
		var hub := v.size()
		put.call(at, 0.0, 1.0, r, Vector3(0, 0.004, 0), 1.0)
		var tilt := rng.randf() * TAU
		for p in 5:
			var a := tilt + TAU * p / 5.0
			put.call(at, 0.0, 1.0, r, Vector3(cos(a), 0.45, sin(a)) * rng.randf_range(0.030, 0.046), 1.0)
		for p in 5:
			idx.append_array([hub, hub + 1 + p, hub + 1 + (p + 1) % 5])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = extra
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


static func _blade(put: Callable, idx: PackedInt32Array, first: int, at: Vector3, steps: int, r: Vector2, kind: float) -> void:
	for s in steps:
		put.call(at, -1.0, float(s) / steps, r, Vector3.ZERO, kind)
		put.call(at, 1.0, float(s) / steps, r, Vector3.ZERO, kind)
		if s > 0:
			idx.append_array([first + s * 2 - 2, first + s * 2 - 1, first + s * 2, first + s * 2 - 1, first + s * 2 + 1, first + s * 2])
	put.call(at, 0.0, 1.0, r, Vector3.ZERO, kind)
	var tip := first + steps * 2
	idx.append_array([tip - 2, tip - 1, tip])


## Ground where the grass is sick (BlightScar): owner -> (x, z, radius, how bad 0..1). The first three count.
static var _scars := {}
static var _scars_new := true


static func mark_scar(owner_id: String, where: Vector4) -> void:
	if where.w <= 0.0:
		_scars.erase(owner_id)
	else:
		_scars[owner_id] = where
	_scars_new = true


## A mound somebody has built on the land (OldBarrow), so that the meadow grows over it:
## how many metres it stands above the ground, over the patch `at` (x, z). One counts.
static var _raised: ImageTexture
static var _raised_at := Rect2()


static func raise_ground(above: Image, at: Rect2) -> void:
	_raised = ImageTexture.create_from_image(above)
	_raised_at = at
	_scars_new = true


func _send_scars() -> void:
	_scars_new = false
	var list := PackedVector4Array()
	for v: Vector4 in _scars.values().slice(0, 3):
		list.append(v)
	while list.size() < 3:
		list.append(Vector4(0, 0, 1, 0))
	for m in materials:
		m.set_shader_parameter("scars", list)
		if _raised:
			m.set_shader_parameter("raised", _raised)
			m.set_shader_parameter("raised_at", Vector4(_raised_at.position.x, _raised_at.position.y, _raised_at.size.x, _raised_at.size.y))


func _process(_delta: float) -> void:
	if _scars_new:
		_send_scars()
	var cam := get_viewport().get_camera_3d()
	if cam == null or data == null:
		return
	var walker := target.get_global_transform_interpolated().origin if target and target.is_inside_tree() else Vector3(0, -1000, 0)
	var at := cam.get_global_transform_interpolated()     # (where this frame is drawn from, between two physics steps)
	for m in materials:
		m.set_shader_parameter("eye", at.origin)
		m.set_shader_parameter("walker", walker)
	if at.origin.distance_squared_to(_seen.origin) < MOVE * MOVE and at.basis.x.distance_squared_to(_seen.basis.x) < TURN * TURN and at.basis.z.distance_squared_to(_seen.basis.z) < TURN * TURN:
		return
	_seen = at
	_lay(cam, at)


## Puts each ring's pieces where the camera sees them.
func _lay(cam: Camera3D, at := cam.global_transform) -> void:
	# The sides of the view, facing out. (Camera3D.get_frustum lags a physics step
	# behind the camera, which left bare ground after a cut.)
	var eye := at.origin
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(view.y, 1.0)
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	var side := atan(t * aspect if cam.keep_aspect == Camera3D.KEEP_HEIGHT else t)
	var rise := atan(t if cam.keep_aspect == Camera3D.KEEP_HEIGHT else t / aspect)
	var b := at.basis.orthonormalized()
	var right := b * Vector3(cos(side), 0, sin(side))
	var left := b * Vector3(-cos(side), 0, sin(side))
	var top := b * Vector3(0, cos(rise), sin(rise))
	var foot := b * Vector3(0, -cos(rise), sin(rise))
	for ring: Dictionary in _rings:
		var size: float = ring.def.size
		var lim := Vector2(ring.def.reach.x, ring.def.reach.w)
		var half := size * 0.708
		var cx := roundi(eye.x / size)
		var cz := roundi(eye.z / size)
		var buffer: PackedFloat32Array = ring.buffer
		var k := 0
		for c: Vector2i in ring.cells:
			var x := (cx + c.x) * size
			var z := (cz + c.y) * size
			var d := Vector2(x - eye.x, z - eye.z).length()
			if d - half > lim.y or d + half < lim.x:
				continue
			var p := Vector3(x, data.terrain_height(x, z), z) - eye
			var r := half * 1.25 + 1.2 + d * TURN + (6.0 if _raised_at.has_point(Vector2(x, z)) else 0.0)
			if d > half and (right.dot(p) > r or left.dot(p) > r or foot.dot(p) > r or top.dot(p) > r):
				continue
			# A quarter turn or more, picked by the place: the same piece never repeats side by side.
			var q := posmod((cx + c.x) * 7 + (cz + c.y) * 13 + (cx + c.x) * (cz + c.y), 4)
			var co: float = [1.0, 0.0, -1.0, 0.0][q]
			var si: float = [0.0, 1.0, 0.0, -1.0][q]
			buffer[k] = co; buffer[k + 1] = 0.0; buffer[k + 2] = si; buffer[k + 3] = x
			buffer[k + 4] = 0.0; buffer[k + 5] = 1.0; buffer[k + 6] = 0.0; buffer[k + 7] = 0.0
			buffer[k + 8] = -si; buffer[k + 9] = 0.0; buffer[k + 10] = co; buffer[k + 11] = z
			k += 12
		ring.buffer = buffer
		ring.mm.buffer = buffer
		ring.mm.visible_instance_count = k / 12


## 1 m cells where no grass grows: under building floors, and wherever something
## flat lies on the ground (data/grass_clear.png, from tools/bake_grass_clear.gd).
static func floor_mask(world_data: WorldData) -> ImageTexture:
	var res := int(WorldData.SIZE)
	var img := (load("res://data/grass_clear.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_R8)
	for f in world_data.floor_list:
		var c: Vector2 = f[0]
		var yaw: float = f[1]
		var half: Vector2 = f[2]
		var r := ceili(half.length())
		for j in range(floori(c.y) - r, floori(c.y) + r + 1):
			for i in range(floori(c.x) - r, floori(c.x) + r + 1):
				var d := Vector2(i + 0.5, j + 0.5) - c
				var lx := d.x * cos(yaw) - d.y * sin(yaw)
				var lz := d.x * sin(yaw) + d.y * cos(yaw)
				var px := i + res / 2
				var pz := j + res / 2
				if absf(lx) < half.x and absf(lz) < half.y and px >= 0 and pz >= 0 and px < res and pz < res:
					img.set_pixel(px, pz, Color(1, 0, 0))
	return ImageTexture.create_from_image(img)
