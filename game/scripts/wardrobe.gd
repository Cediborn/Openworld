class_name Wardrobe
extends RefCounted
## What people look like who aren't in the story. An outfit from the data only says "peasant, brown jacket, headscarf";
## this finds it a head that was made from somebody's photographs and clothes that were cut from some, dyed in its colours.
## (Clothes: tools/creatures/refmodel/costumes/folk.py. Heads: tools/creatures/refmodel/heads, and their colours in heads.json.)

const HEADS := "res://assets/character/heads/"
## Who anybody can be. Where they come from decides, then their age, then what the outfit asks for (a beard, a scarf).
const WEST := {
	"male": ["male_lead", "rook", "hero", "folk_man2", "noble", "varo"], "bearded": ["villager_man", "red_guard"],
	"female": ["female_lead", "folk_woman2", "folk_woman3"], "scarf": ["villager_woman"],
	"old_male": ["brannoc", "folk_oldman"], "old_female": ["folk_oldwoman"], "boy": ["folk_boy"], "girl": ["folk_girl"]}
const EAST := {
	"male": ["east_man2", "iron_lotus", "east_man3"], "bearded": ["east_man3"], "female": ["east_woman2", "mei_lin"], "scarf": ["east_woman3"],
	"old_male": ["east_oldman"], "old_female": ["east_oldwoman"], "boy": ["east_boy"], "girl": ["east_boy"]}
const SOUTH := {
	"male": ["kwaeso_man1", "kwaeso_man2", "kwaeso_man3"], "bearded": ["kwaeso_man1", "kwaeso_man2"], "female": ["kwaeso_woman1", "kwaeso_woman2"], "scarf": ["kwaeso_woman3"],
	"old_male": ["kwaeso_oldman"], "old_female": ["kwaeso_oldwoman"], "boy": ["kwaeso_man2"], "girl": ["kwaeso_woman2"]}
## Heads with a scarf round their hair already.
const SCARFED := ["villager_woman", "kwaeso_woman3", "east_woman3"]
const DESERT := {
	"male": ["kesar_man", "noble"], "bearded": ["kesar_man", "villager_man"], "female": ["kesar_woman"], "scarf": ["kesar_woman"],
	"old_male": ["kwaeso_oldman"], "old_female": ["kesar_woman"], "boy": ["kesar_man"], "girl": ["kesar_woman"]}
## Undyed cloth, for shirts and blouses nobody gave a colour.
const LINEN := [Color(0.66, 0.60, 0.49), Color(0.60, 0.57, 0.51), Color(0.70, 0.66, 0.57), Color(0.55, 0.49, 0.38), Color(0.48, 0.52, 0.55), Color(0.62, 0.50, 0.36)]
const SCARVES := [Color(0.42, 0.17, 0.13), Color(0.36, 0.33, 0.22), Color(0.20, 0.27, 0.34), Color(0.50, 0.40, 0.24), Color(0.30, 0.28, 0.26)]
## The skin in the pictures of the clothes (sRGB), so that hands can be brought to the colour of a face.
const CLOTH_SKIN := {"folk_m": Color(0.65, 0.46, 0.34), "folk_w": Color(0.65, 0.46, 0.34), "folk_f": Color(0.81, 0.61, 0.52),
	"kesar_m": Color(0.56, 0.37, 0.30), "kesar_w": Color(0.56, 0.37, 0.30), "kwaeso_m": Color(0.45, 0.30, 0.24), "kwaeso_w": Color(0.53, 0.35, 0.28)}
## The headscarf in the picture (as light).
const SCARF := [0.46, 0.41, 0.34]
## Lighter and darker people with the same head (as light).
const SHADES := [Vector3(1.05, 1.04, 1.03), Vector3(1, 1, 1), Vector3(0.84, 0.77, 0.70)]

static var _heads := {}
## The hero's own face: nobody else has it, if there is another to be had.
static var taken := ""


static func heads() -> Dictionary:
	if _heads.is_empty() and FileAccess.file_exists(HEADS + "heads.json"):
		_heads = JSON.parse_string(FileAccess.get_file_as_string(HEADS + "heads.json"))
	return _heads


