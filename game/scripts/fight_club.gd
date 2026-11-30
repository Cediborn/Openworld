class_name FightClub
extends Node3D
## The Pit: an underground fight club inside the Vermilion Keep's guard hall
## (data/fight_club.json). A dirt ring behind a wooden barrier, braziers,
## benches and a standing crowd (villagers in "cheer" mode, data/npcs.json),
## a registration desk where Master Gao (role "fight_master", see Services)
## takes your entry, a board with your record, and fighters waiting their turn.
##
## Matches: talk to Gao, pick the next fighter on the ladder (or a grudge
## rematch once you have a name), pay the entry, optionally bet on yourself.
## The ring gates lock, you fight with fists and feet (Player brawl mode)
## against a Brawler, the crowd reacts to every exchange, and the match ends
## at a knockout. Wins pay the purse (and your bet), raise your Pit
## reputation and unlock the next fighter; beating some fighters gives
## unique rewards. Losing costs the entry and a little reputation, and you
## are patched up at a fraction of your health. Everything is kept in
## GameState.flags["fight_club"].
##
## Local space (the room's): floor at y 0, the door at +z.

const RING_HALF := 3.4
static var instance: FightClub
## True while a match is on (spectators cheer, see Villager "cheer").
static var match_on := false

var rules: Dictionary = {}
var ring_c := Vector3(1.5, 0, -0.8)
var player: Player
var state: GameState
var hud: Hud
var sfx: Callable = Callable()
var opponent: Brawler
var fighter: Dictionary = {}
var _bet := 0
var _purse_mult := 1.0
var _rematch := false
var _gates: Array[CollisionShape3D] = []
var _lights: Array[OmniLight3D] = []
var board: Label3D
var _bar_layer: CanvasLayer
var _bar: ProgressBar
var _bar_name: Label
var _ending := false
signal match_ended(won: bool)


