class_name Midas
extends Oathless
## Jagat Soneri in his gold: the villain of Act 3, who will not be worth eleven silver. The court round him, its fires and
## the floor are MidasFight's; this is the man.
##
##   Golden Body      a blade turns on it. It comes off in four pieces, and only when it is hot: then it can be struck for a
##                    while, and under each piece there is an old coat.
##   Greed's Grasp    he can't leave a thing alone if it is loose. He spreads his arms and everything comes: coins, you, and
##                    a fire basket, if one stands between you and him.
##   Midas Prison     a ring of gold round your feet, and then a cage.
##   Kingdom of Gold  he buys the floor.
##
## Numbers: data/oathless.json, kind "midas"; data/act_three.json, "fight".

signal spent
signal reaching                       ## Greed's Grasp has begun
signal wants(what: String)            ## "prison", "kingdom": MidasFight does it
signal cracked(piece: String)

const HOT := preload("res://shaders/spatial_hot.gdshader")
## His gold in four pieces, by the bones they hang on: the order in which they go.
const PIECES := ["left", "right", "legs", "chest"]

var fight: MidasFight
var f: Dictionary = {}                ## data/act_three.json, "fight"
## How many pieces have come off.
var off := 0
## Seconds he stays hot.
var hot_t := 0.0
var _heat := 0.0
var _gold := {}                       # piece -> MeshInstance3D
var _coat := {}
var _hot_mats: Array[ShaderMaterial] = []
var _fires: Array = []
var _grasp_t := 8.0
var _prison_t := 14.0
var _pull := 0.0
var _coins: CPUParticles3D
var _shining: OmniLight3D


func _dress(_seed: int) -> void:
	blighted = false
	set_meta("big", true)
	set_meta("made_of", "gold")
	body.outfit = Cast.SONERI_GOLD.duplicate(true)
	add_to_group("bosses")


func _ready() -> void:
	super()
	body.set_sword_drawn(false)
	_take_apart()
	_shining = OmniLight3D.new()
	_shining.light_color = Color(1.0, 0.72, 0.30)
	_shining.omni_range = 5.5
	_shining.light_energy = 0.9
	_shining.shadow_enabled = false
	_shining.position = Vector3(0, 1.5, 0.9)
	add_child(_shining)
	_coins = CPUParticles3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.045
	c.bottom_radius = 0.045
	c.height = 0.012
	c.radial_segments = 8
	c.rings = 0
	_coins.mesh = c
	_coins.material_override = Gilded.material(null, {"level": 100.0})
	_coins.amount = 60
	_coins.lifetime = 1.0
	_coins.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_coins.emission_sphere_radius = 9.0
	_coins.gravity = Vector3.ZERO
	_coins.radial_accel_min = -20.0
	_coins.radial_accel_max = -16.0
	_coins.particle_flag_rotate_y = true
	_coins.angular_velocity_min = -400.0
	_coins.angular_velocity_max = 400.0
	_coins.scale_amount_min = 0.8
	_coins.scale_amount_max = 1.6
	_coins.emitting = false
	add_child(_coins)
	_coins.position.y = 1.5


func _shield_on_back(_on: bool) -> void:
	pass


func _rouse_all() -> void:
	pass


static func _hangs_on(piece: String, bone: String) -> bool:
	var limb := ""
	if "Leg" in bone or "Foot" in bone or "Toe" in bone:
		limb = "legs"
	elif bone.begins_with("Left"):
		limb = "left"
	elif bone.begins_with("Right"):
		limb = "right"
	else:
		limb = "chest"
	return limb == piece


static var _cut := {}

