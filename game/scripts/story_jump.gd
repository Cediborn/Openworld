class_name StoryJump
extends RefCounted
## For trying the game out (the Story tab of the DEV panel): puts the main story at the start of a
## chapter, as if you had played everything before it. What it was in the middle of is gone, so it
## is best done in a new game.

const ROAD := ["last_quiet_day", "empty_pen", "under_the_hill", "empty_watch", "stone_hart", "the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt", "the_iron_crown", "who_wears_it",
	"no_such_person", "straw_hat", "off_the_map", "first_and_last", "nightfall", "one_line"]
## Quest, what it is about, the hour, and the level you have at least.
const CHAPTERS := [
	["the_mark", "The Mark: Aldric and the first power", 10.0, 6],
	["the_falconer", "The King's Falconer: finding Maelis", 10.0, 6],
	["word_from_the_crown", "Word from the Crown: the forty knights", 18.4, 7],
	["house_of_valcourt", "The House of Valcourt: three ways in", 9.0, 7],
	["the_iron_crown", "The Iron Crown: Lord Odran", 16.1, 8],
	["who_wears_it", "Who Wears It: the choice", 17.0, 9],
	["no_such_person", "Act 2. No Such Person: nineteen letters", 9.5, 9],
	["straw_hat", "The Man in the Straw Hat: Kaizen", 16.6, 10],
	["off_the_map", "The Road Off the Map: Tsukimi", 9.5, 10],
	["first_and_last", "First and Last: the two lions", 10.0, 11],
	["nightfall", "Nightfall: Kage", 15.0, 12],
	["one_line", "One Line: the choice", 5.2, 12],
]
## What the choices on the way are taken to have been.
const CHOICES := {"perrin": "tell", "maelis_promise": "given"}
const CHOICES_2 := {"kaizen_asked": "together"}
## Marks of the way there that no quest step names.
const OTHERS := ["oath_lesson_begun", "perrin_free", "roll_begun", "crown", "crown_how", "crown_settled", "odran_heard", "tax_pay", "valcourt_book", "marr_turned",
	"elara_came_east", "ume_taken", "ronin", "scraps_all", "scraps_told", "honour", "kage_heard"]


