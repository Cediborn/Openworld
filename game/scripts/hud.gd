class_name Hud
extends CanvasLayer
## On-screen game information: health bar, hurt flash, "defeated" screen,
## interact prompt, dialogue box, quest tracker and short notices.
## Touch players tap the prompt / dialogue box; PC players press E.

signal interact_pressed
signal dialogue_advanced
## A dialogue choice was picked (index into the choices shown).
signal choice_made(index: int)
## A big banner was shown (for sounds).
signal banner_shown(title: String)

var bar_bg: PanelContainer
var health_bar: ProgressBar
var health_label: Label
var hurt_rect: ColorRect
var defeated: Label
var prompt: Button
var dialogue: PanelContainer
var dlg_name: Label
var dlg_text: Label
var quest: Label
var notice: Label
var notice_time := 0.0
var hurt_amount := 0.0
var hurt_color := Color(0.8, 0.05, 0.05)
var notices: Array = []         # queued centre messages
var stats: RichTextLabel
var xp_bar: ProgressBar
var toasts: VBoxContainer
var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: ProgressBar
var banner: Label
var banner_sub: Label
var banner_time := 0.0
var choice_box: VBoxContainer
var choice_buttons: Array = []
var hint: Label
var stat_bg: PanelContainer
var quest_box: VBoxContainer
var quest_caption: Label
var banner_rule: TextureRect
var dlg_rule: TextureRect
var letterbox: Array[ColorRect] = []
var _letterbox := 0.0
var _title_a := 0.0
var full := true
var saving: Label
var objective_pos := Vector3.INF
var objective_text := ""
var marker: Control
var underwater_rect: ColorRect
var swim_box: PanelContainer
var swim_stamina: ProgressBar
var swim_breath: ProgressBar
var _breath_row: HBoxContainer


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)

	# Under the water: a green-blue murk that thickens towards the edges.
	underwater_rect = ColorRect.new()
	underwater_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	underwater_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ush := Shader.new()
	ush.code = """shader_type canvas_item;
void fragment() {
	float edge = smoothstep(0.2, 0.9, length(UV - 0.5) * 1.5);
	float wave = sin(UV.y * 40.0 + TIME * 2.0) * 0.02;
	COLOR = vec4(mix(vec3(0.05, 0.28, 0.32), vec3(0.01, 0.08, 0.12), edge) + wave, 0.5 + edge * 0.35);
}"""
	var um := ShaderMaterial.new()
	um.shader = ush
	underwater_rect.material = um
	underwater_rect.visible = false
	root.add_child(underwater_rect)

	hurt_rect = ColorRect.new()
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.8, 0.05, 0.05, 1.0);
uniform float amount = 0.0;
void fragment() {
	float edge = smoothstep(0.35, 0.95, length(UV - 0.5) * 1.6);
	COLOR = vec4(tint.rgb, edge * amount);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	hurt_rect.material = m
	root.add_child(hurt_rect)

	# Cinematic bars that slide in while someone is talking.
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.85)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = 0
		bar.offset_bottom = 0
		root.add_child(bar)
		letterbox.append(bar)

	# Health: heart, crimson bar in a thin gold frame, the number.
	bar_bg = PanelContainer.new()
	bar_bg.position = Vector2(18, 72)
	bar_bg.add_theme_stylebox_override("panel", UiTheme.flat(Color(0.024, 0.038, 0.044, 0.62), Color(UiTheme.GOLD, 0.45), 1, 4))
	root.add_child(bar_bg)
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 10)
	bar_bg.add_child(bar_row)
	var heart := TextureRect.new()
	heart.texture = UiTheme.icon("heart")
	heart.custom_minimum_size = Vector2(26, 26)
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart.modulate = Color(0.86, 0.25, 0.2)
	bar_row.add_child(heart)
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(260, 18)
	health_bar.show_percentage = false
	health_bar.add_theme_stylebox_override("background", UiTheme.flat(Color(0.12, 0.03, 0.02, 0.85), Color(UiTheme.GOLD, 0.55), 1, 2))
	health_bar.add_theme_stylebox_override("fill", UiTheme.flat(Color(0.7, 0.13, 0.1), Color(0, 0, 0, 0), 0, 2))
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_row.add_child(health_bar)
	health_label = _label(20)
	health_label.add_theme_font_override("font", UiTheme.title_font())
	bar_row.add_child(health_label)

	# Coins, level, potions with drawn icons; experience as a thin gold line.
	stat_bg = PanelContainer.new()
	stat_bg.position = Vector2(18, 116)
	stat_bg.add_theme_stylebox_override("panel", UiTheme.flat(Color(0.024, 0.038, 0.044, 0.55), Color(UiTheme.GOLD, 0.3), 1, 4))
	root.add_child(stat_bg)
	var stat_col := VBoxContainer.new()
	stat_col.add_theme_constant_override("separation", 4)
	stat_bg.add_child(stat_col)
	stats = RichTextLabel.new()
	stats.bbcode_enabled = true
	stats.fit_content = true
	stats.autowrap_mode = TextServer.AUTOWRAP_OFF
	stats.scroll_active = false
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_theme_font_size_override("normal_font_size", 20)
	stats.add_theme_constant_override("outline_size", 5)
	stats.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	stat_col.add_child(stats)
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(220, 5)
	xp_bar.show_percentage = false
	var xp_bg := UiTheme.flat(Color(0.026, 0.041, 0.048, 0.8), Color(0, 0, 0, 0), 0, 2)
	var xp_fill := UiTheme.flat(UiTheme.GOLD, Color(0, 0, 0, 0), 0, 2)
	for b in [xp_bg, xp_fill]:
		b.set_content_margin_all(0)   # a thin line, not a box
	xp_bar.add_theme_stylebox_override("background", xp_bg)
	xp_bar.add_theme_stylebox_override("fill", xp_fill)
	stat_col.add_child(xp_bar)

	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	toasts.position = Vector2(24, -330)
	toasts.size = Vector2(560, 150)
	toasts.alignment = BoxContainer.ALIGNMENT_END
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)

	boss_box = VBoxContainer.new()
	boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_box.position = Vector2(-330, 18)
	boss_box.size = Vector2(660, 60)
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = _label(28)
	boss_name.add_theme_font_override("font", UiTheme.title_font())
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	boss_box.add_child(boss_name)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(660, 14)
	boss_bar.show_percentage = false
	boss_bar.add_theme_stylebox_override("background", UiTheme.flat(Color(0.1, 0.03, 0.03, 0.85), Color(UiTheme.GOLD, 0.6), 1, 2))
	boss_bar.add_theme_stylebox_override("fill", UiTheme.flat(Color(0.6, 0.1, 0.08), Color(0, 0, 0, 0), 0, 2))
	boss_box.add_child(boss_bar)

	banner = _label(54)
	banner.add_theme_font_override("font", UiTheme.title_font())
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(-600, 140)
	banner.size = Vector2(1200, 70)
	banner.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	banner.modulate.a = 0.0
	root.add_child(banner)
	banner_rule = TextureRect.new()
	banner_rule.texture = UiTheme.tex("divider")
	banner_rule.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_rule.position = Vector2(-260, 210)
	banner_rule.size = Vector2(520, 18)
	banner_rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner_rule.stretch_mode = TextureRect.STRETCH_SCALE
	banner_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_rule.modulate.a = 0.0
	root.add_child(banner_rule)
	banner_sub = _label(26)
	banner_sub.add_theme_font_override("font", UiTheme.italic_font())
	banner_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.position = Vector2(-500, 230)
	banner_sub.size = Vector2(1000, 40)
	banner_sub.modulate.a = 0.0
	root.add_child(banner_sub)

	marker = Control.new()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	marker.draw.connect(_draw_marker)
	root.add_child(marker)

	# Tracked quest, top right: a small gold caption over the objective.
	quest_box = VBoxContainer.new()
	quest_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quest_box.position = Vector2(-620, 100)
	quest_box.size = Vector2(590, 200)
	quest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_box.add_theme_constant_override("separation", 2)
	root.add_child(quest_box)
	quest_caption = _label(17)
	quest_caption.text = "CURRENT QUEST"
	quest_caption.add_theme_font_override("font", UiTheme.title_font())
	quest_caption.add_theme_color_override("font_color", UiTheme.GOLD)
	quest_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quest_box.add_child(quest_caption)
	quest = _label(22)
	quest.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quest.autowrap_mode = TextServer.AUTOWRAP_WORD
	quest.custom_minimum_size = Vector2(590, 0)
	quest_box.add_child(quest)

	notice = _label(34)
	notice.add_theme_font_override("font", UiTheme.title_font())
	notice.add_theme_color_override("font_color", UiTheme.CREAM)
	notice.set_anchors_preset(Control.PRESET_CENTER)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.position = Vector2(-500, -170)
	notice.size = Vector2(1000, 100)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD
	notice.modulate.a = 0.0
	root.add_child(notice)

	# What someone says while the game goes on (Elara on the road, an order over a fight).
	subtitle = _label(24)
	subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	subtitle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.offset_left = -330
	subtitle.offset_right = 330
	subtitle.offset_bottom = -96
	subtitle.offset_top = -196
	subtitle.add_theme_constant_override("outline_size", 7)
	subtitle.modulate.a = 0.0
	root.add_child(subtitle)

	defeated = _label(70)
	defeated.add_theme_font_override("font", UiTheme.title_font())
	defeated.text = "You were defeated"
	defeated.set_anchors_preset(Control.PRESET_CENTER)
	defeated.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	defeated.position = Vector2(-500, -60)
	defeated.size = Vector2(1000, 120)
	defeated.add_theme_color_override("font_color", Color(0.86, 0.36, 0.3))
	defeated.visible = false
	root.add_child(defeated)

	prompt = Button.new()
	prompt.custom_minimum_size = Vector2(200, 60)
	prompt.icon = load("res://assets/ui/touch/hand.svg")
	prompt.add_theme_font_size_override("font_size", 23)
	prompt.focus_mode = Control.FOCUS_NONE
	prompt.visible = false
	prompt.set_meta("silent", true)
	prompt.pressed.connect(func() -> void: interact_pressed.emit())
	root.add_child(prompt)

	# Dialogue: a framed panel at the bottom; the speaker's name in gold over a rule.
	dialogue = PanelContainer.new()
	dialogue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# Pinned to the bottom edge and grows upwards, so extra choices never push
	# the last buttons off the bottom of the screen.
	dialogue.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialogue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialogue.offset_left = -560
	dialogue.offset_right = 560
	dialogue.offset_bottom = -28
	dialogue.offset_top = -28 - 228
	dialogue.add_theme_stylebox_override("panel", UiTheme.frame_box(30))
	dialogue.visible = false
	dialogue.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and not has_choices():
			dialogue_advanced.emit())
	root.add_child(dialogue)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	dialogue.add_child(col)
	dlg_name = _label(30)
	dlg_name.add_theme_font_override("font", UiTheme.title_font())
	dlg_name.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	col.add_child(dlg_name)
	dlg_rule = TextureRect.new()
	dlg_rule.texture = UiTheme.tex("divider")
	dlg_rule.custom_minimum_size = Vector2(360, 12)
	dlg_rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dlg_rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dlg_rule.stretch_mode = TextureRect.STRETCH_SCALE
	col.add_child(dlg_rule)
	dlg_text = _label(27)
	dlg_text.add_theme_color_override("font_color", UiTheme.CREAM)
	dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	dlg_text.custom_minimum_size = Vector2(1050, 100)
	col.add_child(dlg_text)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 6)
	col.add_child(choice_box)
	for i in 5:
		var b := Button.new()
		b.add_theme_font_override("font", UiTheme.body_font())
		b.add_theme_font_size_override("font_size", 24)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 58)
		var idx := i
		b.pressed.connect(func() -> void: choice_made.emit(idx))
		choice_box.add_child(b)
		choice_buttons.append(b)
	hint = _label(18)
	hint.add_theme_font_override("font", UiTheme.italic_font())
	hint.text = "Tap or press E to continue"
	hint.modulate.a = 0.6
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(hint)


