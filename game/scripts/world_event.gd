class_name WorldEvent
extends Node3D
## One world event while it runs (the World Director's event controller):
## brings its people, props, animals or foes to a clear spot near you,
## runs its stages (a timeline, things people call out, a chase, a fight, a
## procession), offers its conversation, applies what your choices lead to
## (coins, items, standing, the world's memory, event chains), and clears
## everything away again when it ends. The event's data is one entry of
## data/world_events.json; special set pieces ("handler") live in
## EventSetPieces.

signal finished(outcome: String)

var director: WorldDirector
var def: Dictionary = {}
var variant := ""
## The clear spot the event happens round, facing you.
var anchor := Vector3.ZERO
var facing := Basis()
var t := 0.0
var outcome := ""
var done := false
var talked := false
var actors := {}             # actor id -> Villager
var foes: Array = []         # Encounters.Bandit
var creatures: Array = []    # Creature
var critters: Array = []     # EventCritter
var props: Array[Node] = []
var crowd: Array[Villager] = []
var data := {}               # per-handler state
var _step := 0
var _bark := 0
var _bark_t := 4.0
var _sound_t := 0.0
var _stolen := 0
var set_pieces: EventSetPieces


func w() -> Node:
	return director.world


## Position `at` = [right, ahead] metres from the anchor, on the ground.
func spot(at: Array) -> Vector3:
	var p := anchor + facing * Vector3(float(at[0]), 0, -float(at[1]))
	p.y = director.data.height(p.x, p.z)
	return p


func begin() -> bool:
	set_pieces = EventSetPieces.new()
	set_pieces.ev = self
	add_child(set_pieces)
	for a in def.get("actors", []):
		spawn_actor(a)
	for p in def.get("props", []):
		_prop(p)
	if def.has("critters") and def.critters is Dictionary:
		var c: Dictionary = def.critters
		for i in int(c.get("count", 1)):
			_critter(str(c.type), spot(c.get("at", [0, 1])) + Vector3(i * 0.6, 0, 0), c.get("still", true), 0.0)
	if def.get("intro", "") != "":
		director.hud.toast(def.intro, "warn" if def.get("category", "") == "combat" else "quest")
	if def.has("sound"):
		director.sfx(def.sound, -6.0)
	match str(def.get("kind", "talk")):
		"flee":
			_flee_begin()
		"critters":
			_critters_begin()
		"brawl":
			_brawl_begin()
		"procession":
			_procession_begin()
		"hostile":
			_hostile_begin()
		"creatures":
			_creatures_begin()
	if def.has("handler"):
		if not set_pieces.begin(str(def.handler)):
			return false
	if int(def.get("crowd", 0)) > 0:
		_gather_crowd(int(def.crowd))
	return true


# ---------- People ----------

func spawn_actor(a: Dictionary) -> Villager:
	if actors.size() >= int(director.cfg.get("max_actors", 8)):
		return null
	var p := spot(a.get("at", [0, 0]))
	var face := facing.get_euler().y + PI   # towards you
	var vcfg := {"id": "ev_%s_%s" % [def.id, a.id], "name": a.name, "role": "event", "mode": "work", "home": [p.x, p.z], "wander": 0.0, "keep": true,
		"idle_anim": a.get("anim", "Idle"), "outfit": director.outfit(str(a.get("outfit", "peasant")), hash(def.id + a.id)), "face": rad_to_deg(face),
		"lines": {"default": ["..."]}}
	if a.has("perch"):
		vcfg["perch"] = float(a.perch)
	if str(a.get("outfit", "")).begins_with("child"):
		vcfg["scale"] = 0.68
	if director.story.by_id.has(vcfg.id):
		director.story.remove_villager(vcfg.id)
	var v := director.story.spawn_villager(vcfg, hash(vcfg.id))
	v.set_meta("event", self)
	v.set_meta("actor", a.id)
	if a.get("ghost", false) or def.get("ghost", false) or str(a.get("outfit", "")) == "ghost":
		make_ghost(v.body)
	if a.get("zzz", false):
		var z := Structures.label(v, "z z z", Vector3(0, 1.6, 0), 40, Color(0.85, 0.9, 1.0))
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	actors[a.id] = v
	return v


## Translucent, pale blue: the dead.
static func make_ghost(b: Node) -> void:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.6, 0.8, 1.0, 0.35)
	m.emission_enabled = true
	m.emission = Color(0.35, 0.55, 0.9)
	m.emission_energy_multiplier = 0.8
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func say(actor_id: String, text: String) -> void:
	var v: Villager = actors.get(actor_id)
	var who: String = v.display_name if v else ""
	if v and v.global_position.distance_to(director.player.global_position) > 30.0:
		return   # too far away to hear
	director.hud.toast(("%s: %s" % [who, text]) if who != "" else text, "")


## Sends people away (they walk off, then are gone).
func leave(ids: Array) -> void:
	for id in ids:
		var v: Villager = actors.get(id)
		if v == null:
			continue
		var away := (v.global_position - director.player.global_position) * Vector3(1, 0, 1)
		v.path = [v.global_position + away.normalized() * 25.0]
		v.walking = true
		v.cfg.walk_speed = 1.6
		actors.erase(id)
		var vid: String = v.id
		get_tree().create_timer(12.0).timeout.connect(func() -> void:
			if is_instance_valid(director) and director.story.by_id.get(vid) == v:
				director.story.remove_villager(vid))


