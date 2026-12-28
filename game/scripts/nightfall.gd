class_name Nightfall
extends Node3D
## The square of Hanakawa at midnight (act 2): four stone lanterns that won't stay lit, and Kage, who comes for the last names
## on an order.
##
##   In the dark      a piece of his own name belongs in each lantern. While none of them burns he is hardly there: blows go
##                    through him, and he steps out of any shadow he likes. Each one you light makes him more solid and leaves
##                    him one place less; and he goes round and puts his hand over them again.
##   Without the moon One Thousand Shadows: he puts the moon out, and there are a good many of him. Every lantern you light
##                    burns one of them away.
##   A whole name     Kaizen calls him by it. After that he has one shadow, like anybody else, and it is a sword fight.
##
## The lanterns stay on the square; once it is over they burn every night. Words, places, numbers: data/act_two.json.

const LANTERN := "res://assets/sites/east/stone_lantern"
const WARM := Color(1.0, 0.66, 0.34)
const LETTERS := "TERU"

static var instance: Nightfall

var act: ActTwo
var cfg: Dictionary = {}
## Each: {"at", "node", "flame", "light", "lit", "glow" (0 to 1), "ask"}.
var lanterns: Array[Dictionary] = []
var kage: Kage
var copies: Array[Kage] = []
## What it has come to: "", "dark", "thousand", "whole".
var stage := ""
## Shadows that have still to get up.
var left := 0
var _moon := 1.0
var _moon_to := 1.0
var _hand := -1                      # the lantern your hand is at
var _hand_t := 0.0
var _hurt := 0.0
var _shade: ShadowPool               # the one he has at the end
var _street := {}                    # the town's lamps while they go out, one after another
var _indoors := false
var _told := {}
var _time := 0.0
var _check := 0.0


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(a: ActTwo) -> void:
	act = a
	cfg = a.cfg.fight
	for i in (cfg.lanterns as Array).size():
		var e: Array = cfg.lanterns[i]
		var at := act.out(e[0], e[1])
		var n := Node3D.new()
		add_child(n)
		n.global_position = at
		n.rotation.y = act.facing("hk", 0.0)
		var m := CrowRoosts.model(LANTERN, "Toro")
		m.visibility_range_end = 120.0
		n.add_child(m)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = 0.34
		c.height = 2.0
		cs.shape = c
		cs.position.y = 1.0
		body.add_child(cs)
		n.add_child(body)
		var fire := Node3D.new()
		n.add_child(fire)
		fire.position.y = 1.22
		Structures.flame(fire, Vector3.ZERO, 0.26)
		fire.visible = false
		var l := OmniLight3D.new()
		l.light_color = WARM
		l.omni_range = 13.0
		l.omni_attenuation = 1.1
		l.shadow_enabled = false
		l.visible = false
		l.position.y = 1.5
		n.add_child(l)
		var ask := Interactable.new("Set the piece in", 2.3, func(_i: Interactable) -> void: _reach(i))
		n.add_child(ask)
		ask.position.y = 1.2
		ask.enabled = false
		lanterns.append({"at": at, "node": n, "flame": fire, "light": l, "lit": false, "glow": 0.0, "ask": ask})


# ---------- What Kage asks ----------

func burning() -> int:
	return lanterns.filter(func(l: Dictionary) -> bool: return l.lit).size()


## The far side of each lantern that doesn't burn.
func dark_places() -> Array:
	var out := []
	var mid := act.out(0.0, -56.0)
	for l in lanterns:
		if not l.lit:
			var p: Vector3 = l.at + (mid - l.at).normalized() * 1.5
			out.append(act.ground(p.x, p.z))
	return out


func nearest_lit(at: Vector3) -> int:
	var best := -1
	for i in lanterns.size():
		if lanterns[i].lit and (best < 0 or lanterns[i].at.distance_to(at) < lanterns[best].at.distance_to(at)):
			best = i
	return best


## Is this place on the square (and not in a wall)?
func inside(at: Vector3) -> bool:
	var l := act.in_town(at)
	return absf(l.x) < 19.5 and l.z > -65.0 and l.z < -45.0


## A blow has stopped his hand.
func kept(_i: int) -> void:
	if not act.hud.saying():
		act.call_out("@kaizen Good. Keep him off them.")


# ---------- Lanterns ----------

