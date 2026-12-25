class_name IronCrown
extends Node3D
## The end of Act 1, on the steps of Valcourt: Lord Odran's court at dusk, the fight with him,
## the stone and the crown, and what comes of the choice.
##
##   The guard     He stands at the top of his steps and gives orders: under his Royal Decree his
##                 soldiers stand longer and nobody gives in. Maelis calls out the names she has,
##                 and hands open. How many there are depends on what you did first (guards()).
##   The marshal   He comes down himself (Odran).
##   The crown     He calls the ones who did not live through their oath. Empty armour walks out of
##                 his own house, and Maelis gives them the word while you keep them off her.
##   Kneel         You have sworn him nothing.
##
## Then who wears the crown of the west is yours to say, and it shows: banners, who sits in the
## Audience Chamber, prices (price()), and how safe the roads are (roads()).
## Lines, places, numbers: data/act_one.json, "court".

const REALM := "western_crowns"
const BANNER := "res://assets/sites/crowns/banner_%s.png"

static var instance: IronCrown

var act: ActOne
var cfg: Dictionary = {}
var odran: Odran
var men: Array[Soldier] = []
var ghosts: Array[Oathless] = []
## What the fight has come to: "", "guard", "marshal", "tyranny", "last".
var stage := ""
var _check := 0.0
var _held := false            # the clock, by us
var _decree_t := 0.0
var _name_t := 0.0
var _names := 0
var _crown: Node3D
var _crown_ask: Interactable
var _stone_ask: Interactable
var _banners: Node3D
var _whose := ""
var _table: Node3D
var _seats: Array[Villager] = []
var rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(a: ActOne) -> void:
	act = a
	cfg = a.cfg.court
	rng.randomize()
	a.player.oath.broke_free.connect(func() -> void:
		if odran and is_instance_valid(odran):
			odran.ring_broken())


func hall(x: float, y: float, z: float) -> Vector3:
	return act.ways.hall(x, y, z)


func here() -> bool:
	return act.ways.palace() != null


# ---------- What the choice does ----------

## Who has the crown of the west: "maelis", "odran", "council", or "" while it is not settled.
static func ruler(state: GameState) -> String:
	return str(state.flags.get("crown", "")) if state and state.has_flag("crown_settled") else ""


## Is it settled, in the game that is being played?
static func settled() -> bool:
	return instance != null and instance.act != null and ruler(instance.act.state) != ""


const WEST := ["brickton", "swanmere", "valcourt"]

## Does this place answer to whoever has the crown of the west? (a town, or the country round one)
static func in_west(at: Vector3) -> bool:
	return Economy.instance != null and Economy.instance.settlement_near(at, 420.0) in WEST


## What two neighbours say to each other about all this: pairs of lines, [] when there is no news.
static func gossip(at: Vector3) -> Array:
	if instance == null or instance.act == null or not in_west(at):
		return []
	var state := instance.act.state
	var said: Dictionary = instance.cfg.gossip
	var out: Array = said.get(ruler(state), []).duplicate()
	if out.is_empty() and state.has_flag("roll_called"):
		out = said.word.duplicate()
	return out


## What shops ask in the west now (1 = as always). With Maelis the taxes have come down.
static func price(state: GameState, town := "brickton") -> float:
	return 0.9 if ruler(state) == "maelis" and town in WEST else 1.0


## What they pay for what you bring: four towns at one table buy from one another.
static func pays(state: GameState, town := "brickton") -> float:
	return 1.12 if ruler(state) == "council" and town in WEST else 1.0


## How often somebody is robbed on the roads (1 = as always).
static func roads(state: GameState, at: Vector3) -> float:
	return {"odran": 0.25, "maelis": 1.5}.get(ruler(state), 1.0) if in_west(at) else 1.0


# ---------- Who stands where ----------

func is_dusk() -> bool:
	var h: float = act.world.sky.time_of_day
	return h >= float(cfg.hours[0]) and h < float(cfg.hours[1])


func _at(x: float, z: float, y: float, fx: float, fz: float, anim: String) -> Dictionary:
	return {"at": hall(x, y, z), "yaw": act.ways.hall_yaw(fx, fz), "anim": anim}