## Builds the ring and its fittings in a room w x d (inner size).
func setup(w: float, d: float) -> void:
	instance = self
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/fight_club.json"))
	var wood := Structures.wood(Color(0.45, 0.3, 0.18))
	var dark := Structures.wood(Color(0.25, 0.16, 0.1))
	var iron := Structures.plain(Color(0.16, 0.15, 0.14), 0.45, 0.8)
	var c := ring_c
	var h := RING_HALF
	# Packed dirt and sawdust in the ring.
	Structures.box(self, Vector3(h * 2.0, 0.06, h * 2.0), c + Vector3(0, 0.03, 0), Structures.tex_mat("dirt_floor", Color(1.0, 0.86, 0.66), 0.4))
	# Wooden barrier: posts, two rails, gaps on the west (your corner) and east sides.
	for side in 4:
		var n := Vector3([-1, 1, 0, 0][side], 0, [0, 0, -1, 1][side])
		var along := Vector3(n.z, 0, n.x)
		var mid := c + n * h
		var gate := side < 2
		for seg in ([[-h, -0.8], [0.8, h]] if gate else [[-h, h]]):
			var a: float = seg[0]
			var b: float = seg[1]
			var centre := mid + along * (a + b) * 0.5
			var len := b - a
			var rot := Vector3(0, atan2(along.x, along.z) - PI * 0.5, 0)
			for y in [0.55, 1.1]:
				Structures.box(self, Vector3(len, 0.12, 0.12), centre + Vector3(0, y, 0), wood, rot)
			Structures.collider(self, Vector3(len, 1.6, 0.25), centre + Vector3(0, 0.8, 0), rot)
		if gate:
			var g := Structures.collider(self, Vector3(1.6, 1.6, 0.25), mid + Vector3(0, 0.8, 0), Vector3(0, atan2(along.x, along.z) - PI * 0.5, 0))
			var shape: CollisionShape3D = g.get_child(0)
			shape.disabled = true
			_gates.append(shape)
	for sx in [-1.0, -0.24, 0.24, 1.0]:
		for sz in [-1.0, 1.0]:
			Structures.cyl(self, 0.09, 0.11, 1.4, c + Vector3(sx * h, 0.7, sz * h), dark)
			Structures.cyl(self, 0.09, 0.11, 1.4, c + Vector3(sz * h, 0.7, sx * h), dark)
	# Corner cloths: red for you (west), black for the house (east).
	Structures.box(self, Vector3(0.3, 1.0, 0.3), c + Vector3(-h, 0.9, -h), Structures.plain(Color(0.65, 0.08, 0.06)))
	Structures.box(self, Vector3(0.3, 1.0, 0.3), c + Vector3(h, 0.9, h), Structures.plain(Color(0.08, 0.08, 0.09)))
	# Braziers at the corners (two lights only).
	for k in 4:
		var p := c + Vector3((h + 1.0) * (1 if k % 2 == 0 else -1), 0, (h + 1.0) * (1 if k < 2 else -1))
		Structures.cyl(self, 0.06, 0.12, 1.0, p + Vector3(0, 0.5, 0), iron)
		Structures.cyl(self, 0.38, 0.22, 0.3, p + Vector3(0, 1.1, 0), iron)
		Structures.sphere(self, 0.26, p + Vector3(0, 1.28, 0), Structures.glow_mat(Color(1.0, 0.5, 0.18), 4.0), Vector3(1, 0.7, 1))
		if k % 3 == 0:
			var l := Structures.flame_light(self, p + Vector3(0, 1.8, 0), Color(1.0, 0.6, 0.3), 1.6, 9.0)
			_lights.append(l)
	# Benches along the east wall for the seated crowd.
	for z in [-3.0, 0.0, 3.0]:
		Furniture.pew(self, Vector3(w * 0.5 - 1.0, 0, z), -PI * 0.5, 2.6, wood)
	# Registration desk by the door, with the ledger and a coin box.
	var desk := Vector3(-w * 0.5 + 3.2, 0, d * 0.5 - 1.6)
	Structures.box(self, Vector3(2.2, 0.95, 0.7), desk + Vector3(0, 0.47, 0), dark, Vector3.ZERO, true)
	Structures.box(self, Vector3(0.5, 0.05, 0.35), desk + Vector3(-0.4, 0.98, 0), Structures.plain(Color(0.85, 0.8, 0.65)))
	Structures.box(self, Vector3(0.35, 0.22, 0.25), desk + Vector3(0.5, 1.06, 0), Structures.plain(Color(0.55, 0.12, 0.08)))
	# Waiting fighters' bench along the back wall.
	Furniture.pew(self, Vector3(-w * 0.5 + 3.0, 0, -d * 0.5 + 0.6), 0.0, 3.0, dark)
	# Banners, the sign over the ring and the record board.
	for x in [-6.0, -2.0, 5.0, 9.0]:
		Furniture.banner(self, Vector3(x, 3.0, -d * 0.5 + 0.06), Color(0.62, 0.1, 0.07) if int(x) % 2 == 0 else Color(0.1, 0.1, 0.11))
	var sign := Structures.label(self, "THE PIT", c + Vector3(0, 3.9, -h), 128, Color(0.95, 0.75, 0.35))
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	board = Structures.label(self, "", Vector3(-w * 0.5 + 0.08, 2.2, -0.6), 40, Color(0.95, 0.9, 0.8))
	board.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	board.rotation.y = PI * 0.5
	Structures.box(self, Vector3(0.06, 1.8, 2.6), Vector3(-w * 0.5 + 0.03, 2.2, -0.6), dark)
	# Outside, over the door: the only hint of what goes on in here.
	var outside := Structures.label(self, "THE PIT\nfights nightly · ask for Master Gao", Vector3(0, 3.7, d * 0.5 + 2.2), 56, Color(0.95, 0.8, 0.45))
	outside.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_update_board()