var subtitle: Label
var _sub_t := 0.0

## Something said while you play on: the speaker's name and the words, low in the middle.
func say(who: String, text: String, secs := 0.0) -> void:
	subtitle.text = ("%s: %s" % [who, text]) if who != "" else text
	_sub_t = secs if secs > 0.0 else clampf(1.6 + text.length() * 0.055, 2.6, 7.5)


func saying() -> bool:
	return _sub_t > 0.0


## Whatever was called out, announced or noted goes from the screen at once (another adventure begins).
func hush() -> void:
	subtitle.text = ""
	_sub_t = 0.0
	banners.clear()
	banner_time = 0.0
	notices.clear()
	notice_time = 0.0
	notice.modulate.a = 0.0
	for t in toasts.get_children():
		t.queue_free()


## The blight is in a wound: the health bar shows it.
func set_sick(on: bool) -> void:
	health_bar.modulate = Color(0.86, 0.62, 1.35) if on else Color.WHITE


func _process(delta: float) -> void:
	_sub_t = maxf(0.0, _sub_t - delta)
	subtitle.modulate.a = move_toward(subtitle.modulate.a, 1.0 if _sub_t > 0.0 and not dialogue.visible else 0.0, delta * 5.0)
	if hurt_amount > 0.0:
		hurt_amount = maxf(0.0, hurt_amount - delta * 1.6)
	(hurt_rect.material as ShaderMaterial).set_shader_parameter("amount", hurt_amount)
	(hurt_rect.material as ShaderMaterial).set_shader_parameter("tint", hurt_color)
	_messages(delta)
	for t in toasts.get_children():
		var left: float = t.get_meta("left") - delta
		t.set_meta("left", left)
		t.modulate.a = clampf(left, 0.0, 1.0)
		if left <= 0.0:
			t.queue_free()
	marker.queue_redraw()
	var view := get_viewport().get_camera_3d() as SceneCamera      # (while the story shows you something, nothing else is on the screen)
	var want := 1.0 if dialogue.visible or view != null and view.showing() else 0.0
	_letterbox = want if UiTheme.reduced_motion else move_toward(_letterbox, want, delta * 3.0)
	var bar_h := get_viewport().get_visible_rect().size.y * 0.07 * _letterbox
	letterbox[0].offset_bottom = bar_h
	letterbox[1].offset_top = -bar_h
	# While somebody is talking to you there is only their face and their words.
	for c: CanvasItem in [quest_box, marker, bar_bg, stat_bg, boss_box]:
		c.modulate.a = 1.0 - _letterbox
	quest_box.modulate.a *= 1.0 - _title_a


