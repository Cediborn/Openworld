class_name FightClub
extends Node3D
## The Pit: an underground fight club inside the Vermilion Keep's guard hall
## (data/fight_club.json). A dirt ring behind a wooden barrier, braziers and a
## ring of hanging lanterns, benches and a standing crowd (villagers in
## "cheer" mode, data/npcs.json), a referee, a registration desk where Master
## Gao (role "fight_master", see Services) takes your entry, a board with
## your record, and fighters waiting their turn.
##
## Matches: talk to Gao, pick the next fighter on the ladder, a grudge
## rematch, the rival who has called you out, or a three-bout tournament; pay
## the entry, optionally bet on yourself. The ring gates lock, the referee
## calls you to the middle and starts it, you fight with fists and feet
## (Player brawl mode) against a Brawler, the crowd reacts to every exchange,
## and the referee stops it at a knockout. Or watch: an exhibition bout
## between two of the house fighters, with a bet on either. Wins pay the
## purse (and your bet), raise your Pit reputation and unlock the next
## fighter; beating some fighters gives unique rewards. Losing costs the
## entry and a little reputation, and you are patched up at a fraction of
## your health. Everything is kept in GameState.flags["fight_club"].
##
## Local space (the room's): floor at y 0, the door at +z.

const RING_HALF := 3.4
static var instance: FightClub
## True while a match or an exhibition is on (spectators cheer, see Villager "cheer").
static var match_on := false

var rules: Dictionary = {}
var ring_c := Vector3(1.5, 0, -0.8)
var player: Player
var state: GameState
var hud: Hud
var sfx: Callable = Callable()
var opponent: Brawler
var fighter: Dictionary = {}
var referee: ExplorerBody
## Called with (faction, amount) when Pit reputation changes (Reputation).
var on_rep: Callable = Callable()
var _bet := 0
var _purse_mult := 1.0
var _rematch := false
var _rival := false
var _tour: Dictionary = {}       # {"round", "bouts": [fighter dicts]} during a tournament
var _show: Array[Brawler] = []   # the two fighters of an exhibition bout
var _show_bet := {}              # {"side": 0/1, "amount"}
var _gates: Array[CollisionShape3D] = []
var _lights: Array[OmniLight3D] = []
var board: Label3D
var _bar_layer: CanvasLayer
var _bar: ProgressBar
var _bar_name: Label
var _stam: ProgressBar
var _pstam: ProgressBar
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
	# A wheel of paper lanterns hanging over the ring (glow only, no extra lights).
	var paper := Structures.glow_mat(Color(1.0, 0.55, 0.25), 2.2)
	for k in 8:
		var a := k * TAU / 8.0
		var lp := c + Vector3(cos(a) * 2.6, 3.4, sin(a) * 2.6)
		Structures.cyl(self, 0.01, 0.01, 0.6, lp + Vector3(0, 0.45, 0), iron)
		var lan := Structures.sphere(self, 0.2, lp, paper, Vector3(1, 1.3, 1))
		lan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Benches along the east wall for the seated crowd, a second raised row behind.
	for z in [-3.0, 0.0, 3.0]:
		Furniture.pew(self, Vector3(w * 0.5 - 1.6, 0, z), -PI * 0.5, 2.6, wood)
	Structures.box(self, Vector3(1.0, 0.4, 9.0), Vector3(w * 0.5 - 0.5, 0.2, 0), dark, Vector3.ZERO, true)
	for z in [-3.0, 0.0, 3.0]:
		Furniture.pew(self, Vector3(w * 0.5 - 0.5, 0.4, z), -PI * 0.5, 2.6, wood)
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
	# The referee: pale shirt, dark trousers; stands at the ring's north side between calls.
	referee = ExplorerBody.new()
	referee.outfit = {"model": "male", "kit": "peasant", "jacket": Color(0.9, 0.88, 0.82), "pants": Color(0.08, 0.08, 0.09),
		"boots": Color(0.06, 0.05, 0.05), "hair": Color(0.2, 0.15, 0.1), "skin": 2, "seed": 4242, "accessories": ["beard"]}
	add_child(referee)
	referee.position = _ref_home()
	referee.rotation.y = 0.0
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


