class_name SkillsPage
extends HBoxContainer
## The journal's Skills page: the class's three branches side by side, the sleeping branch
## of the First Oath beside them, and on the right what the chosen skill does and the button
## to learn it. Touch-sized: every skill is a button.

var state: GameState
var chosen := ""
var _nodes := {}              # skill id -> Button
var _links: Array = []        # [Control, id of the skill below it]
var _trees: HBoxContainer
var _points: Label
var _title: Label
var _text: RichTextLabel
var _learn: Button
var _tech_row: HBoxContainer
var _again: Button
var _built_for := ""

const GOT := Color(0.55, 0.36, 0.06)
const CAN := Color(0.32, 0.2, 0.08)
const LOCKED := Color(0.42, 0.33, 0.22, 0.75)


func setup(game_state: GameState) -> void:
	state = game_state
	add_theme_constant_override("separation", 22)
	_trees = HBoxContainer.new()
	_trees.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trees.size_flags_stretch_ratio = 3.1
	_trees.add_theme_constant_override("separation", 12)
	add_child(_trees)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	side.custom_minimum_size = Vector2(300, 0)
	add_child(side)
	_points = UiTheme.label("", 21, GOT, UiTheme.bold_font())
	_points.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_points)
	_title = UiTheme.label("", 30, UiTheme.INK, UiTheme.title_font())
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_text)
	_tech_row = HBoxContainer.new()
	_tech_row.add_theme_constant_override("separation", 6)
	side.add_child(_tech_row)
	_learn = UiTheme.button("Learn", "skill", _on_learn, Vector2(0, 60))
	side.add_child(_learn)
	_again = UiTheme.button("Start again", "", _on_again, Vector2(0, 44))
	_again.add_theme_font_size_override("font_size", 17)
	side.add_child(_again)


## Fills the page for the hero as they are now.
func refresh() -> void:
	var cls: String = state.hero.get("class", "knight") + ("+" if Skills.awake(state) else "")
	if _built_for != cls:
		_built_for = cls
		_build()
	var n := Skills.left(state)
	_points.text = "%d skill point%s to spend" % [n, "" if n == 1 else "s"] if n > 0 else "No points to spend. The next comes at level %d." % (state.level + 1)
	for id: String in _nodes:
		var b: Button = _nodes[id]
		var got: bool = id in state.skills
		var why := Skills.why_not(state, id)
		var can := why == ""
		b.text = ("✦ " if got else "") + Skills.skill(id).name
		var edge := GOT if got else (CAN if can else LOCKED)
		var fill := Color(0.86, 0.68, 0.32, 0.62) if got else (Color(1.0, 0.97, 0.88, 0.75) if can else Color(0.75, 0.66, 0.5, 0.22))
		for s in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, UiTheme.flat(fill if s != "hover" else fill.lightened(0.12), Brand.EMBER if id == chosen else edge, 4 if id == chosen else (2 if got or can else 1), 6))
		for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(s, UiTheme.INK if got or can else Color(UiTheme.INK_SOFT, 0.75))
		b.icon = UiTheme.icon("skill") if Skills.skill(id).has("tech") or Skills.skill(id).has("power") else null
		b.add_theme_color_override("icon_normal_color", edge)
	for l in _links:
		(l[0] as ColorRect).color = GOT if l[1] in state.skills else Color(0.42, 0.33, 0.22, 0.45)
	if chosen == "" or not _nodes.has(chosen):
		chosen = _first()
	_show(chosen)


func _first() -> String:
	for id in _nodes:
		if Skills.why_not(state, id) == "":
			return id
	return _nodes.keys()[0]


## Which stone's powers the last column shows.
var _stone := "oath"

