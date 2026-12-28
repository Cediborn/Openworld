class_name BadDream
extends Oathless
## One of those you beat, as you are still afraid of them (act 4, the supper): the shape of Lord Odran, of Kage or of
## Soneri in his gold, and nothing in it. It can't be beaten. A blow makes it start back, and it closes again like water.
## BadSupper lets them out and folds them up. Numbers: data/oathless.json, kind "shade".

const SHADOW := preload("res://shaders/spatial_shadow_body.gdshader")

## The colour each of them had, round the edge of the dark: Odran's red, Kage's blue, Soneri's gold.
const RIM := {"odran": Vector3(0.85, 0.12, 0.08), "kage": Vector3(0.22, 0.42, 1.05), "soneri": Vector3(1.10, 0.68, 0.14)}

static var _mats := {}

var which := "odran"
var _fold := 1.0
var folding := false


static func make(under: Node, hero: Player, what: String, at: Vector3, yaw: float, seed_value: int) -> BadDream:
	var b := BadDream.new()
	b.which = what
	b.setup("shade", hero, at, yaw, seed_value)
	under.add_child(b)
	b.state = "waking"
	b._t = 0.0
	return b


func _dress(_seed: int) -> void:
	blighted = true
	set_meta("big", true)
	set_meta("made_of", "smoke")
	var o: Dictionary = ({"odran": Cast.ODRAN, "kage": Cast.KAGE, "soneri": Cast.SONERI_GOLD}[which] as Dictionary).duplicate(true)
	o["accessories"] = ["sword"]
	body.outfit = o
	body.sword_model = {"odran": "crown_sword", "kage": "katana", "soneri": "mace"}[which]
	add_to_group("bad_dreams")


func _ready() -> void:
	super()
	if not _mats.has(which):
		var m := ShaderMaterial.new()
		m.shader = SHADOW
		m.set_shader_parameter("rim", RIM[which])
		_mats[which] = m
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _mats[which]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.position.y = -2.0
	create_tween().tween_property(body, "position:y", 0.0, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _shield_on_back(_on: bool) -> void:
	pass


func _rouse_all() -> void:
	pass


func take_hit(_amount: float, from_pos: Vector3) -> void:
	if not alive() or folding:
		return
	noise.emit("lost_reach")
	velocity += (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 2.6
	if strike == "" or strike_t / _len < 0.25:
		strike = ""
		state = "rest"
		_t = 0.0
		_len = 0.9
		body.play_once("Hit_Chest", 0.05, 1.0)
	if player and player.fx:
		player.fx.hit(global_position + Vector3.UP * 1.2, (global_position - from_pos).normalized(), "smoke", 0.3)


func stagger() -> void:
	if alive() and not folding:
		state = "rest"
		strike = ""
		_t = 0.0
		_len = 1.5


## Folded up, like paper.
func fold() -> void:
	if folding:
		return
	folding = true
	state = "released"
	strike = ""
	remove_from_group("foes")
	collision_layer = 0
	var tw := create_tween()
	tw.tween_property(body, "scale", Vector3(0.03, 1.0, 1.0) * body.scale.x, 0.28).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "scale", Vector3(0.03, 0.02, 1.0) * body.scale.x, 0.22)
	tw.tween_callback(queue_free)


func _shine(_delta: float) -> void:
	pass


func _go_home(_delta: float) -> Vector3:
	if not player.dead:
		state = "fight"
	body.play("Sword_Idle", 0.3)
	return Vector3.ZERO
