class_name GameState
extends Node
## The explorer's progress outside of quests: coins, experience and level,
## Brickton reputation, inventory, weapons and armour, blacksmith upgrades and
## world flags (discovered places, opened chests, solved shrines, defeated
## bosses...). Applies the resulting stats to the player and is saved with the game.

signal changed
## Short messages for the HUD ("+50 coins", "Level up!").
signal notify(text: String, kind: String)

var items_cfg: Dictionary = {}
var shops: Dictionary = {}
## Blacksmith recipes (items.json "forge"; Gear).
var forge: Array = []
## What each upgrade level costs and gives (data/items.json "upgrade").
var upgrade: Dictionary = {}
## Called at the end of apply_stats (Gear adds wear and weapon traits).
var stats_hook: Callable = Callable()
var player: Player

var coins := 0
var xp := 0
var level := 1
var reputation := 0
var items := {}            # id -> count
var weapon := "iron_sword"
## The bow carried ("" = none); drawn with the gun button (Bow).
var ranged := ""
## What is worn: slot (Armour.SLOTS) -> item id.
var worn := {}
## The piece on your chest (armour was a single item once; old code still asks for it).
var armor: String:
	get:
		return worn.get("chest", "")
	set(id):
		worn["chest"] = id
## Skills learned (data/skills.json), in the order they were, and the technique on the button.
var skills: Array = []
var technique := ""
## The Oath power on its button (data/skills.json "powers").
var oath_power := ""
## Upgrade level of a weapon or a piece of armour: id -> 1..5 (Gear.improve).
var levels := {}
## Clothes the explorer wears (an "outfit" item; every outfit is always carried).
var outfit := "field_clothes"
const OUTFITS := ["field_clothes", "white_coat"]
## Who the player made (see Hero): origin, class, sex and name.
var hero: Dictionary = Hero.default()
var flags := {}            # name -> true / value


func _ready() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	items_cfg = d.items
	forge = d.get("forge", [])
	shops = d.shop
	upgrade = d.upgrade


func item(id: String) -> Dictionary:
	return items_cfg.get(id, {"name": id, "kind": "material"})


func item_name(id: String) -> String:
	return item(id).get("name", id)


func count(id: String) -> int:
	return int(items.get(id, 0))


func add_item(id: String, n := 1, quiet := false) -> void:
	if n <= 0:
		return
	var it := item(id)
	if it.kind == "weapon" or it.kind == "armor":
		if count(id) > 0:
			return
		items[id] = 1
		if not quiet:
			notify.emit("New %s: %s" % ["weapon" if it.kind == "weapon" else "armour", it.name], "item")
		# Equip it straight away when it is better than what you have.
		if it.get("ranged", false):
			if ranged == "" or float(it.get("damage", 1.0)) > float(item(ranged).get("damage", 1.0)):
				ranged = id
		elif it.kind == "weapon" and float(it.get("damage", 1.0)) > float(item(weapon).get("damage", 1.0)):
			equip(id)
		elif it.kind == "armor" and (worn.get(slot_of(id), "") == "" or damage_taken(id) <= damage_taken(worn[slot_of(id)])):
			equip(id)
	else:
		items[id] = count(id) + n
		if not quiet:
			notify.emit("+%d %s" % [n, it.name] if n > 1 else "+ " + it.name, "item")
	if id in ["magic_crystal", "warden_sigil"]:
		apply_stats()
	changed.emit()


func remove_item(id: String, n := 1) -> bool:
	if count(id) < n:
		return false
	items[id] = count(id) - n
	if items[id] <= 0:
		items.erase(id)
	changed.emit()
	return true


func add_coins(n: int, quiet := false) -> void:
	coins = maxi(0, coins + n)
	if n > 0 and not quiet:
		notify.emit("+%d coins" % n, "coins")
	changed.emit()


func xp_for_next() -> int:
	return 150 + 100 * (level - 1)


func add_xp(n: int) -> void:
	if n <= 0:
		return
	xp += n
	notify.emit("+%d XP" % n, "xp")
	while xp >= xp_for_next():
		xp -= xp_for_next()
		level += 1
		notify.emit("Level %d!  You are stronger, and have a skill to learn." % level, "level")
		apply_stats()
		if player:
			player.health = player.max_health
			player.health_changed.emit(player.health, player.max_health)
	changed.emit()


func add_reputation(n: int) -> void:
	reputation += n
	notify.emit("+%d reputation in Brickton" % n, "rep")
	changed.emit()


func set_flag(name: String, value: Variant = true) -> void:
	flags[name] = value
	changed.emit()


