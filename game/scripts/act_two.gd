class_name ActTwo
extends ActStage
## Act 2, "Honour": six quests in the Eastern Isles, from nineteen letters that came back to the empty line in the Kasumi
## book (tools/content/act2_honour.py). The people in it, where they are at each step, and the scenes between the steps.
## Lines, places and numbers: data/act_two.json. Design: design/narrative/act-2-honour.md.
##
## The longer things have scripts of their own: CrowRoosts (four nests, four letters), LionGate (First and Last), Ronin
## (Kaizen on the road with you), RoninDuel (Kaizen before that) and Nightfall (Kage).
##
## Whose name goes in the book is yours to say, and it shows: who lives where, prices (price()), how safe the eastern
## roads are (roads()), and whether there is a village on the map.

static var instance: ActTwo

## Two ground plans: where each lies in the world, and how it is turned.
const PLAN := {"hk": [Vector2(-452.55, 452.55), -0.7853982], "ts": [Vector2(-834.39, 834.39), 2.35619449]}
const BOOK := "res://assets/sites/east/kasumi_book"
const PALE := Color(0.90, 0.94, 1.0)

var roosts: CrowRoosts
var night: Nightfall
var duel: RoninDuel
var _pool: ShadowPool
var _apes: Array = []
var _apes_up := false
var _waits: Interactable              # "Wait for dusk", "Wait for midnight"
var _table: Node3D
var _brush: Interactable
var _sweep_t := 0.0
var _sweep_i := 0
var _saver: Callable
var _held := false                    # the clock, by us
var _duel_hour := INF
var _kaizen_here := false


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node) -> void:
	begin(w, "res://data/act_two.json")
	roosts = CrowRoosts.new()
	add_child(roosts)
	roosts.setup(self)
	roosts.taken.connect(_scrap_taken)
	night = Nightfall.new()
	add_child(night)
	night.setup(self)
	var r := Ronin.new()
	add_child(r)
	r.begin(w)
	if LionGate.instance:
		LionGate.instance.over.connect(_lions_over)
		LionGate.instance.turned.connect(func(how: String) -> void:
			if how == "you":
				bark("lion_rule"))
	_waits = Interactable.new("Wait for dusk", 3.2, func(_i: Interactable) -> void: _wait_here())
	add_child(_waits)
	_waits.enabled = false


# ---------- Two ground plans ----------

## A place on one of the plans, standing on the ground there.
func on_plan(plan: String, x: float, z: float) -> Vector3:
	var o: Vector2 = PLAN[plan][0]
	var a: float = PLAN[plan][1]
	return ground(o.x + x * cos(a) + z * sin(a), o.y - x * sin(a) + z * cos(a))


## In Hanakawa.
func out(x: float, z: float) -> Vector3:
	return on_plan("hk", x, z)


## Which way that is: 0 looks along the plan's own z.
func facing(plan: String, degrees: float) -> float:
	return deg_to_rad(degrees) + float(PLAN[plan][1])


## A place in the world on Hanakawa's plan.
func in_town(at: Vector3) -> Vector3:
	var o: Vector2 = PLAN.hk[0]
	return Vector3(at.x - o.x, at.y, at.z - o.y).rotated(Vector3.UP, -float(PLAN.hk[1]))


func _place_of(e: Variant) -> Dictionary:
	if e is Array and e[0] is String:
		return {"at": on_plan(e[0], e[1], e[2]), "yaw": facing(e[0], e[3]), "anim": str(e[4])}
	return super(e)


func _spot_named(what: String) -> Dictionary:
	match what:
		"sweeping":            # along the front of the tea house, and back
			var z: float = [-26.6, -28.2, -33.0, -31.4][_sweep_i % 4]
			return {"at": out(-6.7, z), "yaw": facing("hk", [115.0, 60.0, 80.0, 130.0][_sweep_i % 4]), "anim": "Sweep"}
		"road":
			return {"at": on_plan("ts", 0.6, 436.0), "yaw": facing("ts", 0.0), "anim": "Idle"}
		"road_side":
			return {"at": on_plan("ts", 4.2, 437.5), "yaw": facing("ts", -35.0), "anim": "Idle"}
		"road_aldric":
			return {"at": on_plan("ts", -5.0, 447.0), "yaw": facing("ts", 40.0), "anim": "Staff_Idle"}
		"square_aldric":
			return {"at": out(-17.4, -52.6), "yaw": facing("hk", 110.0), "anim": "Staff_Idle"}
		"keep_top":
			return _keep_spot(-1.9, 0.9, 35.0, "Hands_Behind")
		"keep_shiori":
			return _keep_spot(0.6, 2.4, -150.0, "Idle")
	return {}


## The room at the top of Kasumi Keep (its own frame: the stair comes up on the right).
func _keep_spot(x: float, z: float, degrees: float, anim: String) -> Dictionary:
	var town: Hanakawa = world.expansion.hanakawa
	if town == null:
		return {}
	var y := Hanakawa.BASE_H + float(Hanakawa.STOREYS[0][1]) + float(Hanakawa.STOREYS[1][1]) + 0.06
	return {"at": town.to_global(town._k(x, y, z)), "yaw": facing("hk", 180.0 + degrees), "anim": anim, "floor": true}