var _veil: ColorRect

## Fades the screen to black (on) or back (off) over `secs`; await the return.
func fade(on: bool, secs := 0.7) -> void:
	if _veil == null:
		_veil = ColorRect.new()
		_veil.color = Color(0, 0, 0, 0)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		get_child(0).add_child(_veil)
	_veil.visible = true
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0 if on else 0.0, secs)
	await tw.finished
	_veil.visible = on


## A small "Saving..." mark in the corner each time progress is written.
func show_saving() -> void:
	if saving == null:
		saving = _label(18)
		saving.add_theme_font_override("font", UiTheme.italic_font())
		saving.add_theme_color_override("font_color", UiTheme.GOLD)
		saving.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if _saving_at == Vector2.ZERO else Control.PRESET_TOP_RIGHT)
		saving.position = Vector2(-200, -48) if _saving_at == Vector2.ZERO else _saving_at
		saving.size = Vector2(180, 30)
		saving.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		saving.text = "Saving…"
		get_child(0).add_child(saving)
	saving.modulate.a = 1.0
	var tw := saving.create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(saving, "modulate:a", 0.0, 0.7)


## Full HUD setting: off keeps only health, prompts, dialogue and notices.
## The swimming bars: stamina while you swim, breath while you're under.
func set_swim(on: bool, stamina: float, breath: float, under: bool) -> void:
	if swim_box == null:
		swim_box = PanelContainer.new()
		swim_box.add_theme_stylebox_override("panel", UiTheme.flat(Color(0.03, 0.05, 0.06, 0.6), Color(UiTheme.GOLD, 0.4), 1, 4))
		swim_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		swim_box.position = Vector2(-170, -150)
		swim_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		get_child(0).add_child(swim_box)
		var col := VBoxContainer.new()
		swim_box.add_child(col)
		var bars := []
		for b in [["Stamina", Color(0.25, 0.75, 0.55)], ["Breath", Color(0.55, 0.8, 1.0)]]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			col.add_child(row)
			var l := _label(16)
			l.text = b[0]
			l.custom_minimum_size = Vector2(118, 0)
			row.add_child(l)
			var pb := ProgressBar.new()
			pb.custom_minimum_size = Vector2(200, 12)
			pb.max_value = 1.0
			pb.show_percentage = false
			pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pb.add_theme_stylebox_override("background", UiTheme.flat(Color(0.02, 0.04, 0.05, 0.85), Color(UiTheme.GOLD, 0.45), 1, 2))
			pb.add_theme_stylebox_override("fill", UiTheme.flat(b[1], Color(0, 0, 0, 0), 0, 2))
			row.add_child(pb)
			bars.append(pb)
			if b[0] == "Breath":
				_breath_row = row
		swim_stamina = bars[0]
		swim_breath = bars[1]
	swim_box.visible = on and not (dialogue and dialogue.visible)   # the text box sits where the bars do
	if not swim_box.visible:
		return
	swim_stamina.value = stamina
	swim_breath.value = breath
	_breath_row.visible = under or breath < 0.999
	# Running out: the bar pulses red.
	swim_breath.modulate = Color(1, 0.4, 0.35) if breath < 0.25 and int(Time.get_ticks_msec() / 250) % 2 == 0 else Color.WHITE
	swim_stamina.modulate = Color(1, 0.5, 0.35) if stamina < 0.15 else Color.WHITE