## His armour and the coat he had on before, each in four parts on the same skeleton: a part of one or of the other shows.
func _take_apart() -> void:
	var gold := body.costume_part("cloth")
	if gold == null or body.skeleton == null:
		return
	var coat: Dictionary = {}
	for p: Dictionary in body._kit_parts(ExplorerBody.COSTUMES_DIR + "soneri.glb"):
		if str(p.name).ends_with("_cloth"):
			coat = p
	var was := (gold.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	was.set_shader_parameter("glow", Vector3(1.5, 1.2, 0.6))      # (it shines of itself, in the shade too)
	_hot_mats.append(was)
	var over := ShaderMaterial.new()
	over.shader = HOT
	_hot_mats.append(over)
	for piece: String in PIECES:
		for old in [false, true]:
			if old and coat.is_empty():
				continue
			var mesh: Mesh = coat.mesh if old else gold.mesh
			var skin: Skin = coat.skin if old else gold.skin
			var key := piece + ("_coat" if old else "")
			if not _cut.has(key):
				_cut[key] = Gilded.part(mesh, skin, body.skeleton, func(b: String) -> bool: return _hangs_on(piece, b))
			if _cut[key] == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = _cut[key]
			mi.skin = skin
			body.skeleton.add_child(mi)
			mi.skeleton = NodePath("..")
			mi.lod_bias = 2.0
			mi.material_override = ExplorerBody._costume_material("soneri") if old else was
			if not old:
				mi.material_overlay = over
			mi.visible = not old
			(_coat if old else _gold)[piece] = mi
	gold.visible = false


# ---------- What a blow is worth ----------

func hot() -> bool:
	return hot_t > 0.0 or off >= PIECES.size()


func is_hostile_to_player() -> bool:
	return alive() and not state in ["aside", "spent"]


func hunting() -> bool:
	return is_hostile_to_player()


## He can't be beaten down further than what has come off him.
func floor_now() -> float:
	return max_health * (1.0 - float(off) / PIECES.size())


func take_hit(amount: float, from_pos: Vector3) -> void:
	if not alive() or state in ["aside", "spent"]:
		return
	if hot():
		noise.emit("crack")
		velocity += (global_position - from_pos).normalized() * Vector3(1, 0, 1) * 0.6
	else:
		amount *= float(f.cold) * (3.0 if player.oath.is_brittle(self) else 1.0)
		noise.emit("ring")
	health = maxf(floor_now(), health - amount)
	if health <= 0.0:
		_be_spent()


## Nothing makes him flinch while he is all there.
func stagger() -> void:
	if state in ["aside", "spent", "grasp", "burn", "buy"] or not hot():
		return
	super()


func _fall(_from: Vector3) -> void:
	pass


func _be_spent() -> void:
	strike = ""
	state = "spent"
	_t = 0.0
	health = 0.0
	_stop_reaching()
	_pressing.erase(get_instance_id())
	body.cancel_action()
	body.upper_pose = ""
	spent.emit()


# ---------- Hot, and in pieces ----------

## A fire has come to him. One piece of the gold goes.
func burn() -> void:
	_stop_reaching()
	hot_t = float(f.open) * (1.5 if player.oath.is_brittle(self) else 1.0)
	state = "burn"
	_t = 0.0
	strike = ""
	body.cancel_action()
	body.upper_pose = ""
	body.play_once("Hit_Head", 0.08, 0.8)
	_flames(2.6)
	if off < PIECES.size():
		var piece: String = PIECES[off]
		off += 1
		get_tree().create_timer(0.8, false).timeout.connect(func() -> void:
			if is_instance_valid(self):
				_drop(piece))


func _drop(piece: String) -> void:
	if _gold.has(piece):
		(_gold[piece] as MeshInstance3D).visible = false
	if _coat.has(piece):
		(_coat[piece] as MeshInstance3D).visible = true
	var high: float = {"left": 1.4, "right": 1.4, "legs": 0.6, "chest": 1.35}[piece]
	var at := global_position + Vector3.UP * high * body.scale.y
	if player.fx:
		for k in 3:
			player.fx.hit(at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2)), Vector3.UP, "gold", 0.9 if k == 0 else 0.3)
	_plates(at)
	noise.emit("plate")
	cracked.emit(piece)


## Bits of it ring on the stones, and then they are brass, and then they aren't there.
func _plates(at: Vector3) -> void:
	var m := Gilded.material(null, {"own": true, "level": 100.0, "heat": 0.8})
	for k in 7:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(randf_range(0.10, 0.24), randf_range(0.08, 0.2), 0.018)
		mi.mesh = b
		mi.material_override = m
		get_parent().add_child(mi)
		mi.top_level = true
		mi.global_position = at
		var a := randf() * TAU
		var out := at + Vector3(cos(a), 0, sin(a)) * randf_range(0.9, 2.3)
		out.y = global_position.y + 0.03
		var turns := Vector3(randf_range(-9, 9), randf_range(-9, 9), 0)
		var tw := mi.create_tween()
		tw.tween_method(func(q: float) -> void:
			mi.global_position = at.lerp(out, q) + Vector3.UP * sin(PI * minf(1.0, q)) * 0.7
			mi.rotation = Vector3(-PI * 0.5, a, 0) * q + turns * (1.0 - q), 0.0, 1.0, 0.55 + 0.05 * k)
		tw.tween_interval(5.0)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.6)
		tw.tween_callback(mi.queue_free)


func _flames(secs: float) -> void:
	for n in _fires:
		if is_instance_valid(n):
			n.queue_free()
	_fires.clear()
	for e: Array in [[Vector3(0, 1.0, 0.18), 0.55], [Vector3(0.24, 1.25, 0), 0.42], [Vector3(-0.22, 0.75, 0.05), 0.45]]:
		var fl := Structures.flame(self, (e[0] as Vector3) * body.scale.y, e[1])
		_fires.append(fl)
		var tw := fl.create_tween()
		tw.tween_interval(secs)
		tw.tween_property(fl, "scale", Vector3.ONE * 0.01, 0.8)
		tw.tween_callback(fl.queue_free)


func _shine(delta: float) -> void:
	_flare = move_toward(_flare, 0.0, delta * 5.0)
	hot_t = maxf(0.0, hot_t - delta)
	var want := 0.0 if hot_t <= 0.0 else clampf(hot_t / 1.6, 0.35, 1.0)
	_heat = move_toward(_heat, want, delta * (3.0 if want > _heat else 1.2))
	if not _hot_mats.is_empty():
		_hot_mats[0].set_shader_parameter("embers", 1.2 + 9.0 * _heat)
		_hot_mats[1].set_shader_parameter("heat", _heat)
	if _shining:
		_shining.light_energy = (0.9 + 2.2 * _heat) * (1.0 - 0.22 * off)
		_shining.light_color = Color(1.0, 0.72 - 0.25 * _heat, 0.30 - 0.18 * _heat)