func _named_place(what: String) -> Vector3:
	match what:
		"hanakawa":
			return out(0.0, -8.0)
		"square":
			return out(0.0, -56.0)
		"road":
			for z: float in [430.0, 330.0, 230.0, 130.0, 60.0]:
				if near(on_plan("ts", 0.0, z), 60.0):
					return on_plan("ts", 0.0, z)
		"temple":
			return LionGate.instance.middle if LionGate.instance else Vector3.INF
	return Vector3.INF


# ---------- What the choice does ----------

## Whose name is in the book: "terukage", "kaizen", "tsukimi", or "" while the line is empty.
static func written(state: GameState) -> String:
	return str(state.flags.get("honour", "")) if state else ""


static func in_east(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_to(PLAN.hk[0]) < 420.0 or Vector2(at.x, at.z).distance_to(PLAN.ts[0]) < 460.0


## What Hanakawa's shops ask (1 = as always): dearer while Shiori holds the town alone, cheaper from a grateful clan.
static func price(state: GameState, town := "") -> float:
	return {"terukage": 1.12, "kaizen": 0.88}.get(written(state), 1.0) if town == "hanakawa" else 1.0


## How often somebody is robbed on the eastern roads.
static func roads(state: GameState, at: Vector3) -> float:
	return {"terukage": 0.5, "kaizen": 0.35, "tsukimi": 1.7}.get(written(state), 1.0) if in_east(at) else 1.0


## What two neighbours say to each other about all this.
static func gossip(at: Vector3) -> Array:
	if instance == null or instance.state == null or Vector2(at.x, at.z).distance_to(PLAN.hk[0]) > 160.0:
		return []
	var w := written(instance.state)
	if w == "" and not (instance.quests.is_active("no_such_person") or instance.done("no_such_person")):
		return []
	return (instance.cfg.gossip.get(w if w != "" else "before", []) as Array).duplicate()


## Those whose names are not to be had just now.
func gone() -> Array:
	return cfg.gone if state.has_flag("ume_taken") and written(state) == "" else []


# ---------- Every frame ----------

func _run(delta: float) -> void:
	_sweep_t -= delta
	if _sweep_t <= 0.0:
		_sweep_t = 11.0
		_sweep_i += 1


func _beat() -> void:
	_keep_gone()
	_no_shadow()
	if _turns_up(Companion.instance, cfg.with_elara, 70.0) and not state.has_flag("elara_came_east"):
		state.set_flag("elara_came_east")
		var pool: Array = lines("elara_comes")
		get_tree().create_timer(2.0, false).timeout.connect(func() -> void:
			if scene == "" and not story.in_dialogue():
				call_out(pool[rng.randi() % pool.size()]))
	if state.has_flag("ronin"):
		_turns_up(Ronin.ronin, cfg.kaizen_near, 70.0)
	_lamps_of_hisato()
	_up_there_with_you()
	_pass()
	_keep_book()
	_keep_clock()
	_waiting()
	if LionGate.instance:
		LionGate.instance.awake = state.has_flag("lions_greeted") and not state.has_flag("lions_free")
	var v := Tsukimi_here()
	if v:
		v.remembered = 1.0 if written(state) in ["tsukimi", "terukage"] else 0.62
		v.floating = Tsukimi.LANTERNS if written(state) == "tsukimi" else 14
	_cues()


func Tsukimi_here() -> Tsukimi:
	return world.expansion.tsukimi if world.expansion else null


## Which scene your being here begins.
func _cues() -> void:
	if not ready_for_scene():
		return
	if at_step("no_such_person", ["isolde"]) and cast.has("isolde") and near(who("isolde").global_position, 6.0) and Companion.with_you():
		play("isolde", _isolde)
	elif at_step("straw_hat", ["dusk"]) and in_hours(cfg.duel.hours) and cast.has("kaizen") and near(who("kaizen").global_position, 7.5):
		play("ronin", _the_ronin)
	elif at_step("straw_hat", ["duel"]) and near(out(0.0, -3.0), 13.0):
		play("duel", _again)
	elif at_step("off_the_map", ["over"]) and near(on_plan("ts", -3.0, 127.0), 11.0):
		play("pass", _over_the_pass)
	elif at_step("off_the_map", ["scraps", "read"]) and state.has_flag("scraps_all") and not state.has_flag("scraps_told") and player.since_damage > 3.0:
		play("scraps", _all_four)
	elif at_step("first_and_last", ["stair"]) and LionGate.instance and near(LionGate.instance.middle, 13.0):
		play("lions", _the_lions)
	elif at_step("first_and_last", ["step"]) and LionGate.instance and near(LionGate.instance.middle, 8.5):
		play("phantom", _phantom)
	elif at_step("nightfall", ["midnight"]) and near(out(0.0, -56.0), 13.0) and in_hours([23.5, 4.5]):
		play("nightfall", _nightfall)
	elif at_step("nightfall", ["kage"]) and near(out(0.0, -56.0), 13.0) and in_hours([22.5, 4.5]):
		play("nightfall", _nightfall)
	elif at_step("one_line", ["isolde"]) and cast.has("isolde") and near(who("isolde").global_position, 6.5) and Companion.with_you():
		play("isolde_home", _isolde_home)


func _on_event(what: String) -> void:
	match what:
		"kettle", "plate":
			if player.fx:
				player.fx.ring(player.global_position + Vector3.UP * 1.1, 1.4, Color(PALE, 0.8))
			sound("oath_turn", player.global_position, -10.0, 30.0, 1.3)
		"kaizen_joins":
			_kaizen_joins()
		"guard_steps_aside":
			get_tree().create_timer(1.6, false).timeout.connect(func() -> void:
				if scene == "" and not story.in_dialogue():
					call_out(lines("guard_aside")[0]))
		"act_two_ends":
			_the_end()


func _the_end() -> void:
	await get_tree().create_timer(1.2, false).timeout
	hud.show_banner("The end of Act Two", "South. The desert road.")
	await get_tree().create_timer(6.0, false).timeout
	hud.toast("The story goes on in a later version. Until then the east is yours to wander.", "quest")


func bar() -> Array:
	if duel and is_instance_valid(duel) and duel.state != "spent":
		return ["The ronin", clampf((duel.health - duel.low) / (duel.max_health - duel.low), 0.0, 1.0)]
	return night.bar() if night else []


func _clear_set() -> void:
	if _saver.is_valid():
		player.saver = _saver
		_saver = Callable()
	if duel and is_instance_valid(duel):
		duel.queue_free()
	duel = null
	hide_person("kaizen", false)
	if _pool and is_instance_valid(_pool):
		_pool.queue_free()
	_pool = null
	_ume_lamp(false)
	if LionGate.instance:
		LionGate.instance._lesson_over()
	if cast.has("kage") and _post_for("kage").is_empty():
		_let_go("kage")
	if night:
		night.clear()


func _forget() -> void:
	for a in _apes:
		if is_instance_valid(a):
			a.queue_free()
	_apes.clear()
	_apes_up = false
	if _table and is_instance_valid(_table):
		_table.queue_free()
	_table = null
	_brush = null


## What they say when no quest has the word.
func _small_talk(id: String) -> Dictionary:
	match id:
		"scholar":
			return {"lines": lines("aldric_square" if at_step("nightfall", ["shiori", "hisato"]) else "aldric_road")}
		"kaizen":
			if str(state.flags.get("ronin", "")) == "waits":
				return {"lines": ["The tea's still hot."], "choices": ["Come with me.", "Finish it. I only wanted to see you."],
					"on_choice": func(i: int) -> Dictionary:
						if i == 0:
							get_tree().create_timer(0.1).timeout.connect(_kaizen_joins)
						return {}}
	return {}


## The broom in the hands of the one who sweeps.
func _dress(id: String, b: ExplorerBody) -> void:
	if id != "isolde":
		return
	var with := done("one_line") == false and not state.has_flag("isolde_home")
	b.hold("broom" if with else "")


# ---------- Small things that stay as they are until something changes ----------

## Whoever he has taken isn't there, and nobody misses them.
func _keep_gone() -> void:
	var away := gone()
	for id: String in cfg.gone:
		var v: Villager = story.by_id.get(id)
		if v and id in away and not v.hiding:
			v.set_hiding(true)
		elif v and not id in away and v.has_meta("taken") and v.hiding:
			v.remove_meta("taken")
			v.set_hiding(false)
		if v and id in away:
			v.set_meta("taken", true)


## Something is not right with old Aldric, and nobody mentions it: at night he throws no shadow.
func _no_shadow() -> void:
	var v := who("scholar")
	if v == null or v.body == null or v.body.is_asleep():
		return
	var dark: bool = world.sky.night > 0.35
	if bool(v.body.get_meta("shadowless", false)) == dark:
		return
	v.body.set_meta("shadowless", dark)
	for mi: GeometryInstance3D in v.body.find_children("*", "GeometryInstance3D", true, false):
		if dark:
			mi.set_meta("shade", mi.cast_shadow)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.has_meta("shade"):
			mi.cast_shadow = mi.get_meta("shade")


var _hundred: Node3D
var _in_his_room := false

## A hundred lamps in the room at the top of the keep, for a man who is afraid of the corners.
func _lamps_of_hisato() -> void:
	var town: Hanakawa = world.expansion.hanakawa
	if town == null:
		return
	var wanted: bool = town.keep_furnished and near_far(town.to_global(town._k(0, 0, 0)), 60.0) and written(state) == ""
	if not wanted:
		if _hundred and is_instance_valid(_hundred):
			_hundred.queue_free()
			_hundred = null
		return
	if _hundred:
		return
	_hundred = Node3D.new()
	add_child(_hundred)
	var spots: Array[Transform3D] = []
	var g := RandomNumberGenerator.new()
	g.seed = 100
	var y := Hanakawa.BASE_H + float(Hanakawa.STOREYS[0][1]) + float(Hanakawa.STOREYS[1][1]) + 0.06
	# Half of them on two shelves at the height of his chest, along the walls behind him.
	var room := Node3D.new()
	_hundred.add_child(room)
	room.global_transform = town.global_transform * town._kx * Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	var wall := float(Hanakawa.STOREYS[2][0]) * 0.5 - Hanakawa.KT
	for side in 2:
		var long := 2.0 * wall - 0.5
		var mid := Vector3(-0.1, 1.06, -wall + 0.11) if side == 0 else Vector3(-wall + 0.11, 1.06, -0.1)
		Structures.box(room, Vector3(long, 0.035, 0.2) if side == 0 else Vector3(0.2, 0.035, long), mid, Structures.wood(Color(0.30, 0.19, 0.12)))
		for i in 25:
			var along := (float(i) + 0.5 + g.randf_range(-0.3, 0.3)) / 25.0 * long - long * 0.5 - 0.1
			var s := Vector3(along, y + 1.08, mid.z + g.randf_range(-0.04, 0.04)) if side == 0 else Vector3(mid.x + g.randf_range(-0.04, 0.04), y + 1.08, along)
			spots.append(Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3.ONE * g.randf_range(0.9, 1.35)), town.to_global(town._k(s.x, s.y, s.z))))
	while spots.size() < 100:
		var a := g.randf() * TAU
		var edge := 3.35 - absf(g.randfn(0.0, 0.28))
		var p := Vector2(cos(a), sin(a))
		p *= edge / maxf(absf(p.x), absf(p.y))
		if p.x > 1.6 and p.y > -0.8:       # (the stair)
			continue
		spots.append(Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3.ONE * g.randf_range(0.8, 1.25)), town.to_global(town._k(p.x, y, p.y))))
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var c := CylinderMesh.new()
		c.radial_segments = 6
		c.rings = 1
		c.top_radius = 0.045 if part == 0 else 0.012
		c.bottom_radius = 0.055 if part == 0 else 0.022
		c.height = 0.05 if part == 0 else 0.07
		mm.mesh = c
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i].translated_local(Vector3(0, 0.025 if part == 0 else 0.085, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.47, 0.36) if part == 0 else Color(1.0, 0.8, 0.45)
		if part == 1:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.70, 0.32)
			m.emission_energy_multiplier = 3.0
		mi.material_override = m
		_hundred.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.74, 0.42)
	l.omni_range = 8.0
	l.light_energy = 1.7
	l.shadow_enabled = false
	_hundred.add_child(l)
	l.global_position = town.to_global(town._k(0, y + 0.9, 0))