## The camera is under water.
func set_underwater(on: bool) -> void:
	if underwater_rect:
		underwater_rect.visible = on


func set_full(on: bool) -> void:
	full = on
	stat_bg.visible = on
	quest_box.visible = on and quest.text != "" and not in_ring
	toasts.visible = on


## In the Pit's ring only the fight matters: the tracked quest and the way to it wait outside.
var in_ring := false

func set_ring(on: bool) -> void:
	if on == in_ring:
		return
	in_ring = on
	marker.visible = not on
	set_full(full)


## On phones: keeps the quest, the small messages and the prompt out from under
## the thumbs. u is the controls' unit, left and right the screen's insets.
func make_room(u: float, left: float, right: float) -> void:
	for b in [bar_bg, stat_bg]:
		b.position.x = 18.0 + left
	# The quest stands left of the button column, under the journal button.
	quest.custom_minimum_size.x = 420.0
	quest_box.offset_right = -right - 88.0 * u
	quest_box.offset_left = quest_box.offset_right - 420.0
	quest_box.offset_top = 84.0 * u
	quest_box.offset_bottom = quest_box.offset_top + 200.0
	# Messages rise above the stick, the prompt sits inside the right thumb's reach.
	toasts.position = Vector2(24.0 + left, get_viewport().get_visible_rect().size.y - 262.0 * u - toasts.size.y)
	_clear = u
	_prompt_right = right + 350.0 * u
	_prompt_up = 196.0 * u
	_place_prompt()
	_saving_at = Vector2(-right - 152.0 * u - 180.0, 30.0 * u)