func _gather_crowd(n: int) -> void:
	# Townsfolk nearby come and watch (they go back to their day afterwards).
	var near: Array = []
	for v in director.story.villagers:
		if v.has_meta("event") or v.hiding or not v.visible or v.role in ["guard", "soldier", "event"] or v.mode == "sit":
			continue
		var d := v.global_position.distance_to(anchor)
		if d < 45.0:
			near.append([d, v])
	near.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	for i in mini(n, near.size()):
		var v: Villager = near[i][1]
		var a := TAU * i / maxf(n, 1) + 0.4
		var r := 5.0 + (i % 2) * 1.2
		v.set_meta("crowd_home", v.home)
		v.set_meta("crowd_mode", v.mode)
		var p := anchor + Vector3(cos(a), 0, sin(a)) * r
		v.home = Vector3(p.x, v.home.y, p.z)
		v.mode = "work"
		v.path = [p]
		v.walking = true
		crowd.append(v)


func _release_crowd() -> void:
	for v in crowd:
		if is_instance_valid(v) and v.has_meta("crowd_home"):
			v.home = v.get_meta("crowd_home")
			v.mode = v.get_meta("crowd_mode")
			v.remove_meta("crowd_home")
			v.remove_meta("crowd_mode")
			v.path = [v.home]
			v.walking = true
	crowd.clear()


# ---------- Props and animals ----------

func _prop(p: Dictionary) -> Node3D:
	var at := spot(p.get("at", [0, 0]))
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	n.rotation.y = facing.get_euler().y
	match str(p.type):
		"cart":
			Structures.wagon(n, Vector3.ZERO, 0.0, false)
		"wagon":
			Structures.wagon(n, Vector3.ZERO, 0.4, p.get("overturned", false))
		"crate":
			Structures.crate(n, Vector3.ZERO, 0.0, 0.8)
			Structures.crate(n, Vector3(0, 0.8, 0), 0.3, 0.7)
		"stall":
			Structures.market_stall(n, Vector3.ZERO, 0.0, Color(0.3, 0.55, 0.3), [Color(0.3, 0.6, 0.2), Color(0.85, 0.4, 0.15), Color(0.6, 0.2, 0.15)])
		"table":
			Structures.table_set(n, Vector3.ZERO, 0.0)
		"fence":
			Structures.fence(n, Vector3(-3, 0, 0), Vector3(-0.4, 0, 0), func(x: float, z: float) -> float: return director.data.height(x, z) - at.y)
			Structures.box(n, Vector3(1.4, 0.12, 0.08), Vector3(0.8, 0.3, 0), Structures.wood(), Vector3(0, 0.3, 0.9))
		"campfire":
			Structures.campfire(n, Vector3.ZERO, true)
		"sacks":
			for k in 4:
				Structures.sphere(n, 0.4, Vector3(k * 0.6 - 0.9, 0.35, 0), Structures.plain(Color(0.7, 0.6, 0.42), 0.95), Vector3(1, 0.8, 1))
		"boat":
			Structures.box(n, Vector3(2.0, 0.6, 5.0), Vector3(0, -0.2, 0), Structures.wood(Color(0.4, 0.28, 0.18)))
	props.append(n)
	return n


func _critter(kind: String, at: Vector3, still: bool, speed: float) -> EventCritter:
	var c := EventCritter.new()
	add_child(c)
	c.build(kind)
	c.global_position = at
	c.still = still
	c.speed = speed if speed > 0.0 else float(def.get("speed", 3.4))
	c.ev = self
	critters.append(c)
	return c


# ---------- Running ----------

func _process(delta: float) -> void:
	if done:
		return
	t += delta
	var p: Player = director.player
	var far := p.global_position.distance_to(anchor) > float(director.cfg.get("leave_distance", 90.0))
	# Timeline steps.
	var tl: Array = def.get("timeline", [])
	while _step < tl.size() and t >= float(tl[_step].t):
		_timeline(tl[_step])
		_step += 1
		if done:
			return
	# Things people call out now and then.
	var barks: Array = def.get("barks", [])
	if not barks.is_empty():
		_bark_t -= delta
		if _bark_t <= 0.0:
			_bark_t = 6.0
			var b: Array = barks[_bark % barks.size()]
			_bark += 1
			say(b[0], b[1])
	if def.has("sound_every"):
		_sound_t -= delta
		if _sound_t <= 0.0:
			_sound_t = float(def.sound_every)
			if p.global_position.distance_to(anchor) < 35.0:
				director.sfx(def.get("sound", "lute"), -10.0)
	match str(def.get("kind", "talk")):
		"flee":
			_flee_update(delta)
		"critters":
			_critters_update(delta)
		"brawl":
			_brawl_update(delta)
		"procession":
			_procession_update(delta)
		"hostile":
			_hostile_update(delta)
		"creatures":
			_creatures_update(delta)
	if data.has("follow"):
		_follow_update()
	if data.has("duel") or data.has("ambush"):
		_fight_update()
	if data.has("job"):
		_job_update()
	if data.has("escort"):
		_escort_update(delta)
	set_pieces.update(delta)
	if done:
		return
	var dur := float(def.get("duration", 180.0))
	if (far and t > 8.0) or (t > dur and not data.has("follow") and not data.has("duel") and not data.has("job") and not data.has("escort") and not set_pieces.holds()):
		var helped := outcome != "" or talked
		if def.get("ignore_tally", false) and not helped:
			finish("ignored", {"tally": {"ignored": 1}})
		elif def.get("kind", "") == "hostile" and not helped and def.has("ignored"):
			finish("ignored", def.ignored)
		else:
			finish(outcome if outcome != "" else ("left" if far else "ended"))


