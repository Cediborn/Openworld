class_name GrassField
extends Node3D
## A patch of grass (and a sparse layer of wildflowers) that travels with the
## player. It snaps to whole grid cells, so blades stay put in the world.
## A sparser far ring of bigger tufts carries the grass on into the distance,
## so it doesn't pop in as you run up to it.

var spacing := 0.45
var radius := 45.0
var far_spacing := 1.3
var far_radius := 110.0
var target: Node3D
var far: MultiMeshInstance3D
var _floors: ImageTexture
var materials: Array[ShaderMaterial] = []


func setup(data: WorldData, follow: Node3D, mobile: bool) -> void:
	target = follow
	spacing = 0.65 if mobile else 0.36
	radius = 26.0 if mobile else 45.0
	var n := int(radius * 2.0 / spacing)
	_floors = floor_mask(data)
	var tuft := Props.make_grass_tuft()
	var grass := _make_layer(data, tuft, n, false)
	var flower := _make_layer(data, _flower_mesh(), n, true)
	add_child(grass)
	add_child(flower)
	far_spacing = 2.0 if mobile else 1.05
	far_radius = 60.0 if mobile else 110.0
	var fn := int(far_radius * 2.0 / far_spacing)
	far = _make_layer(data, tuft, fn, false, far_spacing, far_radius)
	far.top_level = true
	var fm: ShaderMaterial = far.material_override
	fm.set_shader_parameter("inner_radius", radius)
	fm.set_shader_parameter("size_scale", 1.35)
	add_child(far)


func _make_layer(data: WorldData, mesh: Mesh, n: int, flowers: bool, step := -1.0, reach := -1.0) -> MultiMeshInstance3D:
	step = spacing if step < 0.0 else step
	reach = radius if reach < 0.0 else reach
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n * n
	var half := n * step * 0.5
	for j in n:
		for i in n:
			mm.set_instance_transform(j * n + i, Transform3D(Basis(), Vector3(i * step - half, 0, j * step - half)))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/spatial_veg_grass.gdshader")
	m.set_shader_parameter("world_size", WorldData.SIZE)
	m.set_shader_parameter("height_map", data.height_texture())
	m.set_shader_parameter("biome_map", data.biome_texture())
	m.set_shader_parameter("path_map", data.mask_texture())
	m.set_shader_parameter("variation", Props.noise())
	m.set_shader_parameter("floor_mask", _floors)
	m.set_shader_parameter("radius", reach)
	m.set_shader_parameter("flowers", flowers)
	materials.append(m)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-reach - 2, -50, -reach - 2), Vector3(reach * 2 + 4, 500, reach * 2 + 4))
	return mmi


## 1 m cells covered by a building floor, so no grass grows up through floors.
static func floor_mask(data: WorldData) -> ImageTexture:
	var res := int(WorldData.SIZE)
	var img := Image.create(res, res, false, Image.FORMAT_R8)
	for f in data.floor_list:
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


## Grass density setting: thins every tuft field (0.25..1).
func set_density(d: float) -> void:
	for m in materials:
		m.set_shader_parameter("density_scale", clampf(d, 0.0, 1.0))


## A thin stem with a small flat flower head on top.
static func _flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.42
	for q in [[Vector3(-0.006, 0, 0), 0.0], [Vector3(0.006, 0, 0), 0.0], [Vector3(0, h, 0), 0.7]]:
		st.set_uv(Vector2(0.5, q[1]))
		st.add_vertex(q[0])
	var petals := 6
	for p in petals:
		var a0 := TAU * p / petals
		var a1 := TAU * (p + 1) / petals
		for v in [Vector3(0, h, 0), Vector3(cos(a0), 0.15, sin(a0)) * 0.045 + Vector3(0, h, 0), Vector3(cos(a1), 0.15, sin(a1)) * 0.045 + Vector3(0, h, 0)]:
			st.set_uv(Vector2(0.5, 1.0))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func set_night(amount: float) -> void:
	for m in materials:
		m.set_shader_parameter("night", amount)


func _process(_delta: float) -> void:
	if target == null:
		return
	var p := target.global_position
	global_position = Vector3(snappedf(p.x, spacing), 0, snappedf(p.z, spacing))
	far.global_position = Vector3(snappedf(p.x, far_spacing), 0, snappedf(p.z, far_spacing))
