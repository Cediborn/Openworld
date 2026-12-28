class_name TouchControls
extends Control
## Landscape phone controls, hidden on PC: a stick on the left, drag the right
## side to look, and cut-stone buttons in one arc round the right thumb.
##
## What you can do changes with what you are doing, so the buttons follow the
## player's mode (`mode()`): each mode lists its buttons in MODES, and only the
## buttons on screen answer a touch. A place keeps its meaning from mode to mode:
## the big button strikes, the one above it gets you out of the way, the one at
## its upper left guards. Design notes: design/ux/controls.md.

var player: Player
## Called when the pause button is tapped.
var on_pause: Callable
## Called when the journal button is tapped.
var on_journal: Callable

## Places, in units of 1/720 of the screen's height from the bottom right corner
## (y < 0) or the top right (y > 0): centre x, y and width.
const PLACES := {
	"main": [-176, -150, 112], "left": [-291, -126, 82], "guard": [-254, -237, 82], "evade": [-148, -264, 82], "upper": [-64, -192, 82], "corner": [-66, -84, 82],
	"tech": [-356, -216, 82], "oath": [-240, -338, 82], "oath_next": [-326, -306, 54],
	"pause": [-44, 44, 60], "journal": [-114, 44, 60], "belt_1": [-44, 116, 60], "belt_2": [-44, 188, 60], "belt_3": [-44, 260, 60],
}
const _TOP := {"pause": ["pause", "pause", ""], "journal": ["journal", "journal", ""]}
const _BELT := {"belt_1": ["potion", "potion", ""], "belt_2": ["gun", "gun", ""], "belt_3": ["whistle", "horse", ""]}
## mode: {place: [action, icon, caption]}. Captions name what is not plain from everyday play.
const MODES := {
	"foot": {"main": ["attack", "sword", ""], "left": ["heavy", "heavy", ""], "guard": ["block", "block", ""], "evade": ["dodge", "dodge", ""],
		"upper": ["jump", "jump", ""], "corner": ["sprint", "sprint", ""]},
	"bow": {"main": ["attack", "bow", "DRAW"], "evade": ["dodge", "dodge", ""], "upper": ["jump", "jump", ""], "corner": ["sprint", "sprint", ""]},
	"gun": {"main": ["attack", "fire", "FIRE"], "left": ["reload", "reload", "LOAD"], "evade": ["dodge", "dodge", ""], "upper": ["jump", "jump", ""],
		"corner": ["sprint", "sprint", ""]},
	"ring": {"main": ["attack", "fist", "LIGHT"], "left": ["heavy", "fist_heavy", "HEAVY"], "guard": ["block", "block", "BLOCK"], "evade": ["dodge", "slip", "DODGE"],
		"upper": ["kick", "kick", "KICK"]},
	"ride": {"upper": ["jump", "jump", "JUMP"], "corner": ["sprint", "horse", "GALLOP"]},
	"swim": {"evade": ["dodge", "dive", "DIVE"], "upper": ["jump", "surface", "UP"], "corner": ["sprint", "sprint", "FAST"]},
	"climb": {"evade": ["dodge", "hand", "LET GO"], "upper": ["jump", "jump", "LEAP"]},
	"seat": {"upper": ["jump", "jump", "STAND"]},
	"task": {}, "still": {},
}
## Which modes also show the journal, and the belt (potion, shotgun, whistle).
const WITH_JOURNAL := ["foot", "gun", "bow", "ride", "swim", "climb", "seat"]
const WITH_BELT := {"foot": 3, "gun": 3, "bow": 3, "ride": 1, "swim": 1, "climb": 1}
## Where a learned technique (data/skills.json) has its own button.
const WITH_TECH := ["foot", "bow"]
const TECH_ICONS := ["bash", "quake", "crescent", "flash", "arrow", "snare", "rising"]
## Where the powers of the First Oath have theirs (OathPowers), with a small one beside it to change power.
const WITH_OATH := ["foot", "bow", "gun"]
const OATH_ICONS := ["oath_guard", "oath_bind", "oath_edict", "oath_step", "oath_counter", "oath_judgement", "oath_touch", "oath_avarice", "oath_dominion", "oath_kin", "oath_drain", "oath_ancestors", "oath_next"]
## Icons for what a boat, a fishing line or a contest asks for (Player.touch_labels).
const TASK_ICONS := {"FISH": "rod", "STRIKE": "hook", "REEL": "reel", "DRINK": "mug", "DRAW": "bow", "PUSH": "push", "PUSH!": "push", "GET OUT": "out", "ROW HARD": "oar"}

