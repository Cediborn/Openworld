class_name Snare
extends Node3D
## An iron snare on the ground (the Hunter's technique, Player.set_snare): the first foe or
## beast to tread in it is hurt and held. Big ones are only slowed down. One at a time.

const HOLD := 5.0
const DAMAGE := 40.0

static var _set: Snare
var player: Player
var caught: Node3D
var t := 0.0
var _jaws := 0.0
var model: Node3D


static func lay(p: Player, at: Vector3) -> Snare:
	if is_instance_valid(_set):
		_set.queue_free()
	var s := Snare.new()
	s.player = p
	p.get_parent().add_child(s)
	s.global_position = Vector3(at.x, (p.data.height(at.x, at.z) if p.data else at.y) + 0.02, at.z)
	if absf(s.global_position.y - at.y) > 1.2:
		s.global_position.y = at.y + 0.02   # on a floor above the ground
	_set = s
	return s


func _ready() -> void:
	model = WeaponModels.build("snare")
	add_child(model)
	add_to_group("snares")


func _physics_process(delta: float) -> void:
	t += delta
	if caught:
		_jaws = minf(1.0, _jaws + delta * 14.0)
		_pose()
		if not is_instance_valid(caught) or not caught.alive() or t > HOLD:
			queue_free()
			return
		if "stagger_t" in caught:
			caught.stagger_t = maxf(caught.stagger_t, 0.2)
		if t < HOLD and not _big(caught):
			caught.global_position = caught.global_position.lerp(Vector3(global_position.x, caught.global_position.y, global_position.z), 1.0 - exp(-12.0 * delta))
		return
	if t > 90.0:
		queue_free()
		return
	_pose()
	if t < 0.5:
		return
	for c: Node3D in get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes"):
		if not c.visible or not c.alive() or not c.is_hostile_to_player() and c.get("temper") != "flee":
			continue
		if Vector2(c.global_position.x - global_position.x, c.global_position.z - global_position.z).length() < 0.55 + c.hit_radius() * 0.6 and absf(c.global_position.y - global_position.y) < 1.5:
			_snap(c)
			return


func _big(c: Node3D) -> bool:
	return c is Boss or (c is Creature and float(c.cfg.get("mass", 1.0)) > 2.5)


func _snap(c: Node3D) -> void:
	caught = c
	t = HOLD - (1.6 if _big(c) else HOLD)
	c.take_hit(DAMAGE * player.damage_mult * player.blow_mult(c), global_position)
	if c.has_method("stagger"):
		c.stagger()
	player.fx.hit(global_position + Vector3.UP * 0.25, Vector3.UP, ImpactFx.made_of(c), 0.5)
	player._sfx("snare_snap", -3.0)
	player.struck.emit(c, global_position)


func _pose() -> void:
	for s in [["JawA", 1.0], ["JawB", -1.0]]:
		var j := model.find_child(s[0], true, false) as Node3D
		if j:
			j.rotation.x = s[1] * deg_to_rad(lerpf(0.0, 82.0, _jaws))