func _reach(i: int) -> void:
	if _hand >= 0 or lanterns[i].lit or act.player.dead:
		return
	_hand = i
	_hand_t = 0.0
	_hurt = act.player.health
	var p := act.player
	var to: Vector3 = lanterns[i].at - p.global_position
	p.body.rotation.y = atan2(to.x, to.z)
	p.body.cancel_action()
	p.body.play_once("Reach_Out", 0.12, 0.9)
	act.sound("lantern_set", lanterns[i].at + Vector3.UP * 1.3, -4.0, 40.0)


func light(i: int) -> void:
	var l := lanterns[i]
	if l.lit:
		return
	l.lit = true
	(l.ask as Interactable).enabled = false
	act.sound("lantern_lit", l.at + Vector3.UP * 1.3, 2.0, 80.0)
	if act.player.fx:
		act.player.fx.wave(l.at + Vector3.UP * 0.12, 7.0, 0.9, Color(WARM, 0.8))
	if stage == "":
		return
	var n := burning()
	if kage and is_instance_valid(kage) and stage == "dark":
		kage.solid = float(cfg.body[n])
		if kage.state in ["fight", "rest"] and kage.global_position.distance_to(l.at) < 6.0:
			kage._open()
		var said: Array = act.cfg.barks.lantern
		if not _told.has("lit%d" % n):
			_told["lit%d" % n] = true
			act.call_out(said[n - 1])
	if stage == "thousand":
		_burn_one(l.at)


func put_out(i: int, quiet := false) -> void:
	var l := lanterns[i]
	if not l.lit:
		return
	l.lit = false
	(l.ask as Interactable).label = "Light it again"
	(l.ask as Interactable).enabled = stage in ["dark", "thousand"]
	act.sound("lantern_out", l.at + Vector3.UP * 1.3, 0.0, 70.0)
	if act.player.fx:
		act.player.fx.hit(l.at + Vector3.UP * 1.5, Vector3.UP, "smoke", 0.0)
	if kage and is_instance_valid(kage) and stage == "dark":
		kage.solid = float(cfg.body[burning()])
	if not quiet and not act.hud.saying():
		act.bark("snuffed")


## The name over the fight: T, E, R, U come back as the lanterns do.
func title() -> String:
	if stage == "whole":
		return "TERUKAGE"
	var out := ""
	for i in 4:
		out += (LETTERS[i] if lanterns[i].lit else "_") + (" " if burning() < 4 else "")
	return out + "KAGE"


func bar() -> Array:
	if stage == "" or kage == null or not is_instance_valid(kage):
		return []
	if stage == "thousand":
		return [title(), clampf((float(cfg.moon) * kage.max_health - 1.0) / (kage.max_health - 1.0), 0.0, 1.0)]
	return [title(), clampf((kage.health - 1.0) / (kage.max_health - 1.0), 0.0, 1.0)]


func _process(delta: float) -> void:
	if act == null or not act.world.booted:
		return
	_time += delta
	var sky: SkyCycle = act.world.sky
	if absf(_moon - _moon_to) > 0.001:
		_moon = move_toward(_moon, _moon_to, delta * 0.7)
		sky.moon_left = _moon
	_lamps_run(delta)
	# Your hand at a lantern.
	if _hand >= 0:
		_hand_t += delta
		var p := act.player
		if p.dead or p.health < _hurt - 0.5 or p.stagger_t > 0.0 or p.dodge_t >= 0.0 or p.swing >= 0 or p.global_position.distance_to(lanterns[_hand].at) > 2.9:
			_hand = -1
		elif _hand_t >= float(cfg.set):
			var i := _hand
			_hand = -1
			light(i)
	_check -= delta
	if _check <= 0.0:
		_check = 0.4
		if stage == "" and act.state.has_flag("kage_beaten"):
			var dark: bool = sky.night > 0.4
			for l in lanterns:
				l.lit = dark
	var near_: bool = act.player.global_position.distance_to(lanterns[0].at) < 90.0
	for i in lanterns.size():
		var l := lanterns[i]
		l.glow = move_toward(l.glow, 1.0 if l.lit else 0.0, delta * (2.6 if l.lit else 5.0))
		var on: bool = l.glow > 0.02 and near_
		l.light.visible = on
		l.flame.visible = on
		if on:
			l.flame.scale = Vector3.ONE * maxf(0.05, l.glow)
			l.light.light_energy = l.glow * (2.3 + 0.18 * sin(_time * 9.0 + i * 2.0) + 0.12 * sin(_time * 23.0 + i))
	if _shade and is_instance_valid(_shade) and kage and is_instance_valid(kage):
		_lay_his_shadow()