## Ring centre (world).
func ring_world() -> Vector3:
	return to_global(ring_c)


## The referee's spot between calls (room space): the ring's north edge.
func _ref_home() -> Vector3:
	return ring_c + Vector3(0, 0.06, -RING_HALF + 0.55)


# ---------- Record ----------

## {"wins", "losses", "rep", "beaten": [ids], "tournaments", "rival_level"} from the save.
func record() -> Dictionary:
	if state == null:
		return {"wins": 0, "losses": 0, "rep": 0, "beaten": [], "tournaments": 0, "rival_level": 0}
	var r: Dictionary = state.flags.get("fight_club", {})
	for k in ["wins", "losses", "rep", "tournaments", "rival_level"]:
		if not r.has(k):
			r[k] = 0
	if not r.has("beaten"):
		r["beaten"] = []
	state.flags["fight_club"] = r
	return r


func _ladder() -> Array:
	return (rules.fighters as Array).filter(func(f: Dictionary) -> bool: return not f.get("rival", false))


## The next fighter on the ladder, or {} when you have beaten them all.
func next_fighter() -> Dictionary:
	var beaten: Array = record().beaten
	for f: Dictionary in _ladder():
		if not f.id in beaten:
			return f
	return {}


## The rival, tougher each time you beat her ({} until she calls you out).
func rival() -> Dictionary:
	var r := record()
	for f: Dictionary in rules.fighters:
		if f.get("rival", false) and int(r.wins) >= int(f.get("after_wins", 3)):
			var g: Dictionary = f.duplicate(true)
			var lvl := int(r.rival_level)
			g.hp = float(f.hp) * (1.0 + 0.12 * lvl)
			g.power = float(f.power) * (1.0 + 0.07 * lvl)
			g.purse = int(float(f.purse) * (1.0 + 0.25 * lvl))
			return g
	return {}


func _update_board() -> void:
	if board == null:
		return
	var r := record()
	var nx := next_fighter()
	board.text = "THE PIT\n\nWins %d   Losses %d\nTournaments %d\nReputation %d\n\nNext: %s" % [r.wins, r.losses, r.tournaments, r.rep, (nx.name if not nx.is_empty() else "you are the champion")]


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
	var rv := rival()
	if not rv.is_empty():
		lines.append(str(rv.get("callout", "%s has been asking for you." % rv.name)))
		opts.append("Answer %s's challenge, purse %d" % [rv.name, int(rv.purse)])
		acts.append(func() -> Dictionary: return _offer(rv, 1.0, false, true))
	if r.rep >= int(rules.rematch_rep) and not (r.beaten as Array).is_empty():
		var id: String = r.beaten[randi() % r.beaten.size()]
		var f := fighter_by_id(id)
		opts.append("Grudge match: %s again (double purse)" % f.name)
		acts.append(func() -> Dictionary: return _offer(f, float(rules.rematch_purse_mult), true))
	var tour: Dictionary = rules.get("tournament", {})
	if not tour.is_empty() and int(r.wins) >= int(tour.get("after_wins", 2)):
		opts.append("Enter the tournament: %d bouts in a row, entry %d, purse %d" % [int(tour.bouts), int(tour.entry), int(tour.purse)])
		acts.append(func() -> Dictionary: return _offer_tournament())
	opts.append("Watch a festival bout (bets pay triple)" if Festival.active else "Watch a bout")
	acts.append(func() -> Dictionary: return _offer_exhibition())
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
	for f: Dictionary in _ladder():
		out.append("%s, %s%s. %s" % [f.name, f["class"], " (beaten)" if f.id in beaten else "", f.intro])
	return out


func _offer(f: Dictionary, mult: float, rematch: bool, is_rival := false) -> Dictionary:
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
			start_match.call_deferred(f, bet if i == 1 else 0, mult, rematch, is_rival)
			return {}}


