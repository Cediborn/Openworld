class_name Opening
extends CanvasLayer
## Everything before the title menu, as one piece: the loading screen, where the
## five stones of the mark come home as the world really loads, then the intro,
## where the light binds them and the name appears and settles into its place on
## the title screen. Any key, click or tap skips the intro.

signal finished

const ART := "res://assets/ui/brand/five_stones.jpg"
const MARK_SIZE := 380.0
const LOGO_WIDTH := 980.0
## Where each stone waits, far from its place, and how it is turned (Brand's stone_0..4).
const AWAY := [Vector2(-70, 120), Vector2(70, -120), Vector2(-110, -70), Vector2(110, 70), Vector2(0, -190)]
const TURNED := [-0.22, 0.2, 0.16, -0.18, 0.34]
## Shown before a first adventure only.
const PROLOGUE := ["Before the isle had a name, five Wardens swore one oath.", "They grew proud. The oath broke, and the land broke with it.",
	"Its five stones still lie where they fell."]
const LINES := ["Five lands, five stones, one light between them.", "A yellow ! stands over anyone with work for you. A blue ? is waiting to hear how it went.",
	"Whistle, and your horse comes to you wherever you left it.", "Rock too steep to walk can be climbed. Rest where the face leans back.",
	"Hanakawa: two ponds, a castle keep, and snow on the peaks behind.", "Kwaeso: round houses under the palms, far out to the south-east.",
	"Swanmere: a castle, its moat, and a bridge between.", "Kesargarh: red walls, high gates and quiet gardens.",
	"Nobody lives in the Forgotten Village. Not any more.", "What you do is remembered. Listen to how they greet you.",
	"Read the old books. Some of them know the first word.", "Where the ground glows in the Ember Wastes, do not stand."]