const STICK_R := 78.0
const STICK_AT := Vector2(156, -156)
## Fingers are wider than the pictures: every button answers a little outside its rim.
const REACH := 1.16
const FADE := 0.16

## Set from outside: are we between the bouts of a tournament (no buttons fit then)?
var between_bouts: Callable
## Called with (unit, left inset, right inset) when the screen or layout changes, so the HUD can make room.
var on_layout: Callable

var stick_touch := -1
var look_touch := -1
var stick_center := Vector2.ZERO
var stick_pos := Vector2.ZERO
var sprint_on := false
## Buttons on screen now: place -> {action, icon, caption, rect, shown (0..1), press (0..1)}.
var buttons := {}
## Buttons on their way out (a mode changed): drawn, but they answer nothing.
var leaving: Array = []
## Fingers on buttons: touch index -> action.
var held := {}
var _mode := ""
var _laid := Vector4.ZERO
var _tex := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for m in MODES.values() + [_TOP, _BELT]:
		for b in m.values():
			_load(b[1])
	for i in TASK_ICONS.values() + TECH_ICONS + OATH_ICONS + ["cancel", "button_dark", "button_dark_lit", "button_pale", "button_pale_lit"]:
		_load(i)


func _load(n: String) -> void:
	var dir := "res://assets/ui/touch/"
	_tex[n] = load(dir + n + (".png" if n.begins_with("button") else ".svg"))


# ---------- Modes ----------

## What the player is doing, as far as the buttons are concerned.
func mode() -> String:
	if player == null or player.dead or player.in_conversation:
		return "still"
	if not player.brawl.is_empty():
		return "ring"
	if between_bouts.is_valid() and between_bouts.call():
		return "still"
	if player.climbing:
		return "climb"
	if player.controller != null:
		return "task"
	if player.horse != null or not player.mount_anim.is_empty():
		return "ride"
	if player.swim_state != "dry":
		return "swim"
	if player.seat:
		return "seat"
	if not player.touch_labels.is_empty():
		return "task"
	if player.gun and player.gun.drawn:
		return "bow" if player.gun is Bow else "gun"
	return "foot"


## The buttons a mode shows: place -> [action, icon, caption].
func _wanted(m: String) -> Dictionary:
	var out: Dictionary = MODES[m].duplicate()
	if m == "task":
		for e in [["main", "attack"], ["evade", "dodge"], ["corner", "sprint"]]:
			var cap := str(player.touch_labels.get(e[1], ""))
			if cap != "":
				out[e[0]] = [e[1], TASK_ICONS.get(cap, "cancel" if e[1] == "dodge" else "push"), cap]
	out["pause"] = _TOP.pause
	if m in WITH_JOURNAL:
		out["journal"] = _TOP.journal
	for i in int(WITH_BELT.get(m, 0)):
		var place := "belt_%d" % (i + 1)
		if _BELT[place][0] != "gun":
			out[place] = _BELT[place]
		elif player.guns.any(func(g: Firearm) -> bool: return g.owned()):
			out[place] = ["gun", "bow" if _next_is_bow() else "gun", ""]
	if m in WITH_TECH and player.technique != "":
		out["tech"] = ["technique", Skills.technique(player.technique).get("icon", "heavy"), ""]
	if m in WITH_OATH and player.oath and player.oath.current != "":
		out["oath"] = ["oath", Skills.power(player.oath.current).icon, ""]
		if player.oath.known.size() > 1:
			out["oath_next"] = ["oath_next", "oath_next", ""]
	return out


## Would the gun button bring out the bow (its picture says so)?
func _next_is_bow() -> bool:
	return player.bow != null and (player.gun if player.gun.drawn else player.at_hand()) == player.bow


