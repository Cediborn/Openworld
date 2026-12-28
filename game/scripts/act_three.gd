class_name ActThree
extends ActStage
## Act 3, "Pride": six quests in the desert of Kesargarh, from a golden caravan with a tag on every camel to the question
## who pays (tools/content/act3_pride.py). The people in it, where they are at each step, and the scenes between the
## steps. Lines, places and numbers: data/act_three.json (act_three_data.py). Design: design/narrative/act-3-pride.md.
##
## The longer things have scripts of their own: Camp (who comes along), Osei and Asare on the road with you, WeighingCourt
## (scales, fires, the three hundred), Paid (Soneri's men) and MidasFight (Soneri in his gold).
##
## Who pays is yours to say, and it shows: prices (price()), how safe the desert is (roads()), who is where, and your hand.

static var instance: ActThree

## Ground plans: middle, turn, and how high a floor may be to be the ground floor there (there are floors over floors).
const PLAN := {"fort": [Vector2(635.31, 206.42), 2.82743, 12.5], "court": [Vector2(600.7, 312.94), 2.82743, 12.5], "foundry": [Vector2(633.2, 93.2), 5.96902, 12.5], "jharna": [Vector2(830.0, -165.0), 0.25, 9.0],
	"camp": [Vector2(735.0, 78.0), Camp.TURN, INF]}
## Plans whose second number grows into the building, as they were modelled (the others: as the game has them).
const INWARD := ["court", "foundry", "camp"]
## By the scales, if he stands there for good.
const RUBBED := ["His hand is warm from the sun, and already a little worn.", "For luck. That's what they say it's for.", "If he can hear you, he is counting something."]
const CARAVAN := Vector2(724.0, 298.0)
## Jagat Soneri without a coat: an old man in a patched shirt.
const PATCHED := {"model": "male", "from": "desert", "photo_face": "soneri", "hair_style": "buzzed", "skin": 2, "face": 0, "seed": 7402,
	"jacket": Color(0.52, 0.46, 0.36), "pants": Color(0.44, 0.40, 0.34), "sash": Color(0.30, 0.22, 0.16), "hair": Color(0.85, 0.48, 0.18), "accessories": [], "bareheaded": true}
const GOLD := Color(1.0, 0.72, 0.28)
const VIOLET := Color(0.62, 0.28, 1.0)

var court: WeighingCourt
var fight: MidasFight
var caravan: Node3D
var _tracks: Node3D
var _slab: Node3D
var _crate: Node3D
var _sparrow: Interactable
var _waits: Interactable
var _step_up: Interactable
var _men: Array = []
var _men_t := 0.0
var _walk_t := 14.0
var _held := false
var _bow_t := 0.0
var _hooked := false
var _rests := false           # the Bearer stays on its knees for now
## Seconds until you are asked who comes along (once nobody is talking).
var _who_comes := 0.0


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Osei, as he looks by now.
static func osei_now(s: GameState) -> Dictionary:
	return (Cast.OSEI_SCAR if s and s.has_flag("boy_met") else Cast.OSEI).duplicate(true)


func setup(w: Node) -> void:
	begin(w, "res://data/act_three.json")
	for c: Companion in [Osei.new(), Asare.new()]:
		add_child(c)
		(c as Ronin).begin(w)
	var camp := Camp.new()
	add_child(camp)
	camp.setup(w)
	fight = MidasFight.new()
	add_child(fight)
	fight.setup(self)
	_waits = Interactable.new("Wait for noon", 3.4, func(_i: Interactable) -> void: _wait_here())
	add_child(_waits)
	_waits.enabled = false
	_step_up = Interactable.new("Say who pays", 2.8, func(_i: Interactable) -> void: play("pays", _who_pays))
	add_child(_step_up)
	_step_up.enabled = false
	_sparrow = Interactable.new("Put the sparrow in the fire", 2.4, func(_i: Interactable) -> void: play("sparrow", _the_sparrow))
	add_child(_sparrow)
	_sparrow.enabled = false


# ---------- Places ----------

## A place on one of the plans, on its ground floor.
func on_plan(plan: String, x: float, y: float) -> Vector3:
	var o: Vector2 = PLAN[plan][0]
	var a: float = PLAN[plan][1]
	var z := -y if plan in INWARD else y
	var at := Vector2(o.x + x * cos(a) + z * sin(a), o.y - x * sin(a) + z * cos(a))
	return Vector3(at.x, data.height_under(at.x, at.y, float(PLAN[plan][2])), at.y)


## Which way that is. 0 looks: out of the fort's main gate; at the treasury; at the fire; along Jharna's own z.
func facing(plan: String, degrees: float) -> float:
	return deg_to_rad(degrees) + float(PLAN[plan][1]) + (PI if plan in INWARD else 0.0)


func _place_of(e: Variant) -> Dictionary:
	if e is Array and e[0] is String:
		var p := {"at": on_plan(e[0], e[1], e[2]), "yaw": facing(e[0], e[3]), "anim": str(e[4])}
		if e[0] == "camp":
			p.yaw = yaw_to(p.at, on_plan("camp", 0, 0)) + deg_to_rad(float(e[3]))
		if e[0] != "camp":
			p["floor"] = true
		return p
	return super(e)


func _spot_named(what: String) -> Dictionary:
	match what:
		"throne":
			return throne()
		"bowing":
			return {}
		"osei_first":
			return {"at": ground(733.5, 303.6), "yaw": yaw_to(Vector3(733.5, 0, 303.6), Vector3(725, 0, 298)), "anim": "Idle"}
		"asare_first":
			return {"at": ground(734.6, 301.8), "yaw": yaw_to(Vector3(734.6, 0, 301.8), Vector3(725, 0, 298)), "anim": "Arms_Folded"}
		"ila_hiding":
			return _on("fort", 4.4, -23.4, -150.0, "Idle")
		"tea_soneri":
			return _on("fort", -41.6, 33.6, 60.0, "Idle")
		"ila_sleeve":
			var p := player.global_position - Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y)) * 1.0
			var q: Dictionary = cast.ila.post if cast.has("ila") and near(on_plan("fort", -40.6, 35.0), 12.0) and cast.ila.post.get("sleeve", false) else {}
			if not q.is_empty():
				return q
			if near(on_plan("fort", -40.6, 35.0), 12.0):
				return {"at": level(p), "yaw": yaw_to(p, player.global_position), "anim": "Idle", "floor": true, "sleeve": true}
			return _on("fort", -39.2, 37.0, 0.0, "Idle")
		"furnace":
			return _on("foundry", 0.9, -0.6, -20.0, "Interact")
		"last_step":
			var s := on_plan("jharna", -6.2, 0.0)
			return {"at": s + Vector3.UP * 0.05, "yaw": facing("jharna", 90.0), "anim": "Sit_Steps", "floor": true}
		"beaten":
			return _on("court", -1.9, 3.1, 0.0, "Sit_Steps")
	return {}


func _on(plan: String, x: float, y: float, degrees: float, anim: String) -> Dictionary:
	return {"at": on_plan(plan, x, y), "yaw": facing(plan, degrees), "anim": anim, "floor": true}


## On the edge of the dais in the Rang Mahal, feet on the marble.
func throne() -> Dictionary:
	var o := on_plan("fort", 0.0, -28.4)
	var at := on_plan("fort", 0.0, -29.86)
	at.y = o.y
	return {"at": at, "yaw": facing("fort", 0.0), "anim": "Sit_Throne", "floor": true}


func _named_place(what: String) -> Vector3:
	match what:
		"jharna_road":
			for p: Vector2 in [Vector2(735, -127), Vector2(772, -152)]:
				if near(ground(p.x, p.y), 60.0):
					return ground(p.x, p.y)
			return on_plan("jharna", -21.5, -1.6) if player.global_position.distance_to(on_plan("jharna", -21.5, -1.6)) < 60.0 else Vector3.INF
		"court":
			return on_plan("court", 0, 4)
	return Vector3.INF


