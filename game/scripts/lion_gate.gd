class_name LionGate
extends Node3D
## The court in front of the temple above Tsukimi, and the two old lions who keep it: First and Last (StoneLion).
##
## They have a rule: one at a time, face to face, and the other waits. Keep to it and First tests you
## fairly, until he has seen enough. Strike the one who waits and both come. Then Last, who has the blight in
## him, breaks the rule himself; and First gets up and fights beside you to save his brother.
##
## Numbers: data/stone_lions.json. What has happened here is kept in RegionStore, realm eastern_isles, under "gate.";
## the lions are only there while you are near (group "streamed", see RegionStreamer). ActTwo says when they wake.

static var instance: LionGate

## The rule has been broken ("you" or "last"), and it is over.
signal turned(how: String)
signal over

const REALM := "eastern_isles"
const FILES := ["res://assets/creatures/StoneLionFirst.glb", "res://assets/creatures/StoneLionFirst_glow.png", "res://assets/creatures/StoneLionLast.glb", "res://assets/creatures/StoneLionLast_glow.png"]
const GOLD := Color(1.0, 0.72, 0.3)

var world: Node
var data: WorldData
var player: Player
var state: GameState
var hud: Hud
var village: Tsukimi
var first: StoneLion
var last: StoneLion
## still (two statues), greet, duel, both (you broke the rule), broken (Last did), side (First is with you), won, peace.
var phase := "still"
var pt := 0.0
## The story has got as far as this (ActTwo).
var awake := false
var middle := Vector3.ZERO
var _here: Node3D
var _solid := {}              # which -> the statue's collider
var _away := 0.0              # how long you have been out of the court
var _quiet := 0.0             # not again just yet
var _hits := 0                # First's blows on his brother since he last had him by the neck
var _told := {}
var _epoch := -1
var _busy := false


func _enter_tree() -> void:
	instance = self
	add_to_group("streamed")


func _exit_tree() -> void:
	if instance == self:
		instance = null


func get_v(key: String, fallback: Variant) -> Variant:
	return RegionStore.fetch(REALM, "gate." + key, fallback)


func set_v(key: String, value: Variant) -> void:
	RegionStore.put(REALM, "gate." + key, value)


## Is Last himself again, in this save?
static func is_free() -> bool:
	return bool(RegionStore.fetch(REALM, "gate.free", false))


func setup(w: Node, t: Tsukimi) -> void:
	world = w
	data = w.data
	player = w.player
	state = w.state
	hud = w.hud
	village = t
	middle = t.spot("court")
	player.died.connect(_fallen)
	_epoch = RegionStore.epoch


# ---------- Streaming (RegionStreamer) ----------

func stream_center() -> Vector3:
	return middle


func stream_radius() -> float:
	return 150.0


func is_streamed_in() -> bool:
	return _here != null


func stream_in() -> void:
	if _here or _busy:
		return
	_busy = true
	var held := []
	for p: String in FILES:
		Preloader.request(p)
		await Preloader.wait_for(get_tree(), p)
		held.append(Preloader.fetch(p))
		if not is_inside_tree():
			return
	_busy = false
	_here = Node3D.new()
	add_child(_here)
	first = _bring("first")
	last = _bring("last")
	first.low.connect(_first_low)
	first.struck.connect(_first_struck)
	last.low.connect(_last_low)
	last.struck.connect(_last_struck)
	first.attack_landed.connect(func(hit: bool, _an: String) -> void:
		if hit and phase == "side":
			_hits += 1)
	_set_still()
	if get_v("due", false):
		_reward()


func stream_out() -> void:
	if _here == null:
		return
	_here.queue_free()
	_here = null
	first = null
	last = null
	_solid.clear()
	phase = "still"


func _bring(which: String) -> StoneLion:
	var l := StoneLion.new()
	_here.add_child(l)
	l.height_at = func(x: float, z: float) -> float: return data.height(x, z)
	var yaw := village.global_rotation.y
	l.setup_lion(which, player, village.spot(which), yaw + PI)
	l.centre = middle
	l.yaw0 = yaw
	l.global_position = l.plinth
	l.rotation.y = l.plinth_yaw
	l.noise.connect(_on_noise)
	l.paw.connect(_on_paw)
	l.remove_from_group("bosses")
	# A statue is something to walk into.
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 2.6, 2.6)
	cs.shape = box
	cs.position.y = 1.3
	b.add_child(cs)
	_here.add_child(b)
	b.global_position = l.plinth
	b.rotation.y = l.plinth_yaw
	_solid[which] = cs
	return l