## His one shadow, away from the nearest light.
func _lay_his_shadow() -> void:
	var i := nearest_lit(kage.global_position)
	var way: Vector3 = (kage.global_position - lanterns[i].at) * Vector3(1, 0, 1) if i >= 0 else Vector3(1, 0, 0)
	way = way.normalized() if way.length() > 0.05 else Vector3.RIGHT
	var at := kage.global_position + way * 0.85
	at.y = act.data.height(at.x, at.z) + ShadowPool.LIFT
	_shade.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)).scaled(Vector3(0.52, 1.0, 1.5)), at)


# ---------- The night ----------

## Everything as it was (a death, a load, walking off).
func clear() -> void:
	stage = ""
	left = 0
	_hand = -1
	_told.clear()
	_moon_to = 1.0
	_moon = 1.0
	if act.world.sky:
		act.world.sky.moon_left = 1.0
	_lamps_back()
	_keep_indoors(false)
	if kage and is_instance_valid(kage):
		kage.queue_free()
	kage = null
	for c in copies:
		if is_instance_valid(c):
			c.queue_free()
	copies.clear()
	if _shade and is_instance_valid(_shade):
		_shade.queue_free()
	_shade = null
	for l in lanterns:
		(l.ask as Interactable).enabled = false
		(l.ask as Interactable).label = "Set the piece in"
		if not act.state.has_flag("kage_beaten"):
			l.lit = false


## "I told them all to stay indoors."
func _keep_indoors(on: bool) -> void:
	if on == _indoors:
		return
	_indoors = on
	for v: Villager in act.story.villagers:
		if is_instance_valid(v) and v.id.begins_with("hk_") and not act.cast.has(v.id) and not v.id in act.gone() and v.hiding != on:
			v.set_hiding(on)


## The lamps along the main street, from the keep down to the square, one after another.
func _lamps_out(secs: float) -> void:
	var town: Hanakawa = act.world.expansion.hanakawa
	var mi: MeshInstance3D
	for v in town._visuals:
		if is_instance_valid(v) and v is MeshInstance3D and v.material_override == town.lantern_mat:
			mi = v
	if mi:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/spatial_street_lamps.gdshader")
		m.set_shader_parameter("color", Vector3(town.lantern_mat.emission.r, town.lantern_mat.emission.g, town.lantern_mat.emission.b))
		m.set_shader_parameter("energy", town.lantern_mat.emission_energy_multiplier)
		m.set_shader_parameter("dark_to", 60.0)
		mi.material_override = m
		_street = {"mi": mi, "mat": m, "town": town, "at": 60.0, "to": -44.0, "rate": 104.0 / secs, "puff": 0.0}


func _lamps_run(delta: float) -> void:
	if _street.is_empty() or _street.at <= _street.to:
		return
	_street.at = maxf(_street.to, _street.at - _street.rate * delta)
	_street.mat.set_shader_parameter("dark_to", _street.at)
	_street.puff -= delta
	if _street.puff <= 0.0:
		_street.puff = 0.36
		act.sound("lantern_out", act.out(4.0 if fmod(_street.at, 2.0) > 1.0 else -4.0, _street.at) + Vector3.UP * 3.0, -4.0, 120.0, randf_range(0.8, 1.1))


func _lamps_back() -> void:
	if not _street.is_empty() and is_instance_valid(_street.mi):
		_street.mi.material_override = _street.town.lantern_mat
	_street = {}


func him() -> Villager:
	return act.who("kage")


## From the first lamp that goes out to the last thing he says. again: you have been here before.
func night(t: int, again: bool) -> void:
	var player := act.player
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	_keep_indoors(true)
	var mid := act.out(0.0, -56.0)
	var up := act.facing("hk", 0.0)
	act.stage("shiori", act.out(-2.7, -57.4), up, "Idle", 2.4)
	act.stage("elara", act.out(2.5, -57.2), up, "Idle")
	act.stage("kaizen", act.out(1.0, -53.6), up, "Arms_Folded")
	if player.global_position.distance_to(mid) > 6.0:
		player.global_position = act.out(-0.4, -56.6)
	player.body.rotation.y = up
	player.yaw = up + PI
	act.cam.shot(act.out(-1.5, -63.6) + Vector3.UP * 2.0, act.out(0.4, -20.0) + Vector3.UP * 3.4, 1.6, 40.0)
	if not await act.wait(t, 1.2):
		return
	var said: Array = act.lines("nightfall")
	_lamps_out(5.5 if again else 8.0)
	if again:
		if not await act.wait(t, 3.0):
			return
	else:
		if not await act.talk(t, [said[0]], {"no_camera": true}):
			return
		player.in_conversation = true
		if not await act.talk(t, [said[1]], {"no_camera": true}):
			return
		player.in_conversation = true
	act._bring("kage", {"at": act.out(0.3, -31.0), "yaw": act.facing("hk", 180.0), "anim": "Hands_Behind"})
	act.stage("kage", act.out(0.2, -48.5), act.facing("hk", 180.0), "Hands_Behind", 1.45)
	if not again:
		if not await act.talk(t, [said[2]], {"no_camera": true}):
			return
		player.in_conversation = true
	if not await act.until(t, func() -> bool: return him() == null or him().global_position.distance_to(act.out(0.2, -48.5)) < 1.2, 16.0):
		return
	if not await act.talk(t, act.lines("nightfall_again" if again else "nightfall_kage")):
		return
	await _in_the_dark(t)


