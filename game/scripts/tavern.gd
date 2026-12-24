class_name Tavern
extends Node
## The Brickton tavern beyond food and drink: Corwin's rumours point to hidden
## places (once Brickton knows you, a rumour marks one of the island's hidden
## discoveries on your map), and the drinking contest against the regulars
## (once you're a familiar face): mug after mug, drink only while you're
## steady, outlast them before you pass out. Personalities: each regular
## drinks at their own pace and has their own boasts.

const CONTEST := {"entry": 10, "pot": 45, "mugs": 5}
const REGULARS := [
	{"name": "Big Hob", "pace": 3.4, "slow": 0.5, "boast": "Hob's never lost a contest. Never. Ask anyone. Ask Hob."},
	{"name": "Widow Marrow", "pace": 2.8, "slow": 0.35, "boast": "I buried two husbands who thought they could outdrink me."},
	{"name": "Old Fennick", "pace": 2.4, "slow": 0.25, "boast": "Fennick drank the Lantern Festival dry in '09. The whole thing."},
]

var state: GameState
var player: Player
var hud: Hud
var features: WorldFeatures
var rep: Reputation
## Plays a sound effect (name, dB); Expansion sets it.
var sfx: Callable = Callable()


func setup(w: Node, reputation: Reputation) -> void:
	state = w.state
	player = w.player
	hud = w.hud
	features = w.features
	rep = reputation


## A rumour: one that marks a hidden place on your map when Brickton trusts
## you (and there's one left to hear), otherwise ordinary tavern talk.
func rumour(fallback: Array) -> Dictionary:
	if rep and rep.has("brickton", 25):
		for d in features.cfg.discoveries:
			if d.get("hidden", false) and not d.get("secret", false) and not features.discovered.get(d.id, false) and not state.has_flag("rumour:" + d.id):
				state.set_flag("rumour:" + d.id)
				return {"lines": ["*leans in* You've done right by this village, so I'll tell you what I don't tell strangers. " + rumour_of(d), "It's on your map now. Don't say where you heard it."], "note": "Heard at the tavern"}
	return {"lines": [fallback[randi() % fallback.size()]], "note": "Heard at the tavern"}


## Where a place lies, as tavern talk does: a direction from Brickton.
static func rumour_of(d: Dictionary) -> String:
	var dirs := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var v := Vector2(float(d.pos[0]) + 300.0, float(d.pos[1]))
	var a := fposmod(atan2(v.x, -v.y), TAU)
	return "Folk talk of %s, out %s of here, about %d minutes' ride." % [d.name, dirs[int(round(a / (TAU / 8.0))) % 8], maxi(1, int(v.length() / 220.0))]


## The bartender's offer of a drinking contest.
func contest_menu() -> Dictionary:
	if rep and not rep.has("brickton", 10):
		return {"lines": ["The contest? That's for regulars, friend. Drink here a while, help folk out, and we'll see.",
			"(Needs Brickton standing of %d: yours is %d. Help the townsfolk, finish their jobs and contracts to raise it.)" % [10, rep.value("brickton")]]}
	var who: Dictionary = REGULARS[int(state.flags.get("drink_wins", 0)) % REGULARS.size()]
	return {"lines": ["Tonight's challenger is %s. %d coins to sit down, the pot's %d. First to %d mugs wins, and you don't win lying on the floor." % [who.name, CONTEST.entry, CONTEST.pot, CONTEST.mugs], who.boast],
		"choices": ["I'm in (%d coins)" % CONTEST.entry, "Not tonight"], "on_choice": func(i: int) -> Dictionary:
			if i != 0:
				return {}
			if state.coins < CONTEST.entry:
				return {"lines": ["No coin, no contest."]}
			state.add_coins(-CONTEST.entry)
			start_contest.call_deferred(who)
			return {"lines": ["*slams two mugs down* Drink!"]}}


func start_contest(who: Dictionary) -> Contest:
	if player.controller != null:
		return null
	var g := Contest.new()
	g.tavern = self
	g.who = who
	add_child(g)
	g.begin()
	return g


