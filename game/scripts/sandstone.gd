class_name Sandstone
extends RefCounted
## The materials of Kesargarh's stone and cloth, by the names their Blender models use (howdah.py, jharna.py): the
## model's own are only stand-ins. Pictures: assets/ground/sandstone*.jpg (tools/materials/desert_ground.py).

const HERE := "res://assets/ground/"

static var _mats := {}


## [picture, colour, metres the model's uv counts as one, metres the picture covers, roughness]
const STONES := {
	"Ashlar": ["sandstone", Color(1.08, 1.10, 1.15), 3.0, 3.0, 0.92],
	"Stone": ["sandstone_rough", Color(1.02, 1.03, 1.07), 3.0, 3.2, 0.95],
	"Trim": ["sandstone_rough", Color(1.16, 1.16, 1.17), 3.0, 5.5, 0.9],
	"Chain": ["sandstone_rough", Color(0.34, 0.28, 0.27), 1.5, 1.2, 0.75],
}


static func material(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	if STONES.has(name):
		var s: Array = STONES[name]
		if ResourceLoader.exists(HERE + str(s[0]) + ".jpg"):
			m.albedo_texture = LightPictures.half(HERE + str(s[0]) + ".jpg")
			m.normal_enabled = true
			m.normal_texture = LightPictures.half(HERE + str(s[0]) + "_normal.jpg")
			m.uv1_scale = Vector3.ONE * float(s[2]) / float(s[3])
		m.albedo_color = s[1]
		m.roughness = s[4]
	else:
		match name:
			"Gold":
				m.albedo_color = Color(0.86, 0.62, 0.26)
				m.metallic = 0.92
				m.roughness = 0.34
				m.metallic_specular = 0.6
			"Dark":
				m.albedo_color = Color(0.045, 0.032, 0.028)
				m.roughness = 1.0
			"Carpet":
				m.albedo_color = Color(0.40, 0.11, 0.09)
				m.roughness = 1.0
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"Cloth":
				m.albedo_color = Color(0.58, 0.40, 0.17)
				m.roughness = 1.0
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_:
				m.albedo_color = Color(0.6, 0.4, 0.3)
	_mats[name] = m
	return m


## Puts them on everything under a model just made from its file.
static func dress(model: Node) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var was := mi.mesh.surface_get_material(s)
			if was:
				mi.set_surface_override_material(s, material(was.resource_name))