## He himself steps into the place of the one you talk to.
func _bring_him() -> void:
	var v := him()
	var at: Vector3 = v.global_position if v else act.out(0.2, -48.5)
	kage = Kage.new()
	kage.arena = self
	kage.data_ = act.data
	kage.setup("kage", act.player, at + Vector3.UP * 0.05, act.facing("hk", 180.0), 5)
	act.add_child(kage)
	kage.post = act.out(0.0, -56.0)
	kage.solid = float(cfg.body[0])
	kage.noise.connect(_noise.bind(kage))
	kage.snuffed.connect(func(i: int) -> void: put_out(i))
	kage.came_up.connect(func(_at: Vector3) -> void:
		if randf() < 0.4 and not act.hud.saying():
			act.bark("steps"))
	kage.fight_on(kage.max_health * float(cfg.moon))
	if v:
		act.hide_person("kage", true)


func _in_the_dark(t: int) -> void:
	var player := act.player
	stage = "dark"
	player.in_conversation = false
	act.cam.done(0.8)
	act.stage("shiori", act.out(-20.6, -55.6), act.facing("hk", 90.0), "Idle", 3.0)
	for c: Companion in [Companion.instance, Ronin.ronin]:
		if c and c.on:
			c.let_go()
	_bring_him()
	for l in lanterns:
		l.lit = false
		(l.ask as Interactable).label = "Set the piece in"
		(l.ask as Interactable).enabled = true
	act.hud.toast("Your blade goes through him like smoke. Put the four pieces in the four lanterns.", "quest")
	var over := [false]
	kage.spent.connect(func() -> void: over[0] = true, CONNECT_ONE_SHOT)
	var told := 9.0
	while not over[0]:
		await get_tree().process_frame
		if not act.on(t):
			return
		told -= get_process_delta_time()
		if told <= 0.0 and burning() < 2 and not act.hud.saying():
			told = 17.0
			act.bark("dark")
		if _left_it():
			return
	await _thousand(t)


func _left_it() -> bool:
	if act.near(act.out(0.0, -56.0), 60.0):
		return false
	act.hud.toast("Behind you somebody sighs. He will be there tomorrow night, too.", "quest")
	act.cut()
	return true


## One Thousand Shadows.
func _thousand(t: int) -> void:
	var player := act.player
	stage = "thousand"
	var mid := act.out(0.0, -56.0)
	for l in lanterns:
		(l.ask as Interactable).enabled = false
	player.in_conversation = true
	kage.go_under(mid)
	if not await act.wait(t, 1.7):
		return
	kage.step_aside(mid, act.facing("hk", 180.0), "Hands_Behind")
	var way := (mid - player.global_position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.5 else Vector3.FORWARD
	act.cam.shot(mid - way * 4.4 + Vector3.UP * 0.55 + way.cross(Vector3.UP) * 1.2, mid + Vector3.UP * 1.75, 0.9, 46.0)
	if not await act.talk(t, act.lines("thousand"), {"no_camera": true}):
		return
	player.in_conversation = true
	kage.body.play_once("Fist_Raise", 0.2, 0.8)
	act.sound("moon_out", mid + Vector3.UP * 6.0, 6.0, 120.0)
	_moon_to = 0.0
	for i in 4:
		if not await act.wait(t, 0.42):
			return
		put_out(i, true)
	if not await act.wait(t, 0.6):
		return
	kage.go_under(mid + Vector3(0, -0.02, 0))
	if not await act.wait(t, 0.45):
		return
	kage.state = "aside"          # (down there, until somebody calls him)
	kage.visible = false
	kage.global_position = mid - Vector3.UP * 0.02
	var most := int(cfg.copies[0] if act.world.mobile else cfg.copies[1])
	left = most * 2
	act.cam.done(0.7)
	player.in_conversation = false
	for l in lanterns:
		(l.ask as Interactable).enabled = true
	act.hud.toast("They are only shadows. Every lantern you light burns one away.", "quest")
	var next := 0.3
	while left > 0 or not _up().is_empty():
		await get_tree().process_frame
		if not act.on(t):
			return
		next -= get_process_delta_time()
		if left > 0 and next <= 0.0 and _up().size() < most:
			next = 1.5
			left -= 1
			_another()
		if _left_it():
			return
	if not await act.wait(t, 1.1):
		return
	await _the_name(t)


func _up() -> Array:
	return copies.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive())


