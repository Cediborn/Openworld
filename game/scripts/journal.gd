class_name Journal
extends CanvasLayer
## The adventurer's journal (J, or the book button on phones): a two-page
## parchment book with ribbon bookmarks for Quests, People, Discoveries,
## Lore, Notes, Inventory and the Map. Every entry comes from the game's own
## records: quests from Quests, people you have talked to, places, shrines
## and treasure you have found, inscriptions you have read, rumours you have
## heard, the items in your bag. The game pauses while it is open.

signal closed

var quests: Quests
var state: GameState
var features: WorldFeatures
var data: WorldData
var player: Player

const SECTIONS := [["quests", "Quests", "quest"], ["people", "People", "person"], ["discoveries", "Places", "discovery"],
	["lore", "Writings", "lore"], ["skills", "Skills", "skill"], ["inventory", "Gear", "armor"], ["map", "Map", "map"]]
const QUEST_FILTERS := [["main", "Main"], ["side", "Side"], ["special", "Special"], ["contract", "Contracts"], ["done", "Completed"]]
const ITEM_FILTERS := [["gear", "Worn"], ["all", "All"], ["weapon", "Weapons"], ["armor", "Armour"], ["potion", "Potions"], ["material", "Materials"], ["valuable", "Valuables"], ["quest", "Quest"]]
const NOTE_FILTERS := [["lore", "Lore"], ["rumour", "Rumours"]]
const KIND_ICON := {"weapon": "sword", "armor": "armor", "outfit": "armor", "potion": "potion", "key": "key", "quest": "quest", "material": "material",
	"collectible": "collectible", "trophy": "trophy"}
const INK_HEX := "#38230f"
const SOFT_HEX := "#6b4a26"
const DONE_HEX := "#4f6b25"

var section := "quests"
var filter := "main"
var item_filter := "gear"
var note_filter := "lore"
var sort_by_name := false

var book: PanelContainer
var spread: HBoxContainer
var left_page: PanelContainer
var right_page: PanelContainer
var map_page: PanelContainer
var skills_page: PanelContainer
var skills: SkillsPage
var second_btn: Button
var tab_buttons := {}
var page_title: Label
var page_count: Label
var filter_row: HFlowContainer
var list: ItemList
var list_ids: Array = []
var detail: RichTextLabel
var detail_title: Label
var empty_icon: TextureRect
var seal: TextureRect
var action_btn: Button
## You, as you would look with the chosen thing on (Gear only; made when it is wanted, gone after).
var portrait: HeroPreview
var _beside: HBoxContainer

var map_view: Control
var map_tex: Texture2D
var map_zoom := 2.0   # the island fills the map; 1 shows the whole world
var map_pan := Vector2.ZERO
var _dragging := false
var _drag_dist := 0.0
## Reputation.report (your standing with the keep, Brickton, the bay and the Pit).
var standing: Callable = Callable()
## The place picked on the map: [name, Vector2 pos, known] (empty = none).
var map_sel: Array = []
var travel_info: Label
var travel_btn: Button
## Fast travel: on_travel.call(name, Vector2 pos) -> String (why not; "" = went).
var on_travel: Callable = Callable()
## Why you can't travel now ("" = you can): Callable -> String.
var travel_block: Callable = Callable()


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.018, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	book = PanelContainer.new()
	book.set_anchors_preset(Control.PRESET_FULL_RECT)
	book.offset_left = 40
	book.offset_right = -40
	book.offset_top = 22
	book.offset_bottom = -22
	book.add_theme_stylebox_override("panel", UiTheme.frame_box(18))
	root.add_child(book)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	book.add_child(col)

	# Ribbon bookmarks across the top, the close button at the end.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	col.add_child(top)
	for s in SECTIONS:
		var key: String = s[0]
		var b := UiTheme.button(s[1], s[2], func() -> void: _show_section(key), Vector2(0, 58))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 19)
		b.set_meta("silent", true)   # the page turn is the sound
		top.add_child(b)
		tab_buttons[key] = b
	var close := UiTheme.button("Close", "", close_journal, Vector2(130, 58))
	close.tooltip_text = "Close the journal (J or Esc)"
	top.add_child(close)

	spread = HBoxContainer.new()
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spread.add_theme_constant_override("separation", 0)
	col.add_child(spread)
	left_page = _page()
	right_page = _page()
	spread.add_child(left_page)
	spread.add_child(_spine())
	spread.add_child(right_page)
	_build_left()
	_build_right()

	map_page = _page()
	map_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_page.visible = false
	col.add_child(map_page)
	_build_map()

	skills_page = _page()
	skills_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skills_page.visible = false
	col.add_child(skills_page)
	skills = SkillsPage.new()
	skills_page.add_child(skills)


func _page() -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.0
	p.add_theme_stylebox_override("panel", UiTheme.parchment_box(40))
	p.theme = UiTheme.paper_theme()
	return p


