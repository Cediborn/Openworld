class_name Brand
extends RefCounted
## NAMAROTH's identity in the game: the name, its meaning and the logo. Anything
## that shows the title uses these. The art is rendered by tools/brand/; the
## rules are in design/art/namaroth-identity.md.

const NAME := "NAMAROTH"
const MEANING := "The First Oath of the Old World"
const SAY := "NAM-uh-roth"
const BASALT := Color(0.051, 0.078, 0.09)   ## the dark behind everything
const EMBER := Color(1.0, 0.6, 0.14)        ## the light in the cracks
## In the wordmark picture (5 wide, 1 high) the N is the mark: its centre across,
## and where it ends. The square mark picture fits over it at the wordmark's height.
const N_CENTRE := 0.078125
const N_END := 0.147


static func tex(name: String) -> Texture2D:
	return load("res://assets/ui/brand/%s.png" % name)


static func version() -> String:
	return "%s  ·  %s" % [NAME, ProjectSettings.get_setting("application/config/version", "")]


## A picture that fills its parent, `glow` ones adding their light to what is behind them.
static func picture(texture: Texture2D, glow := false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	if glow:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		r.material = m
	return r


## A picture that is in memory only while it can be seen (a title screen's are megabytes each).
static func picture_while_seen(path: String, glow := false) -> TextureRect:
	var r := picture(null, glow)
	var look := func() -> void: r.texture = load(path) if r.is_visible_in_tree() else null
	r.visibility_changed.connect(look)
	r.tree_entered.connect(look)
	return r


## The name in stone, `width` wide, its light slowly breathing (still with reduced motion on).
static func logo(width: float) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(width, width / 5.0)
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := picture_while_seen("res://assets/ui/brand/wordmark_glow.png", true)
	glow.name = "Glow"
	box.add_child(glow)
	box.add_child(picture_while_seen("res://assets/ui/brand/wordmark.png"))
	box.tree_entered.connect(func() -> void: breathe(glow), CONNECT_ONE_SHOT)
	return box


static func breathe(glow: CanvasItem) -> void:
	var tw := glow.create_tween().set_loops().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(a: float) -> void: glow.modulate.a = 0.85 if UiTheme.reduced_motion else a, 1.0, 0.5, 2.6)
	tw.tween_method(func(a: float) -> void: glow.modulate.a = 0.85 if UiTheme.reduced_motion else a, 0.5, 1.0, 2.6)