## The two who are with you come up to his room too, and each finds a place to stand in it.
func _up_there_with_you() -> void:
	var there: bool = at_step("nightfall", ["hisato"]) and cast.has("hisato") and near(who("hisato").global_position, 7.0) \
		and absf(player.global_position.y - who("hisato").global_position.y) < 1.5
	if there == _in_his_room:
		return
	_in_his_room = there
	for e: Array in [[Ronin.ronin, _keep_spot(-0.5, -1.3, -40.0, "Arms_Folded")], [Companion.instance, _keep_spot(1.1, 0.0, -75.0, "Idle")]]:
		var c: Companion = e[0]
		if c == null or not c.on:
			continue
		if not there:
			c.let_go()
			continue
		if c.v.global_position.distance_to(e[1].at) > 2.5:
			c.v.global_position = e[1].at
			c.v.rotation.y = e[1].yaw
		c.stand(e[1].at, e[1].yaw, e[1].anim)


## (near() asks for the same height)
func near_far(at: Vector3, r: float) -> bool:
	return player.global_position.distance_to(at) < r


## The clock waits: at midnight until it is over, and at first light until something is written.
func _keep_clock() -> void:
	var on_square := near(out(0.0, -56.0), 90.0)
	var at := INF
	if scene in ["ronin", "duel"]:          # it stays the hour it was when he came: nobody fights well in the dark
		if _duel_hour == INF:
			_duel_hour = world.sky.time_of_day
		at = _duel_hour
	else:
		_duel_hour = INF
	if on_square and scene == "nightfall":
		at = 23.95
	elif on_square and at_step("one_line", ["hear"]):
		at = float(cfg.fight.morning) + 0.15
	if at != INF:
		world.sky.hold_at = at
		_held = true
	elif _held:
		_held = false
		world.sky.hold_at = INF