var _clear := 0.0           ## the controls' unit on phones, 0 on PC
var _prompt_right := -1.0   ## from the right edge; -1: centred (PC)
var _prompt_up := 190.0     ## its middle, above the bottom edge
var _saving_at := Vector2.ZERO

func _place_prompt() -> void:
	var s := get_viewport().get_visible_rect().size
	prompt.reset_size()
	var x := (s.x - prompt.size.x) * 0.5 if _prompt_right < 0.0 else s.x - _prompt_right - prompt.size.x
	prompt.position = Vector2(x, s.y - _prompt_up - prompt.size.y * 0.5)


## Updates the health bar.
func set_health(hp: float, max_hp: float) -> void:
	health_bar.max_value = max_hp
	health_bar.value = hp
	health_label.text = " %d" % ceili(hp)


## Red flash at the screen edges (orange for lava burns).
func flash_hurt(burn: bool) -> void:
	hurt_color = Color(1.0, 0.45, 0.05) if burn else Color(0.8, 0.05, 0.05)
	hurt_amount = 0.6 if burn else 0.9


func show_defeated(on: bool) -> void:
	defeated.visible = on


const BANNER := 5.0          ## seconds a banner stays
var banners: Array = []      ## waiting for their turn: [title, line under it]
var _notice_len := 4.0       ## how long this notice stays: longer for more words


