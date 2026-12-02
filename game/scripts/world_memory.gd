class_name WorldMemory
extends Node
## What the island remembers about you (kept in the save, GameState.flags
## "world_memory", so older saves simply start with an empty memory):
##   events  - each world event: how often it happened, when, and how it ended
##   tally   - running counts of what you did: helped, ignored, stole,
##             monsters, duels, sailors, contests lost, guards helped, Mira's visits
##   chains  - how far each event chain has got
## and what people make of it: titles ("the Duelist"), greetings that
## change with what you've done, an occasional thank-you gift, and how
## notorious you are (bounty hunters come for the notorious).
## Data: data/world_events.json "memory" (thresholds, titles, lines).

var state: GameState
var cfg: Dictionary = {}
var rng := RandomNumberGenerator.new()


func setup(gs: GameState, memory_cfg: Dictionary) -> void:
	state = gs
	cfg = memory_cfg
	rng.randomize()


func _mem() -> Dictionary:
	if not state.flags.has("world_memory") or not state.flags["world_memory"] is Dictionary:
		state.flags["world_memory"] = {"events": {}, "tally": {}, "chains": {}}
	var m: Dictionary = state.flags["world_memory"]
	for k in ["events", "tally", "chains"]:
		if not m.has(k):
			m[k] = {}
	return m


## Records how an event ended (and its day), and adds to the tallies.
func record(event_id: String, outcome: String, day: int, tally: Dictionary = {}) -> void:
	var ev: Dictionary = _mem().events
	var e: Dictionary = ev.get(event_id, {"count": 0, "outcomes": []})
	e.count = int(e.count) + 1
	e["last_day"] = day
	e["last"] = outcome
	var outs: Array = e.outcomes
	outs.append(outcome)
	if outs.size() > 6:
		outs.pop_front()
	ev[event_id] = e
	for k in tally:
		add(k, int(tally[k]))
	state.changed.emit()


func times(event_id: String) -> int:
	return int(_mem().events.get(event_id, {}).get("count", 0))


func last_outcome(event_id: String) -> String:
	return str(_mem().events.get(event_id, {}).get("last", ""))


func last_day(event_id: String) -> int:
	return int(_mem().events.get(event_id, {}).get("last_day", -999))


func add(key: String, n := 1) -> void:
	var t: Dictionary = _mem().tally
	t[key] = int(t.get(key, 0)) + n


func tally(key: String) -> int:
	return int(_mem().tally.get(key, 0))


func chain(id: String) -> int:
	return int(_mem().chains.get(id, 0))


func set_chain(id: String, stage: int) -> void:
	_mem().chains[id] = stage
	state.changed.emit()


## Bounty hunters' interest: what you've taken that wasn't yours.
func notoriety() -> int:
	return tally("stole") * 2 + tally("cheated")


## The name folk give you, from what you've done most (or "" for none yet).
func title() -> String:
	var best := ""
	var best_n := 0.0
	for t: Dictionary in cfg.get("titles", []):
		var n := float(tally(t.tally)) / float(t.need)
		if n >= 1.0 and n > best_n:
			best_n = n
			best = t.title
	return best


## What a townsperson says on seeing you, given what you've done ("" for
## nothing in particular). role: their job; kid: a child.
func reaction(role: String, kid: bool, place: String) -> String:
	var lines: Dictionary = cfg.get("reactions", {})
	var ttl := title()
	var pool: Array = []
	if kid and ttl != "":
		return (lines.get("kid_title", ["It's %s!"]) as Array)[0] % ttl
	if role == "guard" and tally("guards_helped") >= 2:
		var gf: Array = lines.get("guard_friend", [])
		if not gf.is_empty():
			return gf[rng.randi() % gf.size()]   # the garrison greets its friends first
	if place == "tavern" and tally("contests_lost") >= 1:
		pool.append_array(lines.get("tavern_tease", []))
	if role in ["boatman", "fisher"] and tally("sailors_rescued") >= 1:
		pool.append_array(lines.get("fisher_friend", []))
	if role == "hunter" and tally("monsters") >= 15:
		pool.append_array(lines.get("hunter_respect", []))
	if role == "merchant" and notoriety() >= 2:
		pool.append_array(lines.get("merchant_wary", []))
	if tally("ignored") >= 2:
		pool.append_array(lines.get("ignored", []))
	if tally("helped") >= 3:
		pool.append_array(lines.get("helped", []))
	if ttl != "" and pool.size() < 2:
		pool.append((lines.get("title", ["Good day, %s."]) as Array)[0] % ttl)
	if pool.is_empty():
		return ""
	return pool[rng.randi() % pool.size()]


## Now and then someone you've helped a lot presses a small gift on you: [item, line] or [].
func gift(today: int) -> Array:
	var need := int(cfg.get("gift_after_helped", 4))
	if tally("helped") < need or rng.randf() > float(cfg.get("gift_chance", 0.12)):
		return []
	var day := int(state.flags.get("memory_gift_day", -1))
	if day == today:
		return []
	state.flags["memory_gift_day"] = today
	var gifts: Array = cfg.get("gifts", [["bread", "Here, take this. For all you've done."]])
	return gifts[rng.randi() % gifts.size()]
