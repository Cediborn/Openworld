class_name CrowMan
extends Oathless
## What nests round the lake where Tsukimi was: half a crow, on two legs, with three claws to a hand. It sits on something
## high with its arms round its knees and minds what shines. Come near and it stands up, opens its wings and says so; then
## it is at you, two quick rakes and out of reach again, and down on you out of the air when you hang back.
## It has no guard. After it has come down it is open for a moment. Numbers: data/oathless.json, "crow" and "crow_old".

const EYES := Color(1.0, 0.62, 0.2)

## Where it sits, if that is not on the ground: a roof, a wall, a stone.
var perch := Vector3.INF
var _cawed := false


func _dress(seed_value: int) -> void:
	blighted = true
	set_meta("made_of", "feather")
	var o: Dictionary = Cast.CROW.duplicate(true)
	o["seed"] = seed_value
	body.outfit = o
	_lamp = OmniLight3D.new()
	_lamp.light_color = EYES
	_lamp.omni_range = 1.6
	_lamp.light_energy = 0.0
	_lamp.position = Vector3(0, 1.55, 0.35)
	_lamp.shadow_enabled = false
	_lamp.visible = false
	body.add_child(_lamp)
	add_to_group("crow_men")
	if cfg.get("captain", false):
		add_to_group("bosses_small")


func _ready() -> void:
	super()
	body.set_sword_drawn(false)
	if perch != Vector3.INF:
		global_position = perch


func _shield_on_back(_on: bool) -> void:
	pass


## The whole roost is up at once.
func _rouse_all() -> void:
	for o in get_tree().get_nodes_in_group("crow_men"):
		if o.state == "still" and not o.steadfast and o.global_position.distance_to(global_position) < 18.0:
			o._wake()


func _wake() -> void:
	if state != "still":
		return
	super()
	body.play_once("Crow_Caw", 0.12, 1.0)
	if not _cawed:
		_cawed = true
		noise.emit("caw")


func _begin(id: String) -> void:
	super(id)
	noise.emit("wings" if id in ["swoop", "hop"] else "rake")


## Back where it was minding things, up on its perch again once you don't see it.
func _go_home(delta: float) -> Vector3:
	var out := super(delta)
	if state == "still" and perch != Vector3.INF:
		global_position = perch
	return out


func _fall(from_pos: Vector3) -> void:
	super(from_pos)
	if player and player.fx:
		for h in [0.5, 1.1, 1.6]:
			player.fx.hit(global_position + Vector3.UP * h, (global_position - from_pos).normalized() + Vector3.UP, "feather", 0.2)


func _shine(delta: float) -> void:
	_flare = move_toward(_flare, 1.0 if strike != "" and _move().get("tell", false) and strike_t / _len < float(_move().live[0]) else 0.0, delta * 6.0)
	_lamp.visible = _flare > 0.02
	_lamp.light_energy = _flare * 1.6