func _timeline(s: Dictionary) -> void:
	if s.has("spawn"):
		for a in s.spawn:
			spawn_actor(a)
	if s.has("say"):
		say(s.say[0], s.say[1])
	if s.has("anim"):
		var v: Villager = actors.get(s.anim[0])
		if v:
			v.body.play_once(s.anim[1], 0.1)
	if s.has("sound"):
		director.sfx(s.sound, -6.0)
	if s.has("leave"):
		leave(s.leave)
	if s.has("outcome"):
		finish(str(s.outcome))


## Ends the event: remembers how it went, then clears everything away.
func finish(how: String, result: Dictionary = {}) -> void:
	if done:
		return
	done = true
	outcome = how
	if not result.is_empty():
		apply(result, null)
	var tally: Dictionary = def.get("tally", {})
	director.memory.record(str(def.id), how, director.day(), tally if how != "left" else {})
	set_pieces.end()
	_release_crowd()
	for a in actors.keys():
		leave([a])
	for f in foes:
		if is_instance_valid(f):
			f.queue_free()
	for c in creatures:
		if is_instance_valid(c) and c.alive():
			c.queue_free()
	finished.emit(how)
	get_tree().create_timer(14.0).timeout.connect(queue_free)


# ---------- Conversation ----------

## The conversation with one of the event's people (Services, role "event").
func talk(v: Villager) -> Dictionary:
	var aid: String = v.get_meta("actor", "")
	if data.has("say_next_" + aid):
		var nxt: Dictionary = data["say_next_" + aid]
		data.erase("say_next_" + aid)
		return nxt
	var t_def: Dictionary = def.get("talk", {})
	if set_pieces.talk_override(aid) != {}:
		return set_pieces.talk_override(aid)
	if t_def.is_empty() or (t_def.has("talk_to") and t_def.talk_to != aid) or (not t_def.has("talk_to") and aid != str(def.actors[0].id)):
		return {"lines": [_ambient_line(aid)]}
	talked = true
	var lines: Array = []
	for l in t_def.get("lines", []):
		lines.append(str(l).replace("{title}", director.memory.title() if director.memory.title() != "" else "the Wanderer"))
	var choices: Array = t_def.get("choices", [])
	if choices.is_empty():
		return {"lines": lines}
	var texts: Array = []
	for c in choices:
		texts.append(c.text)
	return {"lines": lines, "choices": texts, "on_choice": func(i: int) -> Dictionary: return choose(choices[i], v)}


func _ambient_line(aid: String) -> String:
	var v: Villager = actors.get(aid)
	return "*%s is busy.*" % (v.display_name if v else "They")


## What a choice leads to (also used directly by tests).
func choose(c: Dictionary, v: Villager) -> Dictionary:
	var r := c.duplicate(true)
	if c.has("by_variant"):
		r.merge(c.by_variant.get(variant, {}), true)
	if r.has("cost") and director.state.coins < int(r.cost):
		return {"lines": ["You don't have %d coins." % int(r.cost)]}
	if r.has("need_item") and director.state.count(r.need_item) <= 0:
		return {"lines": ["You don't have a %s." % director.state.item_name(r.need_item)]}
	if r.has("need_kind") and _item_of_kind(str(r.need_kind)) == "":
		return {"lines": ["You don't have anything like that."]}
	if r.has("cost"):
		director.state.add_coins(-int(r.cost))
	if r.has("take_item"):
		director.state.remove_item(r.take_item)
	if r.has("take_kind"):
		director.state.remove_item(_item_of_kind(str(r.take_kind)))
	return apply(r, v)


func _item_of_kind(kind: String) -> String:
	for id in director.state.items:
		if director.state.item(id).get("kind", "") == kind and director.state.count(id) > 0:
			return id
	return ""


