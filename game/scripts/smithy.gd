class_name Smithy
extends CanvasLayer
## Bram's forge as a screen: improve what you have or make something new, see it on
## yourself before you pay, with what it needs against what you carry. The rules are Gear's.

var gear: Gear
var state: GameState
var tab := "improve"
var _tabs := {}
var _list: ItemList
var _rows: Array = []             # item ids (improve) or recipes (forge)
var _view: HeroPreview
var _title: Label
var _text: RichTextLabel
var _go: Button
var _purse: Label
var _repair: Button
var _picked := 0

const GROUPS := [["weapon", "Weapons"], ["watch", "Brickton Watch"], ["hunt", "Wolf Hunter"], ["crown", "Crownsguard"], ["", "Other work"]]
const SLOT_ICON := {"head": "helm", "chest": "armor", "hands": "gloves", "legs": "legs"}


## Opens it over the game (which waits).
static func open(g: Gear) -> Smithy:
	var s := Smithy.new()
	s.gear = g
	s.state = g.state
	g.get_tree().root.add_child(s)
	return s


## What an item is, for a list: its slot's icon or a blade.
static func icon_of(it: Dictionary) -> String:
	if it.get("ranged", false):
		return "arrows"
	return "sword" if it.get("kind", "") == "weapon" else SLOT_ICON.get(it.get("slot", "chest"), "armor")


## "◆◆◇◇◇": how far an item has been improved.
static func marks(level: int) -> String:
	return "◆".repeat(level) + "◇".repeat(5 - level)


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("smithy")
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiTheme.sound(get_tree(), "ui_open", -12.0)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.018, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		frame.set_offset(side, (36.0 if side in [SIDE_LEFT, SIDE_RIGHT] else 20.0) * (1.0 if side in [SIDE_LEFT, SIDE_TOP] else -1.0))
	frame.add_theme_stylebox_override("panel", UiTheme.frame_box(18))
	root.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	frame.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	for t in [["improve", "Improve", "anvil"], ["forge", "Forge", "sword"]]:
		var key: String = t[0]
		var b := UiTheme.button(t[1], t[2], func() -> void: show_tab(key), Vector2(190, 58))
		b.toggle_mode = true
		top.add_child(b)
		_tabs[key] = b
	_repair = UiTheme.button("", "gear", _on_repair, Vector2(0, 58))
	top.add_child(_repair)
	_purse = UiTheme.label("", 22, UiTheme.GOLD_BRIGHT, UiTheme.bold_font())
	_purse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_purse)
	top.add_child(UiTheme.button("Close", "", close, Vector2(130, 58)))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	col.add_child(body)
	var left := _page(1.05)
	body.add_child(left)
	_list = ItemList.new()
	_list.fixed_icon_size = Vector2i(28, 28)
	_list.item_selected.connect(func(i: int) -> void:
		UiTheme.sound(get_tree(), "ui_click", -16.0)
		pick(i))
	left.add_child(_list)
	_view = HeroPreview.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.size_flags_stretch_ratio = 0.85
	body.add_child(_view)
	var right := _page(1.0)
	body.add_child(right)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	right.add_child(v)
	_title = UiTheme.label("", 30, UiTheme.INK, UiTheme.title_font())
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_text)
	_go = UiTheme.button("", "anvil", _on_go, Vector2(0, 62))
	v.add_child(_go)
	show_tab("improve")
	UiTheme.reveal(frame, 0.2)


func _page(share: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = share
	p.add_theme_stylebox_override("panel", UiTheme.parchment_box(30))
	p.theme = UiTheme.paper_theme()
	return p


func close() -> void:
	get_tree().paused = false
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_E]:
		get_viewport().set_input_as_handled()
		close()


func show_tab(key: String) -> void:
	tab = key
	for k in _tabs:
		(_tabs[k] as Button).set_pressed_no_signal(k == key)
	_picked = 0
	fill()


## Fills the list for the tab and keeps the row that was picked.
func fill() -> void:
	_list.clear()
	_rows.clear()
	if tab == "improve":
		for id in gear.owned():
			var it := state.item(id)
			var on: bool = id == state.weapon or id == state.ranged or state.is_worn(id)
			_row(id, "%s   %s%s" % [it.name, marks(state.level_of(id)), "   in use" if on else ""], icon_of(it), Color(0.55, 0.3, 0.05) if on else UiTheme.INK_SOFT)
	else:
		for g in GROUPS:
			var rs := state.forge.filter(func(r: Dictionary) -> bool: return str(r.get("group", "")) == g[0])
			if rs.is_empty():
				continue
			var i := _list.add_item(g[1], null, false)
			_list.set_item_custom_fg_color(i, Color(0.45, 0.24, 0.06))
			_rows.append(null)
			for r: Dictionary in rs:
				var have := state.count(r.item) > 0
				_row(r, state.item_name(r.item) + ("   ✔" if have else ""), icon_of(state.item(r.item)),
					Color(0.3, 0.42, 0.15) if have else (Color(0.55, 0.3, 0.05) if gear.lacking(r) == "" else Color(UiTheme.INK_SOFT, 0.6)))
	while _picked < _rows.size() and _rows[_picked] == null:
		_picked += 1
	_picked = clampi(_picked, 0, maxi(0, _rows.size() - 1))
	_purse.text = "%d coins" % state.coins
	var cost := gear.repair_cost()
	_repair.text = "Repair everything (%d)" % cost if cost > 0 else "All in good repair"
	_repair.disabled = cost <= 0
	if not _rows.is_empty():
		_list.select(_picked)
		_list.ensure_current_is_visible()
		pick(_picked)