func has_flag(name: String) -> bool:
	return flags.has(name) and not (flags[name] is bool and flags[name] == false)


func equip(id: String) -> void:
	var it := item(id)
	if count(id) <= 0 and id != "iron_sword" and not id in OUTFITS:
		return
	if it.get("ranged", false):
		ranged = id
	elif it.kind == "weapon":
		weapon = id
	elif it.kind == "armor":
		worn[slot_of(id)] = id
	elif it.kind == "outfit":
		outfit = id
	apply_stats()
	changed.emit()


## Takes off what is worn on a slot.
func take_off(slot: String) -> void:
	if worn.get(slot, "") == "":
		return
	worn[slot] = ""
	apply_stats()
	changed.emit()


func slot_of(id: String) -> String:
	return item(id).get("slot", "chest")


func is_worn(id: String) -> bool:
	return id != "" and worn.get(slot_of(id), "") == id and item(id).get("kind", "") == "armor"


## The pieces being worn, head to foot.
func worn_ids() -> Array:
	return Armour.SLOTS.map(func(s: String) -> String: return worn.get(s, "")).filter(func(id: String) -> bool: return id != "")


## A weapon's or piece of armour's upgrade level (0..5).
func level_of(id: String) -> int:
	return clampi(int(levels.get(id, 0)), 0, int(upgrade.get("max", 5)))


func raise_level(id: String, n := 1) -> void:
	levels[id] = clampi(level_of(id) + n, 0, int(upgrade.get("max", 5)))
	apply_stats()
	changed.emit()


## How much of a blow gets through this piece at a level (its own if not given).
func damage_taken(id: String, level := -1) -> float:
	var l := level_of(id) if level < 0 else level
	return 1.0 - (1.0 - float(item(id).get("armor", 1.0))) * (1.0 + float(upgrade.get("armor", 0.15)) * l)


## How hard a weapon strikes at a level (its own if not given), before the hero's level.
func damage_of(id: String, level := -1) -> float:
	var l := level_of(id) if level < 0 else level
	return float(item(id).get("damage", 1.0)) * (1.0 + float(upgrade.get("damage", 0.12)) * l)


## The set all four slots belong to, or "".
func full_set() -> String:
	var ids := worn_ids()
	if ids.size() < Armour.SLOTS.size():
		return ""
	var s: String = item(ids[0]).get("set", "")
	return s if ids.all(func(id: String) -> bool: return item(id).get("set", "") == s) else ""


## What is worn, as the body needs it (see Armour). with: try this item on over the rest.
func armour_pieces(with := "", with_level := -1) -> Array:
	var on := worn.duplicate()
	if with != "":
		on[slot_of(with)] = with
	var out := []
	for slot in Armour.SLOTS:
		var id: String = on.get(slot, "")
		if id == "" or (slot == "head" and has_flag("hide_helm") and id != with):
			continue
		var it := item(id)
		var p := {"set": it.get("set", ""), "slot": slot, "level": with_level if id == with and with_level >= 0 else level_of(id)}
		p.merge(it.get("look", {}), true)
		if p.set != "":
			out.append(p)
	return out


## Price of an item at a shop (Hale's discount once you've helped him).
func price(id: String) -> int:
	var it := item(id)
	var p := int(it.get("price", int(it.get("value", 5)) * 3))
	if has_flag("merchant_discount"):
		p = int(round(p * 0.8))
	return p


func sword_damage_mult() -> float:
	var sigil := 1.08 if count("warden_sigil") > 0 else 1.0
	return damage_of(weapon) * (1.0 + 0.03 * (level - 1)) * sigil