## Applies a result: rewards, standing, memory, chains and what happens next.
func apply(r: Dictionary, v: Villager) -> Dictionary:
	var st := director.state
	if r.has("reward"):
		var rw: Dictionary = r.reward
		if rw.get("coins_back", false) and _stolen > 0:
			st.add_coins(_stolen)
			_stolen = 0
		if rw.has("coins"):
			st.add_coins(int(rw.coins))
		if rw.has("xp"):
			st.add_xp(int(rw.xp))
		for id in rw.get("items", {}):
			st.add_item(id, int(rw.items[id]))
	if r.has("rep") and director.rep:
		for f in r.rep:
			director.rep.add(f, float(r.rep[f]), str(def.get("name", "")))
	for k in r.get("tally", {}):
		director.memory.add(k, int(r.tally[k]))
	if r.has("chain"):
		director.memory.set_chain(str(r.chain.id), int(r.chain.stage))
	if r.has("lore"):
		st.add_note("lore", str(r.lore), "\n".join(r.get("reply", [])))
	if r.has("gamble"):
		var win := director.rng.randf() < float(r.gamble.chance)
		if win:
			st.add_coins(int(r.gamble.win))
		r["reply"] = ["*Big Hob lands a haymaker; you collect your winnings*"] if win else ["*Big Hob goes down like a sack of flour; there goes your coin*"]
	if r.get("heal", false):
		director.player.heal_left += director.player.max_health
	if r.get("rumour", false):
		var rm: Dictionary = director.world.expansion.tavern.rumour(["They say the lake was a valley once. Before the Shattering."]) if director.world.expansion and director.world.expansion.tavern else {}
		r["reply"] = rm.get("lines", ["Nothing worth two coins today."])
	if r.get("show_cut", false):
		director.player.attack_pressed = true
		for k in actors:
			if is_instance_valid(actors[k]):
				actors[k].body.play_once("Cheer", 0.1)
	if r.get("imitate", false):
		set_pieces.imitate()
	if r.get("dance", false):
		director.player.body.play_once("Cheer", 0.1)
	if r.get("repair", false):
		set_pieces.repair()
	if r.has("leave"):
		leave(r.leave)
	if r.get("critters_leave", false):
		for c in critters:
			if is_instance_valid(c):
				c.run_off(director.player.global_position)
	if r.get("end_brawl", false):
		data["brawl_over"] = true
	if r.has("hostile"):
		_turn_hostile(r)
	if r.has("follow"):
		data["follow"] = r.follow
		data["follower"] = v
	if r.has("duel"):
		_start_duel(r.duel, v)
	if r.has("job"):
		_start_job(r.job)
	if r.has("escort"):
		data["escort"] = r.escort
		data["escort_t"] = 0.0
		data["escort_who"] = v
	if r.has("deliver"):
		director.deliveries.append(r.deliver)
	if r.has("wrestle"):
		set_pieces.wrestle(r.wrestle, v)
	if r.has("contest"):
		set_pieces.fishing_contest()
	if r.get("vanish", false):
		for k in actors:
			if is_instance_valid(actors[k]):
				director.story.remove_villager(actors[k].id)
		actors.clear()
	if r.has("start"):
		director.start.call_deferred(str(r.start))
	var out := str(r.get("outcome", ""))
	if out != "":
		outcome = out
	var reply: Array = r.get("reply", r.get("lines", []))
	var next: Dictionary = {"lines": reply} if not reply.is_empty() else {}
	if r.get("end", true) and out != "" and not r.has("follow") and not r.has("duel") and not r.has("job") and not r.has("escort") and not r.has("hostile") and not r.has("wrestle") and not r.has("contest"):
		finish.call_deferred(out)
	elif not r.get("end", true) and v and not r.has("choices"):
		# More to say: talk to them again for the other choices.
		pass
	if r.has("toast"):
		director.hud.toast(str(r.toast), "quest")
	return next


# ---------- Flee (pickpocket) ----------

func _flee_begin() -> void:
	var thief: Villager = actors.values()[0]
	var steal: Array = def.get("steal", [0, 0])
	if steal[1] > 0:
		_stolen = mini(director.state.coins, director.rng.randi_range(int(steal[0]), int(steal[1])))
		director.state.add_coins(-_stolen, true)
		director.hud.toast("-%d coins" % _stolen, "warn")
	thief.cfg.walk_anim = "Sprint"
	thief.cfg.walk_speed = float(def.get("speed", 5.4))
	data["thief"] = thief


func _flee_update(_delta: float) -> void:
	var thief: Villager = data.get("thief")
	if thief == null or not is_instance_valid(thief):
		return
	var p := director.player.global_position
	var d := thief.global_position.distance_to(p)
	if d < float(def.get("catch_radius", 1.9)) or data.get("struck", false):
		# Caught: he hands it back.
		thief.cfg.walk_anim = "Walk"
		thief.walking = false
		thief.path = []
		var res: Dictionary = def.get("caught", {})
		data.erase("thief")
		director.story.open({"speaker": thief.display_name, "lines": res.get("lines", ["Here, take it!"])}, thief)
		apply(res, thief)
		finish(str(res.get("outcome", "caught")))
		return
	if d > float(def.get("escape", 60.0)) or t > float(def.get("tire_after", 22.0)) * 2.5:
		var res2: Dictionary = def.get("escaped", {})
		director.hud.toast(str(res2.get("toast", "They got away.")), "warn")
		finish(str(res2.get("outcome", "escaped")))
		return
	# Keep running away from you (slowing once tired).
	if t > float(def.get("tire_after", 22.0)):
		thief.cfg.walk_speed = float(def.get("speed", 5.4)) * 0.55
	if thief.path.is_empty() or thief.global_position.distance_to(thief.path[-1]) < 3.0:
		var away := (thief.global_position - p) * Vector3(1, 0, 1)
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		for k in 7:
			var dir := away.rotated(Vector3.UP, (k - 3) * 0.35)
			var dest := thief.global_position + dir * 12.0
			if not thief._deep_at(dest) and director.data.terrain_height(dest.x, dest.z) > -50.0:
				thief.path = [dest]
				thief.walking = true
				break


# ---------- Critters (hens, a goat, a dog, a horse) ----------

func _critters_begin() -> void:
	var n := int(def.get("count", 1))
	for i in n:
		var a := TAU * i / n
		var r := float(def.get("spread", 4.0)) * (0.4 + 0.6 * director.rng.randf()) if n > 1 or def.has("spread") else 0.0
		var at := spot([cos(a) * r, 2.0 + sin(a) * r])
		var c := _critter(str(def.critter), at, def.get("still", false), 0.0)
		c.perch = float(def.get("perch", 0.0))
		c.flee_on_approach = float(def.get("flee_on_approach", 0.0))
		c.swim = def.get("swim", false)
		c.lead = def.get("lead", false)