## Is there something here to wait for?
func _waiting() -> void:
	var at := Vector3.INF
	if at_step("straw_hat", ["dusk"]) and not in_hours(cfg.duel.hours):
		at = out(5.4, -4.4)
		_waits.label = "Wait for dusk"
	elif at_step("nightfall", ["midnight", "kage"]) and not in_hours([23.5, 4.5]):
		at = out(0.0, -57.0)
		_waits.label = "Wait for midnight"
	_waits.enabled = at != Vector3.INF and scene == ""
	if at != Vector3.INF:
		_waits.global_position = at + Vector3.UP


func _wait_here() -> void:
	if not ready_for_scene():
		return
	var dusk := at_step("straw_hat", ["dusk"])
	play("wait", func(t: int) -> void:
		var i := await ask(t, lines("dusk_day" if dusk else "midnight_wait"), ["Wait here.", "Not yet."])
		if i != 0:
			return
		await sit_until(float(cfg.duel.dusk) if dusk else float(cfg.fight.midnight), "Dusk" if dusk else "Midnight"))


# ---------- 1. No Such Person ----------

func _isolde(t: int) -> void:
	var her := who("isolde")
	var way := ((player.global_position - her.global_position) * Vector3(1, 0, 1)).normalized()
	var at := her.global_position
	stage("isolde", at, atan2(way.x, way.z), "Idle")
	stage("elara", at + way * 1.35, atan2(-way.x, -way.z), "Idle")
	player.body.set_sword_drawn(false)
	player.in_conversation = true
	if not await until(t, func() -> bool: return Companion.instance.v.global_position.distance_to(at + way * 1.35) < 0.8, 5.0):
		return
	if not await talk(t, lines("isolde")):
		return
	stage("isolde", at, facing("hk", 80.0), "Sweep")
	if not await wait(t, 1.4):
		return
	var p := player.global_position
	stage("elara", Companion.instance.v.global_position, yaw_to(Companion.instance.v.global_position, p), "Idle")
	if not await talk(t, lines("isolde_after")):
		return
	state.set_flag("isolde_found")


# ---------- 2. The Man in the Straw Hat ----------

