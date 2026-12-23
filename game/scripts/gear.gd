class_name Gear
extends Node
## Your weapons and armour as more than numbers (data/items.json): weapons
## differ in swing speed, reach, an element (frost chills and slows, fire
## burns, drain heals you a little) and whether they stagger; armour in
## protection, elemental resistance and weight. Gear wears with use (each
## blow landed or taken): worn gear works less well and broken gear badly,
## until a blacksmith repairs it. The blacksmith also reinforces armour and
## forges new equipment from coins and materials (data/items.json "forge").
## Wear is kept in GameState.flags["wear"] (id -> 0..100, 100 = like new).

const WORN := 35.0
const PER_HIT := 0.6
const PER_BLOW := 0.8

var state: GameState
var player: Player
var hud: Hud
## Reputation, for recipes that need standing somewhere.
var rep: Reputation


func setup(w: Node, reputation: Reputation) -> void:
	state = w.state
	player = w.player
	hud = w.hud
	rep = reputation
	player.struck.connect(func(_c: Node3D, _at: Vector3) -> void: wear_down(state.weapon, PER_HIT))
	player.health_changed.connect(_on_health)
	state.stats_hook = apply
	apply()


var _last_health := INF

func _on_health(h: float, _max: float) -> void:
	if h < _last_health - 0.5 and state.armor != "" and player.brawl.is_empty():
		wear_down(state.armor, PER_BLOW)
	_last_health = h


## 0..100 condition of an item (100 = like new).
func condition(id: String) -> float:
	return float((state.flags.get("wear", {}) as Dictionary).get(id, 100.0))


func wear_down(id: String, amount: float) -> void:
	if id == "" or state.item(id).get("kind", "") not in ["weapon", "armor"]:
		return
	var w: Dictionary = state.flags.get("wear", {})
	var before := float(w.get(id, 100.0))
	w[id] = maxf(0.0, before - amount)
	state.flags["wear"] = w
	if before >= WORN and float(w[id]) < WORN:
		hud.toast("Your %s is getting worn. A blacksmith can fix it." % state.item_name(id), "warn")
		apply()
	elif before > 0.0 and float(w[id]) <= 0.0:
		hud.toast("Your %s is broken! It barely works until it's repaired." % state.item_name(id), "warn")
		apply()


## How well an item works at its condition: 1 (fine), 0.85 (worn), 0.6 (broken).
func effect(id: String) -> float:
	var c := condition(id)
	return 1.0 if c >= WORN else (0.85 if c > 0.0 else 0.6)


## Puts the equipped gear's traits on the hero (on top of GameState.apply_stats).
func apply() -> void:
	if player == null:
		return
	var w := state.item(state.weapon)
	var we := effect(state.weapon)
	player.damage_mult = state.sword_damage_mult() * we
	player.weapon_speed = float(w.get("speed", 1.0))
	player.weapon_reach = float(w.get("reach", 1.0))
	player.weapon_element = str(w.get("element", ""))
	player.weapon_stagger = bool(w.get("stagger", false))
	player.weapon_style = str(w.get("style", "normal"))
	# What the class adds: its own weapons in practised hands, a shield, and the rest.
	var hero: Dictionary = state.hero
	player.perks = {} if hero.get("legacy", false) else Hero.class_of(hero).get("perks", {})
	if not hero.get("legacy", false) and player.weapon_style in Hero.class_of(hero).get("styles", []):
		player.damage_mult *= player.perk("mastery")
	player.has_shield = not Hero.shield(hero).is_empty() and WeaponModels.info(str(w.get("model", ""))).off == "" and WeaponModels.info(str(w.get("model", ""))).carry != "worn"
	if player.body:
		player.body.set_shield(Hero.shield(hero))
	if state.armor != "":
		var a := state.item(state.armor)
		var prot := 1.0 - float(a.get("armor", 1.0))
		prot *= effect(state.armor)
		prot += 0.04 * int(state.flags.get("armor_level", 0))
		player.armor_mult = clampf(1.0 - prot, 0.5, 1.0)
		player.move_mult = float(a.get("move", 1.0))
	else:
		player.armor_mult = 1.0 - 0.04 * int(state.flags.get("armor_level", 0))
		player.move_mult = 1.0
	player.move_mult *= player.perk("move")