func _offer_tournament() -> Dictionary:
	var tour: Dictionary = rules.tournament
	return {"lines": ["%d fighters, one after another, no rest but a splash of water between. Last one standing takes %d." % [int(tour.bouts), int(tour.purse)]],
		"choices": ["Enter (%d coins)" % int(tour.entry), "Not tonight"],
		"on_choice": func(i: int) -> Dictionary:
			if i != 0:
				return {}
			if state and state.coins < int(tour.entry):
				return {"lines": ["Entry's %d. You haven't got it." % int(tour.entry)]}
			start_tournament.call_deferred()
			return {}}


## Two house fighters for tonight's exhibition (it changes every bout).
func exhibition_pair() -> Array:
	var pool := _ladder().filter(func(f: Dictionary) -> bool: return not f.get("champion", false))
	var night := int(state.flags.get("fight_club_nights", 0)) if state else 0
	var a: Dictionary = pool[night % pool.size()]
	var b: Dictionary = pool[(night + 1 + night / pool.size()) % pool.size()]
	if a.id == b.id:
		b = pool[(night + 2) % pool.size()]
	return [a, b]


func _offer_exhibition() -> Dictionary:
	var pair := exhibition_pair()
	var bet := int(rules.bet)
	return {"lines": ["Tonight: %s against %s. Stand by the barrier and enjoy it." % [pair[0].name, pair[1].name],
		"Want a piece of it? %d on either pays double." % bet],
		"choices": ["Just watch", "Bet %d on %s" % [bet, pair[0].name], "Bet %d on %s" % [bet, pair[1].name], "Not now"],
		"on_choice": func(i: int) -> Dictionary:
			if i == 3:
				return {}
			if i > 0 and state and state.coins < bet:
				return {"lines": ["You need %d coins to bet." % bet]}
			start_exhibition.call_deferred(pair[0], pair[1], i - 1, bet if i > 0 else 0)
			return {}}


# ---------- A match ----------

func start_match(f: Dictionary, bet := 0, mult := 1.0, rematch := false, is_rival := false) -> void:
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
	_rival = is_rival
	if state:
		state.add_coins(-(int(rules.entry_fee) + bet) if _tour.is_empty() else 0)
	_lock(true)
	# Into the red corner, patched up and gloves (well, fists) up.
	player.stand_up(true)
	player.global_position = to_global(ring_c + Vector3(-RING_HALF + 1.0, 0.1, 0))
	player.velocity = Vector3.ZERO
	if _tour.is_empty() or int(_tour.round) == 0:
		player.health = player.max_health
	player.health_changed.emit(player.health, player.max_health)
	opponent = _spawn(fighter, player, ring_c + Vector3(RING_HALF - 1.0, 0.1, 0), hash(f.id) + (record().wins as int))
	opponent.knocked_out.connect(_on_opponent_out)
	opponent.knocked_down.connect(func() -> void:
		_ground_dust(opponent.global_position)
		excite(1.0, "crowd_cheer")
		if hud:
			hud.toast("%s is down!" % fighter.name, "quest"))
	opponent.landed.connect(_on_opponent_landed)
	player.set_brawl(rules, opponent)
	player.brawl_mult = float(rules.knuckles_mult) if state and state.count("iron_knuckles") > 0 else 1.0
	if not player.knocked_out.is_connected(_on_player_out):
		player.knocked_out.connect(_on_player_out)
	if not player.landed.is_connected(_on_player_landed):
		player.landed.connect(_on_player_landed)
	if not player.knocked_down.is_connected(_on_player_down):
		player.knocked_down.connect(_on_player_down)
	_show_bar(true)
	if hud:
		var sub: String = fighter["class"]
		if rematch:
			sub += "  ·  grudge match"
		if not _tour.is_empty():
			sub += "  ·  tournament bout %d of %d" % [int(_tour.round) + 1, (_tour.bouts as Array).size()]
		hud.show_banner(fighter.name, sub)
	excite(0.8, "crowd_cheer")
	var t := opponent.enter()
	await _referee_intro(minf(t, 2.7))
	if not is_instance_valid(opponent) or _ending:
		return
	_sound("fight_bell", -3.0)
	if hud:
		hud.toast("Referee: Fight!", "quest")
	opponent.begin()