func _the_ronin(t: int) -> void:
	player.body.set_sword_drawn(false)
	stage("elara", player.global_position + Vector3(0.9, 0, 0.9), yaw_to(player.global_position, who("kaizen").global_position), "Idle")
	if not await talk(t, lines("ronin")):
		return
	state.set_flag("ronin_met")
	stage("kaizen", out(2.6, -3.2), yaw_to(out(2.6, -3.2), player.global_position), "Sword_Idle", 1.9)
	if not await wait(t, 1.5):
		return
	await _the_duel(t)


## You have been here before.
func _again(t: int) -> void:
	if not in_hours(cfg.duel.hours):
		player.in_conversation = true
		await sit_until(float(cfg.duel.dusk), "Dusk")
		if not on(t):
			return
		player.in_conversation = false
	if not await until(t, func() -> bool: return cast.has("kaizen"), 6.0) or not cast.has("kaizen"):
		return
	if not await talk(t, lines("ronin_again")):
		return
	await _the_duel(t)


func _the_duel(t: int) -> void:
	night._keep_indoors(true)      # (swords out, doors shut)
	var v := who("kaizen")
	var at := v.global_position if v else out(2.6, -3.2)
	duel = RoninDuel.new()
	duel.setup("kaizen", player, at + Vector3.UP * 0.05, yaw_to(at, player.global_position), 5)
	duel.low = duel.max_health * float(cfg.duel.until)
	add_child(duel)
	duel.post = out(0.0, -3.0)
	duel.state = "fight"
	duel._think = 1.0
	duel.noise.connect(_his_noise.bind(duel))
	hide_person("kaizen", true)
	if Companion.with_you():
		Companion.instance.let_go()
	var over := [false]
	duel.spent.connect(func() -> void: over[0] = true, CONNECT_ONE_SHOT)
	# Nobody dies of this one. The blow that would have done it stops at your neck.
	var beaten := [false]
	_saver = player.saver
	player.saver = func() -> bool:
		beaten[0] = true
		return true
	var told := 6.0
	while not over[0]:
		await get_tree().process_frame
		if not on(t):
			return
		if beaten[0]:
			beaten[0] = false
			if not await _lets_you_up(t):
				return
			continue
		told -= get_process_delta_time()
		if told <= 0.0 and not hud.saying():
			told = rng.randf_range(9.0, 14.0)
			bark("duel")
		if not near(out(0.0, -3.0), 46.0):
			hud.toast("He doesn't come after you. He is where he was, across from the cloth shop.", "quest")
			cut()
			return
	player.saver = _saver
	_saver = Callable()
	await _kage_comes(t)


## He stops, and takes a step back, and waits.
func _lets_you_up(t: int) -> bool:
	player.in_conversation = true
	duel.velocity = Vector3.ZERO
	duel.strike = ""
	duel.state = "spent"
	duel._t = 2.0
	duel.body.cancel_action()
	player.body.play_once("Hit_Chest", 0.05, 0.7)
	call_out("@kaizen " + ["No. ...Breathe. Again.", "That was your neck. Again.", "Get up. You drop your guard before you swing."][rng.randi() % 3])
	if not await wait(t, 2.6):
		return false
	player.health = player.max_health * 0.75
	player.health_changed.emit(player.health, player.max_health)
	player.in_conversation = false
	duel.health = minf(duel.max_health, duel.health + duel.max_health * 0.12)
	duel.state = "fight"
	duel._think = 1.2
	return true


