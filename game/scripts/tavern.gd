class_name Tavern
extends Node
## The Brickton tavern beyond food and drink: Rowan's rumours point to hidden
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
			if d.get("hidden", false) and not features.discovered.get(d.id, false) and not state.has_flag("rumour:" + d.id):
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
		return {"lines": ["The contest? That's for regulars, friend. Drink here a while, help folk out, and we'll see."]}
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
		lane.color = Color(0.1, 0.08, 0.06, 0.75)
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
				tavern.hud.toast("You slosh it everywhere.", "")
		# The regular drinks at their own pace, slower with each mug.
		foe_t += delta
		if foe_t >= float(who.pace) * (1.0 + foe_mugs * float(who.slow) * 0.3):
			foe_t = 0.0
			foe_mugs += 1
			foe.play_once("Drink", 0.1)
		bar.value = head
		info.text = "You %d / %d   ·   %s %d / %d" % [mugs, CONTEST.mugs, who.name, foe_mugs, CONTEST.mugs]
		if p.dodge_pressed:
			_end(false, "You push the mug away.")
		elif head >= 1.0:
			_end(false, "The floor comes up to meet you.")
		elif mugs >= CONTEST.mugs:
			_end(true, "")
		elif foe_mugs >= CONTEST.mugs:
			_end(false, "%s slams down the last mug first." % who.name)

	func _end(won: bool, msg: String) -> void:
		_done = true
		var p := tavern.player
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