func _sync() -> void:
	var m := mode()
	if m != _mode:
		# A finger still down belongs to what you were doing: nothing is carried over.
		_release_all()
		if m == "ring" or _mode == "ring":
			_set_sprint(false)
		_mode = m
	var want := _wanted(m)
	for place in buttons.keys():
		var b: Dictionary = buttons[place]
		if not want.has(place) or want[place][0] != b.action or want[place][1] != b.icon:
			leaving.append(b)
			buttons.erase(place)
	for place in want:
		var w: Array = want[place]
		if buttons.has(place):
			buttons[place].caption = w[2]
		else:
			buttons[place] = {"action": w[0], "icon": w[1], "caption": w[2], "shown": 1.0 if UiTheme.reduced_motion else 0.0, "press": 0.0, "place": place}
	_layout()


func _process(delta: float) -> void:
	_sync()
	var step := delta / FADE
	for b in buttons.values():
		b.shown = move_toward(b.shown, 1.0, step)
		b.press = 1.0 if b.action in held.values() else move_toward(b.press, 0.0, step)
	for b in leaving:
		b.shown = 0.0 if UiTheme.reduced_motion else move_toward(b.shown, 0.0, step * 1.4)
	leaving = leaving.filter(func(b: Dictionary) -> bool: return b.shown > 0.0)
	queue_redraw()


# ---------- Layout ----------

func _unit() -> float:
	return get_viewport_rect().size.y / 720.0


func _layout() -> void:
	var s := get_viewport_rect().size
	var u := _unit()
	# Keep buttons clear of a camera cutout or rounded corners (landscape: left/right).
	var ins := _safe_inset(s)
	if stick_touch == -1:
		stick_center = Vector2(ins.x, s.y) + STICK_AT * u
	for b in buttons.values() + leaving:
		var p: Array = PLACES[b.place]
		var c := Vector2(s.x - ins.y + p[0] * u, p[1] * u + (s.y if p[1] < 0 else 0.0))
		b.rect = Rect2(c - Vector2.ONE * p[2] * u * 0.5, Vector2.ONE * p[2] * u)
	var now := Vector4(u, ins.x, ins.y, s.x)
	if now != _laid and on_layout.is_valid():
		on_layout.call(u, ins.x, ins.y)
	_laid = now


## Left and right insets of the phone's safe area, in viewport units.
func _safe_inset(s: Vector2) -> Vector2:
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	# The safe area is the screen's, so it only lines up with a full-screen phone window.
	if not OS.has_feature("mobile") or win.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	var k := s.x / win.x
	return Vector2(maxf(0.0, safe.position.x) * k, maxf(0.0, win.x - safe.end.x) * k)


## The button under a finger: the nearest whose rim (and a little more) it is on.
func button_at(p: Vector2) -> Dictionary:
	var best := {}
	var near := INF
	for b in buttons.values():
		var d: float = p.distance_to(b.rect.get_center()) / (b.rect.size.x * 0.5)
		if d < REACH and d < near:
			near = d
			best = b
	return best


# ---------- Touches ----------

func _input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventScreenTouch:
		_sync()
		if event.pressed:
			var b := button_at(event.position)
			if not b.is_empty():
				held[event.index] = b.action
				b.press = 1.0
				_press(b.action)
			elif _mode == "still":
				pass
			elif event.position.x < get_viewport_rect().size.x * 0.4 and stick_touch == -1:
				stick_touch = event.index
				# On the ring the stick stays put; elsewhere it comes to your thumb.
				if event.position.distance_to(stick_center) > STICK_R * 1.25 * _unit():
					stick_center = event.position
				_move_stick(event.position)
			elif event.position.x >= get_viewport_rect().size.x * 0.4 and look_touch == -1:
				look_touch = event.index
		else:
			_lift(event.index)
	elif event is InputEventScreenDrag:
		if event.index == stick_touch:
			_move_stick(event.position)
		elif event.index == look_touch:
			player.look_input += event.relative


func _move_stick(at: Vector2) -> void:
	var r := STICK_R * _unit()
	stick_pos = at
	player.move_input = (at - stick_center).limit_length(r) / r