## The shadowed gutter where the two pages meet.
func _spine() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.1, 0.06, 0.03, 0.0))
	g.set_color(1, Color(0.1, 0.06, 0.03, 0.0))
	g.add_point(0.5, Color(0.1, 0.06, 0.03, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 32
	gt.height = 4
	var r := TextureRect.new()
	r.texture = gt
	r.custom_minimum_size = Vector2(26, 0)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	return r


func _build_left() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	left_page.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	page_title = UiTheme.label("", 34, UiTheme.INK, UiTheme.title_font())
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(page_title)
	page_count = UiTheme.label("", 20, UiTheme.INK_SOFT, UiTheme.italic_font())
	page_count.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(page_count)
	v.add_child(_rule())
	filter_row = HFlowContainer.new()
	filter_row.add_theme_constant_override("h_separation", 6)
	filter_row.add_theme_constant_override("v_separation", 6)
	v.add_child(filter_row)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(30, 30)
	list.item_selected.connect(func(i: int) -> void:
		UiTheme.sound(get_tree(), "ui_click", -16.0)
		_select(i))
	v.add_child(list)


func _build_right() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	right_page.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	detail_title = UiTheme.label("", 32, UiTheme.INK, UiTheme.title_font())
	detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(detail_title)
	seal = TextureRect.new()
	seal.texture = UiTheme.tex("seal")
	seal.custom_minimum_size = Vector2(72, 72)
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	seal.tooltip_text = "Completed"
	head.add_child(seal)
	v.add_child(_rule())

	empty_icon = TextureRect.new()
	empty_icon.custom_minimum_size = Vector2(0, 150)
	empty_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	empty_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	empty_icon.modulate = Color(UiTheme.INK_SOFT, 0.35)
	v.add_child(empty_icon)
	_beside = HBoxContainer.new()
	_beside.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_beside.add_theme_constant_override("separation", 12)
	v.add_child(_beside)
	detail = RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_beside.add_child(detail)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	action_btn = UiTheme.button("", "", _action, Vector2(0, 60))
	action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(action_btn)
	second_btn = UiTheme.button("", "", _second, Vector2(0, 60))
	second_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	second_btn.visible = false
	row.add_child(second_btn)


func _rule() -> TextureRect:
	var r := TextureRect.new()
	r.texture = UiTheme.tex("divider")
	r.custom_minimum_size = Vector2(0, 14)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.modulate = Color(0.55, 0.38, 0.2, 0.9)
	return r


# ---------- Opening, closing, sections ----------

## Opens the journal, optionally on a section ("quests", "inventory", "map", ...).
func open_journal(at := "") -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiTheme.sound(get_tree(), "ui_open", -12.0)
	_show_section(at if at != "" else section, false)
	UiTheme.reveal(book, 0.2)


func close_journal() -> void:
	visible = false
	_drop_portrait()
	get_tree().paused = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J or (visible and event.keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			if visible:
				close_journal()
			elif not get_tree().paused:
				open_journal()
		elif event.keycode == KEY_M and not (map_search and map_search.has_focus()):
			# M: straight to the map (and M again closes it).
			get_viewport().set_input_as_handled()
			if visible and section == "map":
				close_journal()
			elif visible:
				_show_section("map")
			elif not get_tree().paused:
				open_journal("map")


func _show_section(key: String, turn := true) -> void:
	if key in ["lore", "notes"]:
		note_filter = "rumour" if key == "notes" else note_filter
		key = "lore"
	if turn and key != section:
		UiTheme.sound(get_tree(), "page_turn", -10.0)
		_turn_page()
	section = key
	for k in tab_buttons:
		tab_buttons[k].set_pressed_no_signal(k == key)
	spread.visible = not key in ["map", "skills"]
	map_page.visible = key == "map"
	skills_page.visible = key == "skills"
	# The map gets (nearly) the whole screen.
	var m := 6 if key == "map" else 40
	book.offset_left = m
	book.offset_right = -m
	book.offset_top = 6 if key == "map" else 22
	book.offset_bottom = -6 if key == "map" else -22
	refresh()


## A page-turn: the right page folds in from the spine (skipped with reduced motion).
func _turn_page() -> void:
	if UiTheme.reduced_motion or not visible:
		return
	var page: Control = {"map": map_page, "skills": skills_page}.get(section, right_page)
	page.pivot_offset = Vector2(0, page.size.y * 0.5)
	page.scale.x = 0.2
	page.modulate.a = 0.3
	var tw := create_tween().set_parallel()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(page, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(page, "modulate:a", 1.0, 0.22)


func refresh() -> void:
	if not visible:
		return
	if section != "inventory":
		_drop_portrait()
	match section:
		"quests":
			_fill_quests()
		"people":
			_fill_people()
		"discoveries":
			_fill_discoveries()
		"lore":
			_fill_notes(note_filter)
		"skills":
			if skills.state == null:
				skills.setup(state)
			skills.refresh()
		"inventory":
			_fill_inventory()
		"map":
			map_view.queue_redraw()
			_show_place()
			if map_tex == null:
				map_tex = _make_map()


# ---------- Shared page plumbing ----------

func _begin(title: String, filters: Array, current: String, on_pick: Callable) -> void:
	page_title.text = title
	list.clear()
	list_ids.clear()
	for c in filter_row.get_children():
		c.queue_free()
	for f in filters:
		var key: String = f[0]
		var b := UiTheme.button(f[1], "", func() -> void: on_pick.call(key), Vector2(0, 46))
		b.toggle_mode = true
		b.set_pressed_no_signal(key == current)
		b.add_theme_font_size_override("font_size", 18)
		filter_row.add_child(b)
	filter_row.visible = not filters.is_empty()


func _add(id: Variant, text: String, icon_name: String, tint := UiTheme.INK_SOFT) -> void:
	var i := list.add_item(text, UiTheme.icon(icon_name))
	list.set_item_icon_modulate(i, tint)
	list_ids.append(id)


func _finish(empty_title: String, empty_icon_name: String, empty_text: String) -> void:
	page_count.text = "%d" % list_ids.size() if list_ids.size() > 0 else ""
	if list_ids.is_empty():
		_detail(empty_title, "[i]%s[/i]" % empty_text, false)
		empty_icon.texture = UiTheme.icon(empty_icon_name)
		empty_icon.visible = true
		action_btn.visible = false
	else:
		list.select(0)
		_select(0)


func _detail(title: String, bbcode: String, sealed: bool) -> void:
	detail_title.text = title
	detail.text = bbcode
	seal.visible = sealed
	empty_icon.visible = false
	action_btn.visible = false
	second_btn.visible = false
	detail.scroll_to_line(0)


func _select(i: int) -> void:
	if i < 0 or i >= list_ids.size():
		return
	match section:
		"quests":
			_show_quest(list_ids[i])
		"people":
			_show_person(list_ids[i])
		"discoveries":
			_show_discovery(list_ids[i])
		"lore":
			var n: Dictionary = list_ids[i]
			_detail(n.title, "[i]%s[/i]" % n.text, false)
		"inventory":
			_show_item(list_ids[i])


func _action() -> void:
	var sel := list.get_selected_items()
	if sel.is_empty():
		return
	var id = list_ids[sel[0]]
	match section:
		"quests":
			if quests.status(id) == "declined":
				quests.start(id)
			else:
				quests.track(id)
			_show_quest(id)
			_relabel_quests()
		"inventory":
			if id is Array:
				return   # an empty place
			if state.is_worn(id):
				state.take_off(state.slot_of(id))
			else:
				state.equip(id)
			_fill_inventory(id)
		"people":
			var wp = state.flags.get("waypoint", {})
			if wp is Dictionary and wp.get("npc", "") == id:
				state.flags.erase("waypoint")
			else:
				var v: Villager = quests.story.by_id.get(id)
				if v:
					# The way to them, wherever they have got to (World._update_waypoint).
					state.flags["waypoint"] = {"name": v.display_name, "npc": id, "pos": [v.global_position.x, v.global_position.z]}
			_show_person(id)


# ---------- Quests ----------

func _fill_quests() -> void:
	_begin("Quests", QUEST_FILTERS, filter, func(k: String) -> void:
		filter = k
		_fill_quests())
	var order := ["active", "available", "declined", "locked", "completed"]
	var rows := []
	for id in quests.defs:
		var d: Dictionary = quests.defs[id]
		var st := quests.status(id)
		var typ: String = d.get("type", "side")
		if filter == "done":
			if st != "completed":
				continue
		elif typ != filter or st == "completed":
			continue
		if typ == "contract" and st != "active" and filter != "done":
			continue
		if st == "locked" and typ != "main":
			continue   # hidden until it can be started (keeps the list readable)
		rows.append([order.find(st), int(d.get("chapter", 50)), id])
	rows.sort()
	for e in rows:
		var id: String = e[2]
		var st := quests.status(id)
		var tint: Color = {"active": Color(0.55, 0.3, 0.05), "available": Color(0.62, 0.45, 0.1), "completed": Color(0.45, 0.1, 0.08)}.get(st, Color(UiTheme.INK_SOFT, 0.5))
		_add(id, "", "quest" if st != "completed" else "discovery", tint)
	_relabel_quests()
	_finish("No entries", "quest", {"main": "The main story will be written here as it unfolds.", "done": "Quests you complete are sealed here."}.get(filter,
		"Nothing of this kind yet. Talk to people in Brickton and beyond; some of them need help."))


func _relabel_quests() -> void:
	for i in list_ids.size():
		var id: String = list_ids[i]
		var st := quests.status(id)
		var mark: String = {"active": "", "available": "New:  ", "declined": "Declined:  ", "locked": "Later:  ", "completed": ""}.get(st, "")
		list.set_item_text(i, mark + quests.defs[id].title + ("   ✦ tracked" if quests.tracked == id else ""))


func _show_quest(id: String) -> void:
	var d: Dictionary = quests.defs[id]
	var st := quests.status(id)
	var t := "[color=%s]%s  ·  %s  ·  %s[/color]\n\n" % [SOFT_HEX, {"main": "Main Story", "side": "Side Quest", "special": "Special Quest", "contract": "Monster Contract"}.get(d.get("type", "side"), ""),
		d.get("region", ""), {"active": "In progress", "available": "Not yet begun", "declined": "Declined", "locked": "Not yet open", "completed": "Completed"}.get(st, st)]
	t += d.get("description", "") + "\n\n"
	if d.has("giver"):
		t += "[color=%s][b]Given by[/b][/color]  %s%s\n\n" % [SOFT_HEX, _npc_name(d.giver), _npc_where(d.giver)]
	if st == "locked":
		var need := []
		for r in d.get("requires", []):
			if not quests.is_done(r):
				need.append(quests.defs[r].title)
		t += "[i]Opens after: %s[/i]\n\n" % ", ".join(need)
	if st == "available":
		if d.has("giver"):
			t += "[i]Talk to %s to begin.[/i]\n\n" % _npc_name(d.giver)
		elif d.has("trigger"):
			t += "[i]Something in %s will set you on this trail.[/i]\n\n" % d.get("region", "the world")
	if st == "declined":
		t += "[i]You turned this down. Reconsider below, or talk to %s again.[/i]\n\n" % _npc_name(d.giver) if d.has("giver") else "[i]You turned this down. You can reconsider below.[/i]\n\n"
	if id == "island_heart" and st == "active":
		t += "[b]Objectives[/b]\n" + quests.story.original_tracker() + "\n"
	if quests.q.has(id) and st != "declined" and d.has("steps"):
		t += "[b]Objectives[/b]\n"
		var cur: int = quests.q[id].step
		for si in d.steps.size():
			var step: Dictionary = d.steps[si]
			if si < cur or st == "completed":
				t += "[color=%s]✔  %s[/color]\n" % [DONE_HEX, quests.step_text(step)]
			elif si == cur:
				var goals := Quests.goals_of(step)
				if goals.size() > 1:
					t += "○  %s\n" % quests.step_text(step)
				for gi in goals.size():
					var g: Dictionary = goals[gi]
					var done := quests.goal_done(id, gi)
					var need := quests._need(g)
					var have := state.count(g.item) if g.type == "have" else quests.progress(id, gi)
					var prog := " (%d/%d)" % [mini(have, need), need] if need > 1 else ""
					t += ("      " if goals.size() > 1 else "") + ("[color=%s]✔  " % DONE_HEX if done else "○  ") + quests.goal_text(g) + prog + ("[/color]" if done else "") + "\n"
				break
	var r := quests.reward_text(id)
	if r != "":
		t += "\n[b]Rewards[/b]\n%s%s\n" % [r, "  [color=%s](received)[/color]" % DONE_HEX if st == "completed" else ""]
	_detail(d.title, t, st == "completed")
	action_btn.visible = st == "active" and quests.tracked != id or st == "declined"
	action_btn.text = "Reconsider and accept" if st == "declined" else "Track this quest"
	action_btn.icon = UiTheme.icon("pin")


func _npc_name(id: String) -> String:
	if quests.story.by_id.has(id):
		return quests.story.by_id[id].display_name
	return id.capitalize()


func _npc_where(id: String) -> String:
	if not quests.story.by_id.has(id) or data == null:
		return ""
	var home: Vector3 = quests.story.by_id[id].home
	return ", %s" % WorldData.ZONE_NAMES[data.dominant_zone(home.x, home.z)]


# ---------- People ----------

func _fill_people() -> void:
	_begin("People", [], "", Callable())
	var givers := {}
	for qid in quests.defs:
		var d: Dictionary = quests.defs[qid]
		if d.has("giver") and quests.status(qid) in ["active", "completed"]:
			givers[d.giver] = true
	var people := []
	for v in quests.story.villagers:
		# Saves from before Mira Vale had her own id know her by what you've done together.
		var known_mira := v.id == "mira_vale" and Mira.instance and (Mira.instance.stage() != "" or Mira.instance.affection() > 0)
		if state.has_flag("met:" + v.id) or givers.has(v.id) or known_mira:
			people.append(v)
	people.sort_custom(func(a, b): return a.display_name < b.display_name)
	for v in people:
		_add(v.id, v.display_name, "person", UiTheme.INK_SOFT)
	_finish("No one yet", "person", "The people you meet and talk to will be remembered here.")


func _show_person(id: String) -> void:
	var v: Villager = quests.story.by_id.get(id)
	if v == null:
		return
	var role: String = {"quest_giver": "Asks for help", "smith": "Blacksmith", "merchant": "Merchant", "bartender": "Tavern keeper",
		"innkeeper": "Innkeeper", "captain": "Captain of the guard", "hunter": "Hunter", "guard": "Guard", "priest": "Priest",
		"monk": "Monk", "villager": "Townsperson"}.get(v.role, v.role.capitalize())
	var t := "[color=%s]%s%s[/color]\n\n" % [SOFT_HEX, role, _npc_where(id)]
	var said: Array = v.cfg.get("lines", {}).get("default", [])
	if not said.is_empty():
		t += "[i]“%s”[/i]\n\n" % said[0]
	var theirs := []
	for qid in quests.defs:
		var d: Dictionary = quests.defs[qid]
		if d.get("giver", "") == id and quests.status(qid) in ["active", "completed", "available"]:
			theirs.append("%s  [color=%s](%s)[/color]" % [d.title, SOFT_HEX, {"active": "in progress", "completed": "done", "available": "they need help"}[quests.status(qid)]])
	if not theirs.is_empty():
		t += "[b]Quests[/b]\n• " + "\n• ".join(theirs) + "\n"
	if id == "mira_vale" and Mira.instance:
		t += "\n" + Mira.instance.journal_text()
	var wp = state.flags.get("waypoint", {})
	var led: bool = wp is Dictionary and wp.get("npc", "") == id
	if player:
		var away := int(Vector2(player.global_position.x - v.global_position.x, player.global_position.z - v.global_position.z).length())
		t += "\n[color=%s]%s, %d m away%s[/color]\n" % [SOFT_HEX, "Indoors or asleep" if v.hiding else "Out and about", away, ". Follow the blue-green arrow." if led else ""]
	_detail(v.display_name, t, false)
	action_btn.visible = true
	action_btn.text = "Stop leading me there" if led else "Show me the way"
	action_btn.icon = UiTheme.icon("pin")


# ---------- Discoveries ----------

func _fill_discoveries() -> void:
	_begin("Discoveries", [], "", Callable())
	_add("progress", "Your journey so far", "compass", Color(0.55, 0.3, 0.05))
	for d in features.cfg.discoveries:
		if state.has_flag("disc:" + d.id):
			_add(["disc", d], d.name, _place_icon(d.name))
	for s in features.cfg.shrines:
		if state.has_flag("shrine:" + s.id):
			_add(["shrine", s], s.name, "shrine")
	for x in features.cfg.treasures:
		if state.has_flag("treasure:" + x.id):
			_add(["treasure", x], x.get("name", "Hidden treasure"), "treasure")
	for b in features.cfg.rare_bosses:
		if state.has_flag("boss:" + b.id):
			_add(["boss", b], b.get("title", b.get("name", b.id.capitalize())), "boss", Color(0.45, 0.1, 0.08))
	_finish("", "discovery", "")


## Icon for a place from what it is called.
static func _place_icon(name: String) -> String:
	var n := name.to_lower()
	for k in ["grotto", "sinkhole", "vault", "cave"]:
		if k in n:
			return "cave"
	for k in ["ruins", "temple", "forge", "mill", "lodge", "hut", "camp", "sanctuary"]:
		if k in n:
			return "landmark"
	if "square" in n or "market" in n:
		return "town"
	return "discovery"


func _show_discovery(e: Variant) -> void:
	if e is String:
		_detail("Your journey so far", _progress_text(), false)
		return
	var kind: String = e[0]
	var d: Dictionary = e[1]
	var where := ""
	if d.has("pos") and data:
		where = WorldData.ZONE_NAMES[data.dominant_zone(float(d.pos[0]), float(d.pos[1]))]
	var t := "[color=%s]%s%s[/color]\n\n" % [SOFT_HEX, {"disc": "Place", "shrine": "Shrine (awakened)", "treasure": "Treasure (found)", "boss": "Rare beast (defeated)"}[kind],
		("  ·  " + where) if where != "" else ""]
	for l in d.get("lines", []):
		t += "[i]%s[/i]\n\n" % l
	if kind == "shrine" and d.has("hint"):
		t += "[i]%s[/i]\n" % d.hint
	_detail(d.get("name", d.get("title", "")), t, kind == "boss")


func _progress_text() -> String:
	var d_total: int = features.cfg.discoveries.size()
	var d_found := 0
	for d in features.cfg.discoveries:
		if state.has_flag("disc:" + d.id):
			d_found += 1
	var sh := 0
	for s in features.cfg.shrines:
		if state.has_flag("shrine:" + s.id):
			sh += 1
	var tr := 0
	for x in features.cfg.treasures:
		if state.has_flag("treasure:" + x.id):
			tr += 1
	var rb := 0
	for b in features.cfg.rare_bosses:
		if state.has_flag("boss:" + b.id):
			rb += 1
	var qd := 0
	var qt := 0
	for id in quests.defs:
		if quests.defs[id].get("type") in ["main", "side", "special"]:
			qt += 1
			if quests.is_done(id):
				qd += 1
	var t := "Quests completed:  [b]%d[/b] / %d\nPlaces discovered:  [b]%d[/b] / %d\nShrines awakened:  [b]%d[/b] / %d\nTreasures found:  [b]%d[/b] / %d\nRare beasts slain:  [b]%d[/b] / %d\nContracts fulfilled:  [b]%d[/b]\n\n" % [
		qd, qt, d_found, d_total, sh, features.cfg.shrines.size(), tr, features.cfg.treasures.size(), rb, features.cfg.rare_bosses.size(), _contracts_done()]
	if standing.is_valid():
		t += "[b]Your standing[/b]\n" + str(standing.call())
	t += "[b]Deeds[/b]\n"
	var ach := [
		["Heart of the Island", quests.is_done("island_heart")], ["The Shattered Island", quests.is_done("awakening")],
		["Cartographer (all places)", d_found == d_total], ["Pilgrim (all shrines)", sh == features.cfg.shrines.size()],
		["Treasure Hunter (all treasure)", tr == features.cfg.treasures.size()], ["Titan Slayer (all rare beasts)", rb == features.cfg.rare_bosses.size()],
		["Defender of Brickton", quests.is_done("night_beasts")], ["Heir of Caldor", quests.is_done("forgotten_kingdom")]]
	for a in ach:
		t += ("[color=%s]✔  " % DONE_HEX if a[1] else "○  ") + a[0] + ("[/color]" if a[1] else "") + "\n"
	return t


func _contracts_done() -> int:
	var n := 0
	for id in quests.q:
		if quests.defs.get(id, {}).get("type") == "contract" and quests.q[id].state == "completed":
			n += 1
	return n


# ---------- Lore and notes ----------

func _fill_notes(kind: String) -> void:
	_begin("Writings", NOTE_FILTERS, kind, func(k: String) -> void:
		note_filter = k
		_fill_notes(k))
	for n in state.flags.get("journal_notes", []):
		if n.get("kind", "") == kind:
			_add(n, n.get("title", ""), "lore" if kind == "lore" else "note")
	if kind == "lore":
		_finish("Nothing read yet", "lore", "Inscriptions, carvings and old writings you read are copied here: look for them in the church and on the island's ancient stones.")
	else:
		_finish("Nothing noted yet", "note", "Rumours you hear (the tavern keeper always has one) are written down here.")


# ---------- Inventory ----------

## keep: the item to have chosen (the first one if not given).
func _fill_inventory(keep := "") -> void:
	_begin("Gear" if item_filter == "gear" else "Your bag", ITEM_FILTERS + ([["sort", "Sort: name" if sort_by_name else "Sort: kind"]] if item_filter != "gear" else []), item_filter, func(k: String) -> void:
		if k == "sort":
			sort_by_name = not sort_by_name
		else:
			item_filter = k
		_fill_inventory())
	if item_filter == "gear":
		_fill_worn()
	else:
		var ids := (["iron_sword"] if state.count("iron_sword") == 0 else []) + GameState.OUTFITS + state.items.keys()
		var kinds := ["weapon", "armor", "outfit", "potion", "key", "quest", "material", "collectible", "trophy"]
		if sort_by_name:
			ids.sort_custom(func(a, b): return state.item_name(a) < state.item_name(b))
		else:
			ids.sort_custom(func(a, b): return kinds.find(state.item(a).kind) < kinds.find(state.item(b).kind) or (kinds.find(state.item(a).kind) == kinds.find(state.item(b).kind) and a < b))
		for id in ids:
			var it := state.item(id)
			var k: String = it.kind
			var group := "valuable" if k in ["collectible", "trophy"] else ("quest" if k in ["quest", "key"] else ("armor" if k == "outfit" else k))
			if item_filter != "all" and group != item_filter:
				continue
			var n := 1 if id == "iron_sword" or id in GameState.OUTFITS else state.count(id)
			var eq := _in_use(id)
			_add(id, it.name + (" ×%d" % n if n > 1 else "") + ("   ✦ in use" if eq else ""), Smithy.icon_of(it) if k in ["weapon", "armor"] else KIND_ICON.get(k, "collectible"),
				Color(0.55, 0.3, 0.05) if eq else UiTheme.INK_SOFT)
	_finish("Nothing here", "armor", "No items of this kind in your bag.")
	if keep != "" and keep in list_ids:
		list.select(list_ids.find(keep))
		list.ensure_current_is_visible()
		_select(list_ids.find(keep))


func _in_use(id: String) -> bool:
	return id == state.weapon or id == state.ranged or id == state.outfit or state.is_worn(id)


## What you wear and hold, place by place, with what else you have for each under it.
func _fill_worn() -> void:
	var gold := Color(0.55, 0.3, 0.05)
	var others := func(test: Callable) -> void:
		for id in (["iron_sword"] if state.count("iron_sword") == 0 else []) + state.items.keys():
			if not _in_use(id) and state.item(id).get("kind", "") in ["weapon", "armor"] and test.call(id, state.item(id)):
				_add(id, "        %s%s" % [state.item_name(id), "  " + "◆".repeat(state.level_of(id)) if state.level_of(id) > 0 else ""], Smithy.icon_of(state.item(id)), Color(UiTheme.INK_SOFT, 0.55))
	var line := func(place: String, id: String, empty: String, icon: String) -> void:
		if id == "":
			_add([place], "%s:  %s" % [place, empty], icon, Color(UiTheme.INK_SOFT, 0.55))
		else:
			_add(id, "%s:  %s  %s" % [place, state.item_name(id), "◆".repeat(state.level_of(id))], Smithy.icon_of(state.item(id)), gold)
	line.call("In hand", state.weapon, "", "sword")
	others.call(func(_id: String, it: Dictionary) -> bool: return it.kind == "weapon" and not it.get("ranged", false))
	if state.ranged != "":
		line.call("Bow", state.ranged, "", "arrows")
		others.call(func(_id: String, it: Dictionary) -> bool: return it.get("ranged", false))
	for slot in Armour.SLOTS:
		line.call({"head": "Head", "chest": "Chest", "hands": "Hands", "legs": "Legs"}[slot], state.worn.get(slot, ""), "nothing", Smithy.SLOT_ICON[slot])
		others.call(func(_id: String, it: Dictionary) -> bool: return it.kind == "armor" and it.get("slot", "chest") == slot)


func _show_item(id: Variant) -> void:
	_portrait_of("" if id is Array else str(id))
	if id is Array:
		_detail(id[0], "[color=%s]Nothing on.[/color]\n\nBram's forge in Brickton makes armour for the head, chest, hands and legs. Four pieces of one kind give something more.%s" % [SOFT_HEX, _you_line()], false)
		return
	var it := state.item(id)
	var eq := _in_use(id)
	var gear_item: bool = it.kind in ["weapon", "armor"]
	var t := "[color=%s]%s%s[/color]\n\n%s\n" % [SOFT_HEX, Smithy.kind_line(it) if gear_item else it.kind.capitalize(), "  ·  in use" if eq else "", it.get("desc", "")]
	if it.has("source"):
		t += "[color=%s]%s[/color]\n" % [SOFT_HEX, it.source]
	if gear_item:
		t += "\n" + Smithy.numbers(state, id)
		if not eq:
			t += _against(id)
		t += "\n[color=%s]%s[/color]" % [SOFT_HEX, Smithy.marks(state.level_of(id))]
		if state.level_of(id) < 5:
			t += "  [color=%s]A blacksmith can improve it.[/color]" % SOFT_HEX
		t += Smithy.set_line(state, it)
	t += _you_line()
	_detail(it.name, t, false)
	var takes_off := state.is_worn(id)
	action_btn.visible = it.kind in ["weapon", "armor", "outfit"] and (not eq or takes_off)
	action_btn.text = "Take off" if takes_off else ("Wear" if it.kind in ["outfit", "armor"] else "Use this")
	action_btn.icon = UiTheme.icon(Smithy.icon_of(it) if gear_item else KIND_ICON.get(it.kind, "armor"))
	second_btn.visible = takes_off and it.get("slot", "") == "head"
	second_btn.text = "Show it" if state.has_flag("hide_helm") else "Don't show it"


## Better or worse than what is in its place now.
func _against(id: String) -> String:
	var it := state.item(id)
	var now: String = state.worn.get(state.slot_of(id), "") if it.kind == "armor" else (state.ranged if it.get("ranged", false) else state.weapon)
	if now == "":
		return ""
	var d := (state.damage_taken(now) - state.damage_taken(id)) * 100.0 if it.kind == "armor" else (state.damage_of(id) / state.damage_of(now) - 1.0) * 100.0
	if absf(d) < 0.5:
		return "\n[color=%s]About the same as your %s.[/color]" % [SOFT_HEX, state.item_name(now)]
	var what := "blow stopped" if it.kind == "armor" else "damage"
	return "\n[color=%s]%s %d%% %s %s than your %s.[/color]" % [DONE_HEX if d > 0 else "#8c2a18", "▲" if d > 0 else "▼", absi(int(round(d))), "more" if d > 0 else "less", what, state.item_name(now)]


func _you_line() -> String:
	var bits := "\n\n[color=%s]─────────────[/color]\n[b]%s[/b]   Level %d   ·   XP %d / %d\nCoins %d   ·   Health %d   ·   Blows cut by %d%%" % [
		SOFT_HEX, state.hero.get("name", "The Explorer") if not state.hero.get("legacy", false) else "The Explorer", state.level, state.xp, state.xp_for_next(), state.coins,
		int(player.max_health), int(round((1.0 - player.armor_mult) * 100.0))]
	var n := Skills.left(state)
	if n > 0:
		bits += "\n[color=%s]✦ %d skill point%s to spend[/color]" % [DONE_HEX, n, "" if n == 1 else "s"]
	return bits


## The second button: a helm can be worn without being seen.
func _second() -> void:
	state.set_flag("hide_helm", not state.has_flag("hide_helm"))
	state.apply_stats()
	_fill_inventory(state.worn.get("head", ""))


func _portrait_of(item := "") -> void:
	if portrait == null:
		portrait = HeroPreview.new()
		portrait.custom_minimum_size = Vector2(210, 0)
		_beside.add_child(portrait)
		_beside.move_child(portrait, 0)
	portrait.show_state(state, item)


func _drop_portrait() -> void:
	if portrait:
		portrait.queue_free()
		portrait = null


# ---------- Map ----------
# A full-page cartographer's map made from the real island (terrain, water,
# paths) and the game's own records: regions, settlements, discoveries,
# shrines, the people who run shops and services, and anyone you search for.
# Labels never pile up: bigger places show first and take their room, smaller
# ones appear as you zoom in, and a label that would cover another moves to
# another side of its mark or waits for more zoom. Search, category filters, a
# waypoint you can follow in the world (GameState.flags "waypoint"), zoom with
# the wheel / buttons / +- keys / two fingers, drag (mouse or finger) to pan.

## Location categories: [id, button text, icon, ink].
const MAP_CATS := [["settlement", "Settlements", "town", Color(0.24, 0.15, 0.07)], ["landmark", "Landmarks", "landmark", Color(0.36, 0.22, 0.1)],
	["activity", "Activities", "trophy", Color(0.55, 0.12, 0.08)], ["service", "Services", "coin", Color(0.18, 0.36, 0.16)],
	["npc", "People", "person", Color(0.14, 0.26, 0.48)], ["quest", "Quests", "quest", Color(0.7, 0.45, 0.05)]]
## What a person's role offers, for the map and the search: [label, icon, category].
const MAP_ROLES := {"merchant": ["Shop", "coin", "service"], "innkeeper": ["Inn", "potion", "service"], "bartender": ["Tavern", "potion", "service"],
	"smith": ["Blacksmith", "sword", "service"], "boatman": ["Boat hire", "map", "service"], "lantern_maker": ["Lantern shop", "coin", "service"],
	"hunter": ["Hunter", "trophy", "service"], "fight_master": ["The Pit", "trophy", "activity"], "quest_giver": ["Quest giver", "quest", "npc"],
	"captain": ["Captain", "person", "npc"], "drill": ["Training", "sword", "npc"], "traveller": ["Traveller", "person", "npc"]}
## Zoom needed before a tier shows: regions and towns always, then landmarks, then minor places, then shops and people.
const TIER_ZOOM := [0.0, 0.0, 2.0, 4.4, 7.2]   # zoom 2 = the island fills the map
const TIER_FONT := [28, 24, 18, 16, 15]
const TIER_ICON := [0, 34, 26, 22, 20]
const MAP_MAX_ZOOM := 24.0

var map_filters := {"settlement": true, "landmark": true, "activity": true, "service": true, "npc": true, "quest": true}
var map_search: LineEdit
var map_results: ItemList
var _result_rows: Array = []
var waypoint_btn: Button
var _touches := {}
var _pinch := 0.0
var _locs_cache: Array = []
var _locs_t := -1.0
var _bay_cache: Dictionary = {}


func _build_map() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	map_page.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	map_search = LineEdit.new()
	map_search.placeholder_text = "Search a place, a shop or a person (e.g. Mira, Lantern Bay)"
	map_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_search.custom_minimum_size = Vector2(260, 50)
	map_search.clear_button_enabled = true
	map_search.text_changed.connect(_on_search)
	map_search.text_submitted.connect(func(_t: String) -> void:
		if not _result_rows.is_empty():
			_pick_result(0))
	head.add_child(map_search)
	for z in [["−", -1], ["+", 1], ["Me", 2], ["Island", 0], ["World", 3]]:
		var dir: int = z[1]
		head.add_child(UiTheme.button(z[0], "", func() -> void:
			match dir:
				0:
					center_map_on(Vector2.ZERO, 2.0)
				3:
					map_zoom = 1.0
					map_pan = Vector2.ZERO
				2:
					center_map_on(Vector2(player.global_position.x, player.global_position.z), maxf(map_zoom, 6.0))
				_:
					_zoom_at(map_view.size * 0.5, 1.35 if dir > 0 else 1.0 / 1.35)
			map_view.queue_redraw(), Vector2(64 if absi(dir) == 1 else 100, 50)))
	# Category filters down the map's left edge, so the map itself keeps the height.
	var filters := VBoxContainer.new()
	filters.add_theme_constant_override("separation", 6)
	filters.position = Vector2(8, 8)
	for c in MAP_CATS:
		var key: String = c[0]
		var b := UiTheme.button(c[1], c[2], Callable(), Vector2(180, 44))
		b.toggle_mode = true
		b.button_pressed = true
		b.add_theme_font_size_override("font_size", 17)
		b.toggled.connect(func(on: bool) -> void:
			map_filters[key] = on
			map_view.queue_redraw())
		filters.add_child(b)
	map_view = Control.new()
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.clip_contents = true
	map_view.focus_mode = Control.FOCUS_CLICK
	map_view.draw.connect(_draw_map)
	map_view.gui_input.connect(_map_input)
	v.add_child(map_view)
	map_view.add_child(filters)
	# Search results float over the map's top-left corner.
	map_results = ItemList.new()
	map_results.position = Vector2(200, 8)
	map_results.custom_minimum_size = Vector2(480, 0)
	map_results.auto_height = true
	map_results.visible = false
	map_results.add_theme_font_size_override("font_size", 18)
	map_results.item_clicked.connect(func(i: int, _at: Vector2, _b: int) -> void: _pick_result(i))
	map_view.add_child(map_results)
	# The picked place: what it is, how far, a waypoint, fast travel if you've been there.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	v.add_child(bar)
	travel_info = UiTheme.label("Tap a place you've been to travel there.", 19, UiTheme.INK, UiTheme.body_font())
	travel_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	travel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(travel_info)
	waypoint_btn = UiTheme.button("Set waypoint", "pin", func() -> void: toggle_waypoint(), Vector2(230, 56))
	bar.add_child(waypoint_btn)
	travel_btn = UiTheme.button("Travel here", "map", func() -> void: _travel(), Vector2(220, 56))
	travel_btn.disabled = true
	bar.add_child(travel_btn)


## Every place, shop and person the map knows, from the game's own records.
## Each: {name, pos (Vector2 world x/z), cat, tier, known, icon, info,
## travel (the discovery name fast travel uses), home (Vector2 or null: where a
## person lives or works), search (extra words), hidden (searchable, not drawn)}.
func map_locations() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if not _locs_cache.is_empty() and now - _locs_t < 0.5:
		return _locs_cache
	var out := []
	var add := func(e: Dictionary) -> void:
		e.merge({"known": true, "icon": "discovery", "info": "", "travel": "", "home": null, "search": "", "hidden": false})
		e.search = (str(e.name) + " " + str(e.search)).to_lower()
		e["order"] = out.size()   # ties go to whatever was listed first (towns before the keep)
		out.append(e)
	var centres := [Vector2(0, 0), Vector2(0, -300), Vector2(300, 0), Vector2(0, 300), Vector2(-300, 0)]
	for zi in 5:
		add.call({"name": WorldData.ZONE_NAMES[zi], "pos": centres[zi], "cat": "region", "tier": 0, "info": "Region", "search": "region"})
	add.call({"name": "Brickton", "pos": WorldData.VILLAGE_CENTER + Vector2(0, -10), "cat": "settlement", "tier": 1, "icon": "town",
		"info": "Market town: shops, the Brickton Arms tavern, the blacksmith; the church to the south", "travel": "Brickton Market Square",
		"search": "town village"})
	var bay := _bay()
	if not bay.is_empty():
		add.call({"name": str(bay.name), "pos": Vector2(bay.center[0], bay.center[1]), "cat": "settlement", "tier": 1, "icon": "town",
			"info": "Fishing shore below the Vermilion Keep: Mira Vale's lantern stall, Old Pell's boats on the pier", "travel": "Lantern Bay Pier",
			"search": "bay harbour harbor shore pier lantern mira pell"})
	for pt in features.map_points():
		var nm: String = pt[0]
		var is_shrine: bool = features.cfg.shrines.any(func(sh): return sh.name == nm)
		var icon := "shrine" if is_shrine else _place_icon(nm)
		var low := nm.to_lower()
		var cat := "activity" if is_shrine else ("settlement" if icon == "town" or low.contains("camp") or low.contains("keep") else "landmark")
		var tier := 3 if is_shrine or icon == "cave" else 2
		if low.contains("keep"):
			tier = 1
		elif low.contains("market square") or low.contains("pier"):
			tier = 3   # inside a town that already has its own name on the map
		var info := ""
		for d in features.cfg.discoveries:
			if d.name == nm and d.has("lines"):
				info = str(d.lines[0])
		# The keep is on every map of the island, been there or not (travelling there still needs a visit).
		add.call({"name": nm, "pos": pt[1], "cat": cat, "tier": tier, "known": pt[2] or tier == 1, "icon": icon, "info": info, "travel": nm})
	if FightClub.instance and FightClub.instance.is_inside_tree():
		var ring := FightClub.instance.ring_world()
		add.call({"name": "The Pit", "pos": Vector2(ring.x, ring.z), "cat": "activity", "tier": 3, "icon": "trophy",
			"info": "Fighting ring in the Vermilion Keep; fights nightly. Ask for Master Gao.", "search": "fight club fighting pit gao ring"})
	var exp_node = get_parent().get("expansion") if get_parent() else null
	if exp_node and exp_node.get("race"):
		var rc: HorseRace = exp_node.race
		var g: Vector3 = rc.board.global_position
		add.call({"name": rc.cfg.name, "pos": Vector2(g.x, g.z), "cat": "activity", "tier": 2, "icon": "horse",
			"info": "Horse racing below Whitecrest Castle: read the board, then ride into the starting gate.", "search": "horse race racing derby track downs"})
	var st = get_parent().get("stable") if get_parent() else null
	if st:
		add.call({"name": "Hitching rail", "pos": st.get("_rail_spot"), "cat": "service", "tier": 3, "icon": "horse",
			"info": "Stables: the white, black and brown horses wait here.", "search": "stable stables horse horses"})
	# People: who runs what, quest givers, and Mira. Everyone can be searched for.
	for vil: Villager in quests.story.villagers:
		var role := str(vil.role)
		var r: Array = MAP_ROLES.get(role, [])
		var mira := vil.id == "mira_vale"
		var shown := not r.is_empty() or mira
		add.call({"name": vil.display_name, "pos": Vector2(vil.global_position.x, vil.global_position.z), "home": Vector2(vil.home.x, vil.home.z),
			"cat": "npc" if mira else (r[2] if shown else "npc"), "tier": 3 if mira or role in ["fight_master", "boatman"] else 4,
			"icon": "heart" if mira else (r[1] if shown else "person"), "info": "Lantern-maker of Lantern Bay" if mira else (r[0] if shown else "Townsperson"),
			"search": role + " " + (r[0] if shown else "") + (" lantern bay lantern-maker girlfriend" if mira else ""), "hidden": not shown})
	var obj := quests.objective_position()
	if obj != Vector3.INF:
		add.call({"name": "Quest objective", "pos": Vector2(obj.x, obj.z), "cat": "quest", "tier": 1, "icon": "pin", "info": "Where your quest leads", "icon_only": true})
	_locs_cache = out
	_locs_t = now
	return out


## The keep's bay from data/landmarks.json ({name, center, ...}), {} if missing.
func _bay() -> Dictionary:
	if _bay_cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
		if parsed is Dictionary:
			for l in parsed.get("landmarks", []):
				if l is Dictionary and l.has("bay"):
					_bay_cache = l.bay
	return _bay_cache


func _map_input(e: InputEvent) -> void:
	# Fingers also arrive as emulated mouse events: count each touch once.
	if (e is InputEventMouseButton or e is InputEventMouseMotion) and e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_dragging = e.pressed
			if e.pressed:
				_drag_dist = 0.0
				map_view.grab_focus()
			elif _drag_dist < 10.0:
				pick_place(e.position)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_at(e.position, 1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
	elif e is InputEventMouseMotion and _dragging:
		map_pan += e.relative
		_drag_dist += e.relative.length()
	elif e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index] = e.position
			_drag_dist = 0.0 if _touches.size() == 1 else 99.0
			_pinch = 0.0
		else:
			_touches.erase(e.index)
			if _touches.is_empty() and _drag_dist < 10.0:
				pick_place(e.position)
	elif e is InputEventScreenDrag:
		_touches[e.index] = e.position
		if _touches.size() >= 2:
			# Two fingers: pinch to zoom about their midpoint.
			var ps: Array = _touches.values()
			var d: float = (ps[0] as Vector2).distance_to(ps[1])
			if _pinch > 0.0 and d > 1.0:
				_zoom_at(((ps[0] as Vector2) + (ps[1] as Vector2)) * 0.5, d / _pinch)
			_pinch = d
		else:
			map_pan += e.relative
			_drag_dist += e.relative.length()
	elif e is InputEventMagnifyGesture:
		_zoom_at(e.position, e.factor)
	elif e is InputEventPanGesture:
		map_pan -= e.delta * 8.0
	elif e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				_zoom_at(map_view.size * 0.5, 1.25)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom_at(map_view.size * 0.5, 0.8)
			KEY_LEFT:
				map_pan.x += 60
			KEY_RIGHT:
				map_pan.x -= 60
			KEY_UP:
				map_pan.y += 60
			KEY_DOWN:
				map_pan.y -= 60
			KEY_HOME:
				center_map_on(Vector2(player.global_position.x, player.global_position.z), maxf(map_zoom, 6.0))
			KEY_ENTER, KEY_KP_ENTER:
				toggle_waypoint()
			_:
				return
		map_view.accept_event()
	else:
		return
	map_view.queue_redraw()


## Picks the drawn place nearest a point on the map (within a finger's width).
func pick_place(at: Vector2) -> void:
	var best := 34.0
	map_sel = []
	for e: Dictionary in map_locations():
		if not _shows(e):
			continue
		var d := _to_map(e.pos).distance_to(at)
		if d < best:
			best = d
			map_sel = [e.name, e.pos, e.known, e]
	_show_place()
	map_view.queue_redraw()


## Moves the map so `at` (world x/z) is in the middle, at zoom `z`.
func center_map_on(at: Vector2, z: float) -> void:
	map_zoom = clampf(z, 1.0, MAP_MAX_ZOOM)
	map_pan = Vector2.ZERO
	map_pan = map_view.size * 0.5 - _to_map(at)
	map_view.queue_redraw()


func _on_search(text: String) -> void:
	_result_rows = search_map(text)
	map_results.clear()
	for e: Dictionary in _result_rows:
		var where := _here_of(e.home if e.home != null else e.pos)
		var kind := str(e.info) if e.info != "" else str(e.cat).capitalize()
		map_results.add_item("%s  ·  %s%s" % [e.name, kind.left(44), ("  ·  " + where) if where != "" and not str(e.name).contains(where) else ""],
			UiTheme.icon(e.icon))
	map_results.visible = not _result_rows.is_empty()


## Places, shops and people whose name (or what they are) matches `text`, best first.
func search_map(text: String) -> Array:
	var q := text.strip_edges().to_lower()
	if q.length() < 2:
		return []
	var hits := []
	for e: Dictionary in map_locations():
		var nm := str(e.name).to_lower()
		var score := 0 if nm.begins_with(q) else (1 if nm.contains(" " + q) else (2 if nm.contains(q) else (3 if str(e.search).contains(q) else -1)))
		if score >= 0 and not (e.cat == "region" and score > 0):
			hits.append([score, int(e.tier), e])
	hits.sort_custom(func(a, b) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return hits.slice(0, 8).map(func(h): return h[2])


func _pick_result(i: int) -> void:
	if i < 0 or i >= _result_rows.size():
		return
	map_results.visible = false
	select_location(_result_rows[i])


## Selects a location: moves the map to it, rings it and says what it is.
## For a person the map centres on where they live or work, and also rings
## where they are right now if that is elsewhere.
func select_location(e: Dictionary) -> void:
	map_sel = [e.name, e.pos, e.known, e]
	var focus: Vector2 = e.home if e.home != null else e.pos
	center_map_on(focus, maxf(map_zoom, 7.6 if int(e.tier) >= 3 else 4.4))
	_show_place()


## Sets a waypoint on the picked place (a person's: where they live or work),
## or removes it if it is already there (or nothing is picked).
func toggle_waypoint() -> void:
	var wp = state.flags.get("waypoint", {})
	if map_sel.is_empty():
		state.flags.erase("waypoint")
	else:
		var e: Dictionary = map_sel[3] if map_sel.size() > 3 else {}
		var at: Vector2 = e.home if e.get("home") != null else map_sel[1]
		if wp is Dictionary and wp.get("name", "") == map_sel[0]:
			state.flags.erase("waypoint")
		else:
			state.flags["waypoint"] = {"name": map_sel[0], "pos": [at.x, at.y]}
	_show_place()
	map_view.queue_redraw()


func _show_place() -> void:
	var wp = state.flags.get("waypoint", {}) if state else {}
	var has_wp: bool = wp is Dictionary and not wp.is_empty()
	if waypoint_btn:
		waypoint_btn.text = "Remove waypoint" if has_wp and (map_sel.is_empty() or wp.get("name", "") == map_sel[0]) else "Set waypoint"
		waypoint_btn.disabled = map_sel.is_empty() and not has_wp
	if map_sel.is_empty():
		travel_info.text = "You are near %s. Tap a place or search for one.%s" % [_here(), ("  Waypoint: %s." % wp.name) if has_wp else ""]
		travel_btn.disabled = true
		return
	var e: Dictionary = map_sel[3] if map_sel.size() > 3 else {}
	var known: bool = map_sel[2]
	var me := Vector2(player.global_position.x, player.global_position.z)
	var dist := me.distance_to(map_sel[1])
	var lines := "%s · %d m away" % [map_sel[0], int(dist)]
	var desc := str(e.get("info", ""))
	if e.get("home") != null:
		var home: Vector2 = e.home
		lines = "%s · %s" % [map_sel[0], desc]
		desc = "Lives and works near %s (%d m away)." % [_here_of(home), int(me.distance_to(home))]
		if (map_sel[1] as Vector2).distance_to(home) > 25.0:
			desc += " Right now: near %s (%d m away)." % [_here_of(map_sel[1]), int(dist)]
	var obj := quests.objective_position()
	if obj != Vector3.INF and Vector2(obj.x, obj.z).distance_to(map_sel[1]) < 60.0:
		lines += " · your quest leads here"
	var travel_name := str(e.get("travel", map_sel[0])) if not e.is_empty() else str(map_sel[0])
	var travel_known: bool = features.map_points().any(func(pt): return pt[0] == travel_name and pt[2])
	var why := ""
	if travel_name != "" and not travel_known:
		why = "You haven't been there yet."
	if why == "" and travel_name != "" and travel_block.is_valid():
		why = travel_block.call()
	travel_info.text = lines + ("\n" + desc if desc != "" and (known or e.get("home") != null) else "") + ("\n" + why if why != "" else "")
	travel_btn.disabled = why != "" or travel_name == "" or dist < 30.0


## The named settlement or landmark nearest a world point ("" if nothing is close).
func _here_of(at: Vector2) -> String:
	var best := 140.0
	var name := ""
	for e: Dictionary in map_locations():
		# A town's name covers its whole shore or streets: it wins over a small landmark close by.
		var d := at.distance_to(e.pos) - (45.0 if int(e.tier) == 1 else 0.0)
		if e.cat in ["settlement", "landmark"] and e.known and d < best:
			best = d
			name = e.name
	return name


## The known place nearest you (for "you are near").
func _here() -> String:
	var me := Vector2(player.global_position.x, player.global_position.z)
	var near := _here_of(me)
	if near != "":
		return near
	var w := data.zone(me.x, me.y)
	var zi := 0
	for k in w.size():
		if float(w[k]) > float(w[zi]):
			zi = k
	return WorldData.ZONE_NAMES[zi]


func _travel() -> void:
	if map_sel.is_empty() or not on_travel.is_valid():
		return
	var e: Dictionary = map_sel[3] if map_sel.size() > 3 else {}
	var name := str(e.get("travel", map_sel[0])) if not e.is_empty() else str(map_sel[0])
	var at: Vector2 = map_sel[1]
	for pt in features.map_points():
		if pt[0] == name:
			at = pt[1]
	var why: String = await on_travel.call(name, at)
	if why != "":
		travel_info.text = why
		return
	map_sel = []
	close_journal()


func _zoom_at(at: Vector2, f: float) -> void:
	var nz := clampf(map_zoom * f, 1.0, MAP_MAX_ZOOM)
	var base := _map_xf()
	var world: Vector2 = (at - base[0]) / base[1]
	map_zoom = nz
	var after := _map_xf()
	map_pan += at - (after[0] + world * float(after[1]))


## A parchment map drawn from the real terrain: region tints, hill shading and
## contours every 15 m, the high ranges darker and snow-capped, shores inked,
## water blue-grey, lava red, roads and paths brown, the edges aged. 512 px.
func _make_map() -> Texture2D:
	var n := 512
	var step := WorldData.SIZE / n
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var cols := [Color(0.80, 0.76, 0.56), Color(0.90, 0.89, 0.84), Color(0.66, 0.50, 0.38), Color(0.66, 0.62, 0.70), Color(0.82, 0.71, 0.55)]
	for j in n:
		for i in n:
			var x := -WorldData.SIZE * 0.5 + i * step
			var z := -WorldData.SIZE * 0.5 + j * step
			# Tsukimi and the road to it are left out: there the map has mountains and nothing else.
			var left_out := not Tsukimi.on_the_map and Tsukimi.covers(x, z)
			var w: Array = [1.0, 0.0, 0.0, 0.0, 0.0] if left_out else data.zone(x, z)
			var high: Callable = Tsukimi.on_paper if left_out else data.height
			var c := Color(0, 0, 0)
			for k in 5:
				c += cols[k] * float(w[k])
			c = c.lerp(Color(0.86, 0.70, 0.48), Desert.sand(x, z))
			c = c.lerp(Color(0.84, 0.72, 0.42).lerp(Color(0.52, 0.56, 0.36), Savanna.forest(x, z)), Savanna.here(x, z) * 0.9)
			var h: float = high.call(x, z)
			c = c * clampf(0.92 + (h - float(high.call(x - step, z - step))) * 0.06, 0.62, 1.15)
			if h > 70.0:
				c = c.lerp(Color(0.5, 0.42, 0.34), clampf((h - 70.0) / 80.0, 0.0, 0.45))   # mountain ranges read darker
			if h > 150.0:
				c = c.lerp(Color(0.96, 0.96, 0.94), clampf((h - 150.0) / 60.0, 0.0, 0.8))  # snow caps
			if int(h / 15.0) != int(float(high.call(x + step, z)) / 15.0) or int(h / 15.0) != int(float(high.call(x, z + step)) / 15.0):
				c = c.lerp(Color(0.45, 0.32, 0.18), 0.35)   # contour line
			if h < WorldData.LAVA_LEVEL + 0.05 and float(w[2]) > 0.3:
				c = Color(0.72, 0.24, 0.1)
			if left_out:
				pass
			elif data.is_water(x, z):
				c = Color(0.42, 0.58, 0.66).lerp(Color(0.85, 0.9, 0.92), float(w[1]) * 0.8)   # ice in Frost Peaks
				if not (data.is_water(x + step, z) and data.is_water(x - step, z) and data.is_water(x, z + step) and data.is_water(x, z - step)):
					c = c.lerp(Color(0.2, 0.25, 0.27), 0.55)   # inked shoreline
			elif data.on_path(x, z) > 0.5:
				c = c.lerp(Color(0.38, 0.25, 0.12), 0.55)
			c = c.lerp(Color(0.55, 0.42, 0.26), smoothstep(0.86, 1.0, maxf(absf(x), absf(z)) / (WorldData.SIZE * 0.5)) * 0.6)
			img.set_pixel(i, j, c)
	return ImageTexture.create_from_image(img)


func _map_xf() -> Array:
	var size := map_view.size
	var s := minf(size.x, size.y) * map_zoom
	var off := (size - Vector2(s, s)) * 0.5 + map_pan
	return [off, s / WorldData.SIZE]


func _to_map(p: Vector2) -> Vector2:
	var xf := _map_xf()
	return xf[0] + (p + Vector2.ONE * WorldData.SIZE * 0.5) * xf[1]


## Whether a location is drawn (and can be picked) at this zoom with these filters.
func _shows(e: Dictionary) -> bool:
	if _is_selected(e):
		return true
	if e.hidden or e.cat == "region" or not map_filters.get(e.cat, true):
		return false
	return map_zoom >= TIER_ZOOM[clampi(int(e.tier), 0, 4)]


func _is_selected(e: Dictionary) -> bool:
	return not map_sel.is_empty() and map_sel[0] == e.name


func _cat_ink(cat: String) -> Color:
	for c in MAP_CATS:
		if c[0] == cat:
			return c[3]
	return Color(0.24, 0.15, 0.07)


## Where each drawn label went (tests): name -> Rect2 in map_view space.
var label_rects := {}


func _draw_map() -> void:
	if not visible or features == null or map_tex == null:
		return
	var xf := _map_xf()
	var island := Rect2(xf[0], Vector2.ONE * WorldData.SIZE * xf[1])
	map_view.draw_texture_rect(map_tex, island, false, Color(1, 1, 1, 0.95))
	map_view.draw_rect(island, Color(0.3, 0.2, 0.1, 0.8), false, 3.0)
	var font := UiTheme.title_font()
	var body := UiTheme.body_font()
	var ink := Color(0.24, 0.15, 0.07)
	var paper := Color(0.95, 0.89, 0.74, 0.85)
	label_rects.clear()
	var locs := map_locations()
	# Biggest places first (the selection before all), so they claim room before smaller ones.
	var view := Rect2(Vector2(-40, -40), map_view.size + Vector2(80, 80))
	var order := locs.filter(func(e: Dictionary) -> bool: return _shows(e) and view.has_point(_to_map(e.pos)))
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := 0 if _is_selected(a) else 1
		var sb := 0 if _is_selected(b) else 1
		if sa != sb:
			return sa < sb
		return int(a.tier) < int(b.tier) or (int(a.tier) == int(b.tier) and int(a.order) < int(b.order)))
	# Pass 1: every mark's spot is reserved before any name is placed, so no name covers a mark.
	var icons: Array[Rect2] = []
	for e: Dictionary in order:
		var isz: float = TIER_ICON[clampi(int(e.tier), 1, 4)] if e.known else 18.0
		icons.append(Rect2(_to_map(e.pos) - Vector2(isz, isz) * 0.45, Vector2(isz, isz) * 0.9))
	var taken: Array[Rect2] = []
	# A town's name may lie over small marks (it is drawn on top, outlined); everything else keeps clear of marks.
	var free := func(r: Rect2, own: int, over_small := false) -> bool:
		for k in icons.size():
			if k != own and icons[k].intersects(r) and not (over_small and int(order[k].tier) >= 2):
				return false
		return not taken.any(func(t: Rect2) -> bool: return t.intersects(r))
	# Pass 2: names, each on the first free side of its mark, or left off until there's room.
	var labels := []   # [text, font, size, colour, rect]
	for i in order.size():
		var e: Dictionary = order[i]
		if not e.known or e.get("icon_only", false):
			continue
		var mp := _to_map(e.pos)
		var tier := clampi(int(e.tier), 1, 4)
		var isz: float = TIER_ICON[tier]
		var fs: int = TIER_FONT[tier]
		var f := font if tier <= 1 else body
		var txt := str(e.name)
		var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs) + Vector2(8, 2)
		var placed := Rect2()
		for off in [Vector2(isz * 0.55, -sz.y * 0.5), Vector2(-isz * 0.55 - sz.x, -sz.y * 0.5), Vector2(-sz.x * 0.5, -isz * 0.6 - sz.y), Vector2(-sz.x * 0.5, isz * 0.6)]:
			var r := Rect2(mp + off, sz)
			if free.call(r, i, tier <= 1):
				placed = r
				break
		if placed.size == Vector2.ZERO:
			if not _is_selected(e):
				continue   # no room: the mark stays, its name waits for more zoom
			placed = Rect2(mp + Vector2(isz * 0.55, -sz.y * 0.5), sz)
		taken.append(placed)
		label_rects[txt] = placed
		labels.append([txt, f, fs, ink if tier <= 2 else _cat_ink(str(e.cat)), placed])
	# Region names: faint and wide, only where they cover nothing (Brickton is named once, as the town).
	var regions := []
	if map_zoom < 3.0:
		for e: Dictionary in locs:
			if e.cat != "region" or locs.any(func(o: Dictionary) -> bool: return o.cat == "settlement" and o.name == e.name):
				continue
			var txt := str(e.name).to_upper()
			var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, TIER_FONT[0]) + Vector2(8, 2)
			var r := Rect2(_to_map(e.pos) - sz * 0.5, sz)
			if free.call(r, -1):
				taken.append(r)
				regions.append([txt, r])
	for rg in regions:
		var rr: Rect2 = rg[1]
		map_view.draw_string(font, rr.position + Vector2(4, rr.size.y * 0.78), rg[0], HORIZONTAL_ALIGNMENT_LEFT, -1, TIER_FONT[0], Color(ink, 0.3))
	for e: Dictionary in order:
		var mp := _to_map(e.pos)
		if not e.known:
			map_view.draw_circle(mp, 9.0, Color(ink, 0.18))
			map_view.draw_string(font, mp + Vector2(-5, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(ink, 0.55))
			continue
		var tier := clampi(int(e.tier), 1, 4)
		var isz: float = TIER_ICON[tier]
		if tier == 1:
			map_view.draw_circle(mp, isz * 0.62, Color(paper, 0.8))
		_map_icon(e.icon, mp, isz, _cat_ink(str(e.cat)))
	for l in labels:
		var r: Rect2 = l[4]
		var base := r.position + Vector2(4, r.size.y * 0.78)
		map_view.draw_string_outline(l[1], base, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2], 5, paper)
		map_view.draw_string(l[1], base, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2], l[3])
	# People with something for you.
	if map_filters.quest:
		for v in quests.story.villagers:
			var m := quests.marker_for(v)
			if m != "":
				var mp2 := _to_map(Vector2(v.global_position.x, v.global_position.z))
				map_view.draw_string_outline(font, mp2 + Vector2(-6, 9), m, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 5, Color(0.2, 0.1, 0.02, 0.9))
				map_view.draw_string(font, mp2 + Vector2(-6, 9), m, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1.0, 0.8, 0.25) if m == "!" else Color(0.55, 0.85, 1.0))
	# The selection: a ring on it; for a person away from their place, a ring there too and a dotted line between.
	if not map_sel.is_empty():
		var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() / 180.0)
		var sp := _to_map(map_sel[1])
		map_view.draw_arc(sp, 22.0 * pulse, 0, TAU, 40, Color(0.7, 0.12, 0.06), 3.5)
		var se: Dictionary = map_sel[3] if map_sel.size() > 3 else {}
		if se.get("home") != null and (se.home as Vector2).distance_to(map_sel[1]) > 10.0:
			var hp := _to_map(se.home)
			map_view.draw_arc(hp, 26.0, 0, TAU, 40, Color(0.7, 0.12, 0.06, 0.6), 2.5)
			map_view.draw_dashed_line(hp, sp, Color(0.7, 0.12, 0.06, 0.6), 2.0, 8.0)
	# The waypoint: a teal pin, and a dotted line from you to it.
	var wp = state.flags.get("waypoint", {}) if state else {}
	var pp := _to_map(Vector2(player.global_position.x, player.global_position.z))
	if wp is Dictionary and not wp.is_empty():
		var wpp := _to_map(Vector2(wp.pos[0], wp.pos[1]))
		map_view.draw_dashed_line(pp, wpp, Color(0.1, 0.55, 0.5, 0.7), 2.5, 10.0)
		_map_icon("pin", wpp - Vector2(0, 14), 32.0, Color(0.1, 0.55, 0.5))
	# You: an arrow the way you face, always on top.
	var fwd := Vector2(sin(player.body.rotation.y), cos(player.body.rotation.y))
	var tri := PackedVector2Array([pp + fwd * 16.0, pp + fwd.orthogonal() * 10.0 - fwd * 9.0, pp - fwd.orthogonal() * 10.0 - fwd * 9.0])
	map_view.draw_circle(pp, 15.0, Color(1, 1, 1, 0.55))
	map_view.draw_colored_polygon(tri, Color(0.7, 0.1, 0.06))
	map_view.draw_polyline(tri + PackedVector2Array([tri[0]]), Color(0.2, 0.05, 0.02), 2.0)
	_map_icon("compass", Vector2(map_view.size.x - 60, map_view.size.y - 60), 80.0, Color(ink, 0.5))
	map_view.draw_string(font, Vector2(map_view.size.x - 66, map_view.size.y - 106), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(ink, 0.7))
	# Scale bar: 100 m.
	var sb := Vector2(20, map_view.size.y - 24)
	map_view.draw_line(sb, sb + Vector2(100.0 * float(xf[1]), 0), ink, 3.0)
	map_view.draw_string(body, sb + Vector2(0, -8), "100 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)


func _process(_delta: float) -> void:
	if visible and section == "map" and not map_sel.is_empty():
		map_view.queue_redraw()   # keep the selection ring pulsing


func _map_icon(name: String, at: Vector2, size: float, tint: Color) -> void:
	var t := UiTheme.icon(name)
	if t:
		map_view.draw_texture_rect(t, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), false, tint)