## The middle of the screen says one thing at a time: a banner first, then any notice,
## and a notice waits while somebody is talking.
func _messages(delta: float) -> void:
	var a := 0.0
	if banner_time > 0.0 and dialogue.visible and banner_time > BANNER - 0.6:
		pass      # it has only just come, and somebody is talking: it waits
	elif banner_time > 0.0:
		banner_time -= delta
		if not banners.is_empty() and banner_time < BANNER - 2.8:
			banner_time = minf(banner_time, 0.6)   # somebody is waiting: make way
		a = clampf(minf(banner_time, BANNER - banner_time) * 1.5, 0.0, 1.0)
		if banner_time <= 0.0 and not banners.is_empty():
			var b: Array = banners.pop_front()
			banner.text = b[0]
			banner_sub.text = b[1]
			banner_time = BANNER
	a *= 1.0 - _letterbox
	banner.modulate.a = a
	banner_sub.modulate.a = a
	banner_rule.modulate.a = a
	_title_a = a      # (a long title would run into the quest beside it)
	if banner_time > 0.0 or dialogue.visible:
		notice.modulate.a = 0.0
	elif notice_time > 0.0:
		notice_time -= delta
		notice.modulate.a = clampf(minf(notice_time, _notice_len - notice_time) * 2.0, 0.0, 1.0)
	elif not notices.is_empty():
		_put_notice(notices.pop_front())


## Is something written across the middle of the screen now?
func busy() -> bool:
	return banner_time > 0.0 or notice_time > 0.0 or not notices.is_empty() or dialogue.visible


func _put_notice(text: String) -> void:
	notice.text = text
	_notice_len = clampf(2.2 + text.length() * 0.042, 4.0, 8.0)
	notice_time = _notice_len


## Shows a short centred message for a few seconds (queued behind others).
func show_notice(text: String) -> void:
	if notice_time <= 0.0:
		_put_notice(text)
	elif notices.size() < 6 and not text in notices and notice.text != text:
		notices.append(text)


## Small message in the corner ("+50 coins"), with an icon for its kind.
func toast(text: String, kind := "") -> void:
	var colors := {"coins": Color(1.0, 0.85, 0.35), "xp": Color(0.75, 0.85, 1.0), "level": Color(0.7, 1.0, 0.6),
		"item": UiTheme.CREAM, "rep": Color(0.95, 0.75, 1.0), "warn": Color(1.0, 0.55, 0.45), "quest": UiTheme.GOLD_BRIGHT}
	var icons := {"coins": "coin", "xp": "discovery", "level": "discovery", "item": "treasure", "rep": "person", "warn": "boss", "quest": "quest"}
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(icons.get(kind, "note"))
	ic.custom_minimum_size = Vector2(22, 22)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = colors.get(kind, UiTheme.CREAM)
	row.add_child(ic)
	var l := _label(22)
	l.text = text
	l.add_theme_color_override("font_color", colors.get(kind, UiTheme.CREAM))
	row.add_child(l)
	row.set_meta("left", 4.0)
	toasts.add_child(row)
	if not UiTheme.reduced_motion:
		row.position.x = -40.0
		var tw := row.create_tween()
		tw.tween_property(row, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	while toasts.get_child_count() > 4:   # (more would run down into the stick)
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()


## Large title for discoveries and quest milestones (queued behind others).
func show_banner(title: String, sub := "") -> void:
	if banner_time > 0.0 and banner.modulate.a > 0.0 and banner.text != title and banners.size() < 5:
		banners.append([title, sub])
	else:
		banner.text = title
		banner_sub.text = sub
		banner_time = BANNER
	banner_shown.emit(title)


func set_stats(coins: int, level: int, xp: int, xp_next: int, potions: int) -> void:
	stats.text = "[img=22x22 color=#e3c27a]res://assets/ui/icons/coin.svg[/img] %d     [font_size=18][color=#c9a35c]LEVEL[/color][/font_size] %d     [img=22x22 color=#d9534a]res://assets/ui/icons/potion.svg[/img] %d" % [coins, level, potions]
	xp_bar.max_value = xp_next
	xp_bar.value = xp


func show_boss(boss_title: String, frac: float) -> void:
	boss_box.visible = true
	boss_name.text = boss_title
	boss_bar.max_value = 1.0
	boss_bar.value = frac


func hide_boss() -> void:
	boss_box.visible = false


## Where the tracked objective is (Vector3.INF for none); drawn as an on-screen marker.
func set_objective(pos: Vector3, text := "") -> void:
	objective_pos = pos
	objective_text = text


## The map waypoint (Vector3.INF for none) and its name, drawn like the objective in teal.
var waypoint_pos := Vector3.INF
var waypoint_name := ""
## A world event you've been told about but not reached yet (Vector3.INF for none), drawn in amber.
var event_pos := Vector3.INF
var event_name := ""


func _draw_marker() -> void:
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if objective_pos != Vector3.INF:
		_draw_target(cam, objective_pos, Color(1.0, 0.85, 0.3, 0.95), objective_text)
	if waypoint_pos != Vector3.INF:
		_draw_target(cam, waypoint_pos, Color(0.35, 0.95, 0.85, 0.95), waypoint_name)
	if event_pos != Vector3.INF:
		_draw_target(cam, event_pos, Color(1.0, 0.55, 0.2, 0.95), event_name)


## One on-screen marker: a diamond over the place, or an arrow at the screen edge, with the distance.
func _draw_target(cam: Camera3D, target: Vector3, col: Color, name: String) -> void:
	var size := marker.get_viewport_rect().size
	var p := target + Vector3.UP * 2.0
	var behind := cam.is_position_behind(p)
	var sp := cam.unproject_position(p)
	if behind:
		sp = size - sp
	var margin := 60.0
	var inside := not behind and sp.x > margin and sp.x < size.x - margin and sp.y > margin and sp.y < size.y - margin
	var d := cam.global_position.distance_to(target)
	if not inside:
		var c := size * 0.5
		var dir := (sp - c).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.DOWN
		var t := minf((size.x * 0.5 - margin) / maxf(absf(dir.x), 0.001), (size.y * 0.5 - margin) / maxf(absf(dir.y), 0.001))
		sp = c + dir * t
		if _clear > 0.0:   # phones: the arrow stays out from under the buttons and the stick
			sp.x = minf(sp.x, size.x - (_prompt_right if sp.y > size.y - 330.0 * _clear else _prompt_right - 246.0 * _clear))
			if sp.x < 260.0 * _clear:
				sp.y = minf(sp.y, size.y - 290.0 * _clear)
		var tip := sp + dir * 20.0
		var side := Vector2(-dir.y, dir.x) * 14.0
		marker.draw_colored_polygon(PackedVector2Array([tip, sp - dir * 8.0 + side, sp - dir * 8.0 - side]), col)
	else:
		marker.draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -16), sp + Vector2(12, 0), sp + Vector2(0, 16), sp + Vector2(-12, 0)]), col)
		marker.draw_polyline(PackedVector2Array([sp + Vector2(0, -16), sp + Vector2(12, 0), sp + Vector2(0, 16), sp + Vector2(-12, 0), sp + Vector2(0, -16)]), Color(0, 0, 0, 0.6), 2.0)
	var font := UiTheme.title_font()
	var txt := ("%s  %d m" % [name, int(d)]) if name != "" else "%d m" % int(d)
	marker.draw_string_outline(font, sp + Vector2(-160, 36), txt, HORIZONTAL_ALIGNMENT_CENTER, 320, 18, 5, Color(0, 0, 0, 0.7))
	marker.draw_string(font, sp + Vector2(-160, 36), txt, HORIZONTAL_ALIGNMENT_CENTER, 320, 18, col)