static func _pick(list: Array, n: int) -> String:
	var there := list.filter(func(id: String) -> bool: return ExplorerBody.own_head(id))
	if there.size() > 1:
		there.erase(taken)
	return there[n % there.size()] if not there.is_empty() else ""


## The outfit as it is worn: o itself for the people of the story, else a copy with a head and clothes chosen. scale: how big
## the body is drawn (a small one is a child).
static func dress(o: Dictionary, scale := 1.0) -> Dictionary:
	var face: String = o.get("photo_face", "auto")
	if o.get("plain", false) or o.get("headless", false):
		return o
	if o.get("costume", "") != "" and ExplorerBody.own_head(face):
		return o
	var out := o.duplicate()
	var g: String = o.get("model", "male")
	var acc: Array = (o.get("accessories", []) as Array).duplicate()
	var n := absi(hash([o.get("seed", 1), o.get("jacket", 0), o.get("hair", 0)]))
	if not ExplorerBody.own_head(face):
		var id := _head(o, g, acc, n, scale < 0.85)
		if id != "":
			out.photo_face = id
			out["shade"] = SHADES[clampi(int(o.get("skin", 1)), 0, 2)] if int(o.get("skin", 1)) < 3 else SHADES[1]
			if o.get("from", "") == "desert" and not id.begins_with("kesar") and not id.begins_with("kwaeso"):
				out["shade"] = Vector3(0.74, 0.62, 0.52)      # (the same faces, under another sun)
			if id in SCARFED:
				out["hair_tint"] = _tint(SCARF, _col(o.get("scarf_color", o.get("hood_color", LINEN[n % LINEN.size()]))), 0.25, 1.5)
			elif o.has("hair"):
				out["hair_tint"] = hair_tint(id, _col(o.hair))
	elif o.has("hair") and face in WEST.male + WEST.female and o.get("dye_hair", false):
		out["hair_tint"] = hair_tint(face, _col(o.hair))
	if String(o.get("costume", "")) == "kimono_f":
		out["stance"] = "Stand_Kimono"
	elif not o.has("stance"):
		out["stance"] = (["", "Stand_Clasp", "", "Stand_Hip", "Stand_Clasp"] if g == "female" else ["", "", "", "Stand_Hip", ""])[(n / 11) % 5] if scale > 0.85 else ""
	var own := ExplorerBody.own_head(out.get("photo_face", ""))
	if own:
		# (a head of one's own has its beard, its bun and its scarf already)
		for a in ["beard", "bun", "braid", "headscarf"]:
			acc.erase(a)
	out["accessories"] = acc
	if o.get("costume", "") == "":
		_clothes(out, o, g, acc, n)
	return out


static func _col(c) -> Color:
	return c if c is Color else Color(c[0], c[1], c[2])


static func _head(o: Dictionary, g: String, acc: Array, n: int, child: bool) -> String:
	var from := WEST
	var skin := int(o.get("skin", 1)) if not o.get("photo_face", "auto") in ["haldor"] else 1
	if o.has("from"):
		from = {"east": EAST, "desert": DESERT, "south": SOUTH}.get(o.from, WEST)
	elif skin == 3:
		from = DESERT
	elif skin > 3:
		from = SOUTH
	elif String(o.get("costume", "")).begins_with("kimono"):
		from = EAST
	if child:
		return _pick(from["boy" if g == "male" else "girl"], n)
	var hair := _col(o.get("hair", Color(0.2, 0.14, 0.09)))
	if hair.get_luminance() > 0.52 and hair.s < 0.22:
		return _pick(from["old_" + g], n)
	if g == "female":
		return _pick(from["scarf" if "headscarf" in acc else "female"], n)
	return _pick(from["bearded" if "beard" in acc else "male"], n)


## What the hair of that head has to be multiplied with (as light) to come out in this colour.
static func hair_tint(id: String, want: Color) -> Vector3:
	var h: Dictionary = heads().get(id, {})
	# (never quite the colour somebody typed: hair is hair)
	want.s = minf(want.s, 0.62)
	return Vector3.ONE if h.is_empty() else _tint(h.hair, want.darkened(0.22), 0.4, 3.6)


