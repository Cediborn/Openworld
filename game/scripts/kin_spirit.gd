class_name KinSpirit
extends Node3D
## Somebody who comes back because he wants to (act 4, the power Spirit Companion): Kit Marrow, a drummer, one of the forty
## of act 1. You see the world through him. He stands at your shoulder, goes for whoever is after you, and after a while he
## goes home again. Nobody can hurt him, and nobody tries. Numbers: data/skills.json, "spirit_companion".

signal struck(foe: Node3D)
signal left

const LOOK := {"model": "male", "costume": "valcourt_guard", "kit": "ranger", "hair_style": "buzzed", "seed": 40, "skin": 0, "jacket": Color(0.3, 0.06, 0.06),
	"pants": Color(0.16, 0.16, 0.17), "boots": Color(0.2, 0.15, 0.12), "hair": Color(0.25, 0.18, 0.12), "accessories": ["sword"]}
const SHADE := preload("res://shaders/spatial_kin.gdshader")
const GREEN := Color(0.62, 0.95, 0.74)

var player: Player
var body: ExplorerBody
var secs := 20.0
## What a stroke of his does, and how often he strikes.
var blow := 30.0
var every := [1.1, 1.7]
var reach := 15.0
## Standing somewhere for a scene, he only stands there.
var idle := false
var _mat: ShaderMaterial
var _t := 0.0
var _cut_t := 0.6
var _foe: Node3D
var _hit: Node3D
var _hit_t := -1.0
var _speed := 0.0
var _light: OmniLight3D


static func come(hero: Player, under: Node, at: Vector3, yaw: float) -> KinSpirit:
	var k := KinSpirit.new()
	k.player = hero
	k.top_level = true
	under.add_child(k)
	k.global_position = at
	k.rotation.y = yaw
	return k


static func shade(fade := 0.0, painted := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADE
	m.set_shader_parameter("fade", fade)
	m.set_shader_parameter("painted", painted)
	return m


## A drum on his back, whatever else has changed.
func _ready() -> void:
	_mat = KinSpirit.shade()
	body = ExplorerBody.new()
	body.outfit = LOOK.duplicate(true)
	add_child(body)
	body.set_sword_drawn(true)
	var drum := KinYard.thing("DrumSmall")
	var on: Node3D = body._attach("Chest")
	on.add_child(drum)
	drum.position = Vector3(0.16, -0.02, -0.17)
	drum.rotation = Vector3(0.3, 0.2, 1.25)
	drum.scale = Vector3.ONE * 0.9
	for s in drum.mesh.get_surface_count():
		drum.set_surface_override_material(s, null)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.light_color = GREEN
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.3, 0.2)
	_light.light_energy = 0.0
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	var near_end := clampf((secs - _t) / 1.2, 0.0, 1.0) if not idle else 1.0
	var f := minf(clampf(_t / 0.8, 0.0, 1.0), near_end)
	_mat.set_shader_parameter("fade", f)
	_light.light_energy = 0.7 * f
	if _t >= secs and not idle:
		left.emit()
		queue_free()
		return
	if idle or player == null:
		body.play("Idle", 0.3)
		return
	if _hit_t >= 0.0:
		_hit_t -= delta
		if _hit_t < 0.0 and is_instance_valid(_hit) and _hit.alive():
			if player.fx:
				player.fx.hit(_hit.global_position + Vector3.UP * 1.1, (_hit.global_position - global_position).normalized(), ImpactFx.made_of(_hit), 0.5)
			_hit.take_hit(blow, global_position)
			struck.emit(_hit)
	_cut_t -= delta
	_pick()
	var goal := _side()
	var face := player.global_position
	if _foe:
		face = _foe.global_position
		var away := ((global_position - face) * Vector3(1, 0, 1)).normalized()
		goal = face + away * (1.25 + _foe.hit_radius())
	var to := (goal - global_position) * Vector3(1, 0, 1)
	var d := to.length()
	if d > 28.0:
		global_position = _side()
		d = 0.0
	if d > (0.35 if _foe else 0.7) and not body.busy():
		_speed = move_toward(_speed, clampf(d * 2.4, 1.6, 7.5), delta * 18.0)
		global_position += to.normalized() * minf(_speed * delta, d)
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * delta))
		body.play("Jog_Fwd" if _speed > 2.4 else "Walk", 0.2, clampf(_speed / 3.4, 0.6, 1.7) if _speed > 2.4 else 1.0)
	else:
		_speed = 0.0
		var look := (face - global_position) * Vector3(1, 0, 1)
		if look.length() > 0.2:
			rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z), 1.0 - exp(-8.0 * delta))
		if not body.busy():
			body.play("Sword_Idle" if _foe else "Idle", 0.25)
		if _foe and _cut_t <= 0.0 and d < 0.8:
			_cut_t = randf_range(float(every[0]), float(every[1]))
			body.play_once(["Sword_Slash1", "Sword_Slash2", "Sword_Thrust"][randi() % 3], 0.08, 1.15)
			player._sfx("sword_swing_1", -14.0)
			_hit = _foe
			_hit_t = 0.32
	var y: float = player.data.height_under(global_position.x, global_position.z, maxf(global_position.y, player.global_position.y) + 1.4) if player.data else player.global_position.y
	global_position.y = lerpf(global_position.y, y, minf(1.0, delta * 10.0))


func _side() -> Vector3:
	var r := player.body.rotation.y
	return player.global_position + Vector3(cos(r), 0, -sin(r)) * -1.3 - Vector3(sin(r), 0, cos(r)) * 0.5


func _pick() -> void:
	if _foe and is_instance_valid(_foe) and _foe.alive() and _foe.is_hostile_to_player() and _foe.global_position.distance_to(player.global_position) < reach + 3.0:
		return
	_foe = null
	var best := reach
	for f in player._foes():
		var d: float = f.global_position.distance_to(player.global_position)
		if d < best and absf(f.global_position.y - player.global_position.y) < 4.0 and not (f is Called):
			best = d
			_foe = f


## Home again, before his time.
func go() -> void:
	idle = false
	secs = minf(secs, _t + 1.2)