func _critters_update(_delta: float) -> void:
	if critters.is_empty():
		return
	var p := director.player.global_position
	var left := 0
	for c in critters:
		if not is_instance_valid(c) or c.caught:
			continue
		left += 1
		var r := float(def.get("catch_radius", 1.3))
		if c.lead:
			if c.following and actors.size() > 0 and c.global_position.distance_to((actors.values()[0] as Villager).global_position) < 4.5:
				c.caught = true
				left -= 1
		elif r > 0.0 and c.global_position.distance_to(p) < r:
			c.catch_it()
			left -= 1
			director.sfx("chicken" if c.kind == "chicken" else "dog_bark", -8.0)
		elif c.flee_on_approach > 0.0 and c.global_position.distance_to(p) < c.flee_on_approach and not c.fled:
			c.run_off(p)
			var res: Dictionary = def.get("shooed", {})
			if not res.is_empty():
				var owner: Villager = actors.values()[0] if actors.size() > 0 else null
				director.story.open({"speaker": owner.display_name if owner else "", "lines": res.get("lines", [])}, owner)
				apply(res, owner)
				finish(str(res.get("outcome", "shooed")))
				return
	if left == 0 and (float(def.get("catch_radius", 1.3)) > 0.0 or def.get("lead", false)):
		var res2: Dictionary = def.get("all_caught", {})
		var owner2: Villager = actors.values()[0] if actors.size() > 0 else null
		if not res2.is_empty():
			director.story.open({"speaker": owner2.display_name if owner2 else "", "lines": res2.get("lines", [])}, owner2)
		apply(res2, owner2)
		finish(str(res2.get("outcome", "caught")))
	elif t > float(def.get("duration", 120.0)) - 1.0 and def.has("timeout"):
		director.hud.toast(str(def.timeout.get("toast", "")), "")
		finish(str(def.timeout.get("outcome", "timeout")))


# ---------- Brawl / argument ----------

func _brawl_begin() -> void:
	for pair in def.get("pairs", []):
		var a: Villager = actors.get(pair[0])
		var b: Villager = actors.get(pair[1])
		if a and b:
			a.look_at_target = b
			b.look_at_target = a
	data["brawl_t"] = 0.0


func _brawl_update(delta: float) -> void:
	if data.get("brawl_over", false):
		for k in actors:
			var v: Villager = actors[k]
			if is_instance_valid(v):
				v.look_at_target = null
				v.cfg.idle_anim = "Idle_Talking"
		return
	data.brawl_t = float(data.brawl_t) - delta
	if data.brawl_t > 0.0:
		return
	data.brawl_t = director.rng.randf_range(0.7, 1.4)
	var verbal: bool = def.get("verbal", false)
	var swords: bool = def.get("swords", false)
	for pair in def.get("pairs", []):
		var a: Villager = actors.get(pair[0])
		var b: Villager = actors.get(pair[1])
		if a == null or b == null:
			continue
		var hitter: Villager = a if director.rng.randf() < 0.5 else b
		var other: Villager = b if hitter == a else a
		if verbal:
			hitter.body.play_once(["Taunt", "Idle_Talking", "Cheer"][director.rng.randi() % 3], 0.2)
		elif swords:
			hitter.body.set_sword_drawn(true)
			other.body.set_sword_drawn(true)
			hitter.body.play_once(["Sword_Slash1", "Sword_Slash2", "Sword_Slash4"][director.rng.randi() % 3], 0.1)
			other.body.play_once("Sword_Block", 0.1)
			if director.player.global_position.distance_to(anchor) < 25.0:
				director.sfx("block", -12.0)
		else:
			hitter.body.play_once(["Punch_Jab", "Punch_Cross", "Punch_Hook"][director.rng.randi() % 3], 0.1)
			other.body.play_once("Hit_Head" if director.rng.randf() < 0.6 else "Fight_Slip", 0.1)
			if director.player.global_position.distance_to(anchor) < 25.0:
				director.sfx("punch_hit", -10.0)


# ---------- Procession ----------

func _procession_begin() -> void:
	var dir := facing * Vector3(1, 0, 0)   # across your path
	var walk := float(def.get("walk", 40.0))
	for k in actors:
		var v: Villager = actors[k]
		v.cfg.walk_speed = float(def.get("speed", 0.9))
		var dest := v.global_position + dir * walk
		v.path = [dest]
		v.walking = true
		if def.get("ghost", false):
			v.cfg.walk_anim = "Walk"


func _procession_update(_delta: float) -> void:
	if def.get("ghost", false):
		# The dead fade if you come too close.
		var vr := float(def.get("vanish_radius", 4.0))
		for k in actors.keys():
			var v: Villager = actors[k]
			if is_instance_valid(v) and v.global_position.distance_to(director.player.global_position) < vr and k != str(def.get("talk", {}).get("talk_to", "")):
				director.story.remove_villager(v.id)
				actors.erase(k)
	for k in actors:
		var v: Villager = actors[k]
		if is_instance_valid(v) and not v.walking and not v.talking:
			v.body.play(v.cfg.get("idle_anim", "Idle"), 0.3)


# ---------- Foes ----------

func _hostile_begin() -> void:
	for f in def.get("foes", []):
		_spawn_foe(f, spot(f.get("at", [0, 0])))
	data["fight"] = true


func _spawn_foe(f: Dictionary, at: Vector3) -> Node3D:
	var enc: Encounters = director.world.expansion.encounters if director.world.expansion else null
	if enc == null:
		return null
	var c: Dictionary = enc.cfg.bandit.duplicate(true)
	c.name = f.get("name", "Bandit")
	c.hp = float(c.hp) * float(f.get("hp", 1.0))
	c.power = float(c.power) * float(f.get("power", 1.0))
	c.speed = float(c.speed) * float(f.get("speed", 1.0))
	for k in ["block", "counter"]:
		if f.has(k):
			c[k] = float(f[k])
	if f.has("outfit"):
		c.outfit = director.outfit(str(f.outfit), hash(str(f.name)))
	elif f.get("preset", "bandit") != "bandit":
		c.outfit = director.outfit(str(f.preset), hash(str(f.name)))
	var b := Encounters.Bandit.new()
	director.world.add_child(b)
	b.setup_bandit(c, director.player, director.rng.randi() % 1000)
	b.global_position = at + Vector3(0, 0.2, 0)
	foes.append(b)
	return b