func _press(action: String) -> void:
	match action:
		"attack":
			player.attack_pressed = true
			player.attack_held = true   # reeling in, drawing a bow
		"heavy":
			player.heavy_pressed = true
		"kick":
			player.kick_pressed = true
		"block":
			player.block_held = true
		"dodge":
			player.dodge_pressed = true
		"jump":
			player.jump_pressed = true
		"sprint":
			_set_sprint(not sprint_on)
		"reload":
			player.reload_pressed = true
		"potion":
			player.potion_pressed = true
		"gun":
			player.gun_toggle_pressed = true
		"technique":
			player.technique_pressed = true
		"oath":
			player.oath_pressed = true
		"oath_next":
			player.oath_next_pressed = true
		"whistle":
			player.whistle_pressed = true
		"pause":
			if on_pause.is_valid():
				on_pause.call()
		"journal":
			if on_journal.is_valid():
				on_journal.call()


func _lift(index: int) -> void:
	if index == stick_touch:
		stick_touch = -1
		player.move_input = Vector2.ZERO
	if index == look_touch:
		look_touch = -1
	if held.has(index):
		var action: String = held[index]
		held.erase(index)
		if not action in held.values():
			if action == "block":
				player.block_held = false
			elif action == "attack":
				player.attack_held = false


## Lets go of everything: the mode changed, or the game paused under your thumbs
## (the fingers lift unseen, and you would walk on by yourself).
func _release_all() -> void:
	for i in held.keys():
		_lift(i)


func _set_sprint(on: bool) -> void:
	sprint_on = on
	if player:
		player.sprint_held = on


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE] and player:
		_release_all()
		_lift(stick_touch)
		_lift(look_touch)


# ---------- Drawing ----------

## How a button stands: "" ready, "on" (switched on), "off" (nothing to do right now), "call" (you need it).
func state_of(action: String) -> String:
	match action:
		"sprint":
			return "on" if sprint_on else ""
		"gun":
			return "on" if player.gun and player.gun.drawn else ""
		"potion":
			if _potions() == 0 or player.health >= player.max_health:
				return "off"
			return "call" if player.health < player.max_health * 0.35 else ""
		"reload":
			return "off" if player.gun.shells >= player.gun.capacity() or player.gun.ammo() == 0 else ("call" if player.gun.shells == 0 else "")
		"attack":
			if _mode == "gun" and player.gun.shells + player.gun.ammo() == 0:
				return "off"
			if _mode == "bow" and player.gun.ammo() == 0:
				return "off"
		"technique":
			return "off" if player.tech_cd > 0.0 else ""
		"oath":
			if player.oath.wait() > 0.0:
				return "off"
			return "call" if player.bound_t > 0.0 or player.oath.wanted else ""
	return ""


func _potions() -> int:
	return player.healing_left.call() if player.healing_left.is_valid() else 0


## The number on a button's corner ("" for none).
func badge_of(b: Dictionary) -> String:
	match b.action:
		"potion":
			return str(_potions())
		"attack":
			return str(player.gun.shells) if _mode == "gun" else (str(player.gun.ammo()) if _mode == "bow" else "")
		"reload":
			return str(player.gun.ammo())
	return ""


func _draw() -> void:
	if player == null:
		return
	var u := _unit()
	if _mode != "still":
		_draw_stick(u)
	for b in leaving + buttons.values():
		if b.has("rect"):
			_draw_button(b, u)


func _draw_stick(u: float) -> void:
	var r := STICK_R * u
	var on := stick_touch != -1
	draw_circle(stick_center, r, Color(Brand.BASALT, 0.34 if on else 0.22))
	draw_arc(stick_center, r, 0, TAU, 56, Color(UiTheme.CREAM, 0.6 if on else 0.4), 2.0 * u, true)
	for i in 4:   # the heart's four points, so north is never in doubt
		var d := Vector2.from_angle(i * PI / 2)
		draw_line(stick_center + d * r * 0.82, stick_center + d * r * 0.94, Color(UiTheme.CREAM, 0.55), 2.0 * u, true)
	var knob := stick_center
	if on:
		knob += (stick_pos - stick_center).limit_length(r)
	draw_circle(knob, 33 * u, Color(0, 0, 0, 0.25))
	draw_circle(knob, 30 * u, Color(UiTheme.CREAM, 0.92 if on else 0.7))
	draw_colored_polygon(PackedVector2Array([knob + Vector2(0, -13) * u, knob + Vector2(7, 0) * u, knob + Vector2(0, 13) * u, knob + Vector2(-7, 0) * u]),
		Color(Brand.EMBER, 0.95) if on else Color(Brand.BASALT, 0.55))


