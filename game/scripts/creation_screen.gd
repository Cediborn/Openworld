class_name CreationScreen
extends Control
## "Who are you?": name, origin realm, class and sex, with the hero standing
## beside the choices (drag to turn). Made when it opens, freed when it closes,
## so it costs nothing while you play.

## Begin pressed: the hero (see Hero) and a name for the save.
signal done(hero: Dictionary, save_name: String)
signal back

var hero: Dictionary = Hero.default()
var body: ExplorerBody
var name_edit: LineEdit
var _stand: Node3D
var _view: SubViewport
var _buttons := {}          # "origin/<id>", "class/<id>", "sex/<id>" -> Button
var _origin_line: Label
var _class_line: Label
var _class_detail: Label
var _turn := 0.35
var _dragging := false
var _pose_t := 0.0
var _drawn := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.043, 0.05)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_view()
	_build_choices()
	refresh()


# ---------- The hero on the right ----------

func _build_view() -> void:
	var holder := SubViewportContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.stretch = true
	holder.gui_input.connect(_on_drag)
	add_child(holder)
	holder.set_anchor_and_offset(SIDE_LEFT, 0.42, 0.0)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.03, 0.043, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.44, 0.46, 0.52)
	env.environment.ambient_light_energy = 0.8
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_view.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, 28, 0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.0
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 12.0
	_view.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 205, 0)
	rim.light_color = Color(0.6, 0.75, 1.0)
	rim.light_energy = 0.7
	_view.add_child(rim)
	_stand = Node3D.new()
	_view.add_child(_stand)
	# A round of worn stone to stand on.
	var disc := CylinderMesh.new()
	disc.top_radius = 0.85
	disc.bottom_radius = 0.92
	disc.height = 0.16
	disc.radial_segments = 40
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = Structures.old_stone()
	mi.position.y = -0.08
	_stand.add_child(mi)
	body = ExplorerBody.new()
	body.outfit = Hero.look(hero)
	body.sword_model = Hero.weapon_model(hero)
	body.shield_look = Hero.shield(hero)
	_stand.add_child(body)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.15, 4.6)
	_view.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0.92, 0))
	cam.current = true


func _on_drag(e: InputEvent) -> void:
	if e is InputEventMouseButton or e is InputEventScreenTouch:
		_dragging = e.pressed
	elif (e is InputEventMouseMotion and _dragging) or e is InputEventScreenDrag:
		_turn += e.relative.x * 0.008


func _process(delta: float) -> void:
	if body == null or body.anim == null:
		return
	if not _dragging:
		_turn = wrapf(_turn, -PI, PI)
	_stand.rotation.y = lerp_angle(_stand.rotation.y, _turn, 1.0 - exp(-10.0 * delta))
	# Now and then a move with the chosen weapon.
	_pose_t -= delta
	if body.busy():
		return
	body.play("Fight_Idle" if body.sword_model == "gauntlets" and _drawn else "Idle", 0.25)
	if _pose_t <= 0.0:
		_pose_t = 5.0
		_show_move()


func _show_move() -> void:
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json")).combat if _styles.is_empty() else {}
	if not c.is_empty():
		_styles = c.styles
		_styles["_moves"] = c.moves
	var style: String = {"hero_sword": "normal", "katana": "katana", "spear": "spear", "gauntlets": "fists"}.get(body.sword_model, "normal")
	var st: Dictionary = _styles.get(style, {})
	var v: Array = st.get("variants", {}).get("heavy", _styles["_moves"].heavy.variants)
	body.set_sword_drawn(true)
	body.play_once(v[0].anim, 0.12, float(st.get("speed", 1.0)))


var _styles := {}


# ---------- The choices on the left ----------