func _turn_hostile(r: Dictionary) -> void:
	var ids: Array = actors.keys() if r.hostile is bool else r.hostile
	for id in ids:
		var v: Villager = actors.get(id)
		if v == null:
			continue
		var preset: String = v.cfg.get("outfit_preset", "bandit")
		_spawn_foe({"name": v.display_name, "outfit": "bandit"}, v.global_position)
		director.story.remove_villager(v.id)
		actors.erase(id)
	for k in int(r.get("spawn_foes", 0)):
		_spawn_foe({"name": "Bandit"}, spot([-4.0 + k * 8.0, -3.0]))
	data["ambush"] = true
	if r.get("first_strike", false):
		for f in foes:
			if f.has_method("stagger"):
				f.stagger()


func _start_duel(d: Dictionary, v: Villager) -> void:
	var vs: String = d.get("vs", v.get_meta("actor", "") if v else "")
	var who: Villager = actors.get(vs)
	var at := who.global_position if who else spot([0, 0])
	var name: String = who.display_name if who else "Duellist"
	if who:
		director.story.remove_villager(who.id)
		actors.erase(vs)
	var preset := str(d.get("preset", "swordsman"))
	if d.get("legend", false):
		preset = director.knight_look()
	var f := _spawn_foe({"name": name, "preset": preset, "hp": d.get("hp", 1.5), "power": d.get("power", 1.0), "speed": d.get("speed", 1.0),
		"block": d.get("block", 0.3), "counter": d.get("counter", 0.3)}, at)
	data["duel"] = d
	data["duel_foe"] = f
	director.hud.show_banner(def.get("name", "A duel"), "Fight!")


func _fight_update() -> void:
	if foes.is_empty() or not foes.all(func(f) -> bool: return not is_instance_valid(f) or f.fled):
		return
	if data.has("duel"):
		var d: Dictionary = data.duel
		data.erase("duel")
		director.story.open({"speaker": def.get("name", ""), "lines": d.get("lines", ["Well fought."])})
		apply({"reward": d.get("reward", {}), "tally": d.get("tally", {}), "rep": d.get("rep", {})}, null)
		finish("won")
		return
	data.erase("ambush")
	var won: Dictionary = def.get("won", {"toast": "They run off.", "reward": {"xp": 40}, "outcome": "beaten"})
	_won(won)


func _hostile_update(_delta: float) -> void:
	if data.get("fight", false) and not foes.is_empty() and foes.all(func(f) -> bool: return not is_instance_valid(f) or f.fled):
		data.erase("fight")
		_won(def.get("won", {"toast": "They're beaten.", "outcome": "beaten"}))


func _won(won: Dictionary) -> void:
	var who: Villager = actors.get(won.get("talk_to", ""))
	if won.has("lines") and who:
		who.cfg.idle_anim = "Idle_Talking"
		director.story.open({"speaker": who.display_name, "lines": won.lines}, who)
	elif won.has("toast"):
		director.hud.toast(str(won.toast), "level")
	apply(won, who)
	finish(str(won.get("outcome", "beaten")))


# ---------- Following, jobs and escorts ----------

func _follow_update() -> void:
	var f: Dictionary = data.follow
	var v: Villager = data.get("follower")
	if v == null or not is_instance_valid(v):
		data.erase("follow")
		return
	var p := director.player.global_position
	if v.global_position.distance_to(p) > 3.0:
		v.path = [p]
		v.walking = true
		v.cfg.walk_speed = 2.6 if v.global_position.distance_to(p) < 9.0 else 4.5
		v.cfg.walk_anim = "Walk" if v.global_position.distance_to(p) < 9.0 else "Jog_Fwd"
	for place in f.get("to", []):
		if director.near_place(str(place), v.global_position, 45.0):
			data.erase("follow")
			director.story.open({"speaker": v.display_name, "lines": f.get("lines", ["Thank you."])}, v)
			apply({"reward": f.get("reward", {}), "rep": f.get("rep", {}), "tally": {"helped": 1}}, v)
			finish("escorted")
			return


func _start_job(j: Dictionary) -> void:
	var den := spot([0, 22])
	for g in j.get("groups", []):
		for i in int(g[1]):
			var c: Creature = director.world.features.spawn_creature(str(g[0]), den + Vector3(cos(i * 1.7) * 4.0, 0.3, sin(i * 1.7) * 4.0), "event:job")
			if c:
				creatures.append(c)
	for a in j.get("allies", []):
		var v: Villager = actors.get(a)
		if v:
			v.role = "guard"   # mercenaries fight monsters like the town guard does
			v.cfg.guard_damage = 14.0
			v.path = [den]
			v.walking = true
	data["job"] = j


func _job_update() -> void:
	if creatures.is_empty() or creatures.any(func(c) -> bool: return is_instance_valid(c) and c.alive()):
		return
	var j: Dictionary = data.job
	data.erase("job")
	director.story.open({"speaker": def.get("name", ""), "lines": j.get("lines", ["Good work."])})
	apply({"reward": j.get("reward", {}), "tally": {"helped": 1}}, null)
	finish("job_done")


