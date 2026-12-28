class_name RollCall
extends Node3D
## The night the king's guard is let go. Forty men swore to stand by a fire until word came, and
## no word came. They stand in their ranks before the Last Muster: by day only armour, by night
## with a light in every helm. Maelis Caldor reads out their names, and each one goes down on his
## knee when he hears his own. The rest come for her while she reads, and you keep them off.
##
## The ranks are one light figure drawn thirty-nine times (tools/bake_ranks.gd); whoever comes out
## of them is an Oathless. Names, places and numbers: data/act_one.json, "roll" and "roll_call".
## Afterwards they stay as they knelt, and an Oathless alone on a road can be given the word too.

const RANK := "res://assets/creatures/oathless_rank%s.res"
const VIOLET := Color(0.52, 0.2, 1.0)

var act: ActOne
var cfg: Dictionary = {}
## One for each man but the captain: {name, xf, k (0 standing .. 1 kneeling), light, called, live, body}.
var figures: Array[Dictionary] = []
var captain: Oathless
var reading := false
## How many names have been read.
var read := 0
var _here: Node3D
var _mm: MultiMesh
var _lamps: Array[OmniLight3D] = []
var _eyes: MultiMesh           # the light in each helm, as it is seen from across the field
var _fire: Node3D
var _fire_light: OmniLight3D
var _gold: OmniLight3D         # over whoever has just been called
var _next := 0.0
var _send := 0.0
var _check := 0.0
var _paper: Node3D
var _epoch := -1
var rng := RandomNumberGenerator.new()


func setup(a: ActOne) -> void:
	act = a
	cfg = a.cfg.roll_call
	rng.seed = 11
	_epoch = RegionStore.epoch


func muster() -> LastMuster:
	return LastMuster.instance


## The order in which they stand and are called.
static func plain_name(e: String) -> String:
	return e.get_slice(", ", 0)


func is_night() -> bool:
	var h: float = act.world.sky.time_of_day
	return h >= float(cfg.hours[0]) or h < float(cfg.hours[1])


# ---------- Where Maelis and her bird are ----------

func maelis_post(kind: String) -> Dictionary:
	var turn := deg_to_rad(float(muster().cfg.turn))
	if kind == "camp":
		var at := muster().spot(cfg.camp[0], cfg.camp[1])
		return {"at": at, "yaw": ActOne.yaw_to(at, muster().spot(0.0, 1.6)), "anim": "Idle"}
	var p := muster().spot(cfg.stand[0], cfg.stand[1])
	return {"at": p, "yaw": turn, "anim": "Read_Roll" if reading else "Arms_Folded"}


func bird_spot() -> Vector3:
	return muster().pole_top()


## What she says there when you speak to her before the time.
func small_talk() -> Dictionary:
	if not act.at_step("word_from_the_crown", ["night"]) or is_night():
		return {}
	return {"lines": act.lines("muster_day"), "choices": ["Wait here with her until dark.", "I'll come back after dark."],
		"on_choice": func(i: int) -> Dictionary:
			if i == 0:
				act.sit_until(float(cfg.dark), "Dark")
			return {}}


# ---------- The ranks ----------

func wanted() -> bool:
	return muster() != null and act.player.global_position.distance_to(muster().middle) < 135.0 and (act.quests.is_active("word_from_the_crown") or act.state.has_flag("roll_called"))


func _process(delta: float) -> void:
	if act == null or not act.world.booted:
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		if _epoch != RegionStore.epoch:
			_epoch = RegionStore.epoch
			_strike()
		var w := wanted()
		if w and _here == null and muster().is_streamed_in():
			_stand_them_up()
		elif not w and _here and not reading:
			_strike()
		if _here:
			_cue()
	if _here:
		_breathe(delta)


func _cue() -> void:
	if not act.ready_for_scene() or not act.cast.has("maelis") or not act.near(act.who("maelis").global_position, 6.5):
		return
	if act.at_step("word_from_the_crown", ["night"]) and is_night() or act.at_step("word_from_the_crown", ["roll"]):
		act.play("roll", _call_the_roll)


func _strike() -> void:
	reading = false
	for f in figures:
		if is_instance_valid(f.live):
			f.live.queue_free()
	figures.clear()
	_lamps.clear()
	_fire = null
	_fire_light = null
	_gold = null
	_eyes = null
	captain = null
	if _here:
		_here.queue_free()
	_here = null
	_mm = null


