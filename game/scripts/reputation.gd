class_name Reputation
extends Node
## How the keep, Brickton, Lantern Bay, the Pit and Hanakawa see you
## (data/reputation.json). Brickton's standing is the village reputation the
## game already keeps (GameState.reputation) and the Pit's is the fight club
## record's; the keep and the bay are kept in GameState.flags["rep"].
## Standing rises with what you do for each (the siege, garrison contracts,
## sparring, Pit wins, festival games for the keep; helping villagers on the
## road, the tavern, discoveries for Brickton; fishing, selling fish and
## finding the bay's islands for the bay) and unlocks things: prices,
## sparring partners, a sword at the forge, free boats, better fish prices,
## the drinking contest, rumours of hidden places. See has().

signal changed(faction: String, value: int)

const NAMES := {"keep": "Vermilion Keep", "brickton": "Brickton", "bay": "Lantern Bay", "pit": "The Pit", "hanakawa": "Hanakawa", "kesargarh": "Kesargarh", "kwaeso": "Kwaeso"}

static var instance: Reputation

var cfg: Dictionary = {}
var state: GameState
var hud: Hud
var _bits := {}       # fractional gains not yet a whole point


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node) -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/reputation.json"))
	state = w.state
	hud = w.hud


func value(faction: String) -> int:
	match faction:
		"brickton":
			return state.reputation
		"pit":
			return int((state.flags.get("fight_club", {}) as Dictionary).get("rep", 0))
	return int((state.flags.get("rep", {}) as Dictionary).get(faction, 0))


## Raises (or lowers) standing; fractions add up; a new tier is announced.
func add(faction: String, amount: float, why := "") -> void:
	_bits[faction] = float(_bits.get(faction, 0.0)) + amount
	var whole := int(_bits[faction])
	if whole == 0:
		return
	_bits[faction] = float(_bits[faction]) - whole
	var before := tier(faction)
	match faction:
		"brickton":
			state.reputation += whole
		"pit":
			var r: Dictionary = state.flags.get("fight_club", {})
			r["rep"] = int(r.get("rep", 0)) + whole
			state.flags["fight_club"] = r
		_:
			var r: Dictionary = state.flags.get("rep", {})
			r[faction] = maxi(0, int(r.get(faction, 0)) + whole)
			state.flags["rep"] = r
	changed.emit(faction, value(faction))
	var after := tier(faction)
	if hud and after != before:
		hud.show_banner("%s: %s" % [NAMES[faction], after], _unlock_text(faction, value(faction)))
	elif hud and why != "" and whole > 0:
		hud.toast("%s reputation +%d (%s)" % [NAMES[faction], whole, why], "level")


## The name of your standing with a faction.
func tier(faction: String) -> String:
	var name := ""
	for t in cfg.factions[faction].tiers:
		if value(faction) >= int(t[0]):
			name = t[1]
	return name


func _unlock_text(faction: String, v: int) -> String:
	var best := ""
	var at := -1
	for k in cfg.factions[faction].unlocks:
		if int(k) <= v and int(k) > at:
			at = int(k)
			best = cfg.factions[faction].unlocks[k]
	return best


## Is this unlocked? (faction, standing needed)
func has(faction: String, need: int) -> bool:
	return value(faction) >= need


func gain(key: String) -> float:
	return float(cfg.gains.get(key, 0))


## The journal's page: each group, your standing and what it has opened up.
func report() -> String:
	var out := ""
	for f in ["keep", "brickton", "bay", "pit", "hanakawa", "kesargarh", "kwaeso"]:
		var v := value(f)
		out += "[b]%s[/b]: %s (%d)\n" % [NAMES[f], tier(f), v]
		var keys: Array = (cfg.factions[f].unlocks as Dictionary).keys()
		keys.sort_custom(func(a, b): return int(a) < int(b))
		for k in keys:
			out += "   %s %s (%s)\n" % ["✓" if v >= int(k) else "·", cfg.factions[f].unlocks[k], k]
		out += "\n"
	return out
