class_name Skills
extends RefCounted
## The skill trees (data/skills.json): which skills a hero could learn, what they have
## learned (GameState.skills), and the perks that come of it, added to the class's own.

## The stones of the First Oath, in the order they are found: each has a branch of its own in the file.
const STONES := ["oath", "honour", "pride", "kinship"]

static var _cfg: Dictionary = {}
static var _index := {}          # skill id -> [skill, the one before it or "", branch, class]


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json"))
		for c in _cfg["classes"]:
			for b: Dictionary in _cfg["classes"][c]:
				var before := ""
				for s: Dictionary in b.skills:
					_index[s.id] = [s, before, b.id, c]
					before = s.id
		for stone: String in STONES:      # everybody's, whatever their class
			var above := ""
			for s: Dictionary in _cfg[stone].skills:
				_index[s.id] = [s, above, stone, ""]
				above = s.id
	return _cfg


## The three branches a hero can learn.
static func branches(hero: Dictionary) -> Array:
	return cfg()["classes"].get(hero.get("class", "knight"), [])


static func skill(id: String) -> Dictionary:
	cfg()
	return _index[id][0] if _index.has(id) else {}


## Points earned so far at a level, and how many are still to spend.
static func earned(level: int) -> int:
	return maxi(0, level - 1)


## (What the story teaches costs nothing.)
static func left(state: GameState) -> int:
	return maxi(0, earned(state.level) - state.skills.filter(func(id: String) -> bool: return not skill(id).has("story")).size())


## Why a skill can't be learned now ("" = it can).
static func why_not(state: GameState, id: String) -> String:
	cfg()
	if not _index.has(id) or not _index[id][3] in ["", state.hero.get("class", "knight")]:
		return "Not for you"
	if id in state.skills:
		return "Learned"
	if skill(id).has("story"):
		return str(skill(id).story).trim_suffix(".")
	if _index[id][1] != "" and not _index[id][1] in state.skills:
		return "Learn %s first" % skill(_index[id][1]).name
	if left(state) <= 0:
		return "No points: you earn one each level"
	return ""


static func learn(state: GameState, id: String) -> bool:
	if why_not(state, id) != "":
		return false
	state.skills.append(id)
	var t := str(skill(id).get("tech", ""))
	if t != "" and state.technique == "":
		state.technique = t
	var p := str(skill(id).get("power", ""))
	if p != "" and state.oath_power == "":
		state.oath_power = p
	state.apply_stats()
	state.changed.emit()
	return true


## Something the story teaches: no point asked. Does nothing if it is already known, but that take_up puts its power on
## the button all the same.
static func grant(state: GameState, id: String, take_up := false) -> void:
	if skill(id).is_empty() or id in state.skills and not take_up:
		return
	if not id in state.skills:
		state.skills.append(id)
	if state.oath_power == "" or take_up:
		state.oath_power = str(skill(id).get("power", ""))
	state.apply_stats()
	state.changed.emit()


## Gives every point back (what the story taught stays).
static func forget_all(state: GameState) -> void:
	state.skills = state.skills.filter(func(id: String) -> bool: return skill(id).has("story"))
	state.technique = ""
	if not state.oath_power in powers(state):
		state.oath_power = (powers(state) + [""])[0]
	state.apply_stats()
	state.changed.emit()


## What a technique is and does (data/skills.json "techniques").
static func technique(id: String) -> Dictionary:
	return cfg().get("techniques", {}).get(id, {})


## The techniques a hero has learned.
static func techniques(state: GameState) -> Array:
	return state.skills.map(func(id: String) -> String: return str(skill(id).get("tech", ""))).filter(func(t: String) -> bool: return t != "")


## The stones that have taught this hero something.
static func stones(state: GameState) -> Array:
	return STONES.filter(func(b: String) -> bool: return cfg()[b].skills.any(func(s: Dictionary) -> bool: return s.id in state.skills))


## Has the branch of the First Oath woken?
static func awake(state: GameState) -> bool:
	return not powers(state).is_empty()


## What an Oath power is and does (data/skills.json "powers").
static func power(id: String) -> Dictionary:
	return cfg().get("powers", {}).get(id, {})


## The Oath powers a hero has.
static func powers(state: GameState) -> Array:
	return state.skills.map(func(id: String) -> String: return str(skill(id).get("power", ""))).filter(func(t: String) -> bool: return t != "")


## Everything the hero's class, skills and full set of armour give, in one table.
static func perks(state: GameState) -> Dictionary:
	var out: Dictionary = {} if state.hero.get("legacy", false) else (Hero.class_of(state.hero).get("perks", {}) as Dictionary).duplicate()
	for id in state.skills:
		_add(out, skill(id).get("perks", {}))
	var set_id := state.full_set()
	if set_id != "":
		_add(out, Armour.set_of(set_id).get("bonus", {}).get("perks", {}))
	return out


static func _add(out: Dictionary, more: Dictionary) -> void:
	for p in more:
		if p in cfg()["add"]:
			out[p] = float(out.get(p, 0.14 if p == "parry" else 0.0)) + float(more[p])
		elif p == "block" and not out.has("block"):
			pass   # nothing to better without a shield
		else:
			out[p] = float(out.get(p, 1.0)) * float(more[p])