## The named places of data/act_one.json, "posts".
func post(what: String) -> Dictionary:
	if not here():
		return {}
	match what:
		"steps":          # he comes out when the light goes
			return _at(0.0, 11.6, 0.0, 0, 1, "Hands_Behind") if is_dusk() or act.scene in ["court", "fight"] else {}
		"court_odran":
			return _at(1.7, 13.75, -0.17, 0.12, 1, "Sit_Steps")
		"court_maelis":
			return _at(-3.6, 17.2, -0.6, 0.5, -0.6, "Arms_Folded")
		"court_marr":
			return _at(5.4, 17.6, -0.6, -0.5, -0.5, "Hands_Behind")
		"throne":
			return _at(30.4, 0.0, 0.0, -1, 0, "Hands_Behind")
		"throne_left":
			return _at(30.0, -2.6, 0.0, -1, 0.3, "Arms_Folded")
		"drain":
			return _at(-12.0, -13.5, -0.6, 0.2, -1, "Hands_Behind")
		"door":
			return _at(7.4, 15.6, -0.6, -0.4, 1, "Hands_Behind")
	return {}


func bird_spot() -> Vector3:
	if not here() or not (act.quests.is_active("the_iron_crown") or act.quests.is_active("who_wears_it") or act.done("who_wears_it")):
		return Vector3.INF
	if act.done("who_wears_it"):
		return hall(31.6, 1.62, -1.7) if ruler(act.state) in ["maelis", "council"] else Vector3.INF
	return hall(-3.3, 1.35, 30.0)       # the rim of the fountain's upper bowl


## Maelis at the gate, before the time.
func small_talk() -> Dictionary:
	if not act.at_step("the_iron_crown", ["gate"]):
		return {}
	if is_dusk():
		return {"lines": act.lines("dusk_now")}
	var late: bool = act.world.sky.time_of_day >= float(cfg.hours[1])
	return {"lines": act.lines("dusk_late" if late else "dusk_wait"), "choices": ["Wait with her until dusk.", "Not yet."],
		"on_choice": func(i: int) -> Dictionary:
			if i == 0:
				act.sit_until(float(cfg.dusk), "Dusk")
			return {}}


# ---------- Every half second ----------

func _process(delta: float) -> void:
	if act == null or not act.world.booted:
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.4
	if not here():
		return
	var d := act.player.global_position.distance_to(act.ways.palace().global_position)
	_hang_banners(d < 330.0)
	# The sun stays where it is until it is settled who has the crown.
	var waits := act.at_step("the_iron_crown", ["gate", "fight", "stone"]) or act.at_step("who_wears_it", ["hear"])
	if waits and d < 120.0:
		act.world.sky.hold_at = float(cfg.light)
		_held = true
	elif _held:
		_held = false
		act.world.sky.hold_at = INF
	_keep_crown(d < 110.0)
	_keep_council(d < 70.0)
	if d > 90.0:
		return
	# Nell has been trying to catch Elara's eye.
	if act.at_step("who_wears_it", ["nell"]) and not act.cast.has("vc_maid"):
		var maid := act.who("vc_maid")
		if maid and not act._seen(maid.global_position):
			maid.global_position = hall(1.0, 0.0, 10.4)      # she comes out by the front door
		act.borrow("vc_maid", post("door"))
	elif act.done("who_wears_it") and act.cast.has("vc_maid") and act.cast["vc_maid"].borrowed:
		act.give_back("vc_maid")
	if not act.ready_for_scene():
		return
	var l := act.ways.in_house(act.player.global_position)
	if act.at_step("the_iron_crown", ["gate"]) and is_dusk() and absf(l.x) < 9.0 and l.z > 11.0 and l.z < 23.5:
		act.play("court", _court)
	elif act.at_step("the_iron_crown", ["fight"]) and absf(l.x) < 22.0 and l.z > 11.0 and l.z < 40.0:
		act.play("fight", _fight)


## The people who live here keep out of it while he is on his steps.
func _keep_indoors(on: bool) -> void:
	for v: Villager in act.story.villagers:
		if is_instance_valid(v) and v.id.begins_with("vc_") and not act.cast.has(v.id) and v.hiding != on:
			v.set_hiding(on)


## Everything off the steps (a death, a load).
func clear() -> void:
	if stage != "":
		_keep_indoors(false)
	stage = ""
	act.player.bound_t = 0.0
	for s in men:
		if is_instance_valid(s):
			s.queue_free()
	men.clear()
	for g in ghosts:
		if is_instance_valid(g):
			g.queue_free()
	ghosts.clear()
	if odran and is_instance_valid(odran):
		odran.queue_free()
	odran = null


# ---------- Dusk ----------

