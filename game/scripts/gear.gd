class_name Gear
extends Node
## Your weapons and armour as more than numbers (data/items.json): weapons
## differ in swing speed, reach, an element (frost chills and slows, fire
## burns, drain heals you a little) and whether they stagger; armour (head,
## chest, hands, legs) in protection, elemental resistance and weight, and four
## pieces of one set give something more (data/armour.json). Gear wears with
## use (each blow landed or taken): worn gear works less well and broken gear
## badly, until a blacksmith repairs it. The blacksmith forges new equipment
## from coins and materials (data/items.json "forge") and improves what you
## have, five levels each ("upgrade"): see Smithy for the screen.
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
	if h < _last_health - 0.5 and player.brawl.is_empty():
		var on := state.worn_ids()
		if not on.is_empty():
			wear_down(on[_turn % on.size()], PER_BLOW)   # one piece takes each blow, in turn
			_turn += 1
	_last_health = h


var _turn := 0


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
	if player.oath and not player.oath_changed.is_connected(_keep_oath):
		player.oath_changed.connect(_keep_oath)
	var w := state.item(state.weapon)
	player.perks = Skills.perks(state)
	player.damage_mult = state.sword_damage_mult() * effect(state.weapon)
	player.weapon_speed = float(w.get("speed", 1.0)) * player.perk("speed")
	player.weapon_reach = float(w.get("reach", 1.0)) * player.perk("reach")
	player.weapon_element = str(w.get("element", ""))
	player.weapon_stagger = bool(w.get("stagger", false))
	player.weapon_bane = str(w.get("bane", ""))
	player.weapon_style = str(w.get("style", "normal"))
	player.technique = state.technique
	if player.oath:
		player.oath.known = Skills.powers(state)
		player.oath.current = state.oath_power if state.oath_power in player.oath.known else ""
	# What the class adds: its own weapons in practised hands, a shield, and the rest.
	var hero: Dictionary = state.hero
	if not hero.get("legacy", false) and player.weapon_style in Hero.class_of(hero).get("styles", []):
		player.damage_mult *= player.perk("mastery")
	var info := WeaponModels.info(str(w.get("model", "")))
	player.has_shield = not Hero.shield(hero).is_empty() and info.off == "" and info.carry != "worn" and float(info.blade[1]) <= 1.0
	if player.body:
		player.body.set_shield(Hero.shield(hero))
	player.armor_mult = 1.0
	player.move_mult = player.perk("move")
	for id in state.worn_ids():
		player.armor_mult *= 1.0 - (1.0 - state.damage_taken(id)) * effect(id)
		player.move_mult *= float(state.item(id).get("move", 1.0))
	player.armor_mult = maxf(player.armor_mult, 0.42)


## The Oath power chosen with the button is remembered.
func _keep_oath(id: String) -> void:
	state.oath_power = id


## What a full repair of everything you carry would cost.
func repair_cost() -> int:
	var total := 0
	for id in owned():
		total += int(ceil((100.0 - condition(id)) * 0.25 * (1.0 + float(state.item(id).get("damage", 1.0)) * 0.5)))
	return total


## Every weapon and piece of armour you have: what you hold and wear first.
func owned() -> Array:
	var ids := [state.weapon] + state.worn_ids()
	for id in ["iron_sword"] + state.items.keys():
		if not ids.has(id) and state.item(id).get("kind", "") in ["weapon", "armor"]:
			ids.append(id)
	return ids


func repair_all() -> void:
	state.flags["wear"] = {}
	apply()


## Pays for a full repair. Returns what the smith says.
func repair() -> String:
	var cost := repair_cost()
	if cost <= 0:
		return "Everything you carry is in good order."
	if state.coins < cost:
		return "That's %d coins of work and you have %d." % [cost, state.coins]
	state.add_coins(-cost)
	repair_all()
	return "Good as new."


## What the next level of an item asks for ({} at the highest).
func next_level(id: String) -> Dictionary:
	var l := state.level_of(id)
	if l >= int(state.upgrade.max):
		return {}
	return state.upgrade["hide" if state.item(id).get("make", "metal") == "hide" else "metal"][l]


## Why a recipe or a level can't be made now ("" = it can).
func lacking(cost: Dictionary) -> String:
	for f in (cost.get("rep", {}) as Dictionary):
		if rep and rep.value(f) < int(cost.rep[f]):
			return "Only for those %s vouches for (%d reputation needed)" % [Reputation.NAMES.get(f, f), int(cost.rep[f])]
	if state.coins < int(cost.get("coins", 0)):
		return "Not enough coins"
	for m in cost.get("materials", {}):
		if state.count(m) < int(cost.materials[m]):
			return "You need more %s" % state.item_name(m).to_lower()
	return ""


func _pay(cost: Dictionary) -> void:
	state.add_coins(-int(cost.get("coins", 0)))
	for m in cost.get("materials", {}):
		state.remove_item(m, int(cost.materials[m]))


## Improves an item by a level. "" when it is done, otherwise why not.
func improve(id: String) -> String:
	var cost := next_level(id)
	if cost.is_empty():
		return "It can't be made any better"
	var why := lacking(cost)
	if why != "":
		return why
	_pay(cost)
	state.raise_level(id)
	return ""


## Makes a recipe of state.forge. "" when it is done, otherwise why not.
func forge(recipe: Dictionary) -> String:
	if state.count(recipe.item) > 0:
		return "You have one"
	var why := lacking(recipe)
	if why != "":
		return why
	_pay(recipe)
	state.add_item(str(recipe.item))
	return ""


## The blacksmith's talk: the smithy (forge and improve), and a quick repair.
func smith_menu(lines: Array) -> Dictionary:
	var cost := repair_cost()
	return {"lines": lines, "choices": ["Forge and improve gear", "Repair everything (%d coins)" % cost if cost > 0 else "Look over my gear", "Goodbye"],
		"on_choice": func(i: int) -> Dictionary:
			match i:
				0:
					Smithy.open(self)
				1:
					return {"lines": ["*hammering, grinding, a hiss of oil* " + repair() if cost > 0 else repair() + " " + gear_report()]}
			return {}}


func gear_report() -> String:
	var bits := []
	for id in [state.weapon] + state.worn_ids():
		var c := condition(id)
		bits.append("%s: %s" % [state.item_name(id), "like new" if c >= 90.0 else ("sound" if c >= WORN else ("worn" if c > 0.0 else "broken"))])
	return "(" + ", ".join(bits) + ")" if not bits.is_empty() else ""