## One more of him gets up out of the ground, near you and mostly behind you.
func _another() -> void:
	var p := act.player.global_position
	var at := p
	for k in 14:
		var a := act.player.body.global_rotation.y + PI + randf_range(-1.7, 1.7)
		at = p + Vector3(sin(a), 0, cos(a)) * randf_range(3.4, 6.0)
		if inside(at) and lanterns.all(func(l: Dictionary) -> bool: return l.at.distance_to(at) > 1.2):
			break
	at = act.ground(at.x, at.z)
	var c := Kage.new()
	c.arena = self
	c.data_ = act.data
	c.setup("kage_copy", act.player, at, randf() * TAU, 600 + copies.size())
	c.max_health = float(cfg.copy_health)
	c.health = c.max_health
	act.add_child(c)
	c.post = act.out(0.0, -56.0)
	c.noise.connect(_noise.bind(c))
	c.rise_from(at, "cut" if randf() < 0.4 else "")
	copies.append(c)
	act.sound("shadow_step", at, -4.0, 40.0, 1.2)


func _burn_one(from: Vector3) -> void:
	var up := _up()
	if up.is_empty():
		left = maxi(0, left - 1)
		return
	up.sort_custom(func(a: Kage, b: Kage) -> bool: return a.global_position.distance_to(from) < b.global_position.distance_to(from))
	var c: Kage = up[0]
	c.collision_layer = 2
	if c.hidden():
		c.state = "fight"
	c.take_hit(9999.0, from)
	if burning() == 4:         # nowhere left for any of them
		left = 0
		for e: Kage in up.slice(1):
			if e.hidden():
				e.state = "fight"
			e.take_hit(9999.0, from)


## The one thing nobody has called him in ten years.
func _the_name(t: int) -> void:
	var player := act.player
	player.in_conversation = true
	var said: Array = act.lines("the_name")
	var k := act.who("kaizen")
	var mid := act.out(0.0, -56.0)
	var spot := act.out(0.6, -50.4)
	act.stage("kaizen", spot, act.facing("hk", 180.0), "Sword_Idle")
	if k:
		if k.global_position.distance_to(spot) > 0.8:
			k.global_position = spot
		k.rotation.y = act.facing("hk", 180.0)
		k.speak_to = mid
	for i in [2, 3]:      # (two of them on their own, before anybody has touched them)
		light(i)
	var eye := act.out(-0.5, -53.6) + Vector3.UP * 1.45
	act.cam.shot(eye, spot + Vector3.UP * 1.5, 0.9, 34.0)
	act.cam.light_on(act.out(-0.4, -52.1) + Vector3.UP * 1.9, 1.1)
	if not await act.talk(t, [said[0]], {"no_camera": true}):
		_done_naming(k)
		return
	player.in_conversation = true
	# He says it.
	player.shake = maxf(player.shake, 0.5)
	act.sound("the_name", spot + Vector3.UP * 1.5, 6.0, 140.0)
	if player.fx:
		player.fx.wave(spot + Vector3.UP * 0.12, 16.0, 1.4, Color(1.0, 0.92, 0.78, 0.95))
	for i in 4:
		light(i)
	_moon_to = 1.0
	kage.visible = true
	kage.whole = true
	kage.solid = 1.0
	kage.remove_meta("made_of")
	kage.rise_from(act.ground(mid.x, mid.z))
	if not await act.talk(t, [said[1]], {"no_camera": true}):
		_done_naming(k)
		return
	player.in_conversation = true
	kage.step_aside(act.ground(mid.x, mid.z), act.facing("hk", 0.0), "Reeling")
	_shade = ShadowPool.make(act, kage.global_position, 1.0, act.data)
	_shade.to(1.0, 1.2)
	act.cam.shot(act.out(2.2, -51.2) + Vector3.UP * 1.2, mid + Vector3.UP * 0.9, 1.0, 40.0)
	var heard := await act.talk(t, said.slice(2), {"no_camera": true})
	_done_naming(k)
	if not heard:
		return
	stage = "whole"
	player.in_conversation = false
	act.cam.done(0.8)
	for c: Companion in [Companion.instance, Ronin.ronin]:
		if c and c.on:
			c.let_go()
	var over := [false]
	kage.spent.connect(func() -> void: over[0] = true, CONNECT_ONE_SHOT)
	kage.fight_on(1.0)
	while not over[0]:
		await get_tree().process_frame
		if not act.on(t):
			return
		if _left_it():
			return
	await _down(t)