func _set_still() -> void:
	phase = "still"
	pt = 0.0
	_away = 0.0
	_hits = 0
	var free := is_free()
	for l: StoneLion in [first, last]:
		l.health = l.max_health
		l.set_floor(0.0)
		l.friendly = false
		l.fair = false
		l.to_stone()
		l.remove_from_group("bosses")
		_solid[l.who].disabled = false
		l.gold_to = 0.42 if free else (0.12 if awake else 0.0)
		l.gold = l.gold_to
		l.violet_to = 0.0 if free or l.who == "first" else 0.35
		l.violet = l.violet_to


func _to(p: String) -> void:
	phase = p
	pt = 0.0


## Whose health stands over the fight.
func _bar(l: StoneLion) -> void:
	for e: StoneLion in [first, last]:
		if e == l and not e.is_in_group("bosses"):
			e.add_to_group("bosses")
			e.engaged = true
		elif e != l:
			e.remove_from_group("bosses")


# ---------- The duel ----------

func _process(delta: float) -> void:
	if _epoch != RegionStore.epoch:
		_epoch = RegionStore.epoch
		_told.clear()
		stream_out()
		return
	if _here == null or first == null:
		return
	pt += delta
	_quiet = maxf(0.0, _quiet - delta)
	if phase == "lesson":
		return
	match phase:
		"still":
			if awake and not is_free() and _quiet <= 0.0 and _in_court(-3.0) and player.horse == null and not player.in_conversation and not player.dead:
				_wake()
		"greet":
			if first.mode == "bow" and first.mt > 1.9:
				_to("duel")
				first.fair = true
				first.set_floor(first.max_health * float(StoneLion.data().yields))
				first.fight(player)
				_bar(first)
		"duel", "both":
			_keep_to_it(delta)
		"broken":
			_keep_to_it(delta)
			var cfg: Dictionary = StoneLion.data().phase2
			if phase == "broken" and last.mode != "leap" and (pt > float(cfg.first_after) or last.fraction() < 0.80 or player.health < player.max_health * 0.45):
				_stand_by_you()
		"side":
			_keep_to_it(delta)
			if phase == "side":
				_brothers()


## Down from his stone, a bow, and he waits for you to be ready.
func _wake() -> void:
	_to("greet")
	_solid.first.disabled = true
	for l: StoneLion in [first, last]:
		l.gold_to = 0.55
	last.violet_to = 0.35
	var to_you := (player.global_position - middle) * Vector3(1, 0, 1)
	if to_you.length() < 1.0:
		to_you = village.global_transform.basis.z
	var at := first.inside(player.global_position + (middle - player.global_position).limit_length(1.0) * 8.0)
	if at.distance_to(player.global_position) < 5.0:
		at = first.inside(middle - to_you.normalized() * 3.0)
	at.y = middle.y
	var way := player.global_position - at
	first.spring(at, atan2(-way.x, -way.z), "bow", 1.0)
	last.wait_there()
	_tell("bow", "First comes down from his stone and bows. One at a time, face to face; the other waits.")


## Gone from the court for long enough: he goes back to his stone, and it can begin again.
func _keep_to_it(delta: float) -> void:
	_away = _away + delta if not _in_court(6.0) else 0.0
	if _away > 5.0 and not player.dead:
		_quiet = 6.0
		if phase in ["duel", "both", "greet"]:
			hud.toast("First goes back to his stone. He has waited longer than this.", "quest")
		else:
			hud.toast("Behind you, stone runs against stone.", "quest")
		_home()


func _in_court(more: float) -> bool:
	var l := (player.global_position - middle).rotated(Vector3.UP, -village.global_rotation.y)
	return absf(l.x) < 19.0 + more and absf(l.z) < 13.0 + more and absf(l.y) < 6.0