static func _tint(have: Array, want: Color, least: float, most: float) -> Vector3:
	var w := want.srgb_to_linear()
	var t := Vector3(w.r / maxf(have[0], 0.004), w.g / maxf(have[1], 0.004), w.b / maxf(have[2], 0.004))
	var k := clampf(1.0, least / maxf(minf(t.x, minf(t.y, t.z)), 0.001), INF)
	k = minf(k, most / maxf(maxf(t.x, maxf(t.y, t.z)), 0.001))
	return t * k


## How much lighter or darker a costume's painted skin has to be for this head (as light).
static func skin_tint(costume: String, o: Dictionary) -> Vector3:
	var h: Dictionary = heads().get(o.get("photo_face", ""), {})
	var shade: Vector3 = o.get("shade", Vector3.ONE)
	costume = costume.trim_suffix("_parts")
	if h.is_empty() or not CLOTH_SKIN.has(costume):
		return shade
	var a := Color(h.skin[0], h.skin[1], h.skin[2]).srgb_to_linear()
	var b: Color = CLOTH_SKIN[costume].srgb_to_linear()
	return Vector3(a.r / b.r, a.g / b.g, a.b / b.b) * shade


static func _clothes(out: Dictionary, o: Dictionary, g: String, acc: Array, n: int) -> void:
	var armed: bool = acc.any(func(a): return a in ["sword", "spear", "helmet"])
	var kit: String = o.get("kit", "ranger" if armed else "peasant")
	var guard: bool = "helmet" in acc or "armor" in acc or "spear" in acc
	var costume := ""
	if o.get("from", "") == "desert" and not guard:
		_desert(out, o, g, acc, n)
		return
	if o.get("from", "") == "south" and not guard:
		_south(out, o, g, acc, n)
		return
	if g == "male":
		costume = "folk_coat" if kit == "coat" else ("folk_guard" if guard else "folk_m")
	elif guard or kit == "coat" and "sword" in acc:
		costume = "folk_guard_w"
	else:
		costume = "folk_w" if kit == "ranger" or armed or not "skirt" in acc and n % 7 == 3 else "folk_f"
	if not ExplorerBody.has_costume(costume):
		return
	# (somebody who can put armour on over it wears it in pieces)
	out["costume"] = costume + ("_parts" if o.get("armoured", false) and ExplorerBody.has_costume(costume + "_parts") else "")
	var jacket := _col(o.get("jacket", Color(0.4, 0.32, 0.24)))
	var pants := _col(o.get("pants", jacket.darkened(0.3)))
	var linen: Color = LINEN[(n / 7) % LINEN.size()]
	var without := (o.get("without", []) as Array).duplicate()
	match costume:
		"folk_m", "folk_w":
			var vest: bool = "vest" in acc or "bodice" in acc or o.has("vest_color") or n % 5 < 3
			if vest:
				out["dyes"] = [_col(o.get("vest_color", jacket)), pants, _col(o.sleeves) if o.has("sleeves") else (linen if not o.has("vest_color") else jacket)]
			else:
				# (one plain colour: the shirt was cut away under the vest, so without it the collar would be in rags)
				out["dyes"] = [jacket, pants, jacket.lightened(0.10)]
			if n % 3 == 0 or scaled_child(o):
				without.append("pouch")
		"folk_f":
			var skirt := _col(o.get("skirt_color", pants.lightened(0.06)))
			out["dyes"] = [_col(o.get("vest_color", jacket)), skirt, _col(o.sleeves) if o.has("sleeves") else (linen if not o.has("vest_color") else jacket)]
		"folk_coat":
			out["dyes"] = [jacket, _col(o.get("vest_color", o.get("shirt", jacket.darkened(0.25).lerp(Color(0.35, 0.26, 0.17), 0.4)))), _col(o.get("sash", o.get("scarf_color", SCARVES[(n / 3) % SCARVES.size()])))]
		"folk_guard", "folk_guard_w":
			out["dyes"] = [jacket, pants, linen]
	out["without"] = without
	# What the clothes have in them already isn't put on a second time.
	for a in ["vest", "bodice", "skirt", "belt", "armor", "scarf"]:
		acc.erase(a)


