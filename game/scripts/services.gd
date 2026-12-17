class_name Services
extends CanvasLayer
## What townsfolk do for you beyond quests: merchants trade (buy potions and
## supplies, sell materials), the innkeeper and camp fires let you rest until
## night or morning, the captain and the hunter hand out monster contracts,
## and Bram upgrades your sword for coins and starsteel. Also the shop window.

var state: GameState
var quests: Quests
var features: WorldFeatures
var story: Story
var shop_panel: PanelContainer
var shop_title: Label
var buy_list: ItemList
var sell_list: ItemList
var info: Label
var buy_ids: Array = []
var sell_ids: Array = []
var shop_kind := "merchant"
## Called with (fish id, shop kind) when a fish is sold (Lantern Bay reputation).
var on_fish_sold: Callable = Callable()
## Reputation (discounts and what shops will sell you), the blacksmith's
## Gear, the garrison's sparring (Encounters) and the tavern (Tavern).
var rep: Reputation
var gear: Gear
var encounters: Encounters
var tavern: Tavern
## What the barkeep has heard (one per ask).
const RUMOURS := [
	"Father Aldric's relic went missing from the altar. He won't say so, but he's beside himself.",
	"A pilgrim left here for the old shrine in Glow Hollow. Never came back for her pack.",
	"Sister Maud swears something scratches at the church windows after dark.",
	"Brann the hunter says the deer bolt at a gunshot from half a mile off. Shoot once and make it count.",
	"The archivist says the church chronicle has pages torn out. Old pages. Older than Brickton.",
	"Whistle and a good horse will come running. Bad ones too, if they like you.",
	"Hale's prices went up again. Says the roads are dangerous. Says that every year.",
]


func _ready() -> void:
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	shop_panel = PanelContainer.new()
	shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.position = Vector2(-560, -330)
	shop_panel.size = Vector2(1120, 660)
	shop_panel.add_theme_stylebox_override("panel", Hud._box(Color(0.09, 0.08, 0.07, 0.96), 18))
	add_child(shop_panel)
	var col := VBoxContainer.new()
	shop_panel.add_child(col)
	shop_title = Label.new()
	shop_title.add_theme_font_size_override("font_size", 32)
	shop_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	col.add_child(shop_title)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 22)
	col.add_child(info)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	for side in ["Buy", "Sell"]:
		var c2 := VBoxContainer.new()
		c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c2)
		var l := Label.new()
		l.text = side
		l.add_theme_font_size_override("font_size", 26)
		c2.add_child(l)
		var list := ItemList.new()
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.add_theme_font_size_override("font_size", 22)
		c2.add_child(list)
		var b := Button.new()
		b.text = side + " selected"
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 22)
		c2.add_child(b)
		if side == "Buy":
			buy_list = list
			b.pressed.connect(_buy)
		else:
			sell_list = list
			b.pressed.connect(_sell)
	var close := Button.new()
	close.text = "Done"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 24)
	close.pressed.connect(close_shop)
	col.add_child(close)