## Pushes weapon, armour, level and charms onto the player.
func apply_stats() -> void:
	if player == null:
		return
	var w := item(weapon)
	var glow = w.get("glow", null)
	player.damage_mult = sword_damage_mult()
	if player.body:
		var look: Dictionary = ExplorerBody.HERO_OUTFITS.get(outfit, ExplorerBody.EXPLORER)
		if not hero.get("legacy", false):
			look = Hero.look(hero) if outfit == "field_clothes" else Hero.wearing(hero, look)
		if has_flag("white_streak"):      # (what one evening cost, act 4)
			look = look.duplicate()
			look["age"] = Vector3(0, 0, 1)
		Wardrobe.taken = str(look.get("photo_face", ""))
		if player.body.outfit != look:
			player.body.set_outfit(look)
		player.body.set_armour(armour_pieces())
		player.body.set_sword_model(str(w.get("model", "hero_sword")))
		player.body.set_mark(has_flag("oath_mark"))
		if player.body.gold_hand != has_flag("gold_hand"):
			player.body.set_gold_hand(has_flag("gold_hand"))
		if glow is Array:
			player.body.set_blade_glow(Color(glow[0], glow[1], glow[2]))
		else:
			player.body.clear_blade_glow()
	player.armor_mult = 1.0
	player.resist = {"frost": 1.0, "fire": 1.0}
	for id in worn_ids():
		player.armor_mult *= damage_taken(id)
		for e in player.resist:
			player.resist[e] *= float(item(id).get(e, 1.0))
	var base: float = player.combat.get("max_health", 100.0)
	var new_max := base + 10.0 * (level - 1) + (15.0 if count("magic_crystal") > 0 else 0.0) \
			+ float(Skills.perks(self).get("health", 0.0))
	if has_flag("gold_hand"):      # what it cost you (act 3)
		new_max *= 0.94
	if not is_equal_approx(new_max, player.max_health):
		player.max_health = new_max
		player.health = minf(player.health, new_max)
		player.health_changed.emit(player.health, player.max_health)
	if stats_hook.is_valid():
		stats_hook.call()


## What heals you, in the order it is used: potions first, then food (tavern meals).
func _healing() -> Array:
	return ["potion", "elixir"] + items.keys().filter(func(id: String) -> bool: return item(id).get("kind", "") == "food")


## How many of those you carry.
func healing_left() -> int:
	return _healing().reduce(func(n: int, id: String) -> int: return n + count(id), 0)


## Drinks the strongest potion carried. Returns true if one was used.
func use_potion() -> bool:
	for id in _healing():
		if count(id) > 0:
			remove_item(id)
			if player:
				player.heal_left += float(item(id).get("heal", 45)) - float(player.combat.get("potion_heal", 45.0))
			notify.emit(("Ate " if item(id).get("kind", "") == "food" else "Drank a ") + item_name(id), "item")
			return true
	notify.emit("No healing potions left", "warn")
	return false


## Adds a journal entry ("lore": inscriptions read; "rumour": things heard),
## once per text. Kept in the save with the other flags.
func add_note(kind: String, title: String, text: String) -> void:
	var notes: Array = flags.get("journal_notes", [])
	for n in notes:
		if n.get("text", "") == text:
			return
	notes.append({"kind": kind, "title": title, "text": text})
	flags["journal_notes"] = notes


func save_state() -> Dictionary:
	return {"coins": coins, "xp": xp, "level": level, "reputation": reputation, "items": items,
		"hero": hero, "weapon": weapon, "ranged": ranged, "armor": armor, "worn": worn, "levels": levels, "skills": skills, "technique": technique, "oath_power": oath_power, "outfit": outfit, "flags": flags}


func load_state(s: Dictionary) -> void:
	coins = int(s.get("coins", 0))
	xp = int(s.get("xp", 0))
	level = int(s.get("level", 1))
	reputation = int(s.get("reputation", 0))
	items = s.get("items", {}).duplicate()
	for k in items.keys():
		items[k] = int(items[k])
	weapon = s.get("weapon", "iron_sword")
	ranged = str(s.get("ranged", ""))
	if ranged == "" and count("hunting_bow") > 0:
		ranged = "hunting_bow"
	worn = {}
	for slot in Armour.SLOTS:
		worn[slot] = str((s.get("worn", {}) as Dictionary).get(slot, ""))
	if not s.has("worn"):
		armor = s.get("armor", "")
	levels = {}
	for id in s.get("levels", {}):
		levels[id] = int(s.levels[id])
	outfit = s.get("outfit", "field_clothes")
	if not outfit in OUTFITS:
		outfit = "field_clothes"
	flags = s.get("flags", {}).duplicate()
	if not s.has("levels"):
		# Once the smith's work counted for whatever you held or wore: now each piece keeps its own.
		for id in items.keys() + [weapon]:
			var kind: String = item(id).get("kind", "")
			var was := int(s.get("smith_level", 0)) if kind == "weapon" else (int(flags.get("armor_level", 0)) if kind == "armor" else 0)
			if was > 0:
				levels[id] = mini(was, int(upgrade.get("max", 5)))
	flags.erase("armor_level")
	hero = Hero.clean(s.get("hero", {}))
	skills = (s.get("skills", []) as Array).filter(func(id: Variant) -> bool: return id is String and not Skills.skill(id).is_empty())
	technique = str(s.get("technique", ""))
	oath_power = str(s.get("oath_power", ""))
	if s.is_empty():
		items = {"potion": 3}
		Hero.outfit_start(hero, self)
	apply_stats()
	changed.emit()