## Goes there. Returns false if there is no such chapter.
static func to(world: Node, quest: String) -> bool:
	var ch: Array = []
	for c: Array in CHAPTERS:
		if c[0] == quest:
			ch = c
	var act := ActOne.instance
	if ch.is_empty() or act == null:
		return false
	var q: Quests = world.quests
	var s: GameState = world.state
	var p: Player = world.player
	world.leave_off()
	# This chapter and what comes after it: not yet.
	var n := ROAD.find(quest)
	for id: String in ROAD.slice(n):
		if q.is_active(id):
			q._leave_step(id)
		q.q.erase(id)
		for f in _flags(q.defs[id]):
			s.flags.erase(f)
	for f: String in OTHERS + CHOICES.keys() + CHOICES_2.keys():
		s.flags.erase(f)
	for key in ["gate.free", "gate.due", "roost.1.day", "roost.2.day", "roost.3.day", "roost.4.day"]:
		RegionStore.put("eastern_isles", key, false if key.begins_with("gate") else -1)
	# Everything before it: done.
	for id: String in ROAD.slice(0, n):
		if q.is_active(id):
			q._leave_step(id)
		q.q[id] = {"state": "completed", "step": q.defs[id].steps.size(), "prog": {}, "rewarded": true}
		for f in _flags(q.defs[id]):
			s.set_flag(f)
	for f in ["oath_mark", "act1_begun", "muster_roll", "companion_ready"]:
		s.set_flag(f)
	for key in ["free", "stage", "broken"]:
		RegionStore.put("western_crowns", "ring." + key, {"free": true, "stage": 3, "broken": []}[key])
	if n > ROAD.find("the_falconer"):
		s.flags.merge(CHOICES, true)
		s.set_flag("perrin_free")
	if n > ROAD.find("house_of_valcourt"):
		s.set_flag("valcourt_book")      # (two of the three ways: three of his guard are left)
		s.set_flag("marr_turned")
	if n > ROAD.find("the_mark"):
		Skills.grant(s, "o_guard")
		s.oath_power = "oathguard"
	if n > ROAD.find("the_iron_crown"):
		Skills.grant(s, "o_binding")
	if n > ROAD.find("who_wears_it"):
		s.flags["crown"] = "maelis"
		s.set_flag("crown_settled")
	if n > ROAD.find("straw_hat"):
		s.flags.merge(CHOICES_2, true)
		s.set_flag("ume_taken")
		s.flags["ronin"] = "with"
	if n > ROAD.find("off_the_map"):
		s.set_flag("scraps_all")
		s.set_flag("scraps_told")
	if n > ROAD.find("first_and_last"):
		RegionStore.put("eastern_isles", "gate.free", true)
		Skills.grant(s, "h_step")
	if Ronin.ronin:
		Ronin.ronin._sync()
	while s.level < int(ch[3]):
		s.add_xp(s.xp_for_next() - s.xp)
	if s.count("potion") < 6:
		s.add_item("potion", 6 - s.count("potion"), true)
	s.changed.emit()
	if Companion.instance and not Companion.with_you():
		Companion.instance.join(true)
	q.start(quest, true)
	q.tracked = quest
	q.quest_changed.emit()
	# And there you are.
	var spot := _spot(act, quest)
	world.sky.time_of_day = float(ch[2])
	Villager.hour = float(ch[2])
	p.respawn(spot[0] + Vector3.UP * 0.2)
	var way: Vector3 = spot[1] - spot[0]
	p.yaw = atan2(-way.x, -way.z)
	p.body.rotation.y = p.yaw + PI
	p.health = p.max_health
	return true


## Every flag that a quest leaves behind it.
static func _flags(d: Dictionary) -> Array:
	var out: Array = d.get("on_complete_flags", []).duplicate()
	for step: Dictionary in d.steps:
		if step.get("type", "") == "flag" and step.has("flag"):
			out.append(step.flag)
		if step.has("set_flag"):
			out.append(step.set_flag)
		for g: Dictionary in step.get("goals", []):
			if g.get("type", "") == "flag" and not g.get("optional", false) and g.flag != "honour":
				out.append(g.flag)
	return out


## [where you stand, what you look at].
static func _spot(act: ActOne, quest: String) -> Array:
	match quest:
		"the_mark":
			return [act.ground(-268.0, -16.0), act.ground(-256.0, -7.0)]
		"the_falconer":
			return [act.ground(-290.0, 184.0), act.ground(-290.0, 148.0)]
		"word_from_the_crown", "house_of_valcourt":
			var m := LastMuster.instance
			return [m.spot(4.0, 10.0), m.spot(0.0, 0.0)]
		"the_iron_crown":
			return [act.ways.hall(0.0, 0.0, 54.0), act.ways.hall(0.0, 0.0, 0.0)]
		"who_wears_it":
			return [act.ways.hall(1.0, -0.5, 26.0), act.ways.hall(0.0, -0.5, 0.0)]
	var two := ActTwo.instance
	match quest:
		"no_such_person":
			var v: Villager = act.story.by_id.get("keep_captain")
			var at := v.global_position if v else act.ground(0.0, 336.0)
			return [at + Vector3(2.4, 0, 2.4), at]
		"straw_hat":
			return [two.out(3.0, -10.0), two.out(6.0, -4.0)]
		"off_the_map":
			return [two.on_plan("ts", 1.0, 450.0), two.on_plan("ts", 0.6, 436.0)]
		"first_and_last":
			return [two.on_plan("ts", 22.0, -40.0), two.on_plan("ts", 22.0, -90.0)]
		"nightfall":
			return [two.out(1.0, 44.0), two.out(1.9, 50.4)]
	return [two.out(1.0, -51.0), two.out(0.0, -57.0)]