## Player, inventory, HUD and sounds (Expansion.wire).
func wire(p: Player, st: GameState, h: Hud, play_sfx: Callable) -> void:
	player = p
	state = st
	hud = h
	sfx = play_sfx
	_update_board()


func set_night(amount: float) -> void:
	for l in _lights:
		l.visible = amount > 0.2 or (player != null and player.global_position.distance_to(global_position) < 30.0)


# ---------- Record ----------

## {"wins", "losses", "rep", "beaten": [ids]} from the save.
func record() -> Dictionary:
	if state == null:
		return {"wins": 0, "losses": 0, "rep": 0, "beaten": []}
	var r: Dictionary = state.flags.get("fight_club", {})
	for k in ["wins", "losses", "rep"]:
		if not r.has(k):
			r[k] = 0
	if not r.has("beaten"):
		r["beaten"] = []
	state.flags["fight_club"] = r
	return r


## The next fighter on the ladder, or {} when you have beaten them all.
func next_fighter() -> Dictionary:
	var beaten: Array = record().beaten
	for f: Dictionary in rules.fighters:
		if not f.id in beaten:
			return f
	return {}


func _update_board() -> void:
	if board == null:
		return
	var r := record()
	var nx := next_fighter()
	board.text = "THE PIT\n\nWins %d   Losses %d\nReputation %d\n\nNext: %s" % [r.wins, r.losses, r.rep, (nx.name if not nx.is_empty() else "you are the champion")]


# ---------- Master Gao ----------

## Conversation with the fight master (Services, role "fight_master").
func menu(_v: Node = null) -> Dictionary:
	if match_on:
		return {"lines": ["Not now, there's a fight on!"]}
	var r := record()
	var lines := ["Welcome to the Pit. Fists and feet only: no blades, no biting. Stay down and it's over.",
		"Your record: %d wins, %d losses. Reputation %d." % [r.wins, r.losses, r.rep]]
	var opts: Array = []
	var acts: Array[Callable] = []
	var nx := next_fighter()
	if not nx.is_empty():
		var need := int(nx.get("rep_needed", 0))
		if r.rep >= need:
			opts.append("Fight %s (%s), purse %d" % [nx.name, nx["class"], int(nx.purse)])
			acts.append(func() -> Dictionary: return _offer(nx, 1.0, false))
		else:
			lines.append("The champion only fights people with a name. Come back with %d reputation." % need)
	else:
		lines.append("Champion of the Pit. They'll be telling this one for years.")
	if r.rep >= int(rules.rematch_rep) and not (r.beaten as Array).is_empty():
		var id: String = r.beaten[randi() % r.beaten.size()]
		var f := fighter_by_id(id)
		opts.append("Grudge match: %s again (double purse)" % f.name)
		acts.append(func() -> Dictionary: return _offer(f, float(rules.rematch_purse_mult), true))
	opts.append("Who fights here?")
	acts.append(func() -> Dictionary: return {"lines": _ladder_lines()})
	opts.append("Not tonight")
	return {"lines": lines, "choices": opts, "on_choice": func(i: int) -> Dictionary:
		return acts[i].call() if i < acts.size() else {}}


func fighter_by_id(id: String) -> Dictionary:
	for f: Dictionary in rules.fighters:
		if f.id == id:
			return f
	return {}


func _ladder_lines() -> Array:
	var out := []
	var beaten: Array = record().beaten
	for f: Dictionary in rules.fighters:
		out.append("%s, %s%s. %s" % [f.name, f["class"], " (beaten)" if f.id in beaten else "", f.intro])
	return out


func _offer(f: Dictionary, mult: float, rematch: bool) -> Dictionary:
	var fee := int(rules.entry_fee)
	var bet := int(rules.bet)
	return {"lines": [f.intro, "Entry is %d coins. Win and the purse is %d. Put %d on yourself and it pays double." % [fee, int(float(f.purse) * mult), bet]],
		"choices": ["Fight", "Fight and bet %d on myself" % bet, "Not yet"],
		"on_choice": func(i: int) -> Dictionary:
			if i > 1:
				return {"lines": ["Suit yourself. The ring's not going anywhere."]}
			var cost := fee + (bet if i == 1 else 0)
			if state and state.coins < cost:
				return {"lines": ["That's %d coins and you've got %d. Come back with the money." % [cost, state.coins]]}
			start_match.call_deferred(f, bet if i == 1 else 0, mult, rematch)
			return {}}