## What a full repair of everything you carry would cost.
func repair_cost() -> int:
	var total := 0
	var ids: Array = state.items.keys()
	for id in [state.weapon, state.armor]:
		if id != "" and not ids.has(id):
			ids.append(id)
	for id in ids:
		var it := state.item(id)
		if it.get("kind", "") in ["weapon", "armor"]:
			total += int(ceil((100.0 - condition(id)) * 0.25 * (1.0 + float(it.get("damage", 1.0)) * 0.5)))
	return total


func repair_all() -> void:
	state.flags["wear"] = {}
	apply()


## The blacksmith: repair, reinforce your armour, forge something new, and
## (once the island is safe) temper your sword (Services' upgrade).
func smith_menu(lines: Array, upgrade: Callable) -> Dictionary:
	var opts: Array = []
	var acts: Array[Callable] = []
	var cost := repair_cost()
	opts.append("Repair my gear (%d coins)" % cost if cost > 0 else "Look over my gear")
	acts.append(func() -> Dictionary:
		if cost <= 0:
			return {"lines": ["Everything you carry is in good order. " + gear_report()]}
		if state.coins < cost:
			return {"lines": ["That's %d coins of work and you have %d." % [cost, state.coins]]}
		state.add_coins(-cost)
		repair_all()
		return {"lines": ["*hammering, grinding, a hiss of oil* There. Good as new."]})
	var lvl := int(state.flags.get("armor_level", 0))
	if lvl < 3:
		var rc := 60 * (lvl + 1)
		opts.append("Reinforce my armour (%d coins, 2 iron ore)" % rc)
		acts.append(func() -> Dictionary:
			if state.coins < rc or state.count("iron_ore") < 2:
				return {"lines": ["Bring %d coins and two lumps of iron ore and I'll rivet you some extra plates." % rc]}
			state.add_coins(-rc)
			state.remove_item("iron_ore", 2)
			state.flags["armor_level"] = lvl + 1
			apply()
			return {"lines": ["Extra plates at the shoulders and ribs. You'll feel the difference. (4% less damage)"]})
	opts.append("Forge something new")
	acts.append(func() -> Dictionary: return forge_menu())
	if upgrade.is_valid():
		opts.append("Temper my sword")
		acts.append(upgrade)
	opts.append("Goodbye")
	return {"lines": lines + [gear_report()], "choices": opts, "on_choice": func(i: int) -> Dictionary:
		return acts[i].call() if i < acts.size() else {}}


func gear_report() -> String:
	var bits := []
	for id in [state.weapon, state.armor]:
		if id != "":
			var c := condition(id)
			bits.append("%s: %s" % [state.item_name(id), "like new" if c >= 90.0 else ("sound" if c >= WORN else ("worn" if c > 0.0 else "broken"))])
	return "(" + ", ".join(bits) + ")" if not bits.is_empty() else ""


func forge_menu() -> Dictionary:
	var recipes: Array = state.forge
	var names := recipes.map(func(r: Dictionary) -> String:
		var mats := ", ".join((r.materials as Dictionary).keys().map(func(m: String) -> String: return "%d %s" % [int(r.materials[m]), state.item_name(m)]))
		return "%s: %d coins, %s" % [state.item_name(r.item), int(r.coins), mats])
	return {"lines": ["Here's what I can make you."], "choices": names + ["Nothing today"], "on_choice": func(i: int) -> Dictionary:
		if i >= recipes.size():
			return {}
		var r: Dictionary = recipes[i]
		for f in (r.get("rep", {}) as Dictionary):
			if rep and rep.value(f) < int(r.rep[f]):
				return {"lines": ["That's a garrison blade. I only make those for people the keep vouches for. (%s reputation %d needed)" % [Reputation.NAMES.get(f, f), int(r.rep[f])]]}
		if state.coins < int(r.coins):
			return {"lines": ["That's %d coins." % int(r.coins)]}
		for m in r.materials:
			if state.count(m) < int(r.materials[m]):
				return {"lines": ["I need %d %s for that, and you've %d." % [int(r.materials[m]), state.item_name(m), state.count(m)]]}
		state.add_coins(-int(r.coins))
		for m in r.materials:
			state.remove_item(m, int(r.materials[m]))
		state.add_item(str(r.item))
		return {"lines": ["*the forge roars, the hammer rings for an hour* ... Here. Your %s. %s" % [state.item_name(r.item), str(state.item(r.item).get("trait", ""))]]}}
