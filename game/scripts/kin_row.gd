class_name KinRow
extends Node3D
## Ancestral Awakening (act 4): you put your hand on the ground, and a whole row of them gets up behind you and walks
## through whatever is in your way. Still figures (assets/statues/kin_<n>.res) that glide, in one light material.
## Numbers: data/skills.json, "ancestral_awakening".

signal met(foe: Node3D)

const RISE := 0.55

var player: Player
var cfg: Dictionary = {}
var way := Vector3.FORWARD
var _mat: ShaderMaterial
var _figures: Array[MeshInstance3D] = []
var _t := 0.0
var _gone := 0.0
var _hit: Array = []


static func rise(hero: Player, under: Node, at: Vector3, forward: Vector3, p: Dictionary, few: bool) -> KinRow:
	var r := KinRow.new()
	r.player = hero
	r.cfg = p
	r.way = forward
	r.top_level = true
	under.add_child(r)
	r.global_position = at - forward * 1.6
	r._line_up(int(p.count) - (2 if few else 0))
	return r


func _line_up(n: int) -> void:
	_mat = KinSpirit.shade(0.0, 1.0)
	var side := way.cross(Vector3.UP).normalized()
	for i in n:
		var u := (i / float(n - 1) - 0.5) if n > 1 else 0.0
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://assets/statues/kin_%d.res" % [0, 1, 4, 3, 2, 1, 4, 0, 3][i % 9])
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		add_child(mi)
		mi.set_meta("off", side * u * float(cfg.wide) - way * (1.6 * absf(u) + 0.5 * (i % 2)))
		mi.set_meta("sway", randf() * TAU)
		mi.rotation.y = atan2(way.x, way.z) + randf_range(-0.12, 0.12)
		mi.scale = Vector3.ONE * randf_range(0.95, 1.06)
		_figures.append(mi)
	_place()


func _process(delta: float) -> void:
	_t += delta
	if _t > RISE:
		_gone += float(cfg.speed) * delta
	var run := float(cfg.run)
	_mat.set_shader_parameter("fade", minf(clampf(_t / RISE, 0.0, 1.0), clampf((run + 2.0 - _gone) / 3.0, 0.0, 1.0)))
	_place()
	if _t > RISE and _gone < run:
		_sweep()
	if _gone > run + 2.0:
		queue_free()


func _place() -> void:
	var up := smoothstep(0.0, 1.0, clampf(_t / RISE, 0.0, 1.0))
	for mi in _figures:
		var p: Vector3 = global_position + (mi.get_meta("off") as Vector3) + way * _gone
		p.y = player.data.height_under(p.x, p.z, player.global_position.y + 1.8) if player.data else player.global_position.y
		mi.global_position = p + Vector3.UP * ((up - 1.0) * 1.5 + 0.05 * sin(_t * 5.0 + float(mi.get_meta("sway"))))


func _sweep() -> void:
	var side := way.cross(Vector3.UP).normalized()
	for f in player._foes():
		if f in _hit or not f.alive():
			continue
		var to: Vector3 = (f.global_position - global_position) * Vector3(1, 0, 1)
		if absf(to.dot(side)) > float(cfg.wide) * 0.5 + 0.8 or absf(to.dot(way) - _gone) > 1.3 + f.hit_radius() or absf(f.global_position.y - player.global_position.y) > 4.0:
			continue
		_hit.append(f)
		met.emit(f)