func _build_choices() -> void:
	var panel := MarginContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_constant_override("margin_left", 56)
	panel.add_theme_constant_override("margin_right", 12)
	panel.add_theme_constant_override("margin_top", 22)
	panel.add_theme_constant_override("margin_bottom", 20)
	add_child(panel)
	panel.set_anchor_and_offset(SIDE_RIGHT, 0.5, 0.0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	col.add_child(UiTheme.heading("Who are you?", 42))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	name_edit = LineEdit.new()
	name_edit.text = hero.name
	name_edit.max_length = 18
	name_edit.placeholder_text = "Your name"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.custom_minimum_size = Vector2(0, 58)
	name_edit.select_all_on_focus = true
	name_edit.add_theme_font_size_override("font_size", 26)
	name_edit.add_theme_stylebox_override("normal", UiTheme.flat(Color(0.026, 0.041, 0.048, 0.9), Color(UiTheme.GOLD, 0.6), 1))
	name_edit.add_theme_stylebox_override("focus", UiTheme.flat(Color(0.026, 0.041, 0.048, 0.9), UiTheme.GOLD_BRIGHT, 2))
	name_edit.add_theme_color_override("font_color", UiTheme.CREAM)
	name_edit.text_submitted.connect(func(_t: String) -> void: name_edit.release_focus())
	row.add_child(name_edit)
	for s in [["male", "Man"], ["female", "Woman"]]:
		row.add_child(_choice("sex/" + s[0], s[1], Vector2(130, 58)))

	col.add_child(_section("Where you come from"))
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	for id in Hero.origins():
		grid.add_child(_choice("origin/" + id, Hero.cfg().origins[id].name, Vector2(222, 54)))
	_origin_line = _line(col, 20)

	col.add_child(_section("How you fight"))
	var classes := HBoxContainer.new()
	classes.add_theme_constant_override("separation", 8)
	col.add_child(classes)
	for id in Hero.classes():
		var b := _choice("class/" + id, Hero.cfg()["classes"][id].name, Vector2(0, 58))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		classes.add_child(b)
	_class_line = _line(col, 22, UiTheme.CREAM)
	_class_detail = _line(col, 20)

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	col.add_child(bar)
	bar.add_child(UiTheme.button("Back", "", func() -> void: back.emit(), Vector2(190, 66)))
	var go := UiTheme.button("Begin", "continue", _begin, Vector2(0, 66))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(go)


func _section(text: String) -> Label:
	return UiTheme.label(text, 24, UiTheme.GOLD_BRIGHT, UiTheme.title_font())


func _line(parent: Control, size: int, c := UiTheme.CREAM_DIM) -> Label:
	var l := UiTheme.label("", size, c, UiTheme.italic_font())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _choice(key: String, text: String, size_min: Vector2) -> Button:
	var b := UiTheme.button(text, "", func() -> void: pick(key), size_min)
	b.toggle_mode = true
	b.add_theme_font_size_override("font_size", UiTheme.px(21))
	b.add_theme_stylebox_override("pressed", UiTheme.flat(Color(0.2, 0.155, 0.07, 0.95), UiTheme.GOLD_BRIGHT, 2))
	b.add_theme_color_override("font_pressed_color", UiTheme.GOLD_BRIGHT)
	_buttons[key] = b
	return b


## Chooses "origin/<id>", "class/<id>" or "sex/<id>".
func pick(key: String) -> void:
	var p := key.split("/")
	hero[p[0]] = p[1]
	refresh()


func refresh() -> void:
	for key in _buttons:
		var p: PackedStringArray = key.split("/")
		(_buttons[key] as Button).set_pressed_no_signal(hero.get(p[0], "") == p[1])
	var o := Hero.origin_of(hero)
	var c := Hero.class_of(hero)
	_origin_line.text = o.line
	_class_line.text = c.line
	_class_detail.text = c.detail
	var look := Hero.look(hero)
	var other_body: bool = body.outfit.get("model", "male") != look.model
	if other_body:
		# The other body has its own skeleton proportions: start afresh.
		body.queue_free()
		body = ExplorerBody.new()
		body.outfit = look
		body.sword_model = Hero.weapon_model(hero)
		body.shield_look = Hero.shield(hero)
		_stand.add_child(body)
	else:
		if body.outfit != look:
			body.set_outfit(look)
		body.set_sword_model(Hero.weapon_model(hero))
		body.set_shield(Hero.shield(hero))
	_pose_t = 0.35


func _begin() -> void:
	hero.name = name_edit.text.strip_edges()
	var h := Hero.clean(hero)
	done.emit(h, "%s the %s" % [h.name, Hero.class_of(h).name])