## How many of his guard still stand there: fewer for the book, the pay, the captain and Perrin.
func guards() -> int:
	var f: Dictionary = act.state.flags
	var n := int(cfg.guards)
	if f.has("valcourt_book"):
		n -= int(cfg.less.book)
	if f.has("tax_pay"):
		n -= int(cfg.less.pay if str(f.tax_pay) == "guard" else cfg.less.farms)
	if f.has("marr_turned"):
		n -= int(cfg.less.captain)
	if str(f.get("perrin", "")) == "tell":
		n -= int(cfg.less.perrin)
	return maxi(int(cfg.fewest), n)


## His men in two rows, from the steps down towards the fountain.
func _draw_up() -> void:
	if not men.is_empty():
		return
	var n := guards()
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := 16.4 + 3.1 * (i / 2)
		var s := act.recruit("sergeant" if i == 0 else "soldier", i, hall(side * 4.7, -0.55, z), act.ways.hall_yaw(-side, 0.15), 80 + i, true)
		s.way_home = hall(side * 3.0, -0.6, 62.0)
		men.append(s)


## Like guests, up the middle.
func _court(t: int) -> void:
	var player := act.player
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	stage = "court"
	_keep_indoors(true)
	_draw_up()
	var turned: bool = act.state.has_flag("marr_turned")
	act.stage("maelis", hall(-1.9, -0.6, 17.6), act.ways.hall_yaw(0.1, -1), "Arms_Folded", 2.2)
	act.stage("elara", hall(2.0, -0.6, 18.2), act.ways.hall_yaw(-0.1, -1), "Idle")
	act.cam.shot(hall(3.1, 0.75, 24.5), hall(-0.3, 1.0, 11.0), 2.2, 44.0, act.ways.palace().global_transform.basis * Vector3(0, 0, -0.16))
	act.sound("decree", hall(0, 1, 11), -10.0, 90.0, 0.8)
	if not await act.wait(t, 3.4):
		return
	var spot := hall(0.0, -0.55, 17.2)
	player.global_position = spot
	player.body.rotation.y = act.ways.hall_yaw(0, -1)
	player.yaw = act.ways.hall_yaw(0, -1) + PI
	if not await act.talk(t, act.lines("court")):
		return
	if act.state.has_flag("valcourt_book") and not await act.talk(t, act.lines("court_book")):
		return
	if turned and act.cast.has("marr"):
		act.stage("marr", hall(3.4, -0.6, 15.9), act.ways.hall_yaw(-0.8, -0.8), "Hands_Behind", 1.8)
	if not await act.talk(t, act.lines("court_marr" if turned else "court_order")):
		return
	act.state.set_flag("court_entered")
	await _guard(t)


# ---------- The fight ----------

## You fell here before, or went away: he has been waiting.
func _fight(t: int) -> void:
	if not is_dusk():          # he sees people at dusk
		act.player.in_conversation = true
		await act.sit_until(float(cfg.dusk), "Dusk")
		if not act.on(t):
			return
		act.player.in_conversation = false
	stage = "court"
	_keep_indoors(true)
	_draw_up()
	act.stage("maelis", hall(-7.5, -0.6, 27.0), act.ways.hall_yaw(0.5, -1), "Idle", 2.8)
	if not await act.wait(t, 0.6):
		return
	act.call_out(act.lines("court_again")[0])
	if not await act.wait(t, 2.4):
		return
	await _guard(t)


## How much of him is left, for the bar over the fight.
func bar() -> Array:
	const TITLE := "Lord Odran Valcourt"
	if stage == "guard":
		return [TITLE, 1.0]
	if stage in ["", "court", "kneel"] or odran == null or not is_instance_valid(odran):
		return []
	return [TITLE, clampf((odran.health - 1.0) / (odran.max_health - 1.0), 0.0, 1.0)]


func standing() -> Array:
	return men.filter(func(s: Variant) -> bool: return is_instance_valid(s) and s.alive() and not s.given_up())