func _stand_them_up() -> void:
	_here = Node3D.new()
	add_child(_here)
	muster().stand_down()
	var over: bool = act.state.has_flag("roll_called")
	var turn := deg_to_rad(float(muster().cfg.turn)) + PI      # they look at the fire
	var names: Array = act.cfg.roll
	var per: int = cfg.across
	for i in names.size():
		var row := i / per
		var x: float = (i % per - (per - 1) * 0.5) * float(cfg.gap[0]) + rng.randf_range(-0.22, 0.22) + (0.5 * float(cfg.gap[0]) if row == 3 else 0.0)
		var z: float = float(cfg.first) + row * float(cfg.gap[1]) + rng.randf_range(-0.25, 0.25)
		var at := muster().spot(x, z)
		var up := act.data.normal(at.x, at.z).lerp(Vector3.UP, 0.7).normalized()
		var xf := Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn + rng.randf_range(-0.09, 0.09)), at - Vector3.UP * 0.03)
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.32
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
		b.add_child(cs)
		_here.add_child(b)
		b.global_position = at
		figures.append({"name": names[i], "xf": xf, "k": 1.0 if over else 0.0, "to": 1.0 if over else 0.0, "light": 0.0, "called": over, "live": null, "away": false, "gold": 0.0, "body": b, "seed": rng.randf()})
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = load(RANK % ("_lite" if act.world.mobile else ""))
	_mm.instance_count = figures.size()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = _steel()
	_here.add_child(mi)
	var mid := muster().spot(0.0, float(cfg.first) + 5.0)
	mi.custom_aabb = AABB(mid - Vector3(24, 6, 24), Vector3(48, 14, 48))
	_eyes = MultiMesh.new()
	_eyes.transform_format = MultiMesh.TRANSFORM_3D
	_eyes.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1.15, 1.15)
	_eyes.mesh = q
	_eyes.instance_count = figures.size()
	var em := MultiMeshInstance3D.new()
	em.multimesh = _eyes
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/spatial_helm_light.gdshader")
	glow.render_priority = 1
	em.material_override = glow
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	em.custom_aabb = mi.custom_aabb
	_here.add_child(em)
	for i in figures.size():
		_show(i)
	_light_the_fire()
	for x: float in ([-5.0, 5.0] if act.world.lite else [-9.0, 0.0, 9.0]):
		var l := OmniLight3D.new()
		l.light_color = VIOLET
		l.omni_range = 15.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		_here.add_child(l)
		l.global_position = muster().spot(x, float(cfg.first) - 1.6) + Vector3.UP * 2.4
		_lamps.append(l)
	_gold = OmniLight3D.new()
	_gold.light_color = ActOne.GOLD
	_gold.omni_range = 6.5
	_gold.light_energy = 0.0
	_gold.shadow_enabled = false
	_here.add_child(_gold)
	# The captain wrote himself last. He stands where he has always stood.
	captain = Oathless.new()
	captain.steadfast = true
	captain.setup("captain", act.player, muster().spot(cfg.captain[0], cfg.captain[1]) + Vector3.UP * 0.05, deg_to_rad(float(muster().cfg.turn)), 340)
	_here.add_child(captain)
	captain.remove_from_group("foes")
	if over:
		captain.let_go.call_deferred()


## Somebody has lit it again, for the first time in two hundred years.
func _light_the_fire() -> void:
	var at := muster().spot(muster().cfg.fire[0], muster().cfg.fire[1])
	_fire = Node3D.new()
	_here.add_child(_fire)
	_fire.global_position = at
	Structures.flame(_fire, Vector3(0, 0.12, 0), 0.95)
	Structures.flame(_fire, Vector3(0.22, 0.08, 0.14), 0.55)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.62, 0.30)
	_fire_light.omni_range = 17.0
	_fire_light.omni_attenuation = 1.15
	_fire_light.shadow_enabled = not act.world.lite
	_fire.add_child(_fire_light)
	_fire_light.position = Vector3(0, 1.5, 0)