## His own shadow stands up.
func _kage_comes(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	# Wherever the two of you have got to: this happens in the middle of the street, a few steps from the cloth shop.
	await hud.fade(true, 0.35)
	if not on(t):
		hud.fade(false, 0.2)
		return
	var l := in_town(duel.global_position)
	var at := out(0.2, -8.6)
	var up_street := in_town(player.global_position).z < l.z
	var yaw := facing("hk", 180.0 if up_street else 0.0)
	duel.queue_free()
	duel = null
	hide_person("kaizen", false)
	move_person("kaizen", {"at": at, "yaw": yaw, "anim": "Kneel_Pray"})
	stage("kaizen", at, yaw, "Kneel_Pray")
	var way := Vector3(sin(yaw), 0, cos(yaw))
	var side := way.cross(Vector3.UP)
	var there := ground(at.x - way.x * 2.1 + side.x * 0.5, at.z - way.z * 2.1 + side.z * 0.5)
	player.velocity = Vector3.ZERO
	player.global_position = ground(at.x + way.x * 2.6 - side.x * 0.5, at.z + way.z * 2.6 - side.z * 0.5)
	player.body.rotation.y = atan2(-way.x, -way.z)
	player.yaw = player.body.rotation.y + PI
	_ume_lamp(true)
	stage("elara", ground(at.x + way.x * 3.0 - side.x * 1.7, at.z + way.z * 3.0 - side.z * 1.7), atan2(-way.x, -way.z), "Idle")
	cam.shot(at + way * 3.6 + side * 1.9 + Vector3.UP * 1.25, there + Vector3.UP * 0.95, 0.0, 42.0)
	hud.fade(false, 0.5)
	_pool = ShadowPool.make(self, at - way * 0.7, 1.3, data)
	_pool.to(1.0, 1.2)
	sound("shadow_step", there, 0.0, 60.0, 0.75)
	if not await wait(t, 1.3):
		return
	var slide := create_tween()
	slide.tween_method(func(k: float) -> void:
		if is_instance_valid(_pool):
			_pool.lie_at((at - way * 0.7).lerp(there, k)), 0.0, 1.0, 0.8)
	if not await wait(t, 1.0):
		return
	_bring("kage", {"at": there, "yaw": yaw, "anim": "Hands_Behind"})
	stage("kage", there, yaw, "Hands_Behind")
	cast["kage"].sunk = 2.0
	cast["kage"].v.body.position.y = -2.0
	var up := create_tween()
	up.tween_method(func(k: float) -> void:
		if cast.has("kage"):
			cast["kage"].sunk = 2.0 * (1.0 - k), 0.0, 1.0, 2.2).set_trans(Tween.TRANS_SINE)
	sound("shadow_step", there, 3.0, 60.0, 0.6)
	if not await wait(t, 2.3):
		return
	if not await talk(t, lines("kage_comes")):
		return
	player.in_conversation = true
	# "Ume." Across the street a lamp goes out.
	var shop := _ume_door()
	cam.shot(out(-1.5, -4.3) + Vector3.UP * 1.6, shop + Vector3.UP * 0.05, 0.0, 46.0)
	var v := who("kage")
	if v:
		v.body.play_once("Reach_Out", 0.2, 0.8)
	if not await wait(t, 1.0):
		return
	_ume_lamp(false)
	sound("lantern_out", shop, 4.0, 70.0, 0.8)
	sound("name_gone", shop, 0.0, 90.0)
	if player.fx:
		player.fx.hit(shop, Vector3.UP, "smoke", 0.3)
	state.set_flag("ume_taken")
	_keep_gone()
	if not await talk(t, [lines("kage_goes")[0]], {"no_camera": true}):
		return
	player.in_conversation = true
	cam.shot(at + way * 3.4 - side * 1.6 + Vector3.UP * 1.4, there + Vector3.UP * 1.3, 0.9, 38.0)
	if not await talk(t, [lines("kage_goes")[1]], {"no_camera": true}):
		return
	player.in_conversation = true
	var down := create_tween()
	down.tween_method(func(k: float) -> void:
		if cast.has("kage"):
			cast["kage"].sunk = 2.0 * k, 0.0, 1.0, 0.9)
	sound("shadow_step", there, 2.0, 60.0)
	if not await wait(t, 1.0):
		return
	let_go_of("kage")
	if is_instance_valid(_pool):
		_pool.to(0.0, 0.6, true)
	_pool = null
	stage("kaizen", at, yaw, "Idle")
	if not await talk(t, [lines("kage_goes")[2]]):
		return
	cam.done()
	player.in_conversation = false
	night._keep_indoors(false)
	state.set_flag("ronin_fought")


var _lamp: Node3D

## Over the door of the cloth shop.
func _ume_door() -> Vector3:
	return out(-5.75, -2.6) + Vector3.UP * 1.95


## The lamp at Umeya's door: there while he hasn't said her name yet.
func _ume_lamp(burns: bool) -> void:
	if burns:
		if _lamp and is_instance_valid(_lamp):
			return
		_lamp = Node3D.new()
		add_child(_lamp)
		_lamp.global_position = _ume_door()
		var paper := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.15
		ball.height = 0.36
		ball.radial_segments = 14
		ball.rings = 7
		paper.mesh = ball
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.82, 0.62)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.72, 0.40)
		m.emission_energy_multiplier = 2.2
		paper.material_override = m
		_lamp.add_child(paper)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 2.4
		l.omni_range = 7.0
		l.shadow_enabled = false
		l.position = Vector3(0, -0.05, 0)
		_lamp.add_child(l)
		_lamp.set_meta("light", l)
		_lamp.set_meta("paper", m)
	elif _lamp and is_instance_valid(_lamp):
		var gone_ := _lamp
		_lamp = null
		var tw := gone_.create_tween().set_parallel()
		tw.tween_property(gone_.get_meta("light"), "light_energy", 0.0, 0.5)
		tw.tween_property(gone_.get_meta("paper"), "emission_energy_multiplier", 0.0, 0.5)
		tw.chain().tween_interval(0.4)
		tw.chain().tween_property(gone_, "scale", Vector3.ONE * 0.01, 0.25)
		tw.chain().tween_callback(gone_.queue_free)


const DUEL_VOICES := {"step": ["oathless_step", -18.0], "swing": ["sword_swing_1", -3.0], "guard": ["block", -1.0], "open": ["block", 2.0], "tell": ["sword_draw", 0.0], "wind": ["wind_blade", 0.0], "slam": ["quake", 0.0]}

func _his_noise(kind: String, s: Node3D) -> void:
	if DUEL_VOICES.has(kind) and is_instance_valid(s):
		sound(DUEL_VOICES[kind][0], s.global_position + Vector3.UP * 1.3, DUEL_VOICES[kind][1], 55.0, rng.randf_range(0.94, 1.06))


## He comes with you: from here on Ronin moves him.
func _kaizen_joins() -> void:
	var p: Person = cast.get("kaizen")
	if Ronin.ronin == null or Ronin.ronin.on:
		return
	if p and is_instance_valid(p.v):
		p.v.driver = Callable()
		p.v.body.position.y = 0.0
		cast.erase("kaizen")
		Ronin.ronin.take(p.v)
	else:
		Ronin.ronin._make()
	Ronin.ronin.join()


## You have sent him to wait at the tea house: he walks there.
func has_left(v: Villager) -> void:
	var p := Person.new()
	p.id = "kaizen"
	p.v = v
	p.pace = 1.5
	p.post = _post_for("kaizen")
	v.driver = _drive.bind("kaizen")
	v.talk_hook = _small_talk.bind("kaizen")
	cast["kaizen"] = p