## His guard first, with him behind them.
func _guard(t: int) -> void:
	stage = "guard"
	act.player.in_conversation = false
	act.cam.done(0.9)
	act.stage("maelis", hall(-7.5, -0.6, 27.0), act.ways.hall_yaw(0.5, -1), "Idle", 2.8)
	if act.cast.has("marr"):
		act.stage("marr", hall(9.0, -0.6, 14.5), act.ways.hall_yaw(-0.4, 1), "Hands_Behind", 1.6)
	if Companion.with_you():
		Companion.instance.let_go()
	for s in men:
		s.steadfast = false
		s.post = hall(0, -0.55, 20.0)
		s._wake()
	_decree_t = 4.0
	_name_t = 9.0
	while not standing().is_empty():
		await get_tree().process_frame
		if not act.on(t):
			return
		var delta := get_process_delta_time()
		_decree_t -= delta
		if _decree_t <= 0.0:
			_decree_t = float(cfg.decree.every)
			_decree()
		_name_t -= delta
		if _name_t <= 0.0:
			_name_t = float(cfg.name.book if act.state.has_flag("valcourt_book") else cfg.name.every)
			_call_somebody()
		if not act.near(hall(0, 0, 24), 62.0):
			act.cut()
			return
	if not await act.wait(t, 1.6):
		return
	await _marshal(t)


## Royal Decree: over everybody's heads, and they stand up straighter.
func _decree() -> void:
	var v := act.who("odran")
	var at := v.global_position if v else hall(0, 0, 11.6)
	if v:
		v.body.play_once("Command", 0.15, 1.0)
	act.sound("decree", at + Vector3.UP * 1.5, 4.0, 90.0)
	if act.player.fx:
		act.player.fx.wave(at + Vector3.UP * 0.12, float(cfg.decree.reach), 0.9, Color(1.0, 0.42, 0.2, 0.9))
	for s: Soldier in standing():
		if s.global_position.distance_to(at) < float(cfg.decree.reach):
			s.decreed = float(cfg.decree.time)
			if s.stagger_t > 0.0:
				s.stagger_t = 0.1
			_light_feet(s, float(cfg.decree.time))
	if not act.hud.saying():
		act.bark("decree")


## A ring of iron light under somebody who has been given an order.
func _light_feet(who: Node3D, secs: float) -> void:
	var c := OathPowers.circle(act, act.player.oath._under(who.global_position), 0.9, "order_seal", Odran.IRON, act.data, 3)
	var m := c.material_override as ShaderMaterial
	m.set_shader_parameter("grow", 1.0)
	m.set_shader_parameter("fade", 0.75)
	var tw := c.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(who):
			c.global_position = Vector3(who.global_position.x, c.global_position.y, who.global_position.z)
		m.set_shader_parameter("turn", k * secs)
		m.set_shader_parameter("fade", 0.75 * clampf((1.0 - k) * secs, 0.0, 1.0)), 0.0, 1.0, secs)
	tw.tween_callback(c.queue_free)


## Maelis reads a name over the noise: somebody's hand opens. Those who have given in first; the
## rest only if she has the book.
func _call_somebody() -> void:
	var can := men.filter(func(s: Variant) -> bool: return is_instance_valid(s) and s.state == "yield")
	if can.is_empty() and act.state.has_flag("valcourt_book"):
		can = standing().filter(func(s: Soldier) -> bool: return s.decreed <= 0.0)
	if can.is_empty():
		return
	var s: Soldier = can[rng.randi() % can.size()]
	act.call_out("@maelis " + str(act.cfg.barks.soldier_named[rng.randi() % (act.cfg.barks.soldier_named as Array).size()]) % s.called)
	s.release()
	act.sound("named", s.global_position + Vector3.UP, -2.0)


## Nobody is left in front of him.
func _marshal(t: int) -> void:
	stage = "marshal"
	var player := act.player
	if not await act.talk(t, act.lines("court_down")):
		return
	_bring_him()
	odran.low = odran.max_health * float(cfg.tyranny.at)
	act.sound("iron_will", odran.global_position + Vector3.UP * 1.4, 4.0, 90.0)
	act.hud.toast("While the stone on his arm is lit, little can hurt him.", "warn")
	var told := false
	var over := [false]
	odran.spent.connect(func() -> void: over[0] = true, CONNECT_ONE_SHOT)
	odran.ordered.connect(func() -> void: act.bark("order"))
	odran.went_dark.connect(func(secs: float) -> void:
		act.sound("stone_dark", odran.global_position + Vector3.UP, 2.0)
		if secs > 4.0:
			act.hud.say("", "")
			act.bark("dark"))
	while not over[0]:
		await get_tree().process_frame
		if not act.on(t):
			return
		if not told and odran._held:
			told = true
			act.hud.toast("Held! " + ("Tap the mark" if act.story.touch else "Press O") + ": Oathguard breaks it, and his stone goes dark.", "warn")
		if not act.near(hall(0, 0, 24), 62.0):
			act.cut()
			return
	await _tyranny(t)