func _draw_button(b: Dictionary, u: float) -> void:
	if not _tex.has(b.icon):      # (one that nobody named above: late is better than no buttons at all)
		_load(b.icon)
	var st := state_of(b.action)
	var big: bool = b.place == "main"
	var k: float = (0.86 + 0.14 * b.shown) * (1.0 - 0.07 * b.press)
	var rect: Rect2 = b.rect
	var c := rect.get_center()
	# The picture has a soft shadow round it: the stone itself is 92% of it.
	var size := rect.size * k / 0.92
	var a: float = b.shown * (0.5 if st == "off" else 1.0)
	var lit: float = maxf(b.press, 1.0 if st == "on" else 0.0)
	if st == "call" and not UiTheme.reduced_motion:
		lit = maxf(lit, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))
	elif st == "call":
		lit = 1.0
	var base := "button_pale" if big else "button_dark"
	var r := Rect2(c - size * 0.5, size)
	draw_texture_rect(_tex[base], r, false, Color(1, 1, 1, a))
	if lit > 0.0:
		draw_texture_rect(_tex[base + "_lit"], r, false, Color(1, 1, 1, a * lit))
	var icon_size := rect.size * k * (0.5 if b.caption == "" else 0.44)
	var up := Vector2(0, 0.0 if b.caption == "" else -rect.size.y * 0.09)
	draw_texture_rect(_tex[b.icon], Rect2(c + up - icon_size * 0.5, icon_size), false, Color(UiTheme.CREAM, a))
	if b.caption != "":
		_text(c + Vector2(0, rect.size.y * 0.33), b.caption, 15.0 if big else 12.5, u, a)
	var wait: float = player.tech_cd if b.action == "technique" else (player.oath.wait() if b.action == "oath" else 0.0)
	if wait > 0.0:
		# What is left of the wait: a shade that drains round the clock, and the seconds.
		var full: float = maxf(1.0, float(Skills.technique(player.technique).get("cooldown", 10.0)) * player.perk("cooldown")) if b.action == "technique" else player.oath.whole_wait()
		var f := clampf(wait / full, 0.0, 1.0)
		var pie := PackedVector2Array([c])
		for i in 25:
			pie.append(c + Vector2.from_angle(-PI / 2 - TAU * f * i / 24.0) * rect.size.x * 0.46)
		if f > 0.01:
			draw_colored_polygon(pie, Color(0, 0, 0, 0.5 * b.shown))
		_text(c + Vector2(0, 9.0 * u), str(ceili(wait)), 26.0, u, b.shown)
	elif b.action == "attack" and _mode == "bow" and (player.gun as Bow).draw_t > 0.0:
		draw_arc(c, rect.size.x * 0.47, -PI / 2, -PI / 2 + TAU * (player.gun as Bow).draw_t, 40, UiTheme.GOLD_BRIGHT, 5.0 * u, true)
	var n := badge_of(b)
	if n != "":
		var at := c + rect.size * Vector2(0.34, -0.34)
		draw_circle(at, 11.5 * u, Color(Brand.BASALT, 0.95 * b.shown))
		draw_arc(at, 11.5 * u, 0, TAU, 24, Color(UiTheme.GOLD, b.shown), 1.5 * u, true)
		_text(at + Vector2(0, 5.0 * u), n, 14.0, u, b.shown)


func _text(at: Vector2, text: String, size: float, u: float, a: float) -> void:
	var font := UiTheme.bold_font()
	var px := int(size * u)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w * 0.5, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(4 * u), Color(0, 0, 0, 0.75 * a))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(UiTheme.CREAM, a))