var root: Control
var art: TextureRect
var veil: ColorRect
var mark: Control
var stones: Array[TextureRect] = []
var bound: TextureRect
var glow: TextureRect
var logo: Control
var meaning: Label
var line: Label
var bar: ProgressBar
var step_label: Label
var note: Label
var progress := 0.0
var playing := false
var _first_line := 0
var _tween: Tween


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	veil = ColorRect.new()
	veil.color = Brand.BASALT
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(veil)
	art = Brand.picture(load(ART))
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate.a = 0.0
	root.add_child(art)

	mark = Control.new()
	mark.set_anchors_preset(Control.PRESET_CENTER)
	mark.offset_left = -MARK_SIZE / 2
	mark.offset_right = MARK_SIZE / 2
	mark.offset_top = -MARK_SIZE / 2 - 150
	mark.offset_bottom = MARK_SIZE / 2 - 150
	mark.pivot_offset = Vector2.ONE * MARK_SIZE / 2
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mark)
	for i in 5:   # the hollows the stones belong in
		var hollow := Brand.picture(Brand.tex("stone_%d" % i))
		hollow.modulate = Color(0.0, 0.0, 0.0, 0.42)
		hollow.name = "Hollow%d" % i
		mark.add_child(hollow)
	glow = Brand.picture(Brand.tex("mark_glow"), true)
	glow.modulate.a = 0.0
	mark.add_child(glow)
	for i in 5:
		var s := Brand.picture(Brand.tex("stone_%d" % i))
		s.pivot_offset = Vector2.ONE * MARK_SIZE / 2
		mark.add_child(s)
		stones.append(s)
	bound = Brand.picture(Brand.tex("mark"))
	bound.modulate.a = 0.0
	mark.add_child(bound)

	var foot := VBoxContainer.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_bottom = -44
	foot.add_theme_constant_override("separation", 14)
	root.add_child(foot)
	line = UiTheme.label("", 27, UiTheme.CREAM, UiTheme.italic_font())
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	line.add_theme_constant_override("outline_size", 8)
	foot.add_child(line)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(560, 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	for e in [["background", Color(0, 0, 0, 0.6)], ["fill", Brand.EMBER]]:
		var b := StyleBoxFlat.new()
		b.bg_color = e[1]
		b.set_corner_radius_all(2)
		bar.add_theme_stylebox_override(e[0], b)
	foot.add_child(bar)
	step_label = UiTheme.label("", 18, UiTheme.CREAM_DIM)
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(step_label)
	note = UiTheme.label("", 22, UiTheme.CREAM)
	note.position = Vector2(40, 30)
	note.add_theme_constant_override("outline_size", 6)
	root.add_child(note)

	_first_line = randi() % LINES.size()
	set_progress(0.0, "")


## Loading: `p` is how much of the work is done (0..1), `step` what comes next.
func set_progress(p: float, step: String) -> void:
	progress = p
	bar.value = p
	step_label.text = "%s  ·  %d%%" % [step, int(p * 100)] if step != "" else ""
	line.text = LINES[(_first_line + int(p * 2.99)) % LINES.size()]
	art.modulate.a = clampf(0.25 + p * 1.5, 0.0, 1.0)
	_gather(p)


## Each fifth of the way brings one stone home.
func _gather(p: float) -> void:
	for i in 5:
		var left := pow(1.0 - clampf(p * 5.0 - i, 0.0, 1.0), 2.0)
		stones[i].position = AWAY[i] * left
		stones[i].rotation = TURNED[i] * left
		stones[i].modulate.a = 1.0 - left * 0.94


## Loading is over: plays the intro over the title screen, whose logo `target` the
## name settles into. `first`: nobody has played yet, so it tells how the oath broke.
func play(target: Control, first: bool) -> void:
	if UiTheme.reduced_motion:
		end()
		return
	playing = true
	target.modulate.a = 0.0
	logo = Brand.logo(LOGO_WIDTH)
	logo.set_anchors_preset(Control.PRESET_TOP_LEFT)
	logo.size = Vector2(LOGO_WIDTH, LOGO_WIDTH / 5.0)
	logo.position = Vector2((root.size.x - LOGO_WIDTH) / 2, root.size.y / 2 - 150 - LOGO_WIDTH / 10.0)
	logo.modulate.a = 0.0
	root.add_child(logo)
	var cut := ShaderMaterial.new()   # the letters come out of the dark from the N onwards
	cut.shader = load("res://shaders/canvas_wordmark_reveal.gdshader")
	cut.set_shader_parameter("ember", Brand.EMBER)
	logo.get_child(1).material = cut
	meaning = UiTheme.label(Brand.MEANING, 38, UiTheme.CREAM, UiTheme.italic_font())
	meaning.set_anchors_preset(Control.PRESET_CENTER_TOP)
	meaning.grow_horizontal = Control.GROW_DIRECTION_BOTH
	meaning.position.y = root.size.y / 2 - 150 + LOGO_WIDTH / 10.0 + 18
	meaning.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	meaning.add_theme_constant_override("outline_size", 8)
	meaning.modulate.a = 0.0
	root.add_child(meaning)

	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_method(_gather, minf(progress, 0.9), 1.0, 0.4)
	_tween.parallel().tween_property(line.get_parent(), "modulate:a", 0.0, 0.4)
	if first:
		_tween.tween_callback(func() -> void:
			bar.modulate.a = 0.0
			step_label.modulate.a = 0.0
			line.add_theme_font_size_override("font_size", 36))
		for s in PROLOGUE:
			_tween.tween_callback(func() -> void: line.text = s)
			_tween.tween_property(line.get_parent(), "modulate:a", 1.0, 0.6)
			_tween.tween_interval(2.3)
			_tween.tween_property(line.get_parent(), "modulate:a", 0.0, 0.5)
	# The blow: light fills the cracks (0 s of the "oath" sound).
	_tween.tween_callback(func() -> void: UiTheme.sound(get_tree(), "oath", -7.0))
	_tween.tween_property(bound, "modulate:a", 1.0, 0.12)
	_tween.parallel().tween_property(glow, "modulate:a", 1.0, 0.12)
	_tween.parallel().tween_property(mark, "scale", Vector2.ONE * 1.07, 0.12).set_ease(Tween.EASE_OUT)
	_tween.tween_property(mark, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(glow, "modulate:a", 0.75, 0.5)
	# NAM: the mark moves to the head of the name. -uh-roth: the rest is cut into the dark.
	_tween.tween_callback(func() -> void:
		for s in mark.get_children():
			if s != bound and s != glow:
				s.visible = false)
	var n := logo.position + Vector2(LOGO_WIDTH * Brand.N_CENTRE, LOGO_WIDTH / 10.0)
	_tween.tween_property(mark, "position", n - Vector2.ONE * MARK_SIZE / 2, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(mark, "scale", Vector2.ONE * (LOGO_WIDTH / 5.0 / MARK_SIZE), 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(art, "modulate", Color(0.46, 0.36, 0.28), 0.75)   # stone letters over standing stones need the dark
	_tween.tween_callback(func() -> void:
		logo.modulate.a = 1.0
		mark.visible = false)
	_tween.tween_method(func(x: float) -> void: cut.set_shader_parameter("edge", x), Brand.N_END, 1.15, 1.1).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(meaning, "modulate:a", 1.0, 0.9).set_delay(0.6)
	_tween.tween_interval(1.7)
	# The island appears behind, and the name goes to its place on the title screen.
	_tween.tween_property(art, "modulate:a", 0.0, 0.9)
	_tween.parallel().tween_property(veil, "modulate:a", 0.0, 0.9)
	_tween.parallel().tween_property(meaning, "modulate:a", 0.0, 0.4)
	_tween.parallel().tween_method(func(k: float) -> void:   # read every frame: the menu may still be laying itself out
		var to := target.get_global_rect()
		logo.scale = Vector2.ONE.lerp(to.size / logo.size, k)
		logo.position = Vector2((root.size.x - LOGO_WIDTH) / 2, root.size.y / 2 - 150 - LOGO_WIDTH / 10.0).lerp(to.position, k),
		0.0, 1.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(end)
	target.tree_exiting.connect(end, CONNECT_ONE_SHOT)
	finished.connect(func() -> void: target.modulate.a = 1.0)


func _input(event: InputEvent) -> void:
	if not playing:
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton) and event.pressed:
		end()
	get_viewport().set_input_as_handled()


## Straight to the title screen (the intro finished, was skipped, or a game was started).
func end() -> void:
	if is_queued_for_deletion():
		return
	playing = false
	if _tween:
		_tween.kill()
	finished.emit()
	queue_free()