## The man himself steps into the place of the one you talk to.
func _bring_him() -> void:
	var v := act.who("odran")
	var at := v.global_position if v else hall(0, 0, 11.6)
	odran = Odran.new()
	odran.orders = cfg.order
	odran.data_ = act.data
	odran.setup("odran", act.player, at + Vector3.UP * 0.05, act.ways.hall_yaw(0, 1), 5)
	act.add_child(odran)
	odran.post = hall(0, -0.55, 21.0)
	odran.noise.connect(_his_noise)
	odran.state = "fight"
	odran._think = 1.4
	if v:
		act.hide_person("odran", true)


const VOICES := {"step": ["oathless_step", -10.0], "swing": ["sword_heavy", -3.0], "guard": ["block", -1.0], "open": ["oathless_open", 0.0], "tell": ["oathless_tell", 0.0], "slam": ["quake", 0.0], "order": ["binding_order", 3.0], "shut": ["block", 2.0], "broken": ["oath_break", 3.0]}

func _his_noise(kind: String) -> void:
	if VOICES.has(kind) and is_instance_valid(odran):
		act.sound(VOICES[kind][0], odran.global_position + Vector3.UP * 1.4, VOICES[kind][1], 70.0, rng.randf_range(0.94, 1.04))


## The Crown of Tyranny: the ones who did not live through it come out of his own front door.
func _tyranny(t: int) -> void:
	stage = "tyranny"
	var player := act.player
	player.oath.wanted = false
	odran.step_aside(hall(0.0, 0.02, 11.8), act.ways.hall_yaw(0, 1), "Hands_Behind")
	act.sound("stone_dark", odran.global_position, 0.0)
	if not await act.until(t, func() -> bool: return odran.global_position.distance_to(odran.place) < 0.6, 9.0):
		return
	player.in_conversation = true
	player.body.set_sword_drawn(true)
	act.cam.shot(hall(-1.5, 0.45, 15.9), hall(0.12, 1.35, 11.0), 1.1, 42.0)
	odran.body.play_once("Fist_Raise", 0.2, 0.8)
	act.sound("iron_will", odran.global_position + Vector3.UP * 2.0, 6.0, 90.0, 0.8)
	if not await act.talk(t, act.lines("crown_calls"), {"no_camera": true}):
		return
	player.in_conversation = true
	var n := int(cfg.tyranny.most_mobile if act.world.mobile else cfg.tyranny.most)
	for i in n:
		var g := Oathless.new()
		g.setup("guard", player, hall([0.0, -0.9, 0.9, 0.0][i % 4], 0.05, 6.5 - 1.7 * (i / 2)), act.ways.hall_yaw(0, 1), 500 + i)
		act.add_child(g)
		g.max_health = float(cfg.tyranny.health)
		g.health = g.max_health
		g.post = hall(0, -0.55, 21.0)
		g.set_meta("name", act.cfg.gone[i % (act.cfg.gone as Array).size()])
		g.noise.connect(act.roll._noise.bind(g))
		g._wake()
		if i % 2 == 1:
			g.quarry = act.who("maelis")
		ghosts.append(g)
	if not await act.wait(t, 2.6):
		return
	act.cam.done(0.8)
	player.in_conversation = false
	act.call_out(act.cfg.barks.ghosts[0])
	_name_t = 6.0
	var stuck := 0.0
	while not _haunting().is_empty():
		await get_tree().process_frame
		if not act.on(t):
			return
		var delta := get_process_delta_time()
		var her := act.who("maelis")
		var crowd := her != null and _haunting().any(func(g: Oathless) -> bool: return g.global_position.distance_to(her.global_position) < 2.6 and g.state != "reel" and not player.oath.is_bound(g))
		if crowd:
			stuck += delta
			if stuck > 0.6 and not act.hud.saying():
				act.bark("reading")
			continue
		stuck = 0.0
		_name_t -= delta
		if _name_t <= 0.0:
			_name_t = float(cfg.tyranny.every)
			var g: Oathless = _haunting()[0]
			act.call_out("@maelis " + str(act.cfg.barks.ghost_named[_names % (act.cfg.barks.ghost_named as Array).size()]) % g.get_meta("name"))
			_names += 1
			g.let_go()
			act.sound("named", g.global_position + Vector3.UP, 2.0)
		if not act.near(hall(0, 0, 24), 62.0):
			act.cut()
			return
	if not await act.wait(t, 1.8):
		return
	# There is nobody behind him any more.
	stage = "last"
	var over := [false]
	odran.spent.connect(func() -> void: over[0] = true, CONNECT_ONE_SHOT)
	odran.again(1.0)
	act.sound("iron_will", odran.global_position + Vector3.UP * 1.4, 2.0, 90.0)
	while not over[0]:
		await get_tree().process_frame
		if not act.on(t):
			return
		if not act.near(hall(0, 0, 24), 62.0):
			act.cut()
			return
	await _kneel(t)