func _escort_update(delta: float) -> void:
	var e: Dictionary = data.escort
	var v: Villager = data.get("escort_who")
	data.escort_t = float(data.escort_t) + delta
	if v and is_instance_valid(v):
		var p := director.player.global_position
		if v.global_position.distance_to(p) > 3.5:
			v.path = [p]
			v.walking = true
			v.cfg.walk_speed = 2.0
	if float(data.escort_t) > float(e.get("ambush_after", 25.0)) and not data.has("escort_ambush"):
		data["escort_ambush"] = true
		director.hud.toast("Bandits! They were waiting for the wagon!", "warn")
		for k in int(e.get("foes", 2)):
			_spawn_foe({"name": "Bandit"}, director.player.global_position + director.player.body.global_transform.basis.z * 9.0 + Vector3(k * 2.5, 0, 0))
	if data.has("escort_ambush") and foes.all(func(f) -> bool: return not is_instance_valid(f) or f.fled):
		data.erase("escort")
		director.story.open({"speaker": v.display_name if v else "", "lines": e.get("lines", ["Thank you."])}, v)
		apply({"reward": e.get("reward", {}), "tally": {"helped": 1}}, v)
		finish("escorted")


# ---------- Creatures ----------

func _creatures_begin() -> void:
	var mode := str(def.get("mode", "fight"))
	var groups: Array = def.get("groups", [])
	var feats: WorldFeatures = director.world.features
	var sides: Array = []
	for gi in groups.size():
		var g: Array = groups[gi]
		var side: Array = []
		for i in int(g[1]):
			var off: Array = [(-6.0 if gi == 0 else 6.0) + i * 1.4, 8.0 + i * 1.2] if mode == "fight" else [i * 2.0 - g[1], 10.0 + i]
			if mode == "cross" or mode == "migrate":
				off = [-30.0 - i * 3.0, 14.0 + i * 1.5]
			var at := spot(off)
			var c: Creature = feats.spawn_creature(str(g[0]), at, "event:" + str(def.id), def.get("elite", {}))
			if c == null:
				continue
			creatures.append(c)
			side.append(c)
			match mode:
				"fight":
					c.cfg.aggro_radius = 0.0
				"cross", "migrate":
					c.temper = "threaten" if mode == "cross" else "flee"
					c.cfg.aggro_radius = 0.0
					c.cfg.leash = 400.0
					c.target = spot([40.0 - i * 3.0, 14.0 + i * 1.5])
					c.home = c.target
					c.state = Creature.State.WALK
				"hunt", "shy":
					c.temper = "flee"
					c.cfg.aggro_radius = 0.0
					c.cfg.flee_radius = 9.0 if mode == "hunt" else 1.5
				"thief":
					c.cfg.aggro_radius = 0.0
		sides.append(side)
	data["sides"] = sides
	if mode == "fight" and sides.size() == 2:
		for c in sides[0]:
			c.threat = sides[1][0] if not sides[1].is_empty() else director.player
		for c in sides[1]:
			c.threat = sides[0][0] if not sides[0].is_empty() else director.player
	if mode == "thief":
		var fish := _item_of_kind("fish")
		if fish != "":
			director.state.remove_item(fish)
			data["stolen_fish"] = fish
		for c in creatures:
			c.temper = "flee"
			c.scared = 30.0
			c.state = Creature.State.FLEE


func _creatures_update(_delta: float) -> void:
	var mode := str(def.get("mode", "fight"))
	var p := director.player
	var alive := creatures.filter(func(c) -> bool: return is_instance_valid(c) and c.alive())
	match mode:
		"fight":
			# They fight each other until you come close; then you're the threat.
			for c in alive:
				if c.global_position.distance_to(p.global_position) < 10.0 and c.threat != p:
					c.threat = p
					c.cfg.aggro_radius = 18.0
				elif c.threat != p and c.state in [Creature.State.IDLE, Creature.State.GRAZE, Creature.State.WALK, Creature.State.RETURN] and is_instance_valid(c.threat):
					c.state = Creature.State.CHASE
					c.timer = 8.0
		"hunt":
			var deer: Array = data.sides[0] if data.has("sides") else []
			if not deer.is_empty() and is_instance_valid(deer[0]) and not deer[0].alive() and not data.has("hunted"):
				data["hunted"] = true
				_won(def.get("won", {}))
				return
			for k in actors:
				var v: Villager = actors[k]
				if not deer.is_empty() and is_instance_valid(deer[0]) and deer[0].alive():
					v.path = [deer[0].global_position]
					v.walking = true
					v.cfg.walk_speed = 3.0
					v.cfg.walk_anim = "Jog_Fwd"
		"shy":
			# Walk up slowly (no sprinting, weapons away) and it lets you close.
			for c in alive:
				var d: float = c.global_position.distance_to(p.global_position)
				var calm := Vector2(p.velocity.x, p.velocity.z).length() < p.jog_speed and not (p.gun and p.gun.drawn) and p.swing < 0
				c.cfg.flee_radius = 1.0 if calm else 12.0
				if d < float(def.get("approach", 4.0)) and calm and not data.has("befriended"):
					data["befriended"] = true
					_won(def.get("won", {}))
					c.queue_free()
					return
		"thief":
			if data.has("stolen_fish") and alive.is_empty():
				director.state.add_item(data.stolen_fish, 1)
				director.hud.toast("You get your fish back.", "item")
				data.erase("stolen_fish")
				finish("recovered")
	if mode == "fight" and alive.is_empty() and t > 3.0:
		finish("cleared")


