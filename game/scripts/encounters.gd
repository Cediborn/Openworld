class_name Encounters
extends Node
## Things that happen on the road (data/encounters.json), on top of the
## world's events (WorldFeatures): a bandit ambush (armed bandits who fight
## with swords, flee when beaten and leave their purse), a patrol of keep
## guards walking a road (they greet you and fight monsters), and a traveller
## in need (a cart attacked by wolves; save them for a reward and Brickton's
## gratitude). They come every few minutes while you are travelling the
## island's roads away from towns, one at a time, not during a world event, a
## quest battle or the siege, never on top of you or inside anything, and
## not the same kind twice running. They clear themselves away once you have
## left them behind.
##
## Also the keep's training yard: spar with the garrison (sword sparring with
## blunted blades) for keep reputation, rank by rank: a recruit, Sergeant
## Dorn, then Captain Rhen herself.

var cfg: Dictionary = {}
var world: Node
var player: Player
var state: GameState
var hud: Hud
var story: Story
var data: WorldData
var rep: Reputation
var rng := RandomNumberGenerator.new()
var active: Dictionary = {}          # {"kind", "nodes": [...], "villagers": [ids], "at": Vector3}
var _timer := 0.0
var _last := ""
## False when the World Director schedules the encounters (it calls start).
var auto := true


func setup(w: Node, reputation: Reputation) -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters.json"))
	world = w
	player = w.player
	state = w.state
	hud = w.hud
	story = w.story
	data = w.data
	rep = reputation
	rng.randomize()
	_timer = rng.randf_range(float(cfg.every[0]), float(cfg.every[1]))


func _process(delta: float) -> void:
	if player == null:
		return
	if not active.is_empty():
		_update_active(delta)
		return
	if not auto:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = rng.randf_range(float(cfg.every[0]), float(cfg.every[1]))
	if can_start():
		start(pick_kind())


## Quiet enough on a road away from towns for something to happen?
func can_start() -> bool:
	if player.dead or player.controller != null or not player.brawl.is_empty() or player.seat:
		return false
	if world.features and not world.features.event.is_empty():
		return false
	var p := player.global_position
	if data.on_path(p.x, p.z) < 0.3 and player.horse == null:
		return false
	for h in data.houses:
		if Vector2(h.x - p.x, h.z - p.z).length() < float(cfg.town_clear):
			return false
	if p.distance_to(Vector3(-100, p.y, 145)) < 110.0:
		return false   # the keep and the bay
	return true


func pick_kind() -> String:
	var kinds: Array = (cfg.kinds as Dictionary).keys().filter(func(k: String) -> bool: return k != _last)
	var total := 0.0
	for k in kinds:
		total += float(cfg.kinds[k].weight)
	var r := rng.randf() * total
	for k in kinds:
		r -= float(cfg.kinds[k].weight)
		if r <= 0.0:
			return k
	return kinds[0]


## A clear spot on the road ahead, `dist` metres off (or INF).
func spot_ahead(dist: float) -> Vector3:
	var fwd := player.body.global_transform.basis.z * Vector3(1, 0, 1)
	if player.velocity.length() > 1.0:
		fwd = player.velocity * Vector3(1, 0, 1)
	fwd = fwd.normalized()
	for k in 9:
		var a := (k - 4) * 0.25
		var dir := fwd.rotated(Vector3.UP, a)
		var p := player.global_position + dir * dist
		var g := data.height(p.x, p.z)
		var spot := Vector3(p.x, g, p.z)
		if Water.depth_at(spot) > 0.1 or data.is_water(p.x, p.z):
			continue
		if data.is_lava(p.x, p.z):
			continue
		if _clear(spot):
			return spot
	return Vector3.INF


