class_name CampPanel
extends CanvasLayer
## Who comes along: the four of them side by side, each with a face and a word on what they are good for. A touch chooses
## one or lets them go again; two at most.

const WHAT := {
	"elara": ["Elara", "Mends wounds, burns the blight, and once a fight won't let you fall."],
	"kaizen": ["Kaizen", "Quick cuts, an edge of wind, and he is behind them before they know."],
	"osei": ["Osei", "A shot from far off that hits. Sometimes it goes through all of them."],
	"asare": ["Asare", "A wolf when it matters. Bites, leaps, and runs beside your horse."],
}

var chosen: Array = []
var _cards := {}
var _go: Button
var _done: Callable
var _most := 2
var _scar := false            # Osei has been to the well (act 3)


func open(camp: Camp, who: Array, now: Array, done: Callable) -> void:
	_scar = camp.state.has_flag("boy_met")
	layer = 20
	_done = done
	_most = Companion.MOST
	chosen = now.filter(func(id: String) -> bool: return id in who)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dark := ColorRect.new()
	dark.color = Color(0.01, 0.015, 0.02, 0.72)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dark)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(mid)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	mid.add_child(col)
	col.add_child(UiTheme.heading("Who comes along?", 42))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	for id: String in who:
		row.add_child(_card(id))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 18)
	col.add_child(foot)
	_go = UiTheme.button("Set out", "", _finish, Vector2(340, 78))
	foot.add_child(_go)
	_paint()
	UiTheme.reveal(col)
	UiTheme.click_sounds(root)


func _card(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(330, 500)
	b.clip_contents = true
	b.pressed.connect(_touch.bind(id))
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 8
	col.offset_right = -8
	col.offset_top = 8
	col.offset_bottom = -8
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var face := TextureRect.new()
	face.texture = load("res://assets/ui/party/%s.jpg" % ("osei_scar" if id == "osei" and _scar else id))
	face.custom_minimum_size = Vector2(0, 318)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(face)
	var name_ := UiTheme.label(WHAT[id][0], 32, UiTheme.GOLD_BRIGHT, UiTheme.title_font())
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_)
	var text := UiTheme.label(WHAT[id][1], 22, UiTheme.CREAM)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(text)
	_cards[id] = [b, face, name_]
	return b


func _touch(id: String) -> void:
	if id in chosen:
		chosen.erase(id)
	else:
		if chosen.size() >= _most:      # the one who was chosen first stays here
			chosen.pop_front()
		chosen.append(id)
	_paint()


func _paint() -> void:
	for id: String in _cards:
		var on: bool = id in chosen
		for s in ["normal", "hover", "pressed", "focus"]:
			_cards[id][0].add_theme_stylebox_override(s, UiTheme.flat(Color(UiTheme.BROWN, 0.96) if on else Color(UiTheme.CHARCOAL, 0.92), UiTheme.GOLD_BRIGHT if on else Color(UiTheme.BRONZE, 0.6), 3 if on else 1, 6))
		_cards[id][1].modulate = Color.WHITE if on else Color(0.55, 0.55, 0.58)
		_cards[id][2].modulate = Color.WHITE if on else Color(0.75, 0.72, 0.68)
	_go.text = ["Set out alone", "Set out with one", "Set out"][chosen.size()]


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	queue_free()
	if _done.is_valid():
		_done.call(chosen.duplicate())