func _done_naming(k: Villager) -> void:
	if k and is_instance_valid(k):
		k.speak_to = Vector3.INF


## He sits down on the sand, and looks at what is lying next to him.
func _down(t: int) -> void:
	var player := act.player
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	if not await act.wait(t, 1.2):
		return
	await act.hud.fade(true, 0.5)
	if not act.on(t):
		act.hud.fade(false, 0.2)
		return
	var at := act.out(2.6, -57.6)
	if is_instance_valid(kage):
		kage.queue_free()
	kage = null
	act.hide_person("kage", false)
	act.move_person("kage", {"at": at, "yaw": act.facing("hk", -10.0), "anim": "Kneel_Pray"})
	act.stage("kage", at, act.facing("hk", -10.0), "Kneel_Pray")
	if _shade and is_instance_valid(_shade):
		var g := act.out(3.5, -58.2)
		_shade.global_transform = Transform3D(Basis(Vector3.UP, act.facing("hk", 125.0)).scaled(Vector3(0.6, 1.0, 1.1)), g + Vector3.UP * ShadowPool.LIFT)
	player.global_position = act.out(0.4, -54.2)
	player.body.rotation.y = ActStage.yaw_to(player.global_position, at)
	player.yaw = player.body.rotation.y + PI
	act.stage("elara", act.out(-1.0, -54.8), ActStage.yaw_to(act.out(-1.0, -54.8), at), "Idle")
	act.stage("kaizen", act.out(2.2, -53.6), ActStage.yaw_to(act.out(2.2, -53.6), at), "Idle")
	for id in ["elara", "kaizen"]:
		var v := act.who(id)
		if v:
			v.global_position = act.out(-1.0, -54.8) if id == "elara" else act.out(2.2, -53.6)
	act.stage("shiori", act.out(-3.0, -56.6), ActStage.yaw_to(act.out(-3.0, -56.6), at), "Idle")
	act.cam.shot(act.out(1.2, -53.4) + Vector3.UP * 1.15, at + Vector3.UP * 0.75, 0.0, 40.0)
	await get_tree().create_timer(0.5).timeout
	await act.hud.fade(false, 0.8)
	if not act.on(t):
		return
	if not await act.talk(t, act.lines("kage_down")):
		return
	player.in_conversation = true
	await act.hud.fade(true, 0.8)
	if not act.on(t):
		act.hud.fade(false, 0.2)
		return
	stage = ""
	act.state.set_flag("kage_beaten")
	act.world.sky.skip_to(float(cfg.morning))
	Villager.hour = act.world.sky.time_of_day
	_lamps_back()
	if _shade and is_instance_valid(_shade):
		_shade.queue_free()
	_shade = null
	act.cam.drop()
	act.let_go_of("kage")          # (the quest has a place for him now)
	await get_tree().create_timer(0.9).timeout
	await act.hud.fade(false, 1.2)
	player.in_conversation = false
	_keep_indoors(false)


const VOICES := {"step": ["oathless_step", -20.0], "tell": ["sword_draw", 0.0], "smoke": ["shadow_hit", -2.0], "sink": ["shadow_step", 0.0], "rise": ["shadow_step", 2.0], "open": ["block", 0.0], "fall": ["shadow_hit", 2.0], "slam": ["quake", 0.0], "guard": ["block", -2.0]}

func _noise(what: String, who: Kage) -> void:
	if VOICES.has(what) and is_instance_valid(who):
		act.sound(VOICES[what][0], who.global_position + Vector3.UP * 1.3, VOICES[what][1], 60.0, randf_range(0.92, 1.08))