func _stone_row(stones: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for k: String in stones:
		var b := UiTheme.button("Law" if k == "oath" else str(Skills.cfg()[k].name), "", func() -> void:
			_stone = k
			_build()
			chosen = str(Skills.cfg()[k].skills[0].id)
			refresh(), Vector2(0, 44))
		b.toggle_mode = true
		b.set_pressed_no_signal(k == _stone)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		row.add_child(b)
	return row


func _build() -> void:
	for c in _trees.get_children():
		c.free()
	_nodes.clear()
	_links.clear()
	var all := Skills.branches(state.hero).duplicate()
	var stones := Skills.stones(state)
	if not _stone in stones and not stones.is_empty():
		_stone = stones[-1]
	if Skills.awake(state):
		all.append(Skills.cfg()[_stone])
	for b: Dictionary in all:
		var col := _column(b.name, b.line, b.icon)
		if stones.size() > 1 and is_same(b, Skills.cfg()[_stone]):
			col.add_child(_stone_row(stones))
		var skills: Array = b.skills
		for i in skills.size():
			var s: Dictionary = skills[i]
			if i > 0:
				var link := ColorRect.new()
				link.custom_minimum_size = Vector2(4, 22)
				link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				link.mouse_filter = Control.MOUSE_FILTER_IGNORE
				col.add_child(link)
				_links.append([link, s.id])
			var id: String = s.id
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 82)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.clip_text = true
			btn.add_theme_font_override("font", UiTheme.bold_font())
			btn.add_theme_font_size_override("font_size", 21)
			btn.add_theme_constant_override("icon_max_width", 22)
			btn.pressed.connect(func() -> void:
				chosen = id
				UiTheme.sound(get_tree(), "ui_click", -16.0)
				refresh())
			col.add_child(btn)
			_nodes[id] = btn
	if Skills.awake(state):
		return
	# The branch that sleeps.
	var o: Dictionary = Skills.cfg().oath
	var last := _column(o.name, "", "shrine")
	last.size_flags_stretch_ratio = 0.62
	last.modulate = Color(1, 1, 1, 0.62)
	var t := UiTheme.label(o.asleep, 18, UiTheme.INK_SOFT, UiTheme.italic_font())
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	last.add_child(t)


func _column(title: String, line: String, icon: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	_trees.add_child(col)
	var pic := TextureRect.new()
	pic.texture = UiTheme.icon(icon)
	pic.custom_minimum_size = Vector2(0, 40)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.modulate = Color(GOT, 0.9)
	col.add_child(pic)
	var h := UiTheme.label(title, 25, UiTheme.INK, UiTheme.title_font())
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(h)
	if line != "":
		var l := UiTheme.label(line, 17, UiTheme.INK_SOFT, UiTheme.italic_font())
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(0, 48)
		col.add_child(l)
	return col


func _show(id: String) -> void:
	var s := Skills.skill(id)
	_title.text = s.name
	var t: String = s.text
	if s.has("tech"):
		var tech := Skills.technique(s.tech)
		t += "\n\n[color=%s]Its own button%s. Ready again after %d seconds.[/color]" % [Journal.SOFT_HEX, "" if DisplayServer.is_touchscreen_available() else " (Z)", int(tech.cooldown)]
		if tech.get("needs", "") == "shield":
			t += "\n[color=%s]Needs your shield on your arm.[/color]" % Journal.SOFT_HEX
	if s.has("power"):
		t += "\n\n[color=%s]On the Oath button%s. Ready again after %d seconds.[/color]" % [Journal.SOFT_HEX, "" if DisplayServer.is_touchscreen_available() else " (O; I changes the power)", int(Skills.power(s.power).cooldown)]
	var why := Skills.why_not(state, id)
	if why == "Learned":
		t += "\n\n[color=%s]✔  Learned[/color]" % Journal.DONE_HEX
	elif why != "":
		t += "\n\n[color=%s]%s.[/color]" % [Journal.SOFT_HEX, why]
	_text.text = t
	_learn.visible = why == ""
	_again.visible = not state.skills.is_empty()
	for c in _tech_row.get_children():
		c.queue_free()
	var oath: bool = s.has("power")
	var known := Skills.techniques(state) if not oath else Skills.powers(state)
	_tech_row.visible = known.size() > 1
	if known.size() > 1:   # which one the button uses
		for k: String in known:
			var b := UiTheme.button(Skills.power(k).name if oath else Skills.technique(k).name, "", func() -> void:
				if oath:
					state.oath_power = k
				else:
					state.technique = k
				state.apply_stats()
				refresh(), Vector2(0, 52))
			b.toggle_mode = true
			b.set_pressed_no_signal((state.oath_power if oath else state.technique) == k)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			b.add_theme_font_size_override("font_size", 17)
			_tech_row.add_child(b)


func _on_learn() -> void:
	if Skills.learn(state, chosen):
		UiTheme.sound(get_tree(), "skill_learned", -7.0)
		refresh()


var _sure := 0

## Gives the points back (asks once more first).
func _on_again() -> void:
	if Time.get_ticks_msec() - _sure > 4000:
		_sure = Time.get_ticks_msec()
		_again.text = "Tap again to take every point back"
		return
	_sure = 0
	_again.text = "Start again"
	Skills.forget_all(state)
	refresh()