func _haunting() -> Array:
	return ghosts.filter(func(g: Variant) -> bool: return is_instance_valid(g) and g.alive())


## He tells you to kneel. You have sworn him nothing.
func _kneel(t: int) -> void:
	var player := act.player
	player.in_conversation = true
	player.oath.wanted = false
	stage = "kneel"
	if not await act.wait(t, 1.2):
		return
	odran.step_aside(odran.global_position, atan2(player.global_position.x - odran.global_position.x, player.global_position.z - odran.global_position.z), "Command")
	var said: Array = act.lines("kneel")
	var mid := odran.global_position.lerp(player.global_position, 0.5)
	var way := ((player.global_position - odran.global_position) * Vector3(1, 0, 1)).normalized()
	var side := way.cross(Vector3.UP)
	act.cam.shot(mid + side * 4.6 + Vector3.UP * 1.7, mid + Vector3.UP * 1.2, 1.4, 46.0)
	if not await act.talk(t, [said[0]], {"no_camera": true}):
		return
	player.in_conversation = true
	odran.body.play_once("Fist_Raise", 0.15, 1.0)
	act.sound("binding_order", player.global_position, 2.0)
	var ring := OathPowers.circle(act, player.oath._under(player.global_position), 2.0, "order_seal", Odran.IRON, act.data, 7)
	var m := ring.material_override as ShaderMaterial
	var tw := ring.create_tween()
	tw.tween_method(func(k: float) -> void:
		m.set_shader_parameter("grow", clampf(k * 3.0, 0.0, 1.0))
		m.set_shader_parameter("turn", k * 2.0)
		m.set_shader_parameter("fade", clampf((1.0 - k) * 2.2, 0.0, 1.0))
		ring.scale = Vector3.ONE * (0.62 + 0.38 * absf(1.0 - k * 2.0)), 0.0, 1.0, 2.6)
	tw.tween_callback(ring.queue_free)
	if not await act.wait(t, 1.9):
		return
	act.sound("oath_break", player.global_position, -2.0)
	if not await act.talk(t, said.slice(1), {"no_camera": true}):
		return
	player.in_conversation = true
	await act.hud.fade(true, 0.5)
	if not act.on(t):
		act.hud.fade(false, 0.2)
		return
	if is_instance_valid(odran):
		odran.queue_free()
	odran = null
	for s in men:
		if is_instance_valid(s) and s.state != "gone":
			s.queue_free()
	men.clear()
	act.hide_person("odran", false)
	act.state.set_flag("odran_beaten")
	var sat := post("court_odran")
	act.move_person("odran", sat)
	act.move_person("maelis", post("court_maelis"))
	act.move_person("marr", post("court_marr"))
	player.global_position = hall(0.4, -0.55, 17.4)
	player.body.rotation.y = act.ways.hall_yaw(0.2, -1)
	player.yaw = act.ways.hall_yaw(0.2, -1) + PI
	player.body.set_sword_drawn(false)
	_keep_crown(true)
	act.cam.shot(hall(3.6, 0.35, 17.6), hall(1.2, 0.35, 13.4), 0.0, 40.0)
	await get_tree().create_timer(0.5).timeout
	await act.hud.fade(false, 0.8)
	if not act.on(t):
		return
	var sits: Array = act.lines("odran_sits")
	if not await act.talk(t, [sits[0]], {"no_camera": true}):
		return
	if not await act.talk(t, sits.slice(1)):
		return
	act.cam.done(1.0)
	player.in_conversation = false
	stage = ""
	_keep_indoors(false)


# ---------- The stone and the crown ----------