func _contest_over(won: bool, who: Dictionary) -> void:
	if WorldDirector.instance:
		WorldDirector.instance.memory.add("contest_wins" if won else "contests_lost", 1)
	if won:
		state.flags["drink_wins"] = int(state.flags.get("drink_wins", 0)) + 1
		state.add_coins(CONTEST.pot)
		if rep:
			rep.add("brickton", rep.gain("drinking_win"), "won the drinking contest")
		hud.show_banner("You win the drinking contest!", "%s slides under the table. +%d coins" % [who.name, CONTEST.pot])
	else:
		hud.show_banner("You lose the drinking contest", "%s raises a mug over you." % who.name)


## Mug after mug: tap to drink, but only while the sway marker is in the
## steady middle (a tap outside spills and makes it worse). Each mug makes
## the sway wider and faster; pass out at a full head and you lose.
class Contest:
	extends Node
	var tavern: Tavern
	var who: Dictionary
	var t := 0.0
	var mugs := 0
	var sip := 0.0
	var head := 0.0         # 0 sober .. 1 out cold
	var sway := 0.0         # -1..1 marker
	var foe_mugs := 0
	var foe_t := 0.0
	var foe: ExplorerBody
	var ui: CanvasLayer
	var bar: ProgressBar
	var info: Label
	var marker: ColorRect
	var lane: ColorRect
	## Tests: a fixed sway value, or null.
	var sway_override = null
	var _done := false
	var tutorial: Label
	var tutorial_t := 0.0
	var mug_bar: ProgressBar
	var head_label: Label
	var foe_label: Label
	var steady_rect: ColorRect
	var blur: ColorRect
	var spills := 0
	var _foe_said := -1
	var _cam_roll := 0.0

	## The readable parts: what's in your mug, how drunk you are (labelled),
	## how many the regular has sunk, a lit-up "drink now" window, the
	## first-time tutorial, and a blur that grows (gently) with every mug.
	func _build_clarity_ui() -> void:
		steady_rect = lane.get_child(0)
		blur = ColorRect.new()
		blur.set_anchors_preset(Control.PRESET_FULL_RECT)
		blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec2 off = vec2(sin(TIME * 1.3), cos(TIME * 0.9)) * 0.006 * amount;
	vec3 a = textureLod(screen, SCREEN_UV + off, amount * 2.2).rgb;
	vec3 b = textureLod(screen, SCREEN_UV - off, amount * 2.2).rgb;
	COLOR = vec4(mix(a, b, 0.5), 1.0);
}"""
		var m := ShaderMaterial.new()
		m.shader = sh
		blur.material = m
		ui.add_child(blur)
		ui.move_child(blur, 0)
		var caption := func(text: String, y: float) -> Label:
			var l := Label.new()
			l.text = text
			l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
			l.position = Vector2(-240, y)
			l.add_theme_font_size_override("font_size", 18)
			ui.add_child(l)
			return l
		head_label = caption.call("Drunkenness", -186)
		bar.position = Vector2(-240 + 130, -182)
		bar.custom_minimum_size = Vector2(350, 14)
		caption.call("Your mug", -232)
		mug_bar = ProgressBar.new()
		mug_bar.max_value = 1.0
		mug_bar.show_percentage = false
		mug_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		mug_bar.position = Vector2(-240 + 130, -228)
		mug_bar.custom_minimum_size = Vector2(350, 14)
		mug_bar.add_theme_stylebox_override("fill", UiTheme.flat(Color(0.85, 0.62, 0.2), Color(0, 0, 0, 0), 0, 2))
		ui.add_child(mug_bar)
		foe_label = caption.call("", -270)
		foe_label.size = Vector2(480, 30)
		foe_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tutorial = Label.new()
		tutorial.text = "Tap DRINK only while the marker is in the green."
		tutorial.set_anchors_preset(Control.PRESET_CENTER)
		tutorial.position = Vector2(-360, -140)
		tutorial.size = Vector2(720, 60)
		tutorial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tutorial.add_theme_font_size_override("font_size", 30)
		tutorial.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
		tutorial.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		tutorial.add_theme_constant_override("outline_size", 8)
		tutorial.visible = false
		ui.add_child(tutorial)
		head_label.text = "Drunkenness 0%"
		foe_label.text = "%s: %s mugs" % [who.name, "○".repeat(CONTEST.mugs)]

	func begin() -> void:
		var p := tavern.player
		p.controller = self
		p.velocity = Vector3.ZERO
		p.body.hold("mug")
		p.body.play("Idle", 0.2)
		p.touch_labels = {"attack": "DRINK", "dodge": "QUIT"}
		foe = ExplorerBody.new()
		foe.outfit = {"model": "female" if who.name.begins_with("Widow") else "male", "kit": "peasant", "jacket": Color(0.4, 0.28, 0.2), "pants": Color(0.2, 0.16, 0.12), "seed": hash(who.name)}
		p.get_parent().add_child(foe)
		var right := p.body.global_transform.basis.x
		foe.global_transform = Transform3D(p.body.global_basis, p.global_position - right * 1.1)
		foe.hold("mug")
		foe.play("Idle", 0.2)
		ui = CanvasLayer.new()
		ui.layer = 6
		add_child(ui)
		lane = ColorRect.new()
		lane.color = Color(0.053, 0.082, 0.096, 0.75)
		lane.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		lane.position = Vector2(-240, -200)
		lane.size = Vector2(480, 22)
		ui.add_child(lane)
		var steady := ColorRect.new()
		steady.color = Color(0.3, 0.7, 0.3, 0.7)
		steady.position = Vector2(240 - 60, 0)
		steady.size = Vector2(120, 22)
		lane.add_child(steady)
		marker = ColorRect.new()
		marker.color = Color(1.0, 0.85, 0.3)
		marker.size = Vector2(8, 30)
		marker.position = Vector2(236, -4)
		lane.add_child(marker)
		bar = ProgressBar.new()
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		bar.position = Vector2(-240, -166)
		bar.custom_minimum_size = Vector2(480, 14)
		ui.add_child(bar)
		info = Label.new()
		info.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		info.position = Vector2(-240, -144)
		info.size = Vector2(480, 30)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size", 22)
		ui.add_child(info)
		tavern.hud.show_banner("Drinking contest", "against %s · drink only while steady (green)" % who.name)
		_build_clarity_ui()
		# First time at the table: how it works.
		if not tavern.state.has_flag("drink_tutorial"):
			tavern.state.set_flag("drink_tutorial")
			tutorial.visible = true
			tutorial_t = 6.0

	## Inside the steady zone?
	func steady() -> bool:
		return absf(sway) < 0.25

	func control(p: Player, _stick: Vector2, delta: float) -> void:
		if _done:
			return
		t += delta
		var f := p.body.global_transform.basis.z
		p.yaw = lerp_angle(p.yaw, atan2(-f.x, -f.z), 1.0 - exp(-4.0 * delta))
		p.pitch = lerpf(p.pitch, -0.2, 1.0 - exp(-4.0 * delta))
		p.follow_camera(p.global_position + Vector3(0, 1.5, 0) - p.body.global_transform.basis.x * 0.5, delta)
		# The room sways more with every mug.
		var amp := 0.35 + head * 0.9
		sway = clampf(sin(t * (1.6 + head * 2.2)) * amp + sin(t * 3.7) * head * 0.3, -1.0, 1.0) if sway_override == null else float(sway_override)
		marker.position.x = 236 + sway * 236
		head = maxf(0.0, head - 0.018 * delta)
		# The window lights up while it's safe to drink.
		marker.color = Color(0.45, 1.0, 0.45) if steady() else Color(1.0, 0.85, 0.3)
		steady_rect.color = Color(0.35, 0.85, 0.35, 0.95) if steady() else Color(0.3, 0.7, 0.3, 0.6)
		mug_bar.value = sip
		# The room wobbles and swims more with every mug (never so much you can't play).
		_cam_roll = sin(t * (0.9 + head)) * 0.06 * head
		p.camera.rotation.z = _cam_roll
		(blur.material as ShaderMaterial).set_shader_parameter("amount", clampf(head * 0.9, 0.0, 0.75))
		if tutorial_t > 0.0:
			tutorial_t -= delta
			tutorial.visible = tutorial_t > 0.0
		_foe_react()
		if t < 1.0:
			return
		if p.attack_pressed:
			if steady():
				sip += 0.25
				head += 0.03
				p.body.play_once("Drink", 0.1)
				if sip >= 1.0:
					sip = 0.0
					mugs += 1
					head += 0.06
			else:
				head += 0.07   # spilt down your shirt, and the room spins
				spills += 1
				sip = maxf(0.0, sip - 0.15)
				p.body.play_once("Spill", 0.08)
				if tavern.sfx.is_valid():
					tavern.sfx.call("spill", -4.0)
				tavern.hud.toast("You slosh it everywhere.", "")
				if is_instance_valid(foe) and foe_mugs >= mugs:
					foe.play_once("Cheer", 0.1)
		# The regular drinks at their own pace, slower with each mug.
		foe_t += delta
		if foe_t >= float(who.pace) * (1.0 + foe_mugs * float(who.slow) * 0.3):
			foe_t = 0.0
			foe_mugs += 1
			foe.play_once("Drink", 0.1)
		bar.value = head
		info.text = "You %d / %d   ·   %s %d / %d" % [mugs, CONTEST.mugs, who.name, foe_mugs, CONTEST.mugs]
		head_label.text = "Drunkenness %d%%" % int(head * 100.0)
		foe_label.text = "%s: %s mugs  %s" % [who.name, "●".repeat(foe_mugs) + "○".repeat(maxi(0, CONTEST.mugs - foe_mugs)), _foe_mood()]
		if p.dodge_pressed:
			_end(false, "You push the mug away.")
		elif head >= 1.0:
			_end(false, "The floor comes up to meet you.")
		elif mugs >= CONTEST.mugs:
			_end(true, "")
		elif foe_mugs >= CONTEST.mugs:
			_end(false, "%s slams down the last mug first." % who.name)

	## How the regular's holding up, by how far ahead or behind they are.
	func _foe_mood() -> String:
		if foe_mugs >= CONTEST.mugs - 1:
			return "(swaying, grinning)"
		if foe_mugs > mugs:
			return "(smug)"
		if foe_mugs < mugs - 1:
			return "(sweating)"
		return "(steady)"

	## The regular reacts to how the contest is going: boasts, groans, a cheer.
	func _foe_react() -> void:
		if not is_instance_valid(foe):
			return
		foe.rotation.z = sin(t * 1.7) * 0.03 * foe_mugs   # sways more as the mugs go down
		var lead := foe_mugs - mugs
		var key := foe_mugs * 10 + clampi(lead, -3, 3) + 3
		if key == _foe_said:
			return
		_foe_said = key
		if foe_mugs == 0:
			return
		var lines := {"ahead": ["\"Keep up, keep up!\"", "\"Is that water you're drinking?\""],
			"behind": ["*groans* \"The room's... moving.\"", "\"I'm fine. I'm fine.\""], "even": ["\"Neck and neck!\"", "*hiccup*"]}
		var mood := "ahead" if lead > 0 else ("behind" if lead < 0 else "even")
		tavern.hud.toast("%s: %s" % [who.name, lines[mood][foe_mugs % 2]], "")
		if mood == "ahead":
			foe.play_once("Taunt" if foe_mugs % 2 == 0 else "Cheer", 0.1)
		elif mood == "behind":
			foe.play_once("Hit_Head", 0.1)

	## You are gone from the table (Player.let_go): nobody has won.
	func give_up() -> void:
		_done = true
		tavern.player.camera.rotation.z = 0.0
		if is_instance_valid(foe):
			foe.queue_free()
		queue_free()

	func _end(won: bool, msg: String) -> void:
		_done = true
		var p := tavern.player
		p.camera.rotation.z = 0.0
		if p.controller == self:
			p.controller = null
			p.touch_labels = {}
			p.body.hold("")
			p.body.play("Idle", 0.2)
		if not won and head >= 1.0:
			p.body.play_once("Knockdown", 0.1)
		if is_instance_valid(foe):
			foe.queue_free()
		if msg != "":
			tavern.hud.toast(msg, "")
		tavern._contest_over(won, who)
		queue_free()