func _spawn(f: Dictionary, foe, at_local: Vector3, seed_value: int) -> Brawler:
	var b := Brawler.new()
	add_child(b)
	b.setup(f, rules, foe, seed_value)
	b.global_position = to_global(at_local)
	var face: Vector3 = (foe.global_position if foe else ring_world()) - b.global_position
	b.rotation.y = atan2(face.x, face.z)   # world yaw (the fighter is top-level)
	b.ring_centre = ring_world()
	b.ring_half = RING_HALF
	b.ring_yaw = global_rotation.y
	return b


## The referee walks to the middle, calls the fighters in, and steps back.
func _referee_intro(wait: float) -> void:
	_ref_walk(ring_c + Vector3(0, 0.06, 0), 0.8)
	if hud:
		hud.toast("Referee: Fists and feet. When I say stop, you stop.", "")
	await get_tree().create_timer(maxf(wait, 1.6)).timeout
	if referee:
		referee.play_once("Interact", 0.1)
	_ref_walk(_ref_home(), 0.7)
	await get_tree().create_timer(0.3).timeout


func _ref_walk(to_local: Vector3, secs: float) -> void:
	if referee == null:
		return
	var d := to_local - referee.position
	if d.length() > 0.05:
		referee.rotation.y = atan2(d.x, d.z)
	referee.play("Walk", 0.2)
	var tw := create_tween()
	tw.tween_property(referee, "position", to_local, secs)
	tw.tween_callback(func() -> void:
		var look := ring_c - to_local
		referee.rotation.y = atan2(look.x, look.z) if look.length() > 0.2 else 0.0
		referee.play("Idle", 0.3))


## Lock (or open) the ring gates.
func _lock(on: bool) -> void:
	for g in _gates:
		g.set_deferred("disabled", not on)


func _on_player_landed(_target: Node3D, move: String, dmg: float) -> void:
	if dmg <= 0.0:
		_sound("roll", -10.0)   # slipped: just air
		return
	var m: Dictionary = rules.moves.get(move, {})
	var heavy: bool = dmg > 12.0 or m.get("knock", false)
	_sound("kick_hit" if str(m.get("limb", "")).ends_with("Foot") else ("punch_heavy" if heavy else "punch_hit"), -5.0)
	excite(0.25 + dmg / 40.0, "crowd_ooh" if heavy else "")
	if player:
		_impact(player.limb_position(str(m.get("limb", "RightHand"))), heavy)
		player.shake = maxf(player.shake, 0.09 if heavy else 0.025)
	if heavy:
		hit_stop(float(rules.get("hit_stop", 0.08)))


func _on_opponent_landed(move: String, dmg: float) -> void:
	_sound("punch_hit" if dmg > 0.0 else "block", -6.0)
	if dmg <= 0.0 or player == null:
		return
	var m: Dictionary = rules.moves.get(move, {})
	var heavy: bool = dmg > 11.0 or m.get("knock", false)
	if is_instance_valid(opponent):
		_impact(_limb(opponent, str(m.get("limb", "LeftHand"))), heavy)
	player.shake = maxf(player.shake, 0.12 if heavy else 0.04)
	if heavy:
		excite(0.4, "crowd_ooh")
		hit_stop(float(rules.get("hit_stop", 0.08)) * 0.8)


func _limb(b: Brawler, bone: String) -> Vector3:
	var sk := b.body.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin


func _on_player_down() -> void:
	_ground_dust(player.global_position)
	excite(1.0, "crowd_ooh")
	if hud:
		hud.toast("You're down! Get up!", "warn")


var _stop_left := 0

## Freezes the action for a heartbeat (heavy blows): real time, not game time.
func hit_stop(secs: float) -> void:
	if UiTheme.reduced_motion:
		return
	_stop_left += 1
	Engine.time_scale = 0.05
	await get_tree().create_timer(secs, true, false, true).timeout
	_stop_left -= 1
	if _stop_left <= 0:
		Engine.time_scale = 1.0