# ---------- Every frame ----------

func _physics_process(delta: float) -> void:
	if body == null or player == null:
		return
	if state in ["aside", "spent", "grasp", "burn", "buy", "order"]:
		if hold_t > 0.0:
			hold_t -= delta
			delta *= 0.05
		_t += delta
		_shine(delta)
		match state:
			"grasp":
				_grasp(delta)
			"burn":
				if _t > 0.7 and not body.busy():
					body.play("Reeling", 0.25)
				if _t > float(f.reel):
					state = "fight"
					_think = 0.6
					_grasp_t = maxf(_grasp_t, 7.0)
			"spent":
				body.play("Reeling", 0.3)
			"order", "buy":
				if state == "order" and _t > 1.5:
					state = "fight"
					_think = 0.5
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		return
	super(delta)
	if player.dead or fight == null or not fight.on:
		return
	_grasp_t -= delta
	_prison_t -= delta
	if state != "fight" or hot_t > 0.0:
		return
	var d := global_position.distance_to(player.global_position)
	if _grasp_t <= 0.0 and d <= float(f.grasp.nearest):
		_grasp_t = 0.6
		_begin("leave")      # (away from you first: he wants all of it to come to him)
	elif _grasp_t <= 0.0 and d < float(f.grasp.reach):
		_reach_out()
	elif _prison_t <= 0.0 and off >= 1 and d <= 3.0:
		_prison_t = 0.6
		_begin("leave")
	elif _prison_t <= 0.0 and off >= 1 and d < 15.0:
		_prison_t = rng.randf_range(float(f.prison.every[0]), float(f.prison.every[1]))
		order("Command")
		wants.emit("prison")


## A thing he does standing, while something happens somewhere else.
func order(clip: String) -> void:
	state = "order"
	_t = 0.0
	strike = ""
	body.cancel_action()
	body.upper_pose = ""
	_turn((player.global_position - global_position).normalized(), 1.0, 9.0)
	body.play_once(clip, 0.12, 1.0)


## He buys the floor: he stands, and it happens (MidasFight ends it: done_buying()).
func buy() -> void:
	state = "buy"
	_t = 0.0
	strike = ""
	_stop_reaching()
	body.cancel_action()
	body.upper_pose = ""
	body.play_once("Fist_Raise", 0.15, 0.8)
	var at := body
	get_tree().create_timer(1.6, false).timeout.connect(func() -> void:
		if is_instance_valid(self) and state == "buy":
			at.play("Taunt" if at.anim.has_animation("Taunt") else "Hands_Behind", 0.4))


func done_buying() -> void:
	if state == "buy":
		state = "fight"
		_think = 0.4
		_grasp_t = 2.0


## Knocked off his feet for a moment (a cage of his breaks).
func shaken() -> void:
	if state in ["fight", "strike", "rest", "order"]:
		strike = ""
		state = "burn"
		_t = float(f.reel) - 2.2
		body.cancel_action()
		body.play("Reeling", 0.15)


# ---------- Greed's Grasp ----------

func _reach_out() -> void:
	_grasp_t = rng.randf_range(float(f.grasp.every[0]), float(f.grasp.every[1]))
	state = "grasp"
	_t = 0.0
	_pull = 0.0
	strike = ""
	body.cancel_action()
	body.upper_pose = ""
	body.play_once("Oath_Edict", 0.2, 0.7)
	noise.emit("grasp")
	reaching.emit()


func _stop_reaching() -> void:
	_pull = 0.0
	if _coins:
		_coins.emitting = false


## Everything that is loose comes to him, and so do you, unless something burning is in the way.
func _grasp(delta: float) -> void:
	var to := (player.global_position - global_position) * Vector3(1, 0, 1)
	var d := to.length()
	_turn(to.normalized(), delta, 5.0)
	if _t < float(f.grasp.tell):
		return
	if not _coins.emitting:
		_coins.emitting = true
	if not body.busy():
		body.play("Reach_Out", 0.25)
	_pull = move_toward(_pull, 1.0, delta * 1.6)
	if fight and fight.fire_between(global_position, player.global_position):
		return                    # (it is coming to him: MidasFight calls burn())
	if _t > float(f.grasp.tell) + float(f.grasp.time) or player.dead:
		_stop_reaching()
		state = "rest"
		_t = 0.0
		_len = 0.9
		return
	if player.oath.guard_t > 0.0 or player.horse != null:
		return
	if d > float(f.grasp.touch):
		player.move_and_collide(-to.normalized() * float(f.grasp.pull) * _pull * delta)
		return
	_stop_reaching()
	state = "fight"
	_begin("slap")


func _go_home(_delta: float) -> Vector3:
	if not player.dead:
		state = "fight"
	body.play("Fight_Idle", 0.3)
	return Vector3.ZERO


func _exit_tree() -> void:
	super()
	_stop_reaching()
