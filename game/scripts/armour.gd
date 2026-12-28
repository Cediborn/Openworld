class_name Armour
extends RefCounted
## Armour the hero (or an enemy) can be seen wearing: four slots, one skinned mesh each,
## made for a man's and a woman's body (tools/blender/armour.py). What a piece does is in
## data/items.json; what it looks like, and what it hides underneath, in data/armour.json.
##
## A piece is {"set": "crown", "slot": "chest", "level": 0..5, "wear": 0..1}: upgrades clean,
## polish and gild it; use makes it rusty.

const SLOTS := ["head", "chest", "hands", "legs"]
const DIR := "res://assets/armour/"

static var _cfg: Dictionary = {}
static var _mats := {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/armour.json"))
	return _cfg


static func set_of(id: String) -> Dictionary:
	return cfg().sets.get(id, {})


## The names of kit parts these pieces cover ("hands", "hair" and endings of part names).
static func hidden(pieces: Array) -> Array:
	var out := []
	for p: Dictionary in pieces:
		out.append_array(set_of(p.get("set", "")).get("hides", {}).get(p.get("slot", ""), []))
	return out


## The hair that fits under what is on the head, or "" if the head is bare.
static func hair(pieces: Array) -> String:
	for p: Dictionary in pieces:
		if p.get("slot", "") == "head":
			return set_of(p.get("set", "")).get("hair", "")
	return ""


## [{mesh, skin, material}] for a body. extra: more mesh names of the set (an empty
## knight's "visor").
static func meshes(pieces: Array, sex: String, extra: Array = []) -> Array:
	var out := []
	for p: Dictionary in pieces:
		var path := DIR + "%s_%s.glb" % [p.get("set", ""), sex]
		if not ResourceLoader.exists(path):
			continue
		var want := [str(p.get("slot", ""))]
		if p.get("slot", "") == "head":
			want.append_array(extra)
		for part: Dictionary in ExplorerBody._kit_parts(path):
			if part.name.get_slice("_", 1) in want:
				out.append({"mesh": part.mesh, "skin": part.skin, "material": light() if part.name.ends_with("_light") else material(p)})
	return out


## The set's material at this level and wear (shared by everyone who wears it so).
static func material(p: Dictionary) -> ShaderMaterial:
	var id: String = p.get("set", "")
	var level := clampi(int(p.get("level", 0)), 0, 5)
	var wear := float(p.get("wear", -1.0))
	if wear < 0.0:
		wear = float(set_of(id).get("look", {}).get("wear", 0.2)) * [1.0, 0.72, 0.45, 0.22, 0.10, 0.0][level]
	wear = snappedf(wear, 0.05)
	var key := "%s:%d:%.2f" % [id, level, wear]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/spatial_armour.gdshader")
		m.set_shader_parameter("albedo_tex", load(DIR + id + "_albedo.png"))
		m.set_shader_parameter("normal_tex", load(DIR + id + "_normal.png"))
		m.set_shader_parameter("mask_tex", load(DIR + id + "_mask.png"))
		m.set_shader_parameter("grain", Props.noise())
		m.set_shader_parameter("wear", wear)
		m.set_shader_parameter("polish", [0.0, 0.25, 0.5, 0.7, 0.85, 1.0][level])
		m.set_shader_parameter("gild", [0.0, 0.0, 0.0, 0.55, 0.9, 1.0][level])
		m.set_shader_parameter("oath", 0.9 if level >= 5 else 0.0)
		_mats[key] = m
	return _mats[key]


static var _light: StandardMaterial3D

## What looks out of an empty helm.
static func light() -> StandardMaterial3D:
	if _light == null:
		_light = StandardMaterial3D.new()
		_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_light.albedo_color = Color(0.45, 0.16, 1.0)
		_light.emission_enabled = true
		_light.emission = Color(0.5, 0.18, 1.0)
		_light.emission_energy_multiplier = 3.0
		_light.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _light