## It burns while anybody is there to sit by it.
func _keep_fire(delta: float) -> void:
	var lit: bool = act.quests.is_active("word_from_the_crown") and (is_night() or reading) or act.quests.is_active("house_of_valcourt")
	_fire.visible = lit
	if lit:
		var t := Time.get_ticks_msec() * 0.001
		_fire_light.light_energy = lerpf(_fire_light.light_energy, (1.0 + 2.2 * act.world.sky.night) * (0.92 + 0.08 * sin(t * 9.0) + 0.06 * sin(t * 23.0)), minf(1.0, delta * 8.0))
	if _gold:
		_gold.light_energy = maxf(0.0, _gold.light_energy - delta * 1.9)


var _mat: ShaderMaterial

func _steel() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/spatial_ranks.gdshader")
		_mat.set_shader_parameter("steel_tex", load("res://assets/armour/crown_albedo.png"))
		_mat.set_shader_parameter("mask_tex", load("res://assets/armour/crown_mask.png"))
		_mat.set_shader_parameter("blade_tex", load("res://assets/weapons/weapons_albedo.png"))
	return _mat


## Light and knees: what each of them is doing just now.
func _breathe(delta: float) -> void:
	var dark := smoothstep(0.35, 0.8, act.world.sky.night) if act.world.sky else 0.0
	if reading:
		dark = 1.0
	_keep_fire(delta)
	var lit := 0
	var t := Time.get_ticks_msec() * 0.001
	for i in figures.size():
		var f: Dictionary = figures[i]
		var want := 0.0 if f.called else dark * (0.78 + 0.22 * sin(t * (1.1 + f.seed) + f.seed * 40.0))
		var was := Vector2(f.k, f.light)
		f.light = move_toward(f.light, want, delta * (0.9 if f.called else 0.5 + f.seed * 0.6))
		f.k = move_toward(f.k, f.to, delta * 0.72)
		f.gold = move_toward(f.gold, 1.0 if f.called else 0.0, delta * 5.0)
		if f.light > 0.3 and not f.away:
			lit += 1
		if absf(was.x - f.k) + absf(was.y - f.light) > 0.0015:
			_paint(i)
	for l in _lamps:
		l.light_energy = move_toward(l.light_energy, 3.4 * lit / maxf(figures.size(), 1), delta * 1.5)


## Knee, light and whether he is in his place at all.
func _paint(i: int) -> void:
	var f: Dictionary = figures[i]
	_mm.set_instance_custom_data(i, Color(f.k, f.light, 1.0 if f.away else 0.0, 0.0))
	_eyes.set_instance_transform(i, Transform3D(Basis(), (f.xf as Transform3D) * Vector3(-0.02, lerpf(1.545, 1.01, f.k), lerpf(0.16, 0.27, f.k))))
	_eyes.set_instance_custom_data(i, Color(0.0 if f.away else f.light, f.gold, 0.0, 0.0))


func _show(i: int) -> void:
	var f: Dictionary = figures[i]
	_mm.set_instance_transform(i, f.xf)
	_paint(i)
	(f.body as StaticBody3D).process_mode = Node.PROCESS_MODE_INHERIT
	((f.body as StaticBody3D).get_child(0) as CollisionShape3D).set_deferred("disabled", f.away)
	(f.body as StaticBody3D).global_position = f.xf.origin


# ---------- The reading ----------