func _row(data: Variant, text: String, icon: String, tint: Color) -> void:
	var i := _list.add_item(text, UiTheme.icon(icon))
	_list.set_item_icon_modulate(i, tint)
	_rows.append(data)


## Shows a row: what it is, what it would become, what it costs, and how it looks on you.
func pick(i: int) -> void:
	if i < 0 or i >= _rows.size() or _rows[i] == null:
		return
	_picked = i
	var making := tab == "forge"
	var id: String = _rows[i].item if making else _rows[i]
	var it := state.item(id)
	var l := state.level_of(id)
	var cost: Dictionary = _rows[i] if making else gear.next_level(id)
	_title.text = it.name
	var t := "[color=%s]%s[/color]\n%s\n" % [Journal.SOFT_HEX, kind_line(it), it.get("desc", "")]
	t += "\n" + numbers(state, id, -1 if making or cost.is_empty() else l + 1)
	t += _set_line(it)
	if making and state.count(id) > 0:
		t += "\n\n[color=%s]✔  You have one.[/color]" % Journal.DONE_HEX
		_go.visible = false
	elif cost.is_empty():
		t += "\n\n[color=%s]✦  It can't be made any better than this.[/color]" % Journal.DONE_HEX
		_go.visible = false
	else:
		t += "\n\n[b]%s[/b]\n%s" % ["To make it" if making else "Level %d" % (l + 1), needs(cost)]
		var why := gear.lacking(cost)
		_go.visible = true
		_go.disabled = why != ""
		_go.text = ("Forge it" if making else "Improve it") if why == "" else why
	_text.text = t
	_view.show_state(state, id, mini(l + 1, 5) if not making and not cost.is_empty() else -1)


## "Rare · Chest · Crownsguard".
static func kind_line(it: Dictionary) -> String:
	var bits := [str(it.get("rarity", "common")).capitalize(), "Bow" if it.get("ranged", false) else ("Weapon" if it.get("kind", "") == "weapon" else str(it.get("slot", "chest")).capitalize())]
	if it.get("set", "") != "":
		bits.append(Armour.set_of(it.set).name)
	return "  ·  ".join(bits)


## The numbers of an item, and what they become at another level.
static func numbers(state: GameState, id: String, next := -1) -> String:
	var it := state.item(id)
	var up := func(a: String, b: String) -> String: return "[b]%s[/b]" % a if next < 0 else "%s  →  [b]%s[/b]" % [a, b]
	if it.get("kind", "") == "weapon":
		var out: String = "Damage  " + up.call("×%.2f" % state.damage_of(id), "×%.2f" % state.damage_of(id, maxi(next, 0)))
		return out + ("\n[i]%s[/i]" % it.trait if it.has("trait") else "")
	var stops := func(l: int) -> String: return "%d%%" % int(round((1.0 - state.damage_taken(id, l)) * 100.0))
	var s: String = "Stops  %s  of every blow" % up.call(stops.call(state.level_of(id)), stops.call(maxi(next, 0)))
	for e in ["frost", "fire"]:
		if it.has(e):
			s += "\n%d%% less harm from %s" % [int(round((1.0 - float(it[e])) * 100.0)), "cold" if e == "frost" else "fire"]
	if float(it.get("move", 1.0)) != 1.0:
		s += "\n%d%% %s" % [absi(int(round((float(it.move) - 1.0) * 100.0))), "quicker on your feet" if float(it.move) > 1.0 else "slower on your feet"]
	return s


func _set_line(it: Dictionary) -> String:
	return set_line(state, it)


## What the whole set gives, and how much of it is on.
static func set_line(state: GameState, it: Dictionary) -> String:
	var s: String = it.get("set", "")
	if s == "":
		return ""
	var n := state.worn_ids().filter(func(id: String) -> bool: return state.item(id).get("set", "") == s).size()
	return "\n\n[color=%s]All four pieces (%d worn):[/color] %s" % [Journal.DONE_HEX if n == 4 else Journal.SOFT_HEX, n, Armour.set_of(s).bonus.text]


## What something costs against what you carry, one line each.
func needs(cost: Dictionary) -> String:
	var lines := [_need("coins", state.coins, int(cost.get("coins", 0)))]
	for m in cost.get("materials", {}):
		lines.append(_need(state.item_name(m), state.count(m), int(cost.materials[m])))
	for f in cost.get("rep", {}):
		lines.append(_need("reputation with %s" % Reputation.NAMES.get(f, f), gear.rep.value(f) if gear.rep else 0, int(cost.rep[f])))
	return "\n".join(lines)


func _need(what: String, have: int, want: int) -> String:
	return "[color=%s]%s  %d %s[/color]  [color=%s](you have %d)[/color]" % [Journal.DONE_HEX if have >= want else "#8c2a18", "✔" if have >= want else "✘", want, what, Journal.SOFT_HEX, have]


func _on_go() -> void:
	var making := tab == "forge"
	var why := gear.forge(_rows[_picked]) if making else gear.improve(_rows[_picked])
	if why == "":
		UiTheme.sound(get_tree(), "hammer", -4.0)
		if not UiTheme.reduced_motion:
			_view.modulate = Color(2.2, 1.9, 1.5)
			create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(_view, "modulate", Color.WHITE, 0.5)
	fill()


func _on_repair() -> void:
	gear.repair()
	UiTheme.sound(get_tree(), "hammer", -6.0)
	fill()