func _home() -> void:
	_to("won")      # (nothing counts until they stand where they belong)
	for l: StoneLion in [first, last]:
		l.fair = false
		l.friendly = true
		l.remove_from_group("bosses")
		if l.mode in ["statue", "wait"]:
			l.to_stone()
		else:
			l.spring(l.plinth, l.plinth_yaw, "statue", 1.1)
	var here := _here
	await get_tree().create_timer(2.4, false).timeout
	if is_instance_valid(here) and here == _here:
		_set_still()


func _first_struck(amount: float, how: String) -> void:
	if how == "behind" and phase == "duel":
		_tell("behind", "Not from behind. He doesn't count that one.")
	elif amount > 0.0 and phase == "duel" and first.fraction() < 0.75:
		_tell("fair", "He puts his head down a little, the way a swordmaster nods.")


## Somebody has struck the one who was waiting.
func _last_struck(_amount: float, was: String) -> void:
	if was != "wait" or phase not in ["duel", "greet"]:
		return
	_to("both")
	first.fair = false
	if first.mode == "bow":
		first.set_floor(first.max_health * float(StoneLion.data().yields))
		first.fight(player)
		_bar(first)
	hud.toast("You struck the one who was waiting. Now they both come.", "bad")
	turned.emit("you")
	last.set_floor(last.max_health * 0.75)      # (it is not his turn yet, whatever you do to him)
	_last_comes()


func _last_comes() -> void:
	_solid.last.disabled = true
	last.violet_to = 1.0
	var at := last.inside(player.global_position + (last.global_position - player.global_position).normalized() * 3.0)
	at.y = middle.y
	var way := player.global_position - at
	last.prey = player
	last.spring(at, atan2(-way.x, -way.z), "stalk", 0.9)


## First has seen what he wanted to see.
func _first_low() -> void:
	if phase not in ["duel", "both"]:
		return
	var alone := phase == "duel"
	_to("broken")
	first.fair = false
	first.friendly = true
	first.gold_to = 0.9
	first.give_in()
	first.remove_from_group("bosses")
	_say("hart_hum", first.global_position + Vector3.UP * 1.5, 2.0, 0.8)
	hud.toast("First sits down. He has seen enough.", "quest")
	var here := _here
	await get_tree().create_timer(2.0 if alone else 0.6, false).timeout
	if not is_instance_valid(here) or here != _here or phase != "broken":
		return
	last.violet_to = 1.0
	last.set_floor(1.0)
	_say("hart_bellow", last.global_position + Vector3.UP * 2.0, 4.0, 0.72)
	player.shake = maxf(player.shake, 0.4)
	_bar(last)
	if alone:
		_tell("last", "Last does not wait to be asked.")
		turned.emit("last")
		pt = 0.0
		_last_comes()


## He gets up again, and not against you.
func _stand_by_you() -> void:
	_to("side")
	_hits = 0
	first.set_floor(first.health)
	first.gold_to = 1.0
	_say("hart_wake", first.global_position + Vector3.UP * 1.5, 3.0, 0.85)
	if player.fx:
		player.fx.ring(first.global_position + Vector3.UP * 1.2, 3.0, Color(GOLD, 0.7))
	first.fight(last)
	_tell("side", "First gets up. He won't have this from his own brother.")


## While First is on your side: now and then he gets his brother by the neck, and Last minds both of you.
func _brothers() -> void:
	var cfg: Dictionary = StoneLion.data().phase2
	var apart := first.global_position.distance_to(last.global_position)
	if _hits >= int(cfg.hold_every) and apart < 5.2 and first.mode == "stalk" and last.mode in ["stalk", "attack"]:
		_hits = 0
		var way := last.global_position - first.global_position
		first.rotation.y = atan2(-way.x, -way.z)
		first.hold(float(cfg.hold))
		last.be_held(float(cfg.hold))
		_on_noise("crash", last.global_position)
		_tell("held", "First has him by the neck. Now!")
	if last.mode == "stalk" and last.mt < 0.1:
		last.prey = first if last.rng.randf() < float(cfg.minds_brother) else player