# ---------- 3. The Road Off the Map ----------

## What is wrong with the monkeys this year.
func _pass() -> void:
	var P: Dictionary = cfg.pass
	if not at_step("off_the_map", ["monkeys"]):
		if _apes_up and not at_step("off_the_map", ["over"]):
			_forget()
		return
	if not _apes_up:
		if not near(on_plan("ts", 0.0, 262.0), 62.0):
			return
		_apes_up = true
		var i := 0
		for e: Array in P.at:
			if world.mobile and i >= 5:
				break
			var at := on_plan("ts", e[0], e[1])
			var c: Creature = world.features.spawn_creature(P.species, at + Vector3.UP * 0.2, "act2", P.elite)
			_apes.append(c)
			i += 1
		sound("monkey_scream", on_plan("ts", -30.0, 214.0) + Vector3.UP * 4.0, 4.0, 160.0, 0.8)
		return
	var up := _apes.filter(func(a: Variant) -> bool: return is_instance_valid(a) and a.alive())
	if _apes.size() - up.size() >= int(P.needs) or near(on_plan("ts", 0.0, 140.0), 16.0):
		for a: Creature in up:       # the rest have thought better of it
			a.frighten(player.global_position) if a.has_method("frighten") else a.queue_free()
		state.set_flag("pass_clear")
	elif not near(on_plan("ts", 0.0, 215.0), 170.0):
		_forget()


func _over_the_pass(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var here := player.global_position
	var eye := on_plan("ts", 3.4, 121.0) + Vector3.UP * 2.6
	cam.shot(eye, on_plan("ts", 6.0, -30.0) + Vector3.UP * 4.0, 2.6, 52.0, Vector3(0, 0.05, 0))
	hud.show_banner("Tsukimi", "It is on no map")
	sound("name_gone", here, -8.0, 200.0, 1.6)
	if not await wait(t, 3.2):
		return
	if not await talk(t, [lines("pass_stone")[0], lines("pass_stone")[1]], {"no_camera": true}):
		return
	cam.done(1.2)
	if not await talk(t, lines("pass_stone").slice(2)):
		return
	state.set_flag("tsukimi_seen")


func _scrap_taken(_id: String) -> void:
	var n := 0
	for i in 4:
		n += int(state.has_flag("scrap_%d" % (i + 1)))
	if n == 1:
		quests.narrate_soon([str(lines("scrap")[0]).trim_prefix("@- ")])
	if n == 4:
		state.set_flag("scraps_all")


func _all_four(t: int) -> void:
	state.set_flag("scraps_told")
	await talk(t, lines("scrap_all"))


# ---------- 4. First and Last ----------

func _the_lions(t: int) -> void:
	var g := LionGate.instance
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	cam.shot(on_plan("ts", 22.0, -100.5) + Vector3.UP * 1.5, on_plan("ts", 22.0, -86.6) + Vector3.UP * 1.9, 1.6, 50.0)
	if g.first:
		g.first.gold_to = 0.5
		g.last.gold_to = 0.3
	if not await wait(t, 1.6):
		return
	if not await talk(t, [lines("lions")[0]], {"no_camera": true}):
		return
	cam.done(1.0)
	if not await talk(t, lines("lions").slice(1)):
		return
	state.set_flag("lions_greeted")


func _lions_over() -> void:
	state.set_flag("lions_free")
	if scene != "":
		return
	play("lions_after", func(t: int) -> void:
		if not await wait(t, 2.4):
			return
		await talk(t, lines("lions_after")))


## First shows you the step he has: he jumps at you, and you are not where he thinks.
func _phantom(t: int) -> void:
	var g := LionGate.instance
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	g.come_to_you()
	var to := g.first._to if g.first else g.middle
	var way := ((to - player.global_position) * Vector3(1, 0, 1)).normalized()
	player.body.rotation.y = atan2(way.x, way.z)
	player.yaw = player.body.rotation.y + PI
	var side := way.cross(Vector3.UP)
	cam.shot(player.global_position + way * 1.2 + side * 4.4 + Vector3.UP * 1.5, player.global_position + way * 1.5 + Vector3.UP * 1.15, 1.2, 44.0)
	if not await wait(t, 2.1):
		return
	if not await talk(t, [lines("phantom")[0]], {"no_camera": true}):
		return
	cam.done(0.8)
	if not await talk(t, lines("phantom").slice(1)):
		return
	Skills.grant(state, "h_step", true)
	hud.show_banner("Phantom Step", "Tap the mark as he jumps" if story.touch else "Press O as he jumps")
	if not await g.lesson(func() -> bool: return on(t)):
		if on(t):
			cut()
		return
	if not await wait(t, 0.8):
		return
	if not await talk(t, lines("phantom_done")):
		return
	state.set_flag("phantom_learned")


# ---------- 5. Nightfall ----------

func _nightfall(t: int) -> void:
	var again := state.has_flag("nightfall_begun")
	state.set_flag("nightfall_begun")
	await night.night(t, again)


# ---------- 6. One Line ----------

## The clan's book on its stand, open at the empty line, with the ink ready, and the stone next to it.
func _keep_book() -> void:
	var wanted := at_step("one_line", ["hear"]) and near(out(0.0, -56.0), 90.0)
	if not wanted:
		if _table and is_instance_valid(_table):
			_table.queue_free()
		_table = null
		_brush = null
		return
	if _table == null:
		_table = Node3D.new()
		add_child(_table)
		_table.global_position = out(0.0, -56.6)
		_table.rotation.y = facing("hk", 0.0)
		_table.add_child(CrowRoosts.model(BOOK, "Book"))
		Structures.collider(_table, Vector3(0.7, 0.8, 0.6), Vector3(0, 0.4, 0))
		var ink := Structures.plain(Color(0.05, 0.05, 0.06), 0.25)
		Structures.box(_table, Vector3(0.16, 0.035, 0.10), Vector3(0.50, 0.018, 0.06), ink)
		Structures.cyl(_table, 0.007, 0.010, 0.26, Vector3(0.49, 0.045, 0.06), Structures.plain(Color(0.45, 0.30, 0.16), 0.6), Vector3(0, 0.5, PI * 0.5), false, 6)
		var stone := _white_stone()
		_table.add_child(stone)
		stone.position = Vector3(-0.52, 0.10, 0.05)
		var l := OmniLight3D.new()
		l.light_color = PALE
		l.omni_range = 4.5
		l.light_energy = 0.9
		l.shadow_enabled = false
		l.position = Vector3(-0.5, 0.55, 0.1)
		_table.add_child(l)
		_brush = Interactable.new("Take up the brush", 2.3, func(_i: Interactable) -> void: play("write", _write))
		_table.add_child(_brush)
		_brush.position = Vector3(0, 0.6, 0.5)
	_brush.enabled = scene == ""


## The Honour stone: as big as two fists, white, and a light in it that doesn't move.
func _white_stone() -> MeshInstance3D:
	var st := SurfaceTool.new()
	var s := SphereMesh.new()
	s.radius = 0.11
	s.height = 0.19
	s.radial_segments = 9
	s.rings = 5
	st.create_from(s, 0)
	st.deindex()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.94, 0.97)
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = PALE
	m.emission_energy_multiplier = 0.8
	mi.material_override = m
	mi.rotation = Vector3(0.3, 0.7, 0.2)
	return mi