func _call_the_roll(t: int) -> void:
	var her := act.who("maelis")
	var player := act.player
	var stand := muster().spot(cfg.stand[0], cfg.stand[1])
	player.body.set_sword_drawn(false)
	_hold_paper(her)
	if act.at_step("word_from_the_crown", ["night"]):
		reading = true
		player.in_conversation = true
		var behind := muster().spot(float(cfg.stand[0]) + 1.7, float(cfg.stand[1]) - 3.1) + Vector3.UP * 2.05
		act.cam.shot(behind, muster().spot(-1.5, 16.0) + Vector3.UP * 0.9, 2.2, 56.0)
		act.sound("oathless_wake", muster().spot(0, 13), 0.0, 90.0, 0.8)
		if not await act.wait(t, 2.6):
			return _stopped(t)
		if not await act.talk(t, act.lines("muster_begin")):
			return _stopped(t)
		act.cam.done()
		act.state.set_flag("roll_begun")
		read = 0
	else:
		act.call_out(act.lines("muster_again")[0])
		read = maxi(0, read - 4)
	reading = true
	act.stage("maelis", stand, deg_to_rad(float(muster().cfg.turn)), "Read_Roll")
	_next = 2.4
	_send = 1.2
	# Whoever was called before stays called.
	for i in figures.size():
		figures[i].called = i < read
		figures[i].to = 1.0 if i < read else 0.0
	var stuck := 0.0
	while read < figures.size():
		await get_tree().process_frame
		if not act.on(t):
			return _stopped(t)
		var delta := get_process_delta_time()
		if player.global_position.distance_to(stand) > 70.0:
			act.cut()
			return _stopped(t)
		var share := float(read) / figures.size()
		_send -= delta
		if _send <= 0.0 and live().size() < int(cfg.most) and read < figures.size() - 3:
			_send = lerpf(float(cfg.every[0]), float(cfg.every[1]), share)
			_step_out(her)
		var crowd := _crowding(stand)
		if crowd != null:
			stuck += delta
			if stuck > 0.5 and not act.hud.saying():
				act.bark("reading")
			continue
		stuck = maxf(0.0, stuck - delta)
		_next -= delta
		if _next <= 0.0:
			_next = float(cfg.pace) * (0.8 if share > 0.75 else 1.0)
			_name_one()
	for i in figures.size():
		if figures[i].live != null:
			_let_go(i)
	if not await act.wait(t, 2.6):
		return _stopped(t)
	if not await act.until(t, func() -> bool: return player.is_on_floor() and player.swing < 0, 6.0):
		return _stopped(t)
	# One is still standing.
	player.in_conversation = true
	var cap := captain.global_position
	act.stage("maelis", muster().spot(0.7, -0.4), ActOne.yaw_to(muster().spot(0.7, -0.4), cap), "Read_Roll", 1.5)
	act.cam.shot(muster().spot(3.4, 0.9) + Vector3.UP * 1.7, cap + Vector3.UP * 1.35, 2.4, 44.0)
	if not await act.wait(t, 3.0):
		return _stopped(t)
	var said: Array = act.lines("muster_last")
	if not await act.talk(t, [said[0]], {"no_camera": true}):
		return _stopped(t)
	if not await act.talk(t, said.slice(1)):
		return _stopped(t)
	player.in_conversation = true
	act.cam.shot(muster().spot(2.6, -0.2) + Vector3.UP * 1.5, cap + Vector3.UP * 1.0, 1.0, 46.0)
	captain.let_go()
	_shine_on(cap)
	act.sound("named", cap, 2.0)
	if not await act.wait(t, 4.4):
		return _stopped(t)
	act.cam.done(1.2)
	player.in_conversation = false
	reading = false
	_drop_paper()
	act.state.set_flag("roll_called")
	act.hud.show_banner(cfg.over, "")
	_epoch = RegionStore.epoch


## Cut short: she puts the paper away, and they go back to their places.
func _stopped(_t: int) -> void:
	reading = false
	_drop_paper()
	for i in figures.size():
		var f: Dictionary = figures[i]
		if f.live != null and is_instance_valid(f.live):
			f.live.queue_free()
		f.live = null
		f.away = false
		if _mm:
			_show(i)


## How many names there are still to read.
func bar() -> Array:
	return [cfg.title, 1.0 - float(read) / figures.size()] if not figures.is_empty() and read < figures.size() and act.state.has_flag("roll_begun") else []


func live() -> Array:
	return figures.filter(func(f: Dictionary) -> bool: return f.live != null and is_instance_valid(f.live) and f.live.alive())


## Somebody standing over her, near enough to breathe on the paper.
func _crowding(stand: Vector3) -> Oathless:
	for f in live():
		var o: Oathless = f.live
		if o.global_position.distance_to(stand) < 2.7 and o.state != "reel" and not act.player.oath.is_bound(o):
			return o
	return null


## One of the ranks wakes and comes for her.
func _step_out(her: Villager) -> void:
	var can := []
	for i in figures.size():
		if not figures[i].called and figures[i].live == null and not figures[i].away and i > read + 2:
			can.append(i)
	if can.is_empty() or her == null:
		return
	var i: int = can[rng.randi() % mini(can.size(), 14)]
	var f: Dictionary = figures[i]
	f.away = true
	_show(i)
	var o := Oathless.new()
	o.setup("guard", act.player, (f.xf as Transform3D).origin + Vector3.UP * 0.05, (f.xf as Transform3D).basis.get_euler().y, 400 + i)
	_here.add_child(o)
	o.max_health = float(cfg.health)
	o.health = o.max_health
	o.post = muster().spot(0, 6)
	o.quarry = her
	o.noise.connect(_noise.bind(o))
	f.live = o
	o._wake()


