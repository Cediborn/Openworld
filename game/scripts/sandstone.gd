class_name Sandstone
extends RefCounted
## The materials of Kesargarh's stone and cloth, and of the earth and straw of the first Kwaeso, by the names their
## Blender models use (howdah.py, jharna.py, old_town.py): the
## model's own are only stand-ins. Pictures: assets/ground/sandstone*.jpg (tools/materials/desert_ground.py).

const HERE := "res://assets/ground/"

static var _mats := {}


## [picture, colour, metres the model's uv counts as one, metres the picture covers, roughness, (times shorter: courses
## of wall make long planks of a floor)]
const STONES := {
	"Ashlar": ["sandstone", Color(1.08, 1.10, 1.15), 3.0, 3.0, 0.92],
	"Stone": ["sandstone_rough", Color(1.02, 1.03, 1.07), 3.0, 3.2, 0.95],
	"Trim": ["sandstone_rough", Color(1.16, 1.16, 1.17), 3.0, 5.5, 0.9],
	"Paving": ["sandstone", Color(1.02, 1.04, 1.08), 3.0, 4.4, 0.96, 1.9],
	"Mud": ["sandstone_rough", Color(1.30, 1.27, 1.20), 4.0, 7.0, 1.0],
	"Sand": ["sand", Color(0.90, 0.76, 0.62), 3.0, 3.0, 1.0],
	"Clay": ["sandstone_rough", Color(0.95, 0.72, 0.58), 1.0, 2.5, 0.85],
	"Wood": ["sandstone_rough", Color(0.70, 0.58, 0.48), 1.2, 3.0, 0.95],
	"Chain": ["sandstone_rough", Color(0.34, 0.28, 0.27), 1.5, 1.2, 0.75],
	# The first Kwaeso (old_town.py; pictures: tools/materials/kwaeso_earth.py).
	"Earth": ["clay_wall", Color(1.10, 1.13, 1.16), 3.0, 3.0, 0.97],
	"EarthFloor": ["clay_wall", Color(0.88, 0.95, 1.02), 3.0, 4.2, 1.0],
	"Relief": ["clay_relief", Color(1.10, 1.13, 1.16), 1.0, 1.0, 0.97],
	"Thatch": ["thatch", Color(1.10, 1.05, 1.0), 1.0, 1.0, 1.0],
	"Under": ["thatch", Color(1.05, 0.86, 0.66), 1.0, 1.0, 1.0],
	"Cane": ["old_wood", Color(1.75, 1.55, 1.15), 1.0, 0.6, 0.8],
	"OldWood": ["old_wood", Color(1.0, 0.98, 0.95), 1.0, 0.7, 0.62],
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
			m.normal_scale = 0.45 if str(s[0]) == "sandstone_rough" else 0.8      # (steeper, low sun leaves its pits black)
			m.uv1_scale = Vector3.ONE * float(s[2]) / float(s[3]) * Vector3(float(s[5]) if s.size() > 5 else 1.0, 1.0, 1.0)
		m.albedo_color = s[1]
		m.roughness = s[4]
		m.vertex_color_use_as_albedo = true      # (the shade that the model was given: jharna.py)
	else:
		match name:
			"Gold":
				m.albedo_color = Color(0.86, 0.62, 0.26)
				m.metallic = 0.92
				m.roughness = 0.34
				m.metallic_specular = 0.6
			"Brass":
				m.albedo_color = Color(0.80, 0.56, 0.24)
				m.metallic = 0.75
				m.roughness = 0.36
				m.vertex_color_use_as_albedo = true
			"Dyed":
				# (every cloth, spice and flower of the bazaar: the colour is in the model's corners)
				m.vertex_color_use_as_albedo = true
				m.roughness = 1.0
				m.metallic_specular = 0.2
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"Pot":
				# (fired clay, dark where the smoke got at it)
				m.albedo_color = Color(0.50, 0.27, 0.17)
				m.vertex_color_use_as_albedo = true
				m.roughness = 0.72
			"Dark":
				m.albedo_color = Color(0.045, 0.032, 0.028)
				m.roughness = 1.0
			"Flame":
				m.albedo_color = Color(1.0, 0.62, 0.24)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.55, 0.18)
				m.emission_energy_multiplier = 2.5
			"Breach":
				# (its light, in the cracks at the bottom of the well)
				m.albedo_color = Color(0.10, 0.03, 0.18)
				m.emission_enabled = true
				m.emission = Color(0.50, 0.16, 1.0)
				m.emission_energy_multiplier = 3.2
				m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			"Coals":
				m.albedo_color = Color(0.10, 0.03, 0.02)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.24, 0.04)
				m.emission_energy_multiplier = 1.0
			"Glow":
				# (daylight, down the shafts of the treasury)
				m.albedo_color = Color(1.0, 0.94, 0.82)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.90, 0.72)
				m.emission_energy_multiplier = 1.6
			"Iron":
				m.albedo_color = Color(0.13, 0.115, 0.11)
				m.metallic = 0.5
				m.roughness = 0.62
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


## Names that are not here keep what the model brought (the bazaar's carpets).
const OTHERS := ["Pot", "Gold", "Brass", "Dyed", "Flame", "Breach", "Dark", "Carpet", "Cloth", "Coals", "Glow", "Iron"]


## Puts them on everything under a model just made from its file.
static func dress(model: Node) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var was := mi.mesh.surface_get_material(s)
			if was and (STONES.has(was.resource_name) or was.resource_name in OTHERS):
				mi.set_surface_override_material(s, material(was.resource_name))