# ---------- A match ----------

func start_match(f: Dictionary, bet := 0, mult := 1.0, rematch := false) -> void:
	if match_on or player == null:
		return
	match_on = true
	_ending = false
	fighter = f.duplicate(true)
	if rematch:
		fighter.hp = float(f.hp) * 1.25
	_bet = bet
	_purse_mult = mult
	_rematch = rematch
	if state:
		state.add_coins(-(int(rules.entry_fee) + bet))
	for g in _gates:
		g.set_deferred("disabled", false)
	# Into the red corner, patched up and gloves (well, fists) up.
	player.stand_up(true)
	player.global_position = to_global(ring_c + Vector3(-RING_HALF + 1.0, 0.1, 0))
	player.velocity = Vector3.ZERO
	player.health = player.max_health
	player.health_changed.emit(player.health, player.max_health)
	opponent = Brawler.new()
	add_child(opponent)
	opponent.setup(fighter, rules, player, hash(f.id) + (record().wins as int))
	opponent.global_position = to_global(ring_c + Vector3(RING_HALF - 1.0, 0.1, 0))
	opponent.rotation.y = global_rotation.y - PI * 0.5
	opponent.ring_centre = to_global(ring_c)
	opponent.ring_half = RING_HALF
	opponent.ring_yaw = global_rotation.y
	opponent.knocked_out.connect(_on_opponent_out)
	opponent.knocked_down.connect(func() -> void:
		excite(1.0, "crowd_cheer")
		if hud:
			hud.toast("%s is down!" % fighter.name, "quest"))
	opponent.landed.connect(func(_m: String, dmg: float) -> void:
		_sound("punch_hit" if dmg > 0.0 else "block", -6.0)
		if dmg > 9.0:
			excite(0.4, "crowd_ooh"))
	player.set_brawl(rules, opponent)
	player.brawl_mult = float(rules.knuckles_mult) if state and state.count("iron_knuckles") > 0 else 1.0
	if not player.knocked_out.is_connected(_on_player_out):
		player.knocked_out.connect(_on_player_out)
	if not player.landed.is_connected(_on_player_landed):
		player.landed.connect(_on_player_landed)
	_show_bar(true)
	if hud:
		hud.show_banner(fighter.name, "%s%s" % [fighter["class"], "  ·  grudge match" if rematch else ""])
	excite(0.8, "crowd_cheer")
	var t := opponent.enter()
	await get_tree().create_timer(minf(t, 2.7)).timeout
	if not is_instance_valid(opponent) or _ending:
		return
	_sound("fight_bell", -3.0)
	if hud:
		hud.toast("FIGHT!", "quest")
	opponent.begin()


func _on_player_landed(_target: Node3D, move: String, dmg: float) -> void:
	if dmg <= 0.0:
		_sound("roll", -10.0)   # slipped: just air
		return
	var m: Dictionary = rules.moves.get(move, {})
	_sound("kick_hit" if str(m.get("limb", "")).ends_with("Foot") else ("punch_heavy" if dmg > 12.0 else "punch_hit"), -5.0)
	excite(0.25 + dmg / 40.0, "crowd_ooh" if dmg > 12.0 else "")