func _clear(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.2
	q.shape = s
	q.transform = Transform3D(Basis(), at + Vector3(0, 1.6, 0))
	return player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func start(kind: String, at := Vector3.INF) -> bool:
	if at == Vector3.INF:
		at = spot_ahead(float(cfg.distance))
	if at == Vector3.INF:
		return false
	_last = kind
	active = {"kind": kind, "nodes": [], "villagers": [], "at": at, "t": 0.0, "done": false}
	match kind:
		"bandits":
			var n := 2 if state.level < 4 else 3
			for k in n:
				var b := Bandit.new()
				world.add_child(b)
				b.setup_bandit(cfg.bandit, player, k * 31 + rng.randi() % 100)
				b.global_position = at + Vector3(cos(k * 2.1) * 2.5, 0.2, sin(k * 2.1) * 2.5)
				b.beaten.connect(_bandit_beaten.bind(b))
				active.nodes.append(b)
			hud.toast("Bandits! \"Your purse or your life, traveller!\"", "warn")
		"patrol":
			for k in 2:
				var v := story.spawn_villager({"id": "road_patrol_%d" % k, "name": ["Guard Osk", "Guard Mirra"][k], "role": "guard", "mode": "patrol",
					"home": [at.x + k * 1.6, at.z], "wander": 18.0, "keep": true, "guard_damage": 14.0,
					"outfit": {"model": "female" if k else "male", "kit": "ranger", "jacket": [0.58, 0.08, 0.06], "pants": [0.08, 0.08, 0.09], "boots": [0.1, 0.08, 0.07], "accessories": ["helmet", "armor", "sword"]},
					"lines": {"default": ["Keep's road patrol. All quiet so far. Safe travels.", "Bandits were seen near the crossroads. Keep your blade handy."]}}, 700 + k)
				active.villagers.append(v.id)
			hud.toast("A keep patrol is walking the road.", "")
		"traveller":
			var v := story.spawn_villager({"id": "road_traveller", "name": "Wenna the Carter", "role": "villager", "mode": "work", "home": [at.x, at.z],
				"wander": 0.0, "keep": true, "idle_anim": "Crouch_Idle",
				"outfit": {"model": "female", "kit": "peasant", "jacket": [0.4, 0.35, 0.25], "pants": [0.25, 0.2, 0.15], "boots": [0.15, 0.1, 0.08], "hair": [0.5, 0.3, 0.12]},
				"lines": {"default": ["Wolves! They came out of nowhere. Please, help me!"]}}, 710)
			active.villagers.append(v.id)
			var cart := Structures.box(world, Vector3(1.4, 0.5, 2.2), at + Vector3(1.8, 0.6, 0), Structures.wood(Color(0.45, 0.3, 0.18)), Vector3(0, 0.4, 0.12), true)
			active.nodes.append(cart)
			var wolves := []
			for k in 3:
				var c: Creature = world.features.spawn_creature("wolf", at + Vector3(cos(k * 2.0) * 7.0, 0.3, sin(k * 2.0) * 7.0), "road:wolf")
				if c:
					c.threat = v
					c.state = Creature.State.CHASE
					c.timer = 60.0
					wolves.append(c)
			active["wolves"] = wolves
			hud.toast("Someone is shouting for help up the road!", "warn")
	return true


func _update_active(delta: float) -> void:
	active.t = float(active.t) + delta
	var at: Vector3 = active.at
	var far := player.global_position.distance_to(at) > float(cfg.leave_distance)
	match str(active.kind):
		"bandits":
			if not active.done and active.nodes.all(func(b) -> bool: return not is_instance_valid(b) or b.fled):
				active.done = true
		"traveller":
			var wolves: Array = active.get("wolves", [])
			if not active.done and wolves.all(func(c) -> bool: return not is_instance_valid(c) or not c.alive()):
				active.done = true
				var v: Villager = story.by_id.get("road_traveller")
				state.add_coins(int(cfg.traveller_reward))
				state.add_xp(40)
				if rep:
					rep.add("brickton", rep.gain("encounter_help"), "saved a traveller")
				if v:
					v.cfg.idle_anim = "Idle_Talking"
					v.cfg.lines = {"default": ["Thank you, thank you! Take this, it's all I can spare. I'll tell everyone in Brickton."]}
				hud.toast("Wenna gives you %d coins." % int(cfg.traveller_reward), "level")
		"patrol":
			pass
	if far or float(active.t) > float(cfg.max_time):
		clear()


func _bandit_beaten(b: Bandit) -> void:
	var purse := rng.randi_range(int(cfg.bandit.purse[0]), int(cfg.bandit.purse[1]))
	state.add_coins(purse)
	state.add_xp(35)
	hud.toast("The bandit drops his purse and runs: %d coins." % purse, "level")


## Takes the encounter away (you have left it behind).
func clear() -> void:
	for n in active.get("nodes", []):
		if is_instance_valid(n):
			n.queue_free()
	for c in active.get("wolves", []):
		if is_instance_valid(c) and c.alive():
			c.queue_free()
	for id in active.get("villagers", []):
		story.remove_villager(id)
	var npc = active.get("npc")
	if npc and is_instance_valid(npc):
		npc.hiding = false
		npc.visible = true
	active = {}


# ---------- Sparring in the training yard ----------

## The training sergeant's conversation (Services, role "drill").
func spar_menu(v: Villager) -> Dictionary:
	var ranks: Array = cfg.spar
	var opts: Array = []
	var acts: Array[Callable] = []
	for r: Dictionary in ranks:
		var need := int(r.rep)
		if rep and rep.value("keep") >= need:
			opts.append("Spar with %s (%s)" % [r.name, r.rank])
			acts.append(func() -> Dictionary:
				spar.call_deferred(r)
				return {"lines": ["Blunted blades, first to yield. Guard up!"]})
	var lines := ["The yard is open to anyone who'll sweat. Win a bout and the garrison will know your name."]
	if opts.is_empty():
		lines.append("Come back when the keep knows you a little. (Keep reputation %d)" % int(ranks[0].rep))
	opts.append("Not now")
	return {"lines": lines, "choices": opts, "on_choice": func(i: int) -> Dictionary:
		return acts[i].call() if i < acts.size() else {}}


## A sparring bout with one of the garrison (data/encounters.json "spar"):
## the soldier steps out of their place in the yard and fights you with a
## blunted blade; it stops when either of you is beaten.
func spar(r: Dictionary) -> void:
	if not active.is_empty():
		clear()
	var npc: Villager = story.by_id.get(str(r.get("npc", "")))
	var at := player.global_position + player.body.global_transform.basis.z * 3.0
	var c: Dictionary = (cfg.bandit as Dictionary).duplicate(true)
	c.merge(r, true)
	c["spar"] = true
	c["id"] = str(r.get("npc", r.name))
	if npc:
		c.outfit = npc.cfg.outfit
		npc.hiding = true   # Story's culling keeps a hiding villager hidden
		npc.visible = false
	var b := Bandit.new()
	world.add_child(b)
	b.setup_bandit(c, player, hash(r.name))
	b.global_position = Vector3(at.x, data.height(at.x, at.z) + 0.2, at.z)
	var hp0 := player.health
	active = {"kind": "spar", "nodes": [b], "villagers": [], "at": at, "t": 0.0, "done": false, "npc": npc}
	hud.show_banner("Sparring: %s" % r.name, r.rank)
	b.beaten.connect(func() -> void:
		player.health = maxf(player.health, hp0)
		player.health_changed.emit(player.health, player.max_health)
		var key := "spar_beat_" + str(c.id)
		var first := not state.has_flag(key)
		state.set_flag(key)
		if rep:
			rep.add("keep", rep.gain("spar_win") * (2.0 if first else 1.0), "won a sparring bout")
		hud.show_banner("You win the bout", "%s yields." % r.name)
		get_tree().create_timer(3.2).timeout.connect(clear))
	b.yielded_player.connect(func() -> void:
		player.health = maxf(player.health, hp0 * 0.5)
		player.health_changed.emit(player.health, player.max_health)
		hud.show_banner("You yield", "%s lowers the blade. \"Again tomorrow.\"" % r.name)
		get_tree().create_timer(2.2).timeout.connect(clear))


## An armed fighter on the road (or a sparring partner): fights with a sword
## using the Brawler's footwork and timing, but with sword strikes that hurt
## the hero for real; takes sword blows (Player looks in the "foes" group);
## yields and runs when beaten. Sparring partners stop the bout before
## either of you is hurt badly.
class Bandit:
	extends Brawler
	signal beaten
	signal yielded_player
	var fled := false
	var _flee_t := 0.0
	var _spar := false
	var _rolled := false

	func setup_bandit(c: Dictionary, hero: Player, seed_value: int) -> void:
		var fake_rules := {"moves": c.moves_def, "block_factor": 0.3, "counter_window": 0.5, "stamina_regen": 18, "max_knockdowns": 0}
		var f := c.duplicate(true)
		f["moves"] = c.moves
		f["outfit"] = c.outfit
		setup(f, fake_rules, hero, seed_value)
		_spar = c.get("spar", false)
		ring_half = 1.0e9
		state = "fight"
		add_to_group("foes")
		body.set_sword_drawn(true)

	func is_hostile_to_player() -> bool:
		return not fled

	## A sword (or a shot) from the hero.
	func take_hit(amount: float, from_pos: Vector3) -> void:
		if fled:
			return
		var dmg := amount * (0.35 if _spar else 1.0)
		take_strike(dmg, from_pos, {}, false)
		if hp <= max_hp * (0.25 if not _spar else 0.3):
			_yield()

	func take_damage(amount: float, from_pos: Vector3, _burn := false, _element := "") -> void:
		take_hit(amount, from_pos)

	## Staggered by a heavy blade.
	func stagger() -> void:
		if fled or state != "fight":
			return
		strike = ""
		state = "stagger"
		body.cancel_action()
		body.play_once("Hit_Chest", 0.05)

	func _yield() -> void:
		if fled:
			return
		fled = true
		state = "won"
		strike = ""
		body.cancel_action()
		body.set_sword_drawn(false)
		beaten.emit()
		_flee_t = 5.0 if not _spar else 0.0
		if _spar:
			body.play_once("Idle_Talking", 0.2)

	func _physics_process(delta: float) -> void:
		if fled:
			if _flee_t > 0.0:
				_flee_t -= delta
				var away: Vector3 = (global_position - player.global_position) * Vector3(1, 0, 1)
				velocity = away.normalized() * 4.5
				rotation.y = atan2(away.x, away.z)
				velocity.y = 0.0 if is_on_floor() else -9.0
				move_and_slide()
				body.play("Jog_Fwd", 0.2)
				if _flee_t <= 0.0:
					queue_free()
			return
		if state == "out":
			state = "fight"   # nobody is knocked out on the road; they yield (above)
		# Read the hero's sword swing as it starts: a chance to raise the guard.
		if player.swing >= 0 and player.swing_t < 0.12:
			if not _rolled and strike == "" and state == "fight" and global_position.distance_to(player.global_position) < 2.8:
				_rolled = true
				if rng.randf() < float(cfg.block):
					guard_t = 0.5
		else:
			_rolled = false
		super._physics_process(delta)
		if _spar and player.health < player.max_health * 0.35:
			fled = true
			state = "won"
			body.set_sword_drawn(false)
			yielded_player.emit()

	## Sword strikes hit the hero as real damage (not ring punches).
	func _check_land(m: Dictionary) -> void:
		var seg := body.blade_segment()
		var a: Vector3 = player.global_position + Vector3(0, 0.3, 0)
		var b: Vector3 = player.global_position + Vector3(0, 1.7, 0)
		var pts := Geometry3D.get_closest_points_between_segments(seg[0], seg[1], a, b)
		var to: Vector3 = (player.global_position - global_position) * Vector3(1, 0, 1)
		var facing := Vector3(sin(rotation.y), 0, cos(rotation.y)).dot(to.normalized())
		if pts[0].distance_to(pts[1]) < 0.45 or (to.length() < 1.4 and facing > 0.7):
			_landed = true
			var dmg := float(m.damage) * float(cfg.power) * (0.4 if _spar else 1.0)
			player.take_damage(dmg, global_position)
			landed.emit(strike, dmg)