func _keep_crown(near_: bool) -> void:
	var beaten: bool = act.state.has_flag("odran_beaten")
	var wanted := near_ and beaten and not act.state.has_flag("crown_settled")
	if not wanted:
		if _crown:
			_crown.queue_free()
			_crown = null
		return
	if _crown == null:
		_crown = Node3D.new()
		act.add_child(_crown)
		_crown.global_position = hall(0.55, -0.265, 13.95)
		var c := (load("res://assets/weapons/iron_crown.glb") as PackedScene).instantiate() as Node3D
		for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = WeaponModels.own("res://assets/weapons/iron_crown", 0.55)
			(mi.material_override as StandardMaterial3D).metallic = 0.7
		_crown.add_child(c)
		c.rotation = Vector3(0.42, 0.5, 0.05)
		_crown_ask = Interactable.new("Take up the iron crown", 2.0, func(_i: Interactable) -> void: act.play("choice", _decide))
		_crown.add_child(_crown_ask)
		_stone_ask = Interactable.new("Take back the Law", 2.4, func(_i: Interactable) -> void: act.play("law", _take_law))
		_crown.add_child(_stone_ask)
		_stone_ask.global_position = hall(1.5, 0.2, 14.4)
	_crown_ask.enabled = act.at_step("who_wears_it", ["hear"])
	_stone_ask.enabled = act.at_step("the_iron_crown", ["stone"])
	var v := act.who("odran")
	if v and v.body.skeleton:
		var on_head := v.body.costume_part("crown")
		if on_head:
			on_head.visible = false
		var on_arm := v.body.costume_part("stone")
		if on_arm:
			on_arm.visible = not act.state.has_flag("law_taken")


func _take_law(t: int) -> void:
	var player := act.player
	player.body.play_once("PickUp_Table", 0.1, 0.8)
	act.sound("oath_bind", player.global_position, 0.0)
	if player.fx:
		player.fx.ring(hall(1.4, 0.4, 14.2), 1.8, Color(ActOne.GOLD, 0.9))
	if not await act.talk(t, act.lines("law")):
		return
	Skills.grant(act.state, "o_binding")
	act.state.oath_power = "binding_law"
	act.state.changed.emit()
	act.state.set_flag("law_taken")
	act.hud.show_banner("Binding Law", "Hold the mark's button to change what it says" if act.story.touch else "I changes the power, O speaks it")


# ---------- Who wears it ----------

## You have it in your hand, and everybody is looking at you.
func _decide(t: int) -> void:
	var promised: bool = str(act.state.flags.get("maelis_promise", "")) == "given"
	var ways_ := []
	if promised:
		ways_.append(["asked", "Ask Maelis if she will wear it."])
		ways_.append(["broken", "Put it on Maelis's head."])
	else:
		ways_.append(["asked", "Ask Maelis if she will wear it."])
		ways_.append(["plain", "Give it to Maelis."])
	ways_.append(["odran", "Let Lord Odran swear on the stone, and keep the west."])
	ways_.append(["council", "Nobody wears it. Four towns, one table."])
	ways_.append(["", "Not yet."])
	var i := await act.ask(t, act.lines("crown_choose"), ways_.map(func(e: Array) -> String: return e[1]))
	if i < 0 or ways_[i][0] == "":
		return
	var how: String = ways_[i][0]
	var who := "maelis" if how in ["asked", "broken", "plain"] else how
	act.state.flags["crown_how"] = how
	act.weigh("crown", {"asked": 2, "plain": 1, "broken": 0, "council": 1, "odran": 0 if act.state.has_flag("odran_heard") else -1}[how])
	if how == "odran":
		act.stage("odran", hall(1.0, -0.6, 16.0), act.ways.hall_yaw(-0.3, 1), "Kneel_Pray", 1.2)
		if not await act.wait(t, 2.0):
			return
	elif who == "maelis":
		act.stage("maelis", hall(-1.2, -0.6, 16.2), act.ways.hall_yaw(0.7, 0.4), "Idle", 1.6)
		if not await act.wait(t, 1.2):
			return
	var said := "crown_maelis_" + how if who == "maelis" else "crown_" + who
	if how == "asked" and not promised:
		said = "crown_maelis_asked_anyway"
	if not await act.talk(t, act.lines(said)):
		return
	act.state.flags["crown"] = who
	act.state.set_flag("crown_settled")
	act.sound("oath_edict", hall(0, 1, 15), 0.0, 90.0)
	await act.hud.fade(true, 0.7)
	if not act.on(t):
		act.hud.fade(false, 0.2)
		return
	_hang_banners(true)
	_keep_crown(true)
	act.borrow("vc_maid", post("door"))
	act.move_person("vc_maid", post("door"))
	await get_tree().create_timer(0.7).timeout
	await act.hud.fade(false, 0.9)
	act.hud.show_banner(cfg.settled[who][0], cfg.settled[who][1])
	act.quests.nudge()