## Conversation for a villager's role, or {} if they offer nothing special.
func for_villager(v: Villager) -> Dictionary:
	var lines := v.lines_for("default")
	# The World Director: event people, letters you carry, and what folk make of you.
	var director := WorldDirector.instance
	var said := ""
	if director:
		if v.role == "event":
			return director.talk(v)
		var dl := director.delivery_talk(v, lines)
		if not dl.is_empty():
			return dl
		if v.role == "lantern_maker" and Mira.instance:
			return Mira.instance.talk(v)
		said = director.react(v)
		if said != "":
			lines = [said] + lines
	match v.role:
		"merchant":
			var kind: String = v.cfg.get("shop", "merchant")
			if _danger_near(v):
				return {"lines": [["Not now! Can't you see what's out there?", "Shop's shut till it's safe. Go!"][hash(v.id) % 2]]}
			return {"lines": lines + _market_talk(v), "choices": ["Let's trade", "Goodbye"], "on_choice": func(i: int) -> Dictionary:
				if i == 0:
					open_shop(kind, v.display_name, v.traits)
				return {}}
		"innkeeper":
			return {"lines": lines, "choices": ["I'd like to rest", "Goodbye"], "on_choice": func(i: int) -> Dictionary:
				return features.rest_menu(v.display_name) if i == 0 else {}}
		"bartender":
			return {"lines": lines, "choices": ["Something to eat or drink", "Heard any rumours?", "Any work going?", "The drinking contest", "Goodbye"], "on_choice": func(i: int) -> Dictionary:
				match i:
					0:
						open_shop("tavern", v.display_name)
					1:
						return tavern.rumour(RUMOURS) if tavern else {"lines": [RUMOURS[randi() % RUMOURS.size()]], "note": "Heard at the tavern"}
					2:
						var c := quests.contract_convo("board")
						return c if not c.is_empty() else {"lines": ["Father Aldric up at the church was asking for help. And the contract board in the square always has something."]}
					3:
						return tavern.contest_menu() if tavern else {}
				return {}}
		"captain", "hunter":
			var opts := ["Any monster contracts?", "Goodbye"]
			if v.role == "hunter":
				opts.insert(1, "Pistol shot and powder")
			return {"lines": lines, "choices": opts, "on_choice": func(i: int) -> Dictionary:
				if i == 0:
					return quests.contract_convo(v.id)
				if v.role == "hunter" and i == 1:
					open_shop("hunter", v.display_name)
				return {}}
		"smith":
			var lvl := state.smith_level
			var upgrade := Callable()
			if story.stage == "done" and lvl < 3:
				var cost := 150 * (lvl + 1)
				upgrade = func() -> Dictionary:
					if state.coins < cost or state.count("starsteel") < 1:
						return {"lines": ["Tempering costs %d coins and a starsteel ingot. You have %d coins and %d starsteel." % [cost, state.coins, state.count("starsteel")]]}
					state.add_coins(-cost)
					state.remove_item("starsteel")
					state.smith_level += 1
					state.apply_stats()
					return {"lines": ["*clang* *clang* *hiss* ... There. Sharper than ever. (+12% damage)"]}
			return gear.smith_menu(lines, upgrade) if gear else {}
		"drill":
			return encounters.spar_menu(v) if encounters else {}
		"fight_master":
			return FightClub.instance.menu(v) if FightClub.instance else {}
		"festival":
			return Festival.instance.menu_for(v) if Festival.instance else {}
		"boatman":
			var fishing: Fishing = get_tree().get_first_node_in_group("fishing")
			var boat := "Take a boat out (free for you)" if rep and rep.has("bay", 25) else "Rent a boat (10 coins)"
			return {"lines": lines, "choices": [boat, "Rods, bait and fish", "Goodbye"], "on_choice": func(i: int) -> Dictionary:
				match i:
					0:
						return fishing.rent_boat() if fishing else {}
					1:
						open_shop("boatman", v.display_name)
				return {}}
		"traveller":
			if v.id == "lost_traveller":
				return {"lines": lines, "choices": ["Give a healing potion", "Leave"], "on_choice": func(i: int) -> Dictionary:
					return features.help_traveller() if i == 0 else {}}
	if said != "":
		return {"lines": lines}   # a greeting that shows they've heard of you
	return {}


func open_shop(kind: String, who: String, seller_traits: Array = []) -> void:
	shop_kind = kind
	shop_traits = seller_traits
	shop_title.text = who
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fill()


func close_shop() -> void:
	visible = false
	get_tree().paused = false


func _fill() -> void:
	buy_list.clear()
	sell_list.clear()
	buy_ids.clear()
	sell_ids.clear()
	for id in state.shops.get(shop_kind, []):
		if id == "fine_rod" and rep and not rep.has("bay", 10):
			continue   # Old Pell keeps his good rod for those the bay knows
		if Economy.instance and not Economy.instance.in_stock(shop_kind, id):
			continue   # sold out until supplies come in
		buy_list.add_item("%s   %d coins" % [state.item_name(id), buy_price(id)])
		buy_ids.append(id)
	for id in state.items:
		var it := state.item(id)
		if (it.kind in ["material", "potion"] or (it.kind == "fish" and Fishing.buys_fish(shop_kind))) and int(it.get("value", 0)) > 0:
			sell_list.add_item("%s ×%d   %d coins each" % [it.name, state.count(id), sell_price(id)])
			sell_ids.append(id)
	var off := discount()
	info.text = "Coins: %d%s%s" % [state.coins, "   (Hale's discount: 20% off)" if state.has_flag("merchant_discount") else "",
		"   (your reputation: %d%% off)" % int(round(off * 100)) if off > 0.0 else ""]