func site(id: String) -> BlenderSite:
	for s: BlenderSite in world.expansion.sites:
		if is_instance_valid(s) and str(s.info.site) == id:
			return s
	return null


# ---------- Words ----------

## The act's lines, with what they leave open filled in.
func lines(name: String) -> Array:
	return filled(cfg.scenes[name])


func filled(list: Array) -> Array:
	var g: Dictionary = cfg.guests
	var with := {"{coins}": str(state.coins), "{farm}": "Farmgirl" if str(state.hero.get("sex", "male")) == "female" else "Farmboy",
		"{west_bid}": str(g.west_bid[west()]), "{east_bid}": str(g.east_bid[east()])}
	return list.map(func(l: Variant) -> Variant:
		if l is Dictionary:
			return l
		var s: String = l
		for k: String in with:
			s = s.replace(k, with[k])
		return s)


## Who has the crown of the west, and whose name is in the book, as the guests have it.
func west() -> String:
	var c := str(state.flags.get("crown", "maelis"))
	return c if cfg.guests.west.has(c) else ("odran" if "odran" in c else ("council" if c in ["nobody", "council", "towns"] else "maelis"))


func east() -> String:
	var c := ActTwo.written(state)
	return c if cfg.guests.east.has(c) else "terukage"


# ---------- What the choice does ----------

## "nobody", "soneri", "you", or "" while nobody has said.
static func paid(s: GameState) -> String:
	return str(s.flags.get("pride", "")) if s else ""


static func in_desert(at: Vector3) -> bool:
	return Vector2(at.x, at.z).length() > 560.0 and absf(rad_to_deg(atan2(at.z, at.x))) < 33.0


static func price(s: GameState, town := "") -> float:
	return {"nobody": 1.22, "soneri": 0.85}.get(paid(s), 1.0) if town == "kesargarh" else 1.0


static func roads(s: GameState, at: Vector3) -> float:
	return {"nobody": 1.7, "soneri": 0.35, "you": 0.8}.get(paid(s), 1.0) if in_desert(at) else 1.0


static func gossip(at: Vector3) -> Array:
	if instance == null or instance.state == null or Vector2(at.x, at.z).distance_to(Vector2(675.5, 90.0)) > 60.0:
		return []
	var w := paid(instance.state)
	if w == "" and not (instance.quests.is_active("dont_mention") or instance.done("dont_mention")):
		return []
	return (instance.cfg.gossip.get(w if w != "" else "before", []) as Array).duplicate()


# ---------- Every frame ----------

func _run(delta: float) -> void:
	if _held and court == null:
		_held = false
		world.sky.hold_at = INF
	if at_step("eleven_silver", ["camp"]) and scene == "" and player.global_position.distance_to(on_plan("camp", 0, 0)) > 26.0:
		_walk_t -= delta
		if _walk_t <= 0.0 and not hud.saying():
			_walk_t = 17.0
			_say_one("walk")
	if _who_comes > 0.0 and scene == "" and not story.in_dialogue():
		_who_comes -= delta
		if _who_comes <= 0.0 and near(on_plan("camp", 0, 0), 14.0):
			Camp.instance.choose("", ["osei", "asare"])      # (it is their business you are going about)
	fight.tick(delta)


## One of a list of barks, by somebody who is with you.
func _say_one(kind: String) -> void:
	var pool: Array = cfg.barks[kind]
	for k in 6:
		var got := Story.pick([pool[rng.randi() % pool.size()]])
		if not got.is_empty():
			call_out(got[0])
			return


func _beat() -> void:
	_keep_court()
	_keep_caravan()
	_keep_tracks()
	_keep_bearer()
	_all_for_jharna()
	_courtiers()
	_keep_men()
	_guests_words()
	var b := bearer()
	if b:
		quests.moved["bearer_top"] = b.global_position
		quests.moved["bearer_down"] = b.spot("driver")
		quests.moved["touch_learned"] = b.spot("driver")
		quests.moved["paid_beaten"] = b.global_position
	_sparrow.enabled = at_step("dont_mention", ["sparrow"]) and scene == ""
	if _sparrow.enabled:
		_sparrow.global_position = on_plan("foundry", 2.9, 1.1) + Vector3.UP * 1.0
	_keep_clock()
	if near(on_plan("camp", 0, 0), 40.0) and state.has_flag("act3_letter") and not state.has_flag("rang_home"):
		state.set_flag("rang_home")
	_cues()


func bearer() -> Bearer:
	return world.expansion.bearer if world.expansion else null


func _cues() -> void:
	if at_step("drivers_seat", ["seat"]) and state.has_flag("bearer_down_soon") and scene == "" and not story.in_dialogue():
		play("kneels", _kneels)
		return
	if not ready_for_scene():
		return
	if at_step("eleven_silver", ["road"]) and near(ground(CARAVAN.x, CARAVAN.y), 15.0):
		play("caravan", _the_caravan)
	elif at_step("eleven_silver", ["twins"]) and cast.has("osei") and near(ground(CARAVAN.x, CARAVAN.y), 24.0):
		play("twins", _the_twins)
	elif at_step("eleven_silver", ["camp"]) and near(on_plan("camp", 0, 0), 9.0):
		play("camp", _at_the_fire)
	elif at_step("dont_mention", ["court"]) and near(on_plan("fort", 0, -18.0), 6.5):
		play("court", _the_court)
	elif at_step("dont_mention", ["tea"]) and _is_at("soneri", "tea_soneri") and near(on_plan("fort", -40.6, 35.0), 5.0):
		play("tea", _the_tea)
	elif at_step("barefoot_boy", ["rim"]) and near(on_plan("jharna", -21.5, -1.0), 5.5) and _everybody():
		play("rim", _the_rim)
	elif at_step("barefoot_boy", ["boy"]) and _is_at("boy", "last_step") and near(on_plan("jharna", -1.5, 0.0), 6.0) and _everybody():
		play("boy", _the_boy)
	elif at_step("barefoot_boy", ["camp"]) and near(on_plan("camp", 0, 0), 9.0):
		play("scar", _the_scar)
	elif at_step("drivers_seat", ["paid"]) and _men.is_empty() and state.has_flag("touch_learned"):
		_call_men()
	elif at_step("the_auction", ["guests"]) and _noon() and court and near(on_plan("court", 0, 6.0), 9.0):
		play("auction", fight.auction)
	elif at_step("the_auction", ["fight"]) and court and not fight.on and near(on_plan("court", 0, 4.0), 12.0):
		play("auction", fight.again)
	elif at_step("who_pays", ["hall"]) and court and near(on_plan("court", 0, 22.0), 6.5):
		play("hall", _the_hall)
	elif at_step("who_pays", ["letter"]) and near(on_plan("camp", 0, 0), 9.0):
		play("letter", _the_letter)


## Has somebody got to where the quests want them?
func _is_at(id: String, spot: String) -> bool:
	return cast.has(id) and is_instance_valid(cast[id].v) and ((cast[id].v.global_position - _spot_named(spot).at) * Vector3(1, 0, 1)).length() < 1.2


func _on_event(what: String) -> void:
	match what:
		"tag":
			sound("coins", player.global_position + Vector3.UP, -16.0, 14.0, 1.7)


func bar() -> Array:
	return fight.bar() if fight else []


func _clear_set() -> void:
	fight.clear()
	hide_person("soneri", false)
	hide_person("boy", false)
	if Asare.of("asare") and (Companion.of("asare") as Asare).shifted:
		(Companion.of("asare") as Asare).shift(false, true)


func _forget() -> void:
	for m in _men:
		if is_instance_valid(m):
			m.queue_free()
	_men.clear()
	for n in [caravan, _tracks, court, _slab]:
		if n and is_instance_valid(n):
			n.queue_free()
	caravan = null
	_tracks = null
	court = null
	_slab = null
	Camp.instance._build(state.has_flag("camp"))