const VOICES := {"wake": ["oathless_wake", -2.0], "step": ["oathless_step", -9.0], "swing": ["sword_swing_1", -4.0], "guard": ["block", -4.0], "open": ["oathless_open", 0.0], "fall": ["oathless_fall", 2.0], "tell": ["oathless_tell", 0.0], "slam": ["quake", 0.0]}

func _noise(kind: String, o: Oathless) -> void:
	if VOICES.has(kind) and is_instance_valid(o):
		act.sound(VOICES[kind][0], o.global_position + Vector3.UP * 1.3, VOICES[kind][1], 45.0, rng.randf_range(0.92, 1.08))


## The next name. Every third is somebody who is already on his way to her.
func _name_one() -> void:
	var i := read
	var near_ := live()
	if not near_.is_empty() and (read % 3 == 2 or near_.size() >= int(cfg.most)):
		# He changes places in the list with the one whose turn it was.
		var j := figures.find(near_[0])
		if j > i:
			var n: String = figures[i].name
			figures[i].name = figures[j].name
			figures[j].name = n
			var swap: Dictionary = figures[i]
			figures[i] = figures[j]
			figures[j] = swap
			_show(i)
			_show(j)
	read += 1
	var f: Dictionary = figures[i]
	f.called = true
	var who := RollCall.plain_name(f.name)
	if f.live != null and is_instance_valid(f.live) and f.live.alive():
		var pool: Array = act.cfg.barks.names_called
		act.call_out(pool[rng.randi() % pool.size()] % who)
		_let_go(i)
		return
	var trade := str(f.name).trim_prefix(who).trim_prefix(", ")
	act.call_out("@maelis %s.%s" % [who, (" " + trade.left(1).to_upper() + trade.substr(1) + ".") if trade != "" else ""], float(cfg.pace) + 0.3)
	f.to = 1.0
	f.away = false
	f.light = 1.0
	_show(i)
	_shine_on((f.xf as Transform3D).origin)
	act.sound("named", (f.xf as Transform3D).origin + Vector3.UP, -5.0, 60.0, rng.randf_range(0.9, 1.1))


## A gold light over whoever has just heard his name.
func _shine_on(at: Vector3) -> void:
	_gold.global_position = at + Vector3.UP * 1.9
	_gold.light_energy = 3.0


## One who has come out of the ranks is let go where he stands: he stays there, one of the forty again.
func _let_go(i: int) -> void:
	var f: Dictionary = figures[i]
	var o: Oathless = f.live
	f.called = true
	if o == null or not is_instance_valid(o) or not o.alive():
		return
	o.let_go()
	_shine_on(o.global_position)
	act.sound("named", o.global_position + Vector3.UP, 0.0, 60.0, rng.randf_range(0.9, 1.1))
	get_tree().create_timer(4.0, false).timeout.connect(func() -> void:
		if _here == null or not is_instance_valid(o) or f.live != o:
			return
		f.xf = Transform3D(Basis(Vector3.UP, o.rotation.y), o.global_position)
		f.k = 1.0
		f.to = 1.0
		f.light = 0.0
		f.away = false
		f.live = null
		o.queue_free()
		_show(figures.find(f)))


# ---------- The paper in her hands ----------

func _hold_paper(her: Villager) -> void:
	_drop_paper()
	if her == null or her.body == null or her.body.skeleton == null:
		return
	_paper = her.body._attach("LeftHand")
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.80, 0.72, 0.56)
	paper.roughness = 0.95
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := Node3D.new()
	_paper.add_child(n)
	n.position = Vector3(0.10, 0.10, 0.03)
	n.rotation = Vector3(0.1, 0.0, PI * 0.5)
	Structures.box(n, Vector3(0.30, 0.42, 0.003), Vector3(0, -0.02, 0), paper)
	for y in [0.20, -0.24]:
		Structures.cyl(n, 0.018, 0.018, 0.31, Vector3(0, y, 0.01), paper, Vector3(0, 0, PI * 0.5), false, 8)


func _drop_paper() -> void:
	if _paper and is_instance_valid(_paper):
		_paper.queue_free()
	_paper = null


# ---------- Alone on the roads, afterwards ----------

## Has somebody given you the word to give (Quests: "the_word")?
static func has_word(state: GameState) -> bool:
	return state.has_flag("the_word")