## A puff of dust and sweat where a blow lands; bigger for heavy ones.
func _impact(at: Vector3, heavy: bool) -> void:
	var p := _puff(14 if heavy else 7, 0.35, Color(0.92, 0.88, 0.8, 0.75), 0.05)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.2 if heavy else 1.2
	p.gravity = Vector3(0, -3.0, 0)
	p.global_position = at
	p.emitting = true


## A ring of dust off the canvas when someone hits the ground.
func _ground_dust(at: Vector3) -> void:
	var p := _puff(18, 0.9, Color(0.62, 0.5, 0.36, 0.45), 0.18)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.5
	p.emission_ring_inner_radius = 0.2
	p.emission_ring_height = 0.05
	p.spread = 70.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, -0.6, 0)
	p.scale_amount_max = 2.2
	p.global_position = at + Vector3(0, 0.05, 0)
	p.emitting = true
	_sound("block", -4.0)


## A short one-shot burst of soft billboard specks (cheap on phones).
func _puff(n: int, life: float, c: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = n
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = mat
	p.mesh = q
	get_parent().add_child(p)
	get_tree().create_timer(life + 0.8).timeout.connect(p.queue_free)
	return p


func _on_opponent_out() -> void:
	if _ending:
		return
	_ending = true
	_ground_dust(opponent.global_position)
	var r := record()
	r.wins += 1
	var first: bool = not fighter.id in r.beaten
	if first and not _rival:
		r.beaten.append(fighter.id)
	var purse := int(float(fighter.purse) * _purse_mult)
	var gain := int(fighter.rep) + (3 if _rematch else 0)
	if _rival:
		r.rival_level += 1
	if not _tour.is_empty():
		purse = 0   # the tournament pays at the end
	r.rep += gain
	if on_rep.is_valid():
		on_rep.call("pit", gain)
	if state:
		state.add_coins(purse + _bet * 2)
		if first and fighter.has("reward"):
			state.add_item(str(fighter.reward))
		state.changed.emit()
	excite(1.0, "crowd_cheer")
	_sound("fight_bell", -3.0)
	if hud:
		var paid := ("+%d coins%s  ·  " % [purse, (" (and %d from your bet)" % (_bet * 2)) if _bet > 0 else ""]) if purse > 0 or _bet > 0 else ""
		hud.show_banner("Victory!", paid + "+%d Pit reputation" % gain)
	if fighter.get("champion", false) and first and hud:
		hud.toast("You are the Champion of the Pit!", "level")
	player.body.cancel_action()
	player.body.play_once("Cheer", 0.15)   # the winner's moment
	_ref_walk(ring_c + Vector3(0, 0.06, -0.4), 0.6)
	await get_tree().create_timer(3.5).timeout
	_finish(true)


func _on_player_out() -> void:
	if _ending or not match_on or not _show.is_empty():
		return
	_ending = true
	var r := record()
	r.losses += 1
	r.rep = maxi(0, int(r.rep) - int(rules.lose_rep))
	excite(1.0, "crowd_ooh")
	_sound("fight_bell", -3.0)
	_ground_dust(player.global_position)
	if is_instance_valid(opponent):
		opponent.celebrate()
	if hud:
		hud.show_banner("Knocked out", "%s wins. You lose the entry%s." % [fighter.name, " and your bet" if _bet > 0 else ""])
	_tour = {}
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
	Engine.time_scale = 1.0
	if is_instance_valid(opponent):
		opponent.queue_free()
	opponent = null
	_ref_walk(_ref_home(), 0.6)
	# A tournament carries straight on to the next bout.
	if won and not _tour.is_empty():
		_tour.round = int(_tour.round) + 1
		var bouts: Array = _tour.bouts
		if int(_tour.round) < bouts.size():
			match_on = false
			player.health = minf(player.max_health, player.health + player.max_health * float(rules.tournament.get("heal", 0.3)))
			if hud:
				hud.toast("Next: %s. Water, a towel, back in." % bouts[_tour.round].name, "quest")
			await get_tree().create_timer(1.5).timeout
			start_match(bouts[_tour.round], 0, 1.0, false)
			return
		_tournament_won()
	_lock(false)
	_show_bar(false)
	match_on = false
	_update_board()
	if state:
		state.changed.emit()
	match_ended.emit(won)


# ---------- Tournament ----------

func start_tournament() -> void:
	if match_on:
		return
	var tour: Dictionary = rules.tournament
	if state:
		state.add_coins(-int(tour.entry))
	# The toughest of those you have already beaten (or the ladder's first few), easiest first.
	var met := _ladder().filter(func(f: Dictionary) -> bool: return f.id in record().beaten and not f.get("champion", false))
	if met.size() < int(tour.bouts):
		met = _ladder().slice(0, int(tour.bouts))
	var bouts := met.slice(maxi(0, met.size() - int(tour.bouts)))
	_tour = {"round": 0, "bouts": bouts}
	if hud:
		hud.show_banner("The Pit Tournament", "%d bouts · last one standing takes the purse" % bouts.size())
	start_match(bouts[0], 0, 1.0, false)


func _tournament_won() -> void:
	var tour: Dictionary = rules.tournament
	var r := record()
	r.tournaments += 1
	r.rep += int(tour.rep)
	if on_rep.is_valid():
		on_rep.call("pit", int(tour.rep))
	if state:
		state.add_coins(int(tour.purse))
		if int(r.tournaments) == 1 and tour.has("reward"):
			state.add_item(str(tour.reward))
	if hud:
		hud.show_banner("Tournament champion!", "+%d coins  ·  +%d Pit reputation" % [int(tour.purse), int(tour.rep)])
	_tour = {}


## True while a tournament is running (between bouts too).
func in_tournament() -> bool:
	return not _tour.is_empty()


# ---------- Exhibition bouts (watch, bet) ----------

## Two house fighters fight each other; side 0/1 is your bet (-1 = none).
func start_exhibition(a: Dictionary, b: Dictionary, side := -1, bet := 0) -> void:
	if match_on:
		return
	match_on = true
	_ending = false
	_show_bet = {"side": side, "amount": bet} if side >= 0 and bet > 0 else {}
	if state:
		if bet > 0 and side >= 0:
			state.add_coins(-bet)
		state.flags["fight_club_nights"] = int(state.flags.get("fight_club_nights", 0)) + 1
	# You watch from outside the barrier.
	if player and _inside_ring(player.global_position):
		player.global_position = to_global(ring_c + Vector3(-RING_HALF - 1.2, 0.1, 0))
	_lock(true)
	var fa := _spawn(a, null, ring_c + Vector3(-RING_HALF + 1.0, 0.1, 0), hash(a.id) + 17)
	var fb := _spawn(b, fa, ring_c + Vector3(RING_HALF - 1.0, 0.1, 0), hash(b.id) + 31)
	fa.player = fb
	_show = [fa, fb]
	for k in 2:
		var me: Brawler = _show[k]
		var other: int = 1 - k
		me.knocked_out.connect(func() -> void: _exhibition_over(other))
		me.knocked_down.connect(func() -> void:
			_ground_dust(me.global_position)
			excite(1.0, "crowd_cheer"))
		me.landed.connect(func(mv: String, dmg: float) -> void:
			if dmg > 0.0:
				_sound("punch_heavy" if dmg > 11.0 else "punch_hit", -8.0)
				_impact(_limb(me, str(rules.moves[mv].limb)), dmg > 11.0)
				excite(0.2 + dmg / 40.0, "crowd_ooh" if dmg > 11.0 else ""))
	if hud:
		hud.show_banner("%s  vs  %s" % [a.name, b.name], "exhibition bout" + ("  ·  your %d on %s" % [bet, [a, b][side].name] if not _show_bet.is_empty() else ""))
	_show_bar(true)
	excite(0.8, "crowd_cheer")
	fa.enter()
	await _referee_intro(fb.enter())
	if _ending or _show.is_empty():
		return
	_sound("fight_bell", -3.0)
	for f in _show:
		if is_instance_valid(f):
			f.begin()


func _exhibition_over(winner_i: int) -> void:
	if _ending or _show.size() < 2:
		return
	_ending = true
	var winner: Brawler = _show[winner_i]
	excite(1.0, "crowd_cheer")
	_sound("fight_bell", -3.0)
	winner.celebrate()
	_show[1 - winner_i].stop()
	var paid := 0
	if not _show_bet.is_empty() and int(_show_bet.side) == winner_i:
		paid = int(_show_bet.amount) * (int(Festival.instance.cfg.pit_bet_mult) if Festival.active and Festival.instance else 2)
		if state:
			state.add_coins(paid)
	if hud:
		hud.show_banner("%s wins!" % winner.cfg.name, ("Your bet pays %d." % paid) if paid > 0 else ("Your bet is lost." if not _show_bet.is_empty() else "What a fight."))
	await get_tree().create_timer(3.5).timeout
	for f in _show:
		if is_instance_valid(f):
			f.queue_free()
	_show.clear()
	_show_bet = {}
	_lock(false)
	_show_bar(false)
	_ref_walk(_ref_home(), 0.6)
	match_on = false
	match_ended.emit(false)


func _inside_ring(world: Vector3) -> bool:
	var l := to_local(world) - ring_c
	return absf(l.x) < RING_HALF and absf(l.z) < RING_HALF


## Ends whatever is on without a result (you walked off, a load, the siege).
func abandon() -> void:
	for f in _show:
		if is_instance_valid(f):
			f.queue_free()
	_show.clear()
	_show_bet = {}
	if is_instance_valid(opponent):
		opponent.queue_free()
	opponent = null
	_tour = {}
	_ending = false
	if player and not player.brawl.is_empty():
		player.set_brawl({}, null)
	Engine.time_scale = 1.0
	_lock(false)
	_show_bar(false)
	match_on = false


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
	if _bar == null or not _bar_layer.visible:
		return
	if _show.size() == 2 and is_instance_valid(_show[0]) and is_instance_valid(_show[1]):
		_bar.value = _show[1].hp / _show[1].max_hp * 100.0
		_stam.value = _show[1].stamina / _show[1].max_stamina * 100.0
		_pstam.value = _show[0].hp / _show[0].max_hp * 100.0
	elif is_instance_valid(opponent):
		_bar.value = opponent.hp / opponent.max_hp * 100.0
		_stam.value = opponent.stamina / opponent.max_stamina * 100.0
		if player:
			_pstam.value = player.stamina / player.max_stamina * 100.0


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
		_bar_name.add_theme_font_override("font", UiTheme.title_font())
		_bar_name.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
		_bar_name.add_theme_font_size_override("font_size", 24)
		_bar_name.add_theme_color_override("font_outline_color", Color.BLACK)
		_bar_name.add_theme_constant_override("outline_size", 6)
		box.add_child(_bar_name)
		_bar = _make_bar(Vector2(440, 22), Color(0.75, 0.12, 0.08))
		box.add_child(_bar)
		_stam = _make_bar(Vector2(440, 8), Color(0.85, 0.7, 0.2))
		box.add_child(_stam)
		# Your stamina (an exhibition: the first fighter's health), under your health bar.
		_pstam = _make_bar(Vector2(260, 10), Color(0.85, 0.7, 0.2))
		_pstam.position = Vector2(56, 102)
		_bar_layer.add_child(_pstam)
	_bar_layer.visible = on
	if on:
		if _show.size() == 2:
			_bar_name.text = "%s  vs  %s" % [_show[0].cfg.name, _show[1].cfg.name]
		else:
			_bar_name.text = "%s  ·  %s" % [fighter.name, fighter["class"]]
		_bar.value = 100.0
		_stam.value = 100.0
		_pstam.value = 100.0


func _make_bar(size: Vector2, c: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = size
	b.show_percentage = false
	var fill := UiTheme.flat(c, Color(0, 0, 0, 0), 0, 2)
	var bg := UiTheme.flat(Color(0.026, 0.041, 0.048, 0.8), Color(UiTheme.GOLD, 0.45), 1, 2)
	for box in [fill, bg]:
		box.content_margin_top = 0
		box.content_margin_bottom = 0
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b