func _on_opponent_out() -> void:
	if _ending:
		return
	_ending = true
	var r := record()
	r.wins += 1
	var first: bool = not fighter.id in r.beaten
	if first:
		r.beaten.append(fighter.id)
	var purse := int(float(fighter.purse) * _purse_mult)
	var gain := int(fighter.rep) + (3 if _rematch else 0)
	r.rep += gain
	if state:
		state.add_coins(purse + _bet * 2)
		if first and fighter.has("reward"):
			state.add_item(str(fighter.reward))
		state.changed.emit()
	excite(1.0, "crowd_cheer")
	_sound("fight_bell", -3.0)
	if hud:
		hud.show_banner("Victory!", "+%d coins%s  ·  +%d Pit reputation" % [purse, (" (and %d from your bet)" % (_bet * 2)) if _bet > 0 else "", gain])
	if fighter.get("champion", false) and first and hud:
		hud.toast("You are the Champion of the Pit!", "level")
	player.body.cancel_action()
	player.body.play_once("Cheer", 0.15)   # the winner's moment
	await get_tree().create_timer(3.5).timeout
	_finish(true)


func _on_player_out() -> void:
	if _ending or not match_on:
		return
	_ending = true
	var r := record()
	r.losses += 1
	r.rep = maxi(0, int(r.rep) - int(rules.lose_rep))
	excite(1.0, "crowd_ooh")
	_sound("fight_bell", -3.0)
	if is_instance_valid(opponent):
		opponent.celebrate()
	if hud:
		hud.show_banner("Knocked out", "%s wins. You lose the entry%s." % [fighter.name, " and your bet" if _bet > 0 else ""])
	await get_tree().create_timer(2.8).timeout
	player.body.play_once("Get_Up", 0.1)
	await get_tree().create_timer(1.3).timeout
	player.floored = false
	player.health = maxf(player.max_health * float(rules.lose_health), 1.0)
	player.health_changed.emit(player.health, player.max_health)
	_finish(false)


func _finish(won: bool) -> void:
	player.set_brawl({}, null)
	player.brawl_mult = 1.0
	player.floored = false
	for g in _gates:
		g.set_deferred("disabled", true)
	if is_instance_valid(opponent):
		opponent.queue_free()
	opponent = null
	_show_bar(false)
	match_on = false
	_update_board()
	if state:
		state.changed.emit()
	match_ended.emit(won)


## The crowd reacts: strength 0..1 is the share of spectators who cheer.
func excite(strength: float, sound := "") -> void:
	if sound != "":
		_sound(sound, -8.0 + strength * 4.0)
	for v in get_tree().get_nodes_in_group("villagers"):
		var vil := v as Villager
		if vil and vil.cfg.get("cheer", false) and vil.body and randf() < strength \
				and vil.global_position.distance_to(global_position) < 18.0:
			vil.body.play_once("Cheer", 0.1, randf_range(0.9, 1.2))


func _sound(n: String, db: float) -> void:
	if sfx.is_valid():
		sfx.call(n, db, randf_range(0.92, 1.08))


func _process(_delta: float) -> void:
	if _bar and _bar_layer.visible and is_instance_valid(opponent):
		_bar.value = opponent.hp / opponent.max_hp * 100.0


func _show_bar(on: bool) -> void:
	if _bar_layer == null:
		_bar_layer = CanvasLayer.new()
		_bar_layer.layer = 6
		add_child(_bar_layer)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		box.position = Vector2(-220, 18)
		box.custom_minimum_size = Vector2(440, 0)
		_bar_layer.add_child(box)
		_bar_name = Label.new()
		_bar_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bar_name.add_theme_font_size_override("font_size", 24)
		_bar_name.add_theme_color_override("font_outline_color", Color.BLACK)
		_bar_name.add_theme_constant_override("outline_size", 6)
		box.add_child(_bar_name)
		_bar = ProgressBar.new()
		_bar.custom_minimum_size = Vector2(440, 22)
		_bar.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.75, 0.12, 0.08)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.55)
		_bar.add_theme_stylebox_override("fill", fill)
		_bar.add_theme_stylebox_override("background", bg)
		box.add_child(_bar)
	_bar_layer.visible = on
	if on:
		_bar_name.text = "%s  ·  %s" % [fighter.name, fighter["class"]]
		_bar.value = 100.0