## What they wear in Kesargarh: a tunic and a turban, or a skirt and a veil, in dyes that can stand the sun.
const DYES := [Color(0.62, 0.12, 0.20), Color(0.74, 0.32, 0.05), Color(0.06, 0.30, 0.34), Color(0.70, 0.50, 0.10), Color(0.12, 0.16, 0.40), Color(0.10, 0.32, 0.16), Color(0.42, 0.10, 0.34), Color(0.55, 0.17, 0.09)]
const COTTON := [Color(0.80, 0.76, 0.67), Color(0.74, 0.67, 0.54), Color(0.66, 0.60, 0.50), Color(0.55, 0.62, 0.64), Color(0.72, 0.56, 0.40)]


static func _desert(out: Dictionary, o: Dictionary, g: String, acc: Array, n: int) -> void:
	var bright: Color = DYES[(n / 13) % DYES.size()]
	var other: Color = DYES[((n / 13) + 1 + (n / 101) % (DYES.size() - 1)) % DYES.size()]
	if g == "male":
		out["costume"] = "kesar_m"
		out["dyes"] = [_col(o.jacket) if o.has("jacket") else COTTON[(n / 5) % COTTON.size()], _col(o.pants) if o.has("pants") else COTTON[(n / 3) % 3], _col(o.sash) if o.has("sash") else other]
		if not acc.any(func(a): return a in ExplorerBody.HATS) and not o.get("child", false) and not o.get("bareheaded", false):
			acc.append("safa" if n % 3 == 0 else "turban")
		if not out.has("turban_color"):
			out["turban_color"] = bright
		if not o.has("accessories") or (o.accessories as Array).is_empty():
			if n % 5 < 2:
				acc.append("waistcoat")
			elif n % 5 == 2:
				acc.append("shawl")
	else:
		out["costume"] = "kesar_w"
		out["dyes"] = [_col(o.jacket) if o.has("jacket") else bright, _col(o.vest_color) if o.has("vest_color") else other, _col(o.sash) if o.has("sash") else Color(0.74, 0.52, 0.14)]
		if not "veil" in acc and n % 6 != 0 and not o.get("bareheaded", false):
			acc.append("veil")
		out["stance"] = "Stand_Clasp" if n % 2 == 0 else ""
	for a in ["vest", "bodice", "skirt", "belt", "armor", "scarf", "headscarf"]:
		acc.erase(a)


## What they wear in Kwaeso: a smock of striped cotton with a cloth over the shoulder, or a top and a long skirt of kente and a
## headcloth of the same. Everybody's weaver has colours of his own (turn, in radians round the wheel).
const WEAVES := [0.0, 0.0, 0.35, -0.45, 2.6, -1.0]
const STRIPES := [0.0, 0.0, 2.75, -1.35, 0.5, 1.9]


static func _south(out: Dictionary, o: Dictionary, g: String, acc: Array, n: int) -> void:
	out["costume"] = "kwaeso_m" if g == "male" else "kwaeso_w"
	if g == "male":
		out["turn"] = o.get("turn", STRIPES[(n / 13) % STRIPES.size()])
		if (n / 5) % 3 < 2 and not o.get("child", false):
			acc.append("shawl")
	else:
		out["turn"] = o.get("turn", WEAVES[(n / 13) % WEAVES.size()])
		if (n / 7) % 4 < 3 and not o.get("child", false) and not acc.any(func(a): return a in ExplorerBody.HATS):
			acc.append("headwrap")
			var tint := Color.from_hsv(0.08, 0.0, 0.9)
			out["headwrap_color"] = tint
		out["stance"] = "Stand_Clasp" if n % 2 == 0 else ""
	for a in ["vest", "bodice", "skirt", "belt", "armor", "scarf", "headscarf", "apron"]:
		acc.erase(a)


static func scaled_child(o: Dictionary) -> bool:
	return o.get("child", false)