func _buy() -> void:
	var sel := buy_list.get_selected_items()
	if sel.is_empty():
		return
	var id: String = buy_ids[sel[0]]
	if state.coins < buy_price(id):
		info.text = "Not enough coins (%d needed, you have %d)." % [buy_price(id), state.coins]
		return
	state.add_coins(-buy_price(id), true)
	state.add_item(id, int(state.item(id).get("pack", 1)))
	if Economy.instance:
		Economy.instance.traded(shop_kind, id, false)
	_fill()


func _sell() -> void:
	var sel := sell_list.get_selected_items()
	if sel.is_empty():
		return
	var id: String = sell_ids[sel[0]]
	if state.remove_item(id, 1):
		state.add_coins(sell_price(id), true)
		if Economy.instance:
			Economy.instance.traded(shop_kind, id, true)
		if state.item(id).kind == "fish" and on_fish_sold.is_valid():
			on_fish_sold.call(id, shop_kind)
	_fill()


## What this shop pays for one: fish fetch more at the castle kitchen (and
## a quarter more again once the bay calls you an Old Salt).
func sell_price(id: String) -> int:
	var it := state.item(id)
	var v := int(it.get("value", 0))
	if Economy.instance:
		# Shops pay more for what their town is short of (and haggle by nature, the other way round).
		var f := Economy.instance.shop_factor(shop_kind, id)
		for t in shop_traits:
			f /= float(Economy.instance.cfg.trait_prices.get(t, 1.0))
		v = maxi(1, int(round(v * f)))
	if it.kind != "fish":
		return v
	var bonus := 1.25 if shop_kind == "kitchen" and rep and rep.has("bay", 50) else 1.0
	return maxi(1, int(round(v * Fishing.shop_mult(shop_kind) * bonus)))


## Reputation discount at this shop (0..1).
func discount() -> float:
	if rep == null:
		return 0.0
	if shop_kind == "quartermaster" and rep.has("keep", 25):
		return 0.15
	if shop_kind in ["merchant", "tavern"] and rep.has("brickton", 50):
		return 0.1
	return 0.0


func buy_price(id: String) -> int:
	var f := Economy.instance.shop_factor(shop_kind, id, shop_traits) if Economy.instance else 1.0
	return maxi(1, int(round(state.price(id) * f * (1.0 - discount()))))


## The seller's nature, for prices (greedy, generous): set when a shop opens.
var shop_traits: Array = []


## A hostile (a raider, a bandit, a monster hunting) within 25 m of this person.
func _danger_near(v: Villager) -> bool:
	for f in get_tree().get_nodes_in_group("foes"):
		if f is Node3D and is_instance_valid(f) and (f as Node3D).global_position.distance_to(v.global_position) < 25.0 and (not f.has_method("is_hostile_to_player") or f.is_hostile_to_player()):
			return true
	return false


## What a seller says about trade: what's dear and what's cheap in their town, and why.
func _market_talk(v: Villager) -> Array:
	var e := Economy.instance
	if e == null:
		return []
	var s := e.settlement_at(v.global_position)
	if s == "":
		return []
	var t := e.talk_of(s)
	var goods: Dictionary = e.cfg.goods
	var out := []
	if float(t.dear_f) > 1.3:
		out.append("%s is dear this week. %s" % [str(goods[t.dear].name).capitalize(),
			"The roads aren't safe, so the carts don't come." if float(e.danger.get(s, 0.0)) > 0.3 else "We can't get enough of it."])
	if float(t.cheap_f) < 0.85:
		out.append("Plenty of %s, though, if you're buying." % goods[t.cheap].name)
	if "greedy" in v.traits:
		out.append("Prices are what they are. Take it or leave it.")
	elif "generous" in v.traits:
		out.append("For you, a fair price. Always.")
	return out


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_E]:
		get_viewport().set_input_as_handled()
		close_shop()