## The page is open, and everybody is looking at your hand.
func _write(t: int) -> void:
	var i := await ask(t, lines("brush"), ["TERUKAGE. The man who did it.", "KAIZEN. The man who wouldn't.", "TSUKIMI. The village.", "Not yet."])
	if i < 0 or i > 2:
		return
	var what: String = ["terukage", "kaizen", "tsukimi"][i]
	player.in_conversation = true
	player.body.play_once("PickUp_Table", 0.1, 0.8)
	sound("oath_edict", out(0.0, -56.0), 0.0, 90.0, 1.2)
	if player.fx:
		player.fx.wave(out(0.0, -56.6) + Vector3.UP * 0.12, 18.0, 1.6, Color(PALE, 0.95))
	if not await wait(t, 1.2):
		return
	if what == "kaizen":           # there was never anybody sitting there
		if player.fx and who("kage"):
			for h: float in [0.3, 0.8, 1.3]:
				player.fx.hit(who("kage").global_position + Vector3.UP * h, Vector3.UP, "smoke", 0.3)
		hide_person("kage", true)
	elif what == "tsukimi":
		_doors_open()
	if not await talk(t, lines("write_" + what)):
		if not on(t) and what == "kaizen":
			hide_person("kage", false)
		return
	weigh("honour", {"terukage": 1, "kaizen": -1, "tsukimi": 1}[what])
	state.flags["honour"] = what
	state.changed.emit()
	await hud.fade(true, 0.7)
	if not on(t):
		hud.fade(false, 0.2)
		return
	world.sky.hold_at = INF
	_held = false
	world.sky.skip_to(7.3)
	Villager.hour = world.sky.time_of_day
	_keep_book()
	for id in ["kage", "natsu"]:
		let_go_of(id)
	_keep_gone()
	await get_tree().create_timer(0.8).timeout
	await hud.fade(false, 1.0)
	hud.show_banner(cfg.settled[what][0], cfg.settled[what][1])
	quests.nudge()
	# What was in the stone is on your arm now, next to the Law.
	Skills.grant(state, "h_counter", true)
	get_tree().create_timer(6.0, false).timeout.connect(func() -> void:
		if state.oath_power != "" and "h_counter" in state.skills:
			hud.toast("The stone is only a stone now. What was in it is on your arm: Perfect Counter.", "quest"))


## Everybody in the street at once, with nothing on their feet.
func _doors_open() -> void:
	var i := 0
	for v: Villager in story.villagers:
		if is_instance_valid(v) and v.id.begins_with("hk_") and not cast.has(v.id) and not v.hiding:
			var at := out(-16.0 + 3.4 * i, -46.4 - 1.6 * (i % 3))
			if not _seen(v.global_position) and not _seen(at):
				v.global_position = at
			i += 1


func _isolde_home(t: int) -> void:
	var her := who("isolde")
	var at := her.global_position
	var way := ((player.global_position - at) * Vector3(1, 0, 1)).normalized()
	stage("isolde", at, atan2(way.x, way.z), "Idle")
	stage("elara", at + way * 0.95, atan2(-way.x, -way.z), "Idle")
	player.body.set_sword_drawn(false)
	player.in_conversation = true
	if not await until(t, func() -> bool: return Companion.instance.v.global_position.distance_to(at + way * 0.95) < 0.7, 5.0):
		return
	if not await talk(t, lines("isolde_home")):
		return
	state.set_flag("isolde_home")