## It has gone out of him.
func _last_low() -> void:
	if phase not in ["broken", "side"]:
		return
	_to("won")
	set_v("free", true)
	set_v("due", true)
	state.set_flag("lions_free")
	state.set_flag("boss:lions")
	for l: StoneLion in [first, last]:
		l.friendly = true
		l.remove_from_group("bosses")
	first.prey = last
	first.wait_there()
	last.lie_down()
	_say("hart_fall", last.global_position, 2.0, 0.9)
	var here := _here
	await get_tree().create_timer(1.5, false).timeout
	if not is_instance_valid(here) or here != _here:
		return
	last.violet_to = 0.0
	_say("crystal_break", last.global_position + Vector3.UP, 4.0)
	if player.fx:
		player.fx.hit(last.global_position + Vector3.UP * 1.4, Vector3.UP, "corrupt", 1.0)
		player.fx.ring(last.global_position + Vector3.UP * 1.2, 4.0, Color(0.65, 0.35, 1.0, 0.8))
	player.shake = maxf(player.shake, 0.4)
	await get_tree().create_timer(2.2, false).timeout
	if not is_instance_valid(here) or here != _here:
		return
	last.gold_to = 0.9
	first.gold_to = 0.9
	last.prey = player
	first.prey = player
	_say("hart_free", middle, 0.0, 0.9)
	last.bow()
	await get_tree().create_timer(1.0, false).timeout
	if not is_instance_valid(here) or here != _here:
		return
	first.bow()
	await get_tree().create_timer(2.6, false).timeout
	if not is_instance_valid(here) or here != _here:
		return
	for l: StoneLion in [first, last]:
		l.spring(l.plinth, l.plinth_yaw, "statue", 1.1)
	await get_tree().create_timer(2.2, false).timeout
	if not is_instance_valid(here) or here != _here:
		return
	_set_still()
	_to("peace")
	_reward()
	over.emit()


func _reward() -> void:
	var cfg := StoneLion.data()
	set_v("due", false)
	if world.features:
		hud.show_banner("First and Last", "The gate is whole again")
	state.add_xp(int(cfg.xp))
	state.add_coins(int(cfg.coins))
	for id in cfg["items"]:
		state.add_item(id, int(cfg["items"][id]))


# ---------- What First has to teach (ActTwo: Phantom Step) ----------

const LATE := ["@kaizen Too late. He tells you when. Watch his shoulders.", "@elara You were still THERE!", "@kaizen Say it as he leaves the ground."]
const WALKED := ["@kaizen That was walking. He means the other thing.", "@kaizen No. Don't get out of the way. Stop being in it."]
const GOOD := ["@elara He went right through you! He went right through where you WERE!", "@kaizen Again. That could have been luck."]

## Down from his stone and up to you, his head low (before the lesson).
func come_to_you() -> void:
	if _here == null or first == null:
		return
	_to("lesson")
	_solid.first.disabled = true
	first.friendly = true
	first.fair = false
	first.gold_to = 1.0
	first.prey = player
	var at := _off_from_you(2.7)
	first.spring(at, _towards_you(at), "bow", 1.0)


## Three times he jumps at the place where you are, and three times you are not there. on: is the scene still going on?
## Answers false if it was broken off.
func lesson(on: Callable) -> bool:
	if _here == null or first == null:
		return false
	var here := _here
	var going := func() -> bool: return on.call() and is_instance_valid(here) and here == _here
	_to("lesson")
	_solid.first.disabled = true
	first.friendly = true
	first.fair = false
	first.gold_to = 0.9
	first.prey = player
	first.spring(_off_from_you(6.5), _towards_you(_off_from_you(6.5)), "wait", 0.9)
	await get_tree().create_timer(2.0, false).timeout
	var good := 0
	var missed := 0
	while good < 3:
		if not going.call():
			_lesson_over()
			return false
		if not _in_court(4.0):
			if not _in_court(26.0):      # you have walked off
				_lesson_over()
				return false
			await get_tree().create_timer(0.5, false).timeout
			continue
		var said := [false]
		var heard := func(id: String) -> void:
			if id == "phantom_step":
				said[0] = true
		player.oath.used.connect(heard)
		player.oath.cd["phantom_step"] = 0.0
		if player.oath.current != "phantom_step":      # (you have put something else on the button since)
			Skills.grant(state, "h_step", true)
		player.oath.wanted = true
		var mark := first.inside(player.global_position)
		mark.y = middle.y
		first.spring(mark, _towards_you(first.global_position), "wait", 0.62)
		await get_tree().create_timer(1.12, false).timeout
		player.oath.used.disconnect(heard)
		player.oath.wanted = false
		if not going.call():
			_lesson_over()
			return false
		var away := ((player.global_position - mark) * Vector3(1, 0, 1)).length()
		var words := ""
		if said[0] and away > 1.8:
			good += 1
			if good < 3:
				words = GOOD[good - 1]
		else:
			var pool := WALKED if away > 3.0 and not said[0] else LATE
			words = pool[missed % pool.size()]
			missed += 1
		await get_tree().create_timer(0.5, false).timeout
		if words != "" and ActTwo.instance:
			ActTwo.instance.call_out(words)
		await get_tree().create_timer(1.5, false).timeout
		if good < 3 and going.call():
			var to := _off_from_you(6.5)
			first.spring(to, _towards_you(to), "wait", 0.8)
			await get_tree().create_timer(2.3, false).timeout
	if not going.call():
		_lesson_over()
		return false
	first.bow()
	await get_tree().create_timer(2.2, false).timeout
	_lesson_over()
	return true