# ---------- What it looks like afterwards ----------

## A long banner on a pole of its own, or (pole = false) only the cloth, hung by its top edge.
func flag(under: Node3D, at: Vector3, yaw: float, whose: String, pole := true, size := Vector2(1.05, 2.1)) -> void:
	var n := Node3D.new()
	under.add_child(n)
	n.global_position = at
	n.rotation.y = yaw
	var top := 3.9 if pole else 0.0
	if pole:
		var wood := Structures.wood(Color(0.40, 0.30, 0.22))
		Structures.cyl(n, 0.035, 0.05, 4.3, Vector3(0, 2.05, -0.06), wood, Vector3.ZERO, false, 8)
		Structures.cyl(n, 0.022, 0.022, size.x + 0.16, Vector3(0, top + 0.03, 0.0), wood, Vector3(0, 0, PI * 0.5), false, 6)
		Structures.collider(n, Vector3(0.2, 3.0, 0.2), Vector3(0, 1.5, -0.06))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 6
	var ny := 10
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			st.set_uv(Vector2(u, v))
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3((u - 0.5) * size.x, top - v * size.y, 0.03 + 0.025 * sin(u * 9.0) * v))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _cloth(whose)
	mi.visibility_range_end = 260.0
	n.add_child(mi)


static var _cloths := {}

static func _cloth(whose: String) -> ShaderMaterial:
	if not _cloths.has(whose):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/spatial_torn_cloth.gdshader")
		m.set_shader_parameter("weave", load("res://assets/sites/crowns/canvas.png"))
		m.set_shader_parameter("threads", Vector2(8, 15))
		m.set_shader_parameter("sway", 0.12)
		m.set_shader_parameter("picture", load(BANNER % whose))
		m.set_shader_parameter("has_picture", true)
		_cloths[whose] = m
	return _cloths[whose]


## His colours on the house and at the gate; whoever has the west now, afterwards.
func _hang_banners(near_: bool) -> void:
	var whose: String = {"maelis": "caldor", "council": "council"}.get(ruler(act.state), "valcourt")
	if _banners and (not near_ or whose != _whose):
		_banners.queue_free()
		_banners = null
	if not near_ or _banners:
		return
	_whose = whose
	_banners = Node3D.new()
	add_child(_banners)
	var out := act.ways.hall_yaw(0, 1)
	for x: float in [-3.8, 3.8]:
		flag(_banners, hall(x, 4.85, 12.95), out, whose, false, Vector2(1.45, 2.9))
	for x: float in [-28.2, 28.2]:
		flag(_banners, hall(x, 9.3, 9.95), out, whose, false, Vector2(2.0, 4.0))
	for x: float in [-6.2, 6.2]:
		flag(_banners, hall(x, -0.6, 57.0), out, whose)


## The Audience Chamber, once there are four chairs in it.
func _keep_council(near_: bool) -> void:
	var want := near_ and act.done("who_wears_it") and ruler(act.state) == "council" and act.ways.palace().furnished
	if want == (_table != null):
		return
	if not want:
		for v in _seats:
			if is_instance_valid(v):
				act.story.remove_villager(v.id)
		_seats.clear()
		_table.queue_free()
		_table = null
		return
	_table = Node3D.new()
	add_child(_table)
	_table.global_position = hall(27.8, 0.06, 0.0)
	_table.rotation.y = act.ways.hall_yaw(0, 1)
	var wood := Structures.wood(Color(0.46, 0.34, 0.24))
	Furniture.table(_table, Vector3.ZERO, 0.0, wood, 0)
	var spots := [Vector3(0, 0, 1.25), Vector3(0, 0, -1.25), Vector3(1.35, 0, 0), Vector3(-1.35, 0, 0)]
	for i in 4:
		var s: Vector3 = spots[i]
		Furniture.chair(_table, s, atan2(-s.x, -s.z), wood)
	var list: Array = cfg.council
	for i in list.size():
		var e: Dictionary = list[i]
		var at := _table.to_global(spots[i])
		var look := _table.global_transform.basis * -(spots[i] as Vector3)
		var v := act.story.spawn_villager({"id": "council_%d" % i, "name": e.name, "home": [at.x, at.z], "role": "story", "mode": "sit", "keep": true, "face": rad_to_deg(atan2(look.x, look.z)), "outfit": e.outfit, "lines": {"default": e.lines}}, 640 + i)
		_seats.append(v)