func _small_talk(id: String) -> Dictionary:
	match id:
		"scholar":
			if at_step("the_auction", ["guests"]):
				return {"lines": ["Don't mind me. I collect moments.", "Look at him polish it. He's quite right, you know. It's exact to the coin."]}
			return {"lines": [["The desert was a sea once. I'm told. One reads such things.", "How is the arm? Warm? Good. ...Good. That is, I'm glad it isn't cold."][rng.randi() % 2]]}
		"veer":
			if paid(state) == "":
				return {"lines": ["@- Solid gold. If you put your ear to it, there is something that could be a laugh, a very long way down."]}
		"ila":
			if paid(state) == "you":
				return {"lines": ["Can I knock on it again?"]}
	return {}


func _dress(id: String, b: ExplorerBody) -> void:
	match id:
		"veer":
			if paid(state) == "":
				if not Gilded.is_gold(b) and b.current == "Sit_Throne" and not b.is_asleep() and b.anim.current_animation_position > 0.6:      # (he has sat down)
					b.anim.seek(0.4, true)
					b.set_face("open", 0.55)
					Gilded.turn(b)
			elif Gilded.is_gold(b):
				Gilded.undo(b)
		"soneri":      # what is left of him when the gold is gone
			if (state.has_flag("soneri_beaten") or scene == "down") and b.outfit.has("costume"):
				b.set_outfit(PATCHED)
			b.hold("paper" if b.current in ["Sit_Steps", "Sit_Steps_Up"] else "")


## They bow now and then, to be on the safe side.
func _courtiers() -> void:
	_bow_t -= 0.4
	if _bow_t > 0.0 or paid(state) != "" or not near(on_plan("fort", 0, -20.0), 30.0):
		return
	_bow_t = rng.randf_range(3.0, 7.0)
	var id: String = ["kg_court1", "kg_court2", "kg_diwan"][rng.randi() % 3]
	if cast.has(id) and is_instance_valid(cast[id].v) and cast[id].v.body and not cast[id].v.body.is_asleep() and not cast[id].v.talking and cast[id].speed < 0.1:
		cast[id].v.body.play_once("Bow", 0.25, 0.8)


func _guests_words() -> void:
	if not at_step("the_auction", ["guests"]):
		return
	var g: Array = quests.defs.the_auction.steps[1].goals
	g[0]["lines"] = cfg.guests.west[west()]
	g[1]["lines"] = cfg.guests.east[east()]


# ---------- What stands about ----------

func _keep_court() -> void:
	var s := site("weighing_court")
	var here: bool = s != null and Vector2(player.global_position.x - s.global_position.x, player.global_position.z - s.global_position.z).length() < (150.0 if court == null else 180.0)
	if here and court == null:
		court = WeighingCourt.make(self, s, player, world.audio, world.mobile)
		court.rubbed.connect(func() -> void:
			player.body.play_once("Reach_Out", 0.15, 1.0)
			sound("clang_gold", court.place(-1.7, 3.4, 1.0), -14.0, 14.0, 1.4)
			hud.toast(RUBBED[rng.randi() % RUBBED.size()], "quest"))
	elif not here and court:
		court.queue_free()
		court = null
	if court:
		court.fill(paid(state) == "" and Vector2(player.global_position.x - s.global_position.x, player.global_position.z - s.global_position.z).length() < 75.0)
		court.statue(paid(state) == "soneri")
	# What he sits on when it is over: a crate that the coins came in.
	var sits: bool = court != null and paid(state) == "" and (state.has_flag("soneri_beaten") or scene == "down")
	if sits != (_crate != null and is_instance_valid(_crate)):
		if sits:
			_crate = Node3D.new()
			court.add_child(_crate)
			_crate.global_position = on_plan("court", -1.9, 2.84)
			_crate.rotation.y = 0.06
			Structures.box(_crate, Vector3(0.86, 0.43, 0.52), Vector3(0, 0.215, 0), Structures.plain(Color(0.30, 0.19, 0.10), 0.92), Vector3.ZERO, true)
			for q in [-0.30, 0.30]:
				Structures.box(_crate, Vector3(0.06, 0.45, 0.54), Vector3(q, 0.215, 0), Structures.plain(Color(0.14, 0.12, 0.11), 0.7), Vector3.ZERO, false)
		else:
			_crate.queue_free()
			_crate = null
	_step_up.enabled = court != null and at_step("who_pays", ["decide"]) and scene == ""
	if _step_up.enabled:
		_step_up.global_position = court.place(0.0, 3.5, 1.0)


