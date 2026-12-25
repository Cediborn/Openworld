class_name Hero
extends RefCounted
## Who the player made: {origin, class, sex, name}. Turns that into a look, a
## starting kit and perks (data/classes.json). A save from before character
## creation has "legacy": true and keeps the explorer's old clothes.

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	return _cfg


static func origins() -> Array:
	return cfg().origins.keys()


static func classes() -> Array:
	return cfg()["classes"].keys()


static func default() -> Dictionary:
	return (cfg()["default"] as Dictionary).duplicate()


## A hero with every field present and valid (bad or missing ones take the default).
static func clean(h: Dictionary) -> Dictionary:
	var out := default()
	if h.get("origin", "") in cfg().origins:
		out.origin = h.origin
	if h.get("class", "") in cfg()["classes"]:
		out["class"] = h["class"]
	if h.get("sex", "") in ["male", "female"]:
		out.sex = h.sex
	var n := str(h.get("name", "")).strip_edges().left(18)
	if n != "":
		out.name = n
	if h.get("legacy", false):
		out["legacy"] = true
	return out


static func class_of(h: Dictionary) -> Dictionary:
	return cfg()["classes"][h.get("class", "knight")]


static func origin_of(h: Dictionary) -> Dictionary:
	return cfg().origins[h.get("origin", "western_crowns")]


static func perk(h: Dictionary, name: String, fallback: float) -> float:
	return float(class_of(h).get("perks", {}).get(name, fallback))


static func _c(a) -> Color:
	return Color(a[0], a[1], a[2])


## The head: face, skin and hair, the same whatever is worn.
static func head(h: Dictionary) -> Dictionary:
	var f: Dictionary = origin_of(h)[h.get("sex", "male")]
	return {"model": h.get("sex", "male"), "photo_face": f.photo_face, "hair_style": f.hair_style, "skin": int(f.skin),
		"face": int(f.get("face", 0)), "hair": _c(f.hair), "beard": false}


## Your own clothes: the origin gives the colours, the class the cut.
static func look(h: Dictionary) -> Dictionary:
	var o := origin_of(h)
	var sex: String = h.get("sex", "male")
	var out := head(h)
	var shirt := _c(o.shirt)
	var main := _c(o.main)
	var acc := ["explorer", "sword", "belt"]
	match h.get("class", "knight"):
		"knight":
			# A padded jerkin with shoulder and forearm plates.
			out.merge({"kit": "ranger", "jacket": main, "sleeves": main.lerp(shirt, 0.35)})
			acc = ["explorer", "sword", "armor"]
		"duelist":
			# A light open vest over the shirt.
			out.merge({"kit": "peasant", "jacket": shirt, "sleeves": shirt, "vest_color": main})
			acc.append("vest")
		"hunter":
			out.merge({"kit": "ranger", "jacket": main.lerp(Color(0.22, 0.26, 0.15), 0.45), "sleeves": shirt.darkened(0.15)})
			acc = ["explorer", "sword", "hood"]
			out["hood_color"] = main.darkened(0.2)
		"brawler":
			out.merge({"kit": "peasant", "jacket": shirt.darkened(0.12), "sleeves": shirt.darkened(0.12), "vest_color": main.darkened(0.15)})
			acc.append("vest")
	if h.get("origin", "") == "western_crowns" and h.get("class", "") in ["duelist", "brawler"] and sex == "female":
		acc.erase("vest")
		acc.append("bodice")
	out["pants"] = _c(o.pants)
	out["boots"] = _c(o.boots)
	out["trim"] = _c(o.trim)
	out["accessories"] = acc
	out["armoured"] = true      # (clothes in pieces, so that armour can take the place of some)
	out["stance"] = ""
	out["from"] = {"eastern_isles": "east", "kesargarh": "desert", "kwaeso": "south"}.get(h.get("origin", ""), "west")
	# Somebody from Brickton comes in the clothes they farm in.
	if h.get("origin", "") == "western_crowns":
		var own := "rowan" if sex == "male" else "rowan_f"
		if ExplorerBody.has_costume(own):
			out["costume"] = own
			out["accessories"] = ["explorer", "sword"]
	return out


## Another outfit (the white coat, the Pit garb) worn by this hero.
static func wearing(h: Dictionary, outfit: Dictionary) -> Dictionary:
	var out := outfit.duplicate()
	out.merge(head(h), true)
	return out


static func weapon_model(h: Dictionary) -> String:
	return {"iron_sword": "hero_sword", "travellers_katana": "katana", "ash_spear": "spear", "iron_gauntlets": "gauntlets"}.get(class_of(h).weapon, "hero_sword")


## The shield's colours, or {} for classes that carry none.
static func shield(h: Dictionary) -> Dictionary:
	if h.get("legacy", false) or not class_of(h).get("shield", false):
		return {}
	var o := origin_of(h)
	return {"face": _c(o.shield), "trim": _c(o.trim)}


## Hands over the starting weapon, the second weapon and the origin's keepsake.
static func outfit_start(h: Dictionary, state: GameState) -> void:
	var c := class_of(h)
	state.items[c.weapon] = 1
	for id in c.get("also", {}):
		state.items[id] = int(state.items.get(id, 0)) + int(c.also[id])
		if state.item(id).get("ranged", false):
			state.ranged = id
	for id in origin_of(h).get("item", {}):
		state.items[id] = int(state.items.get(id, 0)) + int(origin_of(h).item[id])
	state.weapon = c.weapon