## A small animal made from simple shapes: hens, a goat, a dog, a donkey, a horse, otters.
class EventCritter:
	extends Node3D
	var ev: WorldEvent
	var kind := "chicken"
	var still := false
	var speed := 3.4
	var perch := 0.0
	var flee_on_approach := 0.0
	var swim := false
	var lead := false
	var following := false
	var caught := false
	var fled := false
	var _t := 0.0
	var _dir := Vector3.FORWARD
	var _wander := 0.0
	var _legs: Array[Node3D] = []

	func build(k: String) -> void:
		kind = k
		var col: Color = {"chicken": Color(0.95, 0.9, 0.82), "goat": Color(0.85, 0.8, 0.7), "dog": Color(0.55, 0.4, 0.25), "donkey": Color(0.5, 0.47, 0.44),
			"horse": Color(0.45, 0.3, 0.18), "otter": Color(0.35, 0.25, 0.16)}.get(k, Color(0.6, 0.5, 0.4))
		var size: Vector3 = {"chicken": Vector3(0.25, 0.28, 0.38), "goat": Vector3(0.38, 0.5, 0.9), "dog": Vector3(0.3, 0.38, 0.75), "donkey": Vector3(0.5, 0.7, 1.3),
			"horse": Vector3(0.6, 0.85, 1.7), "otter": Vector3(0.22, 0.2, 0.7)}.get(k, Vector3(0.3, 0.3, 0.6))
		var mat := Structures.plain(col, 0.9)
		var leg_h: float = size.y * 0.9 if k != "otter" else 0.05
		Structures.box(self, size, Vector3(0, leg_h + size.y * 0.5, 0), mat)
		var head := Vector3(0, leg_h + size.y * 0.95, size.z * 0.55)
		Structures.box(self, Vector3(size.x * 0.8, size.y * 0.6, size.z * 0.35), head, mat)
		if k == "chicken":
			Structures.box(self, Vector3(0.06, 0.08, 0.08), head + Vector3(0, 0.08, 0.1), Structures.plain(Color(0.85, 0.15, 0.1)))
			Structures.box(self, Vector3(0.05, 0.04, 0.08), head + Vector3(0, -0.02, 0.14), Structures.plain(Color(0.95, 0.7, 0.2)))
		if k in ["goat", "donkey"]:
			for s in [-1.0, 1.0]:
				Structures.box(self, Vector3(0.05, 0.2, 0.05), head + Vector3(s * 0.1, size.y * 0.35, 0), Structures.plain(Color(0.3, 0.28, 0.25)), Vector3(0, 0, s * 0.3))
		if k == "dog":
			Structures.box(self, Vector3(0.08, 0.08, 0.25), head + Vector3(0, -0.05, 0.25), Structures.plain(Color(0.4, 0.25, 0.15)))   # the shoe
		if k == "horse":
			Structures.box(self, Vector3(size.x * 0.5, size.y * 0.9, size.z * 0.35), head + Vector3(0, 0.25, 0.25), mat, Vector3(-0.5, 0, 0))
		for i in 4 if k != "chicken" else 2:
			var x: float = (size.x * 0.35) * (1.0 if i % 2 == 0 else -1.0)
			var z: float = (size.z * 0.35) * (1.0 if i < 2 else -1.0) if k != "chicken" else 0.0
			var leg := Node3D.new()
			add_child(leg)
			leg.position = Vector3(x, leg_h, z)
			Structures.box(leg, Vector3(0.05 if k == "chicken" else size.x * 0.22, leg_h, 0.05 if k == "chicken" else size.x * 0.22), Vector3(0, -leg_h * 0.5, 0),
				Structures.plain(Color(0.9, 0.7, 0.2)) if k == "chicken" else mat)
			_legs.append(leg)

	func catch_it() -> void:
		caught = true
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3)
		tw.tween_callback(queue_free)

	func run_off(from: Vector3) -> void:
		fled = true
		still = false
		perch = 0.0
		_dir = ((global_position - from) * Vector3(1, 0, 1)).normalized()
		_wander = 99.0

	func _process(delta: float) -> void:
		if caught or ev == null or ev.director == null:
			return
		_t += delta
		var p := ev.director.player.global_position
		var d := global_position.distance_to(p)
		var move := 0.0
		if lead:
			if d < 3.0:
				following = true
			if following and d > 2.2:
				_dir = ((p - global_position) * Vector3(1, 0, 1)).normalized()
				move = minf(speed, d)
		elif fled:
			move = speed * 1.2
		elif not still:
			_wander -= delta
			if d < 6.0:
				_dir = ((global_position - p) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, sin(_t * 3.0) * 0.6)
				move = speed
			elif _wander <= 0.0:
				_wander = randf_range(1.0, 3.0)
				_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
			else:
				move = speed * 0.25
		if move > 0.0:
			var nxt := global_position + _dir * move * delta
			var deep := Water.depth_at(Vector3(nxt.x, ev.director.data.height(nxt.x, nxt.z), nxt.z)) > 0.4
			if deep != swim:
				_dir = -_dir   # hens don't swim; otters don't walk far
			else:
				global_position = nxt
			rotation.y = lerp_angle(rotation.y, atan2(_dir.x, _dir.z), 1.0 - exp(-8.0 * delta))
		var g := ev.director.data.height(global_position.x, global_position.z)
		global_position.y = (Player.surface_y(global_position) - 0.15 if swim and Player.surface_y(global_position) != -INF else g) + perch
		for i in _legs.size():
			_legs[i].rotation.x = sin(_t * 14.0 + i * PI) * 0.6 * clampf(move, 0.0, 1.0)
		if fled and d > 40.0:
			queue_free()