## Three camels, two drivers and a dog, in gold, on the road.
func _keep_caravan() -> void:
	var wanted: bool = (quests.is_active("eleven_silver") or done("eleven_silver")) and paid(state) == "" and player.global_position.distance_to(ground(CARAVAN.x, CARAVAN.y)) < 170.0
	if wanted == (caravan != null):
		return
	if not wanted:
		caravan.queue_free()
		caravan = null
		return
	caravan = Node3D.new()
	add_child(caravan)
	var gold := Gilded.material(null, {"painted": 1.0})
	for e: Array in [["stand", 725.4, 293.2, 28.0], ["look", 722.0, 297.4, 34.0], ["lie", 717.8, 305.4, 62.0]]:
		var m: Node3D = (load("res://assets/statues/camel_%s.glb" % e[0]) as PackedScene).instantiate()
		caravan.add_child(m)
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = gold
		m.global_position = ground(e[1], e[2]) - Vector3.UP * 0.02
		m.rotation.y = deg_to_rad(e[3]) + PI
		Structures.collider(m, Vector3(1.4, 1.5, 2.6) if e[0] == "lie" else Vector3(1.1, 2.2, 2.4), Vector3(0, 0.75 if e[0] == "lie" else 1.1, 0))
		_tag(m, Vector3(0.12, 1.95 if e[0] != "lie" else 1.2, -1.72))
	for e: Array in [[6, 722.6, 300.9, 120.0], [2, 727.4, 290.6, 200.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://assets/statues/paid_%d.res" % ([0, 2][int(e[0] == 2)]))
		mi.material_override = gold
		caravan.add_child(mi)
		mi.global_position = ground(e[1], e[2])
		mi.rotation.y = deg_to_rad(e[3])
		Structures.collider(mi, Vector3(0.6, 1.8, 0.6), Vector3(0, 0.9, 0))
		_tag(mi, Vector3(0.05, 1.16, 0.27))
	var dog := Asare.WolfSkin.new()
	var c: Dictionary = (world.features.species.dog as Dictionary).duplicate(true)
	dog.setup(c, 3)
	dog.remove_from_group("creatures")
	caravan.add_child(dog)
	dog.global_position = ground(719.9, 303.0) + Vector3.UP * 0.10
	dog.rotation.y = 2.4
	dog.strike("bite")
	dog.atk_t = 0.22
	dog._process(0.001)
	dog.set_process(false)
	for mi: MeshInstance3D in dog.model.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = Gilded.material(mi.mesh.surface_get_material(0))
	_tag(dog, Vector3(0.0, 0.52, -0.40))


func _tag(on_what: Node3D, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = WeighingCourt.tag_mesh()
	mi.material_override = WeighingCourt.tag_mat()
	on_what.add_child(mi)
	mi.position = at
	mi.scale = Vector3.ONE * 1.4
	mi.rotation = Vector3(-0.1, 0.5, 0.12)


const TRAIL := [Vector2(733, -124), Vector2(741, -131), Vector2(752, -142), Vector2(772, -152), Vector2(796, -158)]

## A child's bare feet, going along as if it were a beach, and nothing alive in them.
func _keep_tracks() -> void:
	var wanted: bool = quests.is_active("barefoot_boy") and near_far(ground(765, -145), 190.0)
	if wanted == (_tracks != null):
		return
	if not wanted:
		_tracks.queue_free()
		_tracks = null
		return
	_tracks = Node3D.new()
	add_child(_tracks)
	var spots: Array[Transform3D] = []
	var pts: Array = TRAIL + [Vector2(on_plan("jharna", -23.0, -1.6).x, on_plan("jharna", -23.0, -1.6).z)]
	var i := 0
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var way := (b - a).normalized()
		var yaw := atan2(way.x, way.y)
		var n := int(a.distance_to(b) / 0.46)
		for j in n:
			i += 1
			var skip := 0.10 * sin(i * 0.55)
			var side := Vector2(way.y, -way.x) * (0.10 if i % 2 == 0 else -0.10)
			var p: Vector2 = a.lerp(b, float(j) / n) + side + Vector2(way.y, -way.x) * skip * 4.0
			var y: float = data.height(p.x, p.y)
			var up := Vector3(data.height(p.x - 0.3, p.y) - data.height(p.x + 0.3, p.y), 0.6, data.height(p.x, p.y - 0.3) - data.height(p.x, p.y + 0.3)).normalized()
			var turn := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw + (0.16 if i % 2 == 0 else -0.16))
			spots.append(Transform3D(turn.scaled(Vector3(-1.0 if i % 2 else 1.0, 1, 1)), Vector3(p.x, y + 0.025, p.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.44)
	q.orientation = PlaneMesh.FACE_Y
	mm.mesh = q
	mm.instance_count = spots.size()
	for k in spots.size():
		mm.set_instance_transform(k, spots[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _foot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.render_priority = 1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracks.add_child(mi)


static var _foot_tex: ImageTexture

## One bare foot in dead black ground.
static func _foot() -> ImageTexture:
	if _foot_tex:
		return _foot_tex
	var im := Image.create(64, 84, true, Image.FORMAT_RGBA8)
	var g := FastNoiseLite.new()
	g.frequency = 0.09
	for y in 84:
		for x in 64:
			var p := Vector2(x - 32.0, y - 42.0)
			var d := 99.0
			d = minf(d, ((p - Vector2(1.5, 18)) / Vector2(7.5, 9.0)).length())          # heel
			d = minf(d, ((p - Vector2(4.0, 4)) / Vector2(5.5, 13.0)).length())
			d = minf(d, ((p - Vector2(0.5, -10)) / Vector2(10.0, 8.0)).length())        # ball
			for t in 5:
				d = minf(d, ((p - Vector2(-8.5 + t * 4.4, -21.0 + absf(t - 0.6) * 1.9)) / Vector2(3.1 - 0.35 * t, 3.9 - 0.4 * t)).length())
			var foot := 1.0 - smoothstep(0.86, 1.08, d)
			var dead := (1.0 - smoothstep(0.55, 1.0, p.length() / 32.0 + 0.35 * g.get_noise_2d(x, y))) * 0.62
			im.set_pixel(x, y, Color(0.03 + 0.07 * (1.0 - foot), 0.024 + 0.055 * (1.0 - foot), 0.04 + 0.05 * (1.0 - foot), maxf(foot * 0.93, dead)))
	im.generate_mipmaps()
	_foot_tex = ImageTexture.create_from_image(im)
	return _foot_tex


func near_far(at: Vector3, r: float) -> bool:
	return ((player.global_position - at) * Vector3(1, 0, 1)).length() < r


# ---------- 1. Eleven Silver ----------

func _the_caravan(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var c := ground(CARAVAN.x, CARAVAN.y)
	cam.shot(ground(731.5, 291.0) + Vector3.UP * 1.5, c + Vector3.UP * 1.3, 1.8, 46.0, Vector3(-0.14, 0.02, 0.10))
	sound("name_gone", c, -8.0, 90.0, 0.8)
	if not await wait(t, 2.2):
		return
	if not await talk(t, lines("caravan").slice(0, 2), {"no_camera": true}):
		return
	cam.done(1.0)
	if not await talk(t, lines("caravan").slice(2)):
		return
	state.set_flag("caravan_seen")


func _the_twins(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var o := who("osei")
	var a := who("asare")
	var me := player.global_position
	var way := ((o.global_position - me) * Vector3(1, 0, 1)).normalized()
	var at := me + way * 4.2
	at = ground(at.x, at.z)
	var side := way.cross(Vector3.UP)
	move_person("osei", {"at": at, "yaw": atan2(-way.x, -way.z), "anim": "Pistol_Aim"})
	move_person("asare", {"at": ground(at.x + side.x * 1.7 + way.x * 0.5, at.z + side.z * 1.7 + way.z * 0.5), "yaw": atan2(-way.x, -way.z), "anim": "Arms_Folded"})
	stage("osei", at, atan2(-way.x, -way.z), "Pistol_Aim")
	stage("asare", cast.asare.post.at, atan2(-way.x, -way.z), "Arms_Folded")
	o.body.set_gun_drawn(true)
	sound("shotgun_click", at + Vector3.UP * 1.4, 4.0, 30.0, 0.8)
	player.body.rotation.y = atan2(way.x, way.z)
	player.yaw = player.body.rotation.y + PI
	if not await talk(t, lines("twins")):
		return
	o.body.set_gun_drawn(false)
	stage("osei", at, atan2(-way.x, -way.z), "Stand_Hip")
	var i := await ask(t, lines("twins_ask"), ["Shoot first. Then ask.", "Ask first. Then see.", "I want to know who paid for the dog."])
	if i < 0:
		return
	state.flags["twins_first"] = ["osei", "asare", "dog"][i]
	if not await talk(t, lines(["twins_1", "twins_2", "twins_3"][i])):
		return
	if not await talk(t, lines("twins_after")):
		return
	for id in ["osei", "asare"]:
		_goes_along(id)
	state.set_flag("twins_met")


## From the stage onto the road with you: Osei and Asare move him from here on.
func _goes_along(id: String) -> void:
	var c := Companion.of(id) as Ronin
	var p: Person = cast.get(id)
	if c == null or c.on:
		return
	if p and is_instance_valid(p.v):
		p.v.driver = Callable()
		p.v.body.position.y = 0.0
		cast.erase(id)
		c.take(p.v)
	else:
		c._make()
	c.join(true)


func _at_the_fire(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	await hud.fade(true, 0.5)
	if not on(t):
		hud.fade(false, 0.2)
		return
	state.set_flag("camp")
	Camp.instance._build(true)
	world.sky.skip_to(maxf(world.sky.time_of_day, 18.9) if world.sky.time_of_day > 6.0 and world.sky.time_of_day < 21.0 else 21.0)
	Villager.hour = world.sky.time_of_day
	_round_the_fire()
	await get_tree().create_timer(0.5).timeout
	hud.show_banner("The camp", "by the dry river")
	await hud.fade(false, 0.8)
	if not on(t):
		return
	if not await talk(t, lines("camp")):
		return
	for id in ["elara", "kaizen", "osei", "asare"]:
		var c := Companion.of(id)
		if c and c.on:
			c.settle(true)
	state.set_flag("camp_sat")
	_who_comes = 1.4


## Everybody in their place by the fire, and you among them.
func _round_the_fire() -> void:
	for id: String in ["elara", "kaizen", "osei", "asare"]:
		var c := Companion.of(id)
		if c == null or not is_instance_valid(c.v):
			continue
		var s := Camp.place_of(id)
		c.v.global_position = s.at
		c.v.rotation.y = s.yaw
		if c.on:
			c.settle(true)
	var me := Camp.place_of("hero")
	player.velocity = Vector3.ZERO
	player.global_position = me.at + Vector3.UP * 0.05
	player.body.rotation.y = me.yaw
	player.yaw = me.yaw + PI


# ---------- 2. Don't Mention the King ----------

func _the_court(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var k := throne()
	var mid := on_plan("fort", 0.0, -19.4)
	player.velocity = Vector3.ZERO
	var with := Companion.party()
	for i in with.size():
		var p := on_plan("fort", [1.4, -1.5][i % 2], -17.8)
		stage(with[i].who_id(), p, yaw_to(p, k.at), "Idle")
	cam.shot(on_plan("fort", 1.9, -23.6) + Vector3.UP * 1.5, k.at + Vector3.UP * 0.95, 2.2, 36.0, Vector3(0, 0.02, 0))
	if not await wait(t, 2.4):
		return
	for id in ["kg_court1", "kg_court2", "kg_diwan"]:
		if who(id):
			who(id).body.play_once("Bow", 0.2, 0.8)
	if not await talk(t, lines("court").slice(0, 2), {"no_camera": true}):
		return
	cam.done(1.0)
	player.body.rotation.y = yaw_to(player.global_position, k.at)
	if not await talk(t, lines("court").slice(2)):
		return
	player.body.play_once("Bow", 0.2, 0.9)
	# He comes in from the side room, wiping his hands, as if you had been expected.
	_bring("soneri", {"at": on_plan("fort", -6.6, -15.0), "yaw": facing("fort", 60.0), "anim": "Idle"})
	cast.soneri.v.body.wake()
	var there := on_plan("fort", -1.5, -16.4)
	stage("soneri", there, yaw_to(there, player.global_position), "Idle", 1.2)
	if not await until(t, func() -> bool: return who("soneri") != null and who("soneri").global_position.distance_to(there) < 0.7, 6.0):
		return
	if not await talk(t, lines("soneri_in")):
		return
	state.set_flag("court_seen")


func _the_tea(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var s := who("soneri")
	var with := Companion.party()
	for i in with.size():
		var p := on_plan("fort", -40.2 + 0.4 * i, 37.4 - 4.6 * i)
		stage(with[i].who_id(), p, yaw_to(p, s.global_position), "Idle")
	if not await talk(t, lines("tea")):
		return
	# And somebody has come up behind you.
	player.in_conversation = true
	var r := player.body.rotation.y
	var fwd := Vector3(sin(r), 0, cos(r))
	var side := Vector3(cos(r), 0, -sin(r))
	var by := level(player.global_position - fwd * 0.34 + side * 0.52)
	if not cast.has("ila"):
		_bring("ila", {"at": by, "yaw": r - 0.9, "anim": "Idle"})
	move_person("ila", {"at": by, "yaw": r - 0.9, "anim": "Idle", "floor": true, "sleeve": true})
	stage("ila", by, r - 0.9, "Idle")
	cast.ila.v.body.wake()
	cam.shot(player.global_position + fwd * 2.1 + side * 1.3 + Vector3.UP * 1.15, player.global_position + side * 0.25 + Vector3.UP * 1.05, 0.7, 40.0)
	if not await talk(t, lines("tea_ila"), {"no_camera": true}):
		return
	cam.done(0.6)
	state.set_flag("tea_had")


## A sparrow on the coals.
func _the_sparrow(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var fire := on_plan("foundry", 2.55, 1.75) + Vector3.UP * 1.18
	var eye := on_plan("foundry", 1.95, 0.98) + Vector3.UP * 1.60
	var me := on_plan("foundry", 1.5, 0.42)
	player.velocity = Vector3.ZERO
	player.global_position = me + Vector3.UP * 0.03
	player.body.rotation.y = yaw_to(me, fire)
	player.yaw = player.body.rotation.y + PI
	var b := MeshInstance3D.new()
	b.mesh = _bird()
	var m := Gilded.material(null, {"own": true, "heat": 0.0})
	b.material_override = m
	add_child(b)
	b.global_position = fire
	b.rotation.y = 0.8
	player.body.play_once("PickUp_Table", 0.1, 1.0)
	cam.shot(eye, fire, 1.0, 26.0)
	sound("coins", fire, -10.0, 20.0, 1.6)
	if not await talk(t, [lines("sparrow")[0]], {"no_camera": true}):
		b.queue_free()
		return
	player.in_conversation = true
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("heat", k), 0.0, 2.6, 1.6)
	sound("gold_crack", fire, 2.0, 40.0)
	if not await wait(t, 1.7):
		b.queue_free()
		return
	if player.fx:
		player.fx.hit(fire, Vector3.UP, "stone", 0.4)
		player.fx.ring(fire, 0.5, Color(GOLD, 0.9))
	b.queue_free()
	_flies(fire)
	if not await talk(t, [lines("sparrow")[1]], {"no_camera": true}):
		return
	cam.done(1.0)
	if not await talk(t, [lines("sparrow")[2]] + lines("sparrow_free")):
		return
	state.set_flag("sparrow_free")


## A small bird, sitting.
static func _bird() -> ArrayMesh:
	var st := SurfaceTool.new()
	var parts := [[Vector3(0, 0, 0), Vector3(0.034, 0.032, 0.052)], [Vector3(0, 0.032, -0.040), Vector3(0.022, 0.021, 0.024)], [Vector3(0, 0.030, -0.068), Vector3(0.006, 0.005, 0.014)],
		[Vector3(0, 0.008, 0.062), Vector3(0.014, 0.006, 0.036)], [Vector3(0.026, 0.006, 0.014), Vector3(0.012, 0.020, 0.044)], [Vector3(-0.026, 0.006, 0.014), Vector3(0.012, 0.020, 0.044)]]
	for p: Array in parts:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 14
		s.rings = 7
		st.append_from(s, 0, Transform3D(Basis.from_scale(p[1]), p[0]))
	return st.commit()


## And then it isn't gold any more, and it goes.
func _flies(from: Vector3) -> void:
	var b := MeshInstance3D.new()
	b.mesh = _bird()
	b.material_override = Structures.plain(Color(0.34, 0.24, 0.16), 0.9)
	add_child(b)
	b.global_position = from
	sound("wings", from, 0.0, 40.0, 1.3)
	var tw := b.create_tween()
	var up := from + Vector3(0.6, 9.0, -7.0)
	tw.tween_method(func(k: float) -> void:
		b.global_position = from.lerp(up, k * k) + Vector3(sin(k * 9.0) * 0.5, 0.25 * absf(sin(k * 60.0)), 0)
		b.scale = Vector3(1.0 + 0.6 * absf(sin(k * 60.0)), 1, 1), 0.0, 1.0, 2.6)
	tw.tween_callback(b.queue_free)


# ---------- 3. The Barefoot Boy ----------

## This one is for all of them: nobody stays by the fire until it is over.
func all_go() -> bool:
	return at_step("barefoot_boy", ["prints", "rim", "boy"])


func _everybody() -> bool:
	return Camp.instance.folk().all(func(id: String) -> bool: return Companion.of(id).on and is_instance_valid(Companion.of(id).v))


func _all_for_jharna() -> void:
	if not all_go() or scene != "" or story.in_dialogue() or player.dead or _everybody():
		return
	state.set_flag("twins_come")
	Camp.instance.take(Camp.instance.folk())


## Everybody who is with you, here and on their feet: a scene that needs them doesn't wait for who is still on the road.
func _gather(places: Dictionary, look: Vector3) -> void:
	for id: String in places:
		var c := Companion.of(id)
		if c == null or not c.on or not is_instance_valid(c.v):
			continue
		var to: Vector3 = places[id]
		stage(id, to, yaw_to(to, look), "Idle")
		c.v.process_mode = Node.PROCESS_MODE_INHERIT
		c.v.visible = true
		c.v.body.wake()
		c.v.body.visible = true
		if c.v.global_position.distance_to(to) > 5.0:
			c.v.global_position = to
			c.v.rotation.y = yaw_to(to, look)


func _the_rim(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var boy := on_plan("jharna", -6.2, 0.0)
	var by := {}
	for e: Array in [["osei", 1.6, 1.2], ["asare", 1.4, -1.5], ["elara", -0.9, -1.9], ["kaizen", -1.0, 1.9]]:
		var from := player.global_position
		var ahead := ((boy - from) * Vector3(1, 0, 1)).normalized()
		var q := level(from + ahead * float(e[1]) * 0.4 + ahead.cross(Vector3.UP) * float(e[2]))
		by[e[0]] = q if absf(q.y - from.y) < 1.0 else from - ahead * 1.2
	_gather(by, boy)
	# (he sits there, even if you have been looking into the well all along and nobody could walk in unseen)
	var sits := _spot_named("last_step")
	if not cast.has("boy"):
		_bring("boy", sits)
	move_person("boy", sits)
	cast.boy.v.process_mode = Node.PROCESS_MODE_INHERIT
	cast.boy.v.visible = true
	cast.boy.v.body.wake()
	cast.boy.v.body.visible = true
	var rim := on_plan("jharna", -21.5, -1.0).y
	var over := func(x: float, y: float, h: float) -> Vector3:
		var q := on_plan("jharna", x, y)
		return Vector3(q.x, rim + h, q.z)
	cam.shot(over.call(3.5, 13.0, 4.2), boy + Vector3(0, -5.0, 0), 2.4, 52.0, Vector3(-0.05, -0.10, -0.12))
	if not await wait(t, 2.6):
		return
	if not await talk(t, lines("rim").slice(0, 2), {"no_camera": true}):
		return
	player.in_conversation = true
	cam.shot(over.call(0.6, 4.4, -17.5), boy + Vector3.UP * 0.25, 2.8, 26.0)
	if not await wait(t, 2.6):
		return
	if not await talk(t, [lines("rim")[2]], {"no_camera": true}):
		return
	cam.done(1.4)
	if not await talk(t, lines("rim").slice(3)):
		return
	state.set_flag("rim_seen")


## What he sits on: the last step, at the foot of the west side.
func _keep_slab(wanted: bool) -> void:
	if wanted == (_slab != null and is_instance_valid(_slab)):
		return
	if not wanted:
		_slab.queue_free()
		_slab = null
		return
	_slab = Node3D.new()
	add_child(_slab)
	_slab.global_position = on_plan("jharna", -6.45, 0.0)
	_slab.rotation.y = facing("jharna", 0.0)
	Structures.box(_slab, Vector3(0.62, 0.34, 1.9), Vector3(0, 0.13, 0), Sandstone.material("Ashlar"), Vector3.ZERO, true)


func _the_boy(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	var b := who("boy")
	var last := _spot_named("last_step")
	move_person("boy", last)
	b.body.wake()
	var at: Vector3 = last.at
	var out := (on_plan("jharna", 0.0, 0.0) - at) * Vector3(1, 0, 1)
	out = out.normalized()
	var side := out.cross(Vector3.UP)
	var hero := at + out * 4.4
	player.velocity = Vector3.ZERO
	player.global_position = ground(hero.x, hero.z) + Vector3.UP * 0.05
	player.body.rotation.y = atan2(-out.x, -out.z)
	player.yaw = player.body.rotation.y + PI
	var o_at := at + out * 5.6 + side * 1.7
	var a_at := at + out * 3.5 - side * 1.7
	o_at = ground(o_at.x, o_at.z)
	a_at = ground(a_at.x, a_at.z)
	var e_at := at + out * 5.7 - side * 2.6
	var k_at := at + out * 6.8 + side * 3.3
	_gather({"osei": o_at, "asare": a_at, "elara": ground(e_at.x, e_at.z), "kaizen": ground(k_at.x, k_at.z)}, at)
	cast.boy.stage = {"at": at, "yaw": b.rotation.y, "anim": "Sit_Steps_Up", "floor": true}
	# (he is small, and he looks up at you: the camera goes down to him)
	var up := ground((at + out * 0.95).x, (at + out * 0.95).z)
	for l: String in lines("boy"):
		player.in_conversation = true
		if "under here" in l:          # he hops down from his step to show you
			move_person("boy", {"at": up, "yaw": last.yaw, "anim": "Idle", "floor": true})
			stage("boy", up, atan2(out.x, out.z), "Idle")
		if l.begins_with("@boy"):
			if b.global_position.distance_to(up) < 0.5:
				cam.shot(up + out * 1.75 + side * 0.42 + Vector3.UP * 1.05, up + Vector3.UP * 0.92, 0.0, 40.0)
			else:
				cam.shot(at + out * 1.75 + side * 0.42 + Vector3.UP * 0.62, at + Vector3.UP * 0.46, 0.5, 40.0)
		else:
			cam.done(0.5)
		if not await talk(t, [l], {"no_camera": l.begins_with("@boy")}):
			return
	# He fires, and you see it hit. (The owner's wish, 28 Dec: the view stays on it. One small wound; no more than that.)
	player.in_conversation = true
	var osei := Companion.of("osei")
	osei.v.body.set_gun_drawn(true)
	stage("osei", o_at, yaw_to(o_at, up), "Pistol_Aim")
	cam.shot(o_at + (up - o_at).normalized() * 1.9 + Vector3.UP * 1.55 + side * 0.55, o_at + Vector3.UP * 1.45, 0.25, 34.0)
	if not await wait(t, 1.0):
		osei.v.body.set_gun_drawn(false)
		return
	osei.v.body.play_once("Pistol_Shoot", 0.04)
	var muzzle: Vector3 = osei.v.body.muzzle_position()
	(osei as Osei)._flash_at(muzzle, Osei.SOUL)
	sound("rifle_soul", o_at + Vector3.UP * 1.5, 6.0, 260.0)
	if not await wait(t, 0.14):
		return
	var brow := up + Vector3.UP * 1.12
	cam.shot(up + out * 2.5 - side * 1.15 + Vector3.UP * 1.12, up + Vector3.UP * 0.80, 0.0, 40.0, (out - side * 0.3) * 0.06)
	b.body.set_outfit(_shot())
	b.body.play_once("Death01", 0.03, 1.1)
	b.body._busy_left = 600.0          # (he stays down until he is somewhere else)
	if player.fx:
		player.fx.streak(muzzle, brow, Osei.SOUL)
		player.fx.hit(brow, -out, "smoke", 0.25)
	sound("body_fall", up, -2.0, 60.0, 1.25)
	if not await wait(t, 2.8):
		return
	osei.v.body.set_gun_drawn(false)
	stage("osei", o_at, yaw_to(o_at, up), "Idle")
	cam.done(0.6)
	if not await talk(t, lines("shot")):
		return
	# And he is behind you.
	player.in_conversation = true
	var back := at + out * 7.2 + side * 0.9
	back = ground(back.x, back.z)
	b.body.cancel_action()
	move_person("boy", {"at": back, "yaw": atan2(-out.x, -out.z), "anim": "Hands_Behind", "floor": true})
	stage("boy", back, atan2(-out.x, -out.z), "Hands_Behind")
	cam.shot(at + out * 2.3 + Vector3.UP * 1.45, back + Vector3.UP * 1.02, 0.0, 30.0)
	sound("name_gone", back, 0.0, 60.0, 1.8)
	if not await wait(t, 0.9):
		return
	# Closer: the hole in his forehead, and what has run down from it.
	cam.shot(back - out * 0.98 - side * 0.30 + Vector3.UP * 1.12, back + Vector3.UP * 1.06, 0.0, 30.0, out * 0.03)
	cam.light_on(back - out * 0.9 - side * 0.5 + Vector3.UP * 1.45, 0.8)
	if not await talk(t, lines("behind"), {"no_camera": true}):
		return
	player.in_conversation = true
	player.body.rotation.y = atan2(out.x, out.z)
	player.yaw = player.body.rotation.y + PI
	stage("osei", o_at, yaw_to(o_at, back), "Idle")
	a_at = ground((at + out * 5.0 - side * 1.5).x, (at + out * 5.0 - side * 1.5).z)
	stage("asare", a_at, yaw_to(a_at, back), "Idle", 1.8)
	for id in ["elara", "kaizen"]:
		if Companion.of(id):
			stage(id, Companion.of(id).v.global_position, yaw_to(Companion.of(id).v.global_position, back), "Idle")
	cam.done(0.8)
	if not await talk(t, lines("bullet")):
		return
	# The strike: a black flash, and the walls again.
	player.in_conversation = true
	cam.shot(on_plan("jharna", 1.0, -1.0) + Vector3.UP * 1.0, on_plan("jharna", 9.0, -6.0) + Vector3.UP * 17.0, 0.0, 58.0)
	sound("boy_strike", o_at + Vector3.UP * 1.5, 5.0, 160.0)
	_breach(3.2, 9.0)
	hud.fade(true, 0.05)
	if not await wait(t, 0.45):
		hud.fade(false, 0.1)
		return
	state.set_flag("boy_struck")
	osei.v.body.set_outfit(_scarred())
	osei.v.body.cancel_action()
	stage("osei", o_at, yaw_to(o_at, back), "Yield")
	hud.fade(false, 0.5)
	cam.shot(o_at + (back - o_at).normalized() * 1.7 + side * 1.0 + Vector3.UP * 1.0, o_at + Vector3.UP * 0.95, 0.0, 38.0)
	cam.light_on(o_at + (back - o_at).normalized() * 1.2 + side * 1.0 + Vector3.UP * 1.6, 0.8)
	if not await wait(t, 0.9):
		return
	cam.done(0.5)
	if not await talk(t, lines("struck")):
		return
	# He lets go of the place: light in every crack, and nobody there.
	player.in_conversation = true
	cam.shot(o_at - out * 2.2 + Vector3.UP * 1.7, back + Vector3.UP * 0.8, 0.8, 44.0)
	_breach(3.2, 14.0)
	sound("boy_goes", back + Vector3.UP, 4.0, 200.0)
	if not await wait(t, 0.9):
		return
	if player.fx:
		for h: float in [0.2, 0.6, 1.0]:
			player.fx.hit(back + Vector3.UP * h, Vector3.UP, "smoke", 0.4)
		player.fx.wave(back + Vector3.UP * 0.1, 7.0, 1.1, Color(VIOLET, 0.9))
	hide_person("boy", true)
	if not await wait(t, 1.6):
		return
	cam.done(0.9)
	stage("asare", ground((o_at - out * 0.9).x, (o_at - out * 0.9).z), yaw_to(o_at - out * 0.9, o_at), "Reach_Out")
	if not await talk(t, lines("gone")):
		return
	let_go_of("boy")
	state.set_flag("boy_met")


## The boy with Osei's bullet in his forehead: it doesn't seem to trouble him.
static func _shot() -> Dictionary:
	var o: Dictionary = Cast.BOY.duplicate(true)
	o["marked"] = "vaelith_child_shot"
	return o


static func _scarred() -> Dictionary:
	return Cast.OSEI_SCAR.duplicate(true)


## The violet in the cracks flares up, and dies down again.
func _breach(low: float, high: float) -> void:
	var m := Sandstone.material("Breach") as StandardMaterial3D
	var tw := create_tween()
	tw.tween_property(m, "emission_energy_multiplier", high, 0.25)
	tw.tween_property(m, "emission_energy_multiplier", low, 2.2)


func _the_scar(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	await hud.fade(true, 0.6)
	if not on(t):
		hud.fade(false, 0.2)
		return
	world.sky.skip_to(20.6)
	Villager.hour = world.sky.time_of_day
	_round_the_fire()
	var o := Camp.place_of("osei")
	var beside: Vector3 = o.at + (on_plan("camp", 0, 0) - o.at).normalized() * 0.8
	beside = ground(beside.x, beside.z)
	stage("elara", beside, yaw_to(beside, o.at), "Reach_Out")
	Companion.of("elara").v.global_position = beside
	await get_tree().create_timer(0.6).timeout
	await hud.fade(false, 0.8)
	if not on(t):
		return
	if not await until(t, func() -> bool: return cast.has("scholar"), 2.0):
		return
	if not await talk(t, lines("scar")):
		return
	state.set_flag("scar_told")
	_who_comes = 1.4             # (all of them came with you: now it is two again)


# ---------- 4. The Driver's Seat ----------

func _keep_bearer() -> void:
	var b := bearer()
	if b == null:
		return
	if not _hooked:
		_hooked = true
		b.sat.connect(_sat_up_there)
	var here: bool = at_step("drivers_seat", ["touch", "paid"]) or state.has_flag("touch_learned") and not state.has_flag("paid_beaten")
	var rests := here or paid(state) != "" or at_step("drivers_seat", ["seat"]) and state.has_flag("bearer_down_soon")
	if rests != _rests:
		_rests = rests
		b.rest_after = INF if rests else 25.0
	if paid(state) != "" and not b.kneel and not near_far(b.global_position, 90.0):
		b.kneel = true               # it has nothing left to look for
	_keep_slab(at_step("barefoot_boy", ["prints", "rim", "boy"]) and near_far(on_plan("jharna", 0, 0), 120.0))
	if not at_step("drivers_seat", ["climb", "seat"]):
		return
	var up: bool = b._aboard and player.global_position.y > b.spot("terrace").y - 0.7
	if up and at_step("drivers_seat", ["climb"]):
		state.set_flag("bearer_top")
		if scene == "" and not story.in_dialogue():
			var l := Story.pick(lines("bearer_first"))
			if not l.is_empty():
				call_out(l[0])
	elif b._aboard and not up and not hud.saying() and rng.randf() < 0.05:
		_say_one("climb")


func _sat_up_there(where: String) -> void:
	if not at_step("drivers_seat", ["climb", "seat"]):
		return
	if where == "king":
		get_tree().create_timer(3.4).timeout.connect(func() -> void:
			var l := Story.pick(lines("bearer_thrown"))
			if scene == "" and not l.is_empty():
				call_out(l[0]))
	else:
		state.set_flag("bearer_top")
		state.set_flag("bearer_down_soon")


func _kneels(t: int) -> void:
	var b := bearer()
	player.in_conversation = true
	if not await until(t, func() -> bool: return b._low > 0.96, 14.0):
		state.flags.erase("bearer_down_soon")
		return
	if not await talk(t, lines("bearer_kneel").slice(0, 3), {"no_camera": true}):
		return
	player.in_conversation = true
	if player.fx:
		player.fx.ring(player.global_position + Vector3.UP * 0.7, 2.4, Color(GOLD, 0.9))
	sound("gold_rise", player.global_position, 2.0, 60.0)
	var hand := Gilded.hand_of(player.body, 0.0)
	var h := _left_hand(player.body)
	var turn := player.body.global_basis.orthonormalized()
	cam.shot(h + turn * Vector3(0.55, 0.42, 0.95), h + turn * Vector3(-0.10, -0.16, 0.0), 1.0, 40.0)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if hand:
			hand.set_shader_parameter("level", k), 0.0, 3.0, 1.6)
	if not await talk(t, lines("bearer_kneel").slice(3), {"no_camera": true}):
		Gilded.drop_hand(player.body)
		return
	cam.done(0.9)
	Gilded.drop_hand(player.body)
	Skills.grant(state, "p_touch", true)
	hud.show_banner("Golden Touch", "Hold the oath button, then strike" if story.touch else "Press O, then strike")
	state.set_flag("bearer_down")
	state.set_flag("touch_learned")
	state.flags.erase("bearer_down_soon")
	var l := Story.pick([lines("touch")[0]])
	if not l.is_empty():
		call_out(l[0], 5.0)


## Where a left hand is (for a camera to look at).
static func _left_hand(b: ExplorerBody) -> Vector3:
	var i := b.skeleton.find_bone("LeftHand") if b.skeleton else -1
	return b.skeleton.global_transform * b.skeleton.get_bone_global_pose(i).origin if i >= 0 else b.global_position + Vector3.UP


## Soneri has sent for you: five of his men, each half gold.
func _call_men() -> void:
	var b := bearer()
	if b == null or not near_far(b.global_position, 70.0) or player.seat != null or b._aboard and player.global_position.y > b.global_position.y + 4.0:
		return      # (when you have climbed down)
	var n := int(cfg.paid.mobile if world.mobile else cfg.paid.count)
	var c := player.global_position
	var to_fort := ((on_plan("fort", 0, 90.0) - c) * Vector3(1, 0, 1)).normalized()
	for i in n:
		var a := (i - (n - 1) * 0.5) * 0.24
		var p := c + to_fort.rotated(Vector3.UP, a) * (float(cfg.paid.from) + 2.0 * (i % 2))
		p = ground(p.x, p.z)
		var m := Paid.new()
		m.setup("paid", player, p + Vector3.UP * 0.1, yaw_to(p, c), 60 + i)
		add_child(m)
		m.state = "fight"
		m.noise.connect(_paid_noise.bind(m))
		_men.append(m)
	hud.toast(str(lines("touch")[1]).trim_prefix("@- "), "quest")


const PAID_VOICES := {"ring": ["clang_gold", -7.0], "crack": ["gold_crack", -8.0], "fall": ["plate_falls", -3.0], "step": ["oathless_step", -16.0]}

func _paid_noise(kind: String, m: Node3D) -> void:
	if PAID_VOICES.has(kind) and is_instance_valid(m):
		sound(PAID_VOICES[kind][0], m.global_position + Vector3.UP * 1.3, PAID_VOICES[kind][1], 45.0, rng.randf_range(0.92, 1.08))
	else:
		soldier_noise(kind, m)


func _keep_men() -> void:
	if _men.is_empty():
		return
	if not at_step("drivers_seat", ["paid"]):
		_forget_men()
		return
	var left := _men.filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.alive())
	if left.is_empty():
		_men.clear()
		state.set_flag("paid_beaten")
		play("paid_done", func(t: int) -> void:
			if await wait(t, 1.6):
				await talk(t, lines("paid_done")))
	elif not near_far(left[0].global_position, 110.0):
		_forget_men()


func _forget_men() -> void:
	for m in _men:
		if is_instance_valid(m):
			m.queue_free()
	_men.clear()


# ---------- 5. The Auction ----------

func _noon() -> bool:
	return in_hours([11.4, 13.6])


func _keep_clock() -> void:
	var here := court != null and near(on_plan("court", 0, 0), 60.0)
	if here and (scene == "auction" or fight.going()):
		world.sky.hold_at = 12.1
		_held = true
	elif _held:
		_held = false
		world.sky.hold_at = INF
	var wait_: bool = here and at_step("the_auction", ["guests"]) and not _noon() and scene == ""
	_waits.enabled = wait_
	if wait_:
		_waits.global_position = court.place(0.0, 6.4, 1.0)


func _wait_here() -> void:
	if not ready_for_scene():
		return
	play("wait", func(t: int) -> void:
		var i := await ask(t, lines("noon_wait"), ["Wait for noon.", "Not yet."])
		if i == 0:
			await sit_until(11.95, "Noon"))


# ---------- 6. Who Pays? ----------

func _the_hall(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	cam.shot(court.place(0.8, 20.0, 2.1), court.place(-6.0, 30.0, 2.4), 2.0, 56.0, Vector3(0.05, 0.02, 0.04))
	if not await wait(t, 2.4):
		return
	if not await talk(t, [lines("hall")[0]], {"no_camera": true}):
		return
	cam.shot(court.place(2.0, 24.0, 2.0), court.place(9.0, 31.0, 2.2), 1.6, 50.0)
	if not await wait(t, 1.7):
		return
	cam.done(1.2)
	if not await talk(t, lines("hall").slice(1)):
		return
	state.set_flag("hall_seen")


func _who_pays(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	cam.shot(court.place(-4.6, -5.6, 2.0), court.place(0.0, 2.0, 3.0), 1.6, 58.0)
	court.lean_to = 0.0
	if not await wait(t, 1.6):
		return
	var i := await ask(t, lines("ask"), ["Nobody. You can't count them.", "He does. Soneri.", "I do.", "Not yet."])
	if i < 0 or i > 2:
		if court:
			court.lean_to = 0.55
		return
	var what: String = ["nobody", "soneri", "you"][i]
	var said: Array = lines("ans_" + what)
	player.in_conversation = true
	sound("oath_edict", court.place(0, 0, 1.0), 0.0, 120.0, 0.9)
	court.lean_to = {"nobody": 0.0, "soneri": -1.0, "you": -1.0}[what]
	if what == "nobody":
		court._swing = 2.4
	if not await talk(t, said.slice(0, 2), {"no_camera": true}):
		court.lean_to = 0.55
		return
	player.in_conversation = true
	match what:
		"soneri":
			var v := who("soneri")
			v.body.cancel_action()
			var there := on_plan("court", -1.7, 3.4)
			stage("soneri", there, facing("court", 190.0), "Hands_Behind", 1.1)
			if not await talk(t, said.slice(2, 4)):
				return
			player.in_conversation = true
			sound("gold_rise", v.global_position, 3.0, 80.0)
			cast.soneri.hidden = false
			v.driver = Callable()
			Gilded.climb(v.body, 2.4)
			if not await wait(t, 2.7):
				return
			_wake_hall()
			if not await talk(t, [said[4]], {"no_camera": true}):
				return
			cam.done(0.9)
			if not await talk(t, said.slice(5)):
				return
		"you":
			sound("gold_rise", player.global_position, 3.0, 80.0)
			state.set_flag("gold_hand")
			var m := Gilded.hand_of(player.body, 0.0)
			var tw := create_tween()
			tw.tween_method(func(k: float) -> void:
				if m:
					m.set_shader_parameter("level", k), 0.0, 3.0, 2.2)
			var h := _left_hand(player.body)
			var turn := player.body.global_basis.orthonormalized()
			cam.shot(h + turn * Vector3(0.62, 0.30, 0.95), h + turn * Vector3(-0.08, -0.14, 0.0), 0.8, 40.0)
			state.add_coins(-int(state.coins / 2))
			state.apply_stats()
			if not await talk(t, [said[2]], {"no_camera": true}):
				return
			_wake_hall()
			if not await talk(t, [said[3]], {"no_camera": true}):
				return
			cam.done(0.9)
			if not await talk(t, said.slice(4)):
				return
		_:
			_wake_hall()
			if not await talk(t, [said[2]], {"no_camera": true}):
				return
			cam.done(0.9)
			if not await talk(t, said.slice(3)):
				return
	weigh("pride", {"nobody": 1, "soneri": -1, "you": 2}[what])
	state.flags["pride"] = what
	state.set_flag("pride_done")
	state.changed.emit()
	await hud.fade(true, 0.8)
	if not on(t):
		hud.fade(false, 0.2)
		return
	world.sky.hold_at = INF
	_held = false
	world.sky.skip_to(8.2)
	Villager.hour = world.sky.time_of_day
	if what == "soneri":
		state.flags["elara_silent"] = int(world.sky.day)      # (until tomorrow)
	for id in ["soneri", "veer", "ila", "zeenat", "scholar", "kg_court1", "kg_court2", "kg_diwan"]:
		let_go_of(id)
	_keep_court()
	_keep_caravan()
	await get_tree().create_timer(0.8).timeout
	await hud.fade(false, 1.0)
	hud.show_banner(cfg.settled[what][0], cfg.settled[what][1])
	quests.nudge()
	Skills.grant(state, "p_avarice", true)
	get_tree().create_timer(6.0, false).timeout.connect(func() -> void:
		hud.toast("The stone is only a stone now. What was in it is on your arm: Avarice.", "quest"))


## A sound like rain, and then voices.
func _wake_hall() -> void:
	player.in_conversation = true
	if court and court.hoard:
		cam.shot(court.place(0.7, 18.6, 2.3), court.place(-6.4, 28.0, 2.5), 0.0, 56.0, Vector3(0.06, 0.02, 0.05))
		sound("tags_fall", court.place(0, 27.0, 2.0), 3.0, 160.0)
		court.wake()


func _the_letter(t: int) -> void:
	player.in_conversation = true
	player.body.set_sword_drawn(false)
	await hud.fade(true, 0.6)
	if not on(t):
		hud.fade(false, 0.2)
		return
	world.sky.skip_to(20.2)
	Villager.hour = world.sky.time_of_day
	_round_the_fire()
	await get_tree().create_timer(0.6).timeout
	await hud.fade(false, 0.8)
	if not on(t):
		return
	state.flags.erase("elara_silent")
	if not await talk(t, lines("letter")):
		return
	state.set_flag("act3_letter")
	await get_tree().create_timer(1.6, false).timeout
	hud.show_banner("The end of Act Three", "Kwaeso. The house with one place too many.")
	await get_tree().create_timer(6.0, false).timeout
	hud.toast("The story goes on in a later version. Until then the desert is yours to wander.", "quest")