func _off_from_you(d: float) -> Vector3:
	var way := (middle - player.global_position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 1.5 else village.global_transform.basis.z * -1.0
	var at := first.inside(player.global_position + way * d)
	at.y = middle.y
	return at


func _towards_you(from: Vector3) -> float:
	var way := player.global_position - from
	return atan2(-way.x, -way.z)


func _lesson_over() -> void:
	player.oath.wanted = false
	if _here == null or first == null or phase != "lesson":
		return
	_to("peace")
	first.spring(first.plinth, first.plinth_yaw, "statue", 1.1)
	var here := _here
	await get_tree().create_timer(2.0, false).timeout
	if is_instance_valid(here) and here == _here and phase == "peace":
		_solid.first.disabled = false


## You fell here. They stand on their stones again when you come back, as if nothing had been.
func _fallen() -> void:
	if _here and phase not in ["still", "peace"]:
		if phase == "won" and is_free():
			stream_out()      # (that was over already: what is owed comes when you are back)
			return
		_quiet = 8.0
		_set_still()


## Said once in an adventure.
func _tell(what: String, words: String) -> void:
	if _told.has(what):
		return
	_told[what] = true
	hud.toast(words, "quest")


# ---------- What is heard and felt ----------

const VOICES := {"clang": ["block", -4.0, 0.8], "crack": ["crystal_chip", -1.0, 0.8], "crash": ["hart_fall", 4.0, 0.95], "grind": ["stone_set", 0.0, 0.85], "swing": ["hart_swing", 0.0, 1.05],
	"word": ["hart_bellow", 5.0, 0.78], "hush": ["hart_snort", 6.0, 0.55], "tell_paw": ["hart_creak", -2.0, 1.1], "tell_bite": ["hart_creak", -1.0, 0.95], "tell_slam": ["hart_creak", 1.0, 0.8],
	"tell_pounce": ["hart_snort", 1.0, 0.8], "tell_word": ["hart_wake", 0.0, 0.9], "tell_hush": ["hart_wake", 0.0, 0.7]}

func _on_noise(kind: String, at: Vector3) -> void:
	if VOICES.has(kind):
		var v: Array = VOICES[kind]
		_say(v[0], at + Vector3.UP * 1.4, v[1], v[2] * randf_range(0.95, 1.05))
	if kind == "crash":
		_dust(at, 18, 2.2)


func _on_paw(at: Vector3, hard: float) -> void:
	_say("hart_step", at, lerpf(-10.0, 2.0, hard), randf_range(0.95, 1.12))
	if hard > 0.5:
		_dust(at, 12, 1.8)


func _say(sound: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	if world.audio:
		world.audio.play_at(sound, at, db, pitch, 90.0)


func _dust(at: Vector3, n: int, r: float) -> void:
	if player.fx and at.distance_to(player.global_position) < 60.0:
		player.fx.hit(at + Vector3.UP * 0.2, Vector3.UP, "stone", clampf(r * n / 40.0, 0.4, 1.0))