func set_quest(text: String) -> void:
	quest.text = text
	quest_box.visible = full and text != "" and not in_ring


## Shows or hides the interact prompt, e.g. "Talk to Mara".
func set_prompt(text: String, touch: bool) -> void:
	prompt.visible = text != ""
	var t := text if touch else text + "   [E]"
	if prompt.visible:
		prompt.text = t
		_place_prompt()
	hint.text = "Tap to continue" if touch else "Press E to continue"


func show_dialogue(speaker: String, text: String, choices: Array = []) -> void:
	var was_open := dialogue.visible
	dialogue.visible = true
	dlg_name.text = speaker
	dlg_name.visible = speaker != ""
	dlg_rule.visible = speaker != ""
	dlg_text.text = text
	for i in choice_buttons.size():
		var b: Button = choice_buttons[i]
		b.visible = i < choices.size()
		if i < choices.size():
			b.text = "  %d   %s" % [i + 1, choices[i]]
	hint.visible = choices.is_empty()
	if not was_open:
		UiTheme.reveal(dialogue, 0.18)


func has_choices() -> bool:
	return dialogue.visible and choice_buttons[0].visible


func hide_dialogue() -> void:
	dialogue.visible = false
	for b in choice_buttons:
		b.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if has_choices() and event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode - KEY_1
		if k >= 0 and k < choice_buttons.size() and choice_buttons[k].visible:
			choice_made.emit(k)
			get_viewport().set_input_as_handled()


func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _box(c: Color, radius: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(radius)
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b
