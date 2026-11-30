class_name Siege
extends Node3D
## The Siege of Vermilion Keep (quest "siege_keep", data/quests.json): what
## the quest steps can't show by themselves.
##
## Before: Captain Rhen walks up to you the first time you come into the
## keep. The three preparations really change the keep: spiked barricades
## before the gate, arrow bundles and archers on the front wall, lit
## braziers. A "Wait with the garrison" spot near the gate brings on the night.
## The battle (steps "hold the gate", "the courtyard", "the Gatebreaker"):
## a horn and drums, extra guards at the gate who fight on their own (and fall
## back or go down wounded, see Villager.take_damage), archers on the walls
## loosing real arrows at raiders, raiders who go for the nearest of you, a
## guard or the gate (which has its own health). When the gate waves are
## beaten the east wall gives way (rubble, a breach) and everyone falls back
## to the courtyard. Afterwards the extra guards stand down and the wounded
## are patched up.

const QUEST := "siege_keep"
const S_REPORT := 1
const S_PREPARE := 2
const S_NIGHT := 3
const S_GATE := 4
const S_COURT := 5
const S_BOSS := 6
const GATE_HP := 600.0

var fortress: Fortress
var quests: Quests
var story: Story
var player: Player
var hud: Hud
var state: GameState
var sky: SkyCycle
var sfx: Callable = Callable()
var mobile := false
var gate_hp := GATE_HP
var gate: SiegeGate
var archers: Array[SiegeArcher] = []
var defenders: Array[Villager] = []
var _props := {}            # name -> Node3D (barricade, arrows, braziers, rubble)
var _fires: Array[OmniLight3D] = []
var _phase := -2
var _tick := 0.0
var _wait: Interactable
var _gate_said := 1.0


func setup(f: Fortress, w: Node) -> void:
	fortress = f
	quests = w.quests
	story = w.story
	player = w.player
	hud = w.hud
	state = w.state
	sky = w.sky
	mobile = w.mobile
	gate = SiegeGate.new()
	gate.siege = self
	fortress.add_child(gate)
	gate.position = Vector3(0, fortress._g(0, 40) + 1.2, 41.5)
	if quests and not quests.quest_changed.is_connected(_on_quest_changed):
		quests.quest_changed.connect(_on_quest_changed)


## World position of a keep-local point (on whatever stands there).
func at(x: float, z: float, up := 0.0) -> Vector3:
	return fortress.to_global(Vector3(x, fortress._top(x, z) + up, z))


func step() -> int:
	if quests == null or not quests.q.has(QUEST) or quests.status(QUEST) != "active":
		return -1
	return int(quests.q[QUEST].step)


func _on_quest_changed() -> void:
	_tick = 0.0


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or quests == null or state == null:
		return
	_tick = 0.3
	if quests.status(QUEST) == "available":
		_approach()
	_sync_props()
	var s := step()
	if s != _phase:
		_enter(s)
		_phase = s
	if s in [S_GATE, S_COURT, S_BOSS]:
		_battle()


# ---------- Rhen comes to you ----------

func _approach() -> void:
	if state.has_flag("siege_rhen_met"):
		return
	var rhen: Villager = story.by_id.get("keep_captain")
	if rhen == null or story.in_dialogue():
		return
	var d := rhen.global_position.distance_to(player.global_position)
	if d < 2.6:
		state.set_flag("siege_rhen_met")
		rhen.walking = false
		rhen.path = []
		rhen.cfg.walk_speed = 0.9
		hud.toast("Captain Rhen wants a word with you.", "quest")
	elif d < 26.0:
		var to := player.global_position - rhen.global_position
		to.y = 0.0
		rhen.path = [player.global_position - to.normalized() * 1.8]
		rhen.walking = true
		rhen.cfg.walk_speed = 1.9   # a brisk officer's walk
		if not state.has_flag("siege_rhen_called"):
			state.set_flag("siege_rhen_called")
			hud.toast("Captain Rhen: You there, traveller! A word!", "quest")


# ---------- What the preparations put up ----------

func _sync_props() -> void:
	var done := quests.status(QUEST) == "completed"
	if state.has_flag("siege_barricade") and not _props.has("barricade"):
		_props.barricade = _barricade()
	if state.has_flag("siege_arrows") and not _props.has("arrows"):
		_props.arrows = _arrow_bundles()
	if state.has_flag("siege_braziers") and not _props.has("braziers"):
		_props.braziers = _braziers()
	var battle := step() in [S_GATE, S_COURT, S_BOSS]
	for l in _fires:
		l.visible = battle or (not done and step() >= S_NIGHT)
	var want_archers := (state.has_flag("siege_arrows") and step() >= S_PREPARE) and not done
	if want_archers and archers.is_empty():
		_post_archers()
	elif not want_archers and not archers.is_empty():
		for a in archers:
			a.queue_free()
		archers.clear()
	if (step() >= S_COURT or done) and not _props.has("rubble"):
		_props.rubble = _breach(not done and step() == S_COURT)


func _barricade() -> Node3D:
	# Spiked timber frames either side of the approach (the gate stays passable).
	var n := Node3D.new()
	fortress.add_child(n)
	var wood := Structures.plain(Color(0.38, 0.26, 0.16), 0.9)
	for s in [-1.0, 1.0]:
		for k in 2:
			var x: float = s * (3.6 + k * 2.6)
			var z := 45.5 + k * 0.8
			var y := fortress._g(x, z)
			Structures.box(n, Vector3(2.4, 0.16, 0.16), Vector3(x, y + 0.7, z), wood, Vector3(0, 0, 0), true)
			for j in 3:
				Structures.box(n, Vector3(0.12, 1.5, 0.12), Vector3(x - 0.9 + j * 0.9, y + 0.65, z + 0.2), wood, Vector3(0.75, 0, 0))
	return n


func _arrow_bundles() -> Node3D:
	var n := Node3D.new()
	fortress.add_child(n)
	var straw := Structures.plain(Color(0.7, 0.6, 0.38), 0.9)
	for x in [-26.0, -14.0, 14.0, 26.0]:
		var y := fortress._g(x, 40.0) + 4.3
		Structures.cyl(n, 0.18, 0.18, 0.7, Vector3(x + 0.8, y + 0.35, 39.6), straw)
	return n


func _braziers() -> Node3D:
	var n := Node3D.new()
	fortress.add_child(n)
	var iron := Structures.plain(Color(0.16, 0.15, 0.14), 0.45, 0.8)
	var spots := [-38.0, -20.0, -9.0, 9.0, 20.0, 38.0]
	var lit := 0
	for x in spots:
		var y := fortress._g(x, 40.0) + 4.3
		var p := Vector3(x, y, 39.4)
		Structures.cyl(n, 0.3, 0.18, 0.35, p + Vector3(0, 0.2, 0), iron)
		var f := Structures.sphere(n, 0.24, p + Vector3(0, 0.45, 0), Structures.glow_mat(Color(1.0, 0.5, 0.15), 4.5), Vector3(1, 0.8, 1))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# A few real lights only (phones fewer).
		if absf(x) > 15.0 and lit < (2 if mobile else 4):
			var l := Structures.flame_light(n, p + Vector3(0, 1.2, 0), Color(1.0, 0.55, 0.25), 2.2, 16.0)
			l.visible = false
			_fires.append(l)
			lit += 1
	return n


## Rubble and a gap where the east wall's side gate gave way.
func _breach(fresh: bool) -> Node3D:
	var n := Node3D.new()
	fortress.add_child(n)
	var stone := Structures.plain(Color(0.55, 0.5, 0.46), 0.95)
	var red := Structures.plain(Color(0.6, 0.18, 0.12), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 18:
		var p := Vector3(rng.randf_range(40.0, 47.0), 0, rng.randf_range(17.0, 29.0))
		p.y = fortress._g(p.x, p.z) + 0.15
		Structures.box(n, Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.2, 0.5), rng.randf_range(0.3, 0.8)), p,
			stone if k % 3 else red, Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6))
	if fresh:
		_sound("rubble", -2.0)
		hud.show_banner("The east wall is breached!", "Fall back to the courtyard!")
	return n


# ---------- Phases ----------

func _enter(s: int) -> void:
	if s == S_NIGHT:
		_wait_spot(true)
	elif _wait:
		_wait_spot(false)
	match s:
		S_GATE:
			_sound("siege_horn", -1.0)
			_sound("war_drum", -4.0)
			gate_hp = GATE_HP
			_gate_said = 1.0
			hud.show_banner("The Siege of Vermilion Keep", "Hold the gate!")
			hud.toast("Captain Rhen: Here they come! Archers, find your marks!", "quest")
			_post_defenders(Vector2(0, 47.5))
		S_COURT:
			_sound("siege_horn", -3.0)
			hud.toast("Captain Rhen: Fall back! Into the courtyard, all of you!", "quest")
			for g in _guards():
				g.fallback = at(4, 24)
				g.home = at(10 + randf_range(-4, 4), 22 + randf_range(-3, 3))
				g._retreat = 3.0   # run back with you
			hud.hide_boss()
		S_BOSS:
			_sound("war_drum", -2.0)
			hud.toast("Captain Rhen: That's their leader! Bring it down!", "quest")
		_:
			if not defenders.is_empty() or _phase in [S_GATE, S_COURT, S_BOSS]:
				_stand_down()


func _wait_spot(on: bool) -> void:
	if on and _wait == null:
		_wait = Interactable.new("Wait with the garrison until nightfall", 2.6)
		fortress.add_child(_wait)
		_wait.global_position = at(0, 32)
		_wait.set_quest_mark("!")
		_wait.action = func(_n: Interactable) -> void: wait_for_night()
	elif not on and _wait:
		_wait.queue_free()
		_wait = null


## The garrison waits it out: the screen fades and it is dark.
func wait_for_night() -> void:
	await hud.fade(true, 0.6)
	if sky:
		sky.skip_to(21.0)
		Villager.hour = sky.time_of_day
	await get_tree().create_timer(0.3).timeout
	hud.show_banner("Night falls on the keep", "Every eye is on the shore.")
	await hud.fade(false, 0.6)


func _post_defenders(local: Vector2) -> void:
	if not defenders.is_empty():
		return
	var names := ["Guard Tolly", "Guard Ama", "Guard Brisk", "Guard Wen"]
	for k in names.size():
		var x := local.x + (k - 1.5) * 2.4
		var p := at(x, local.y)
		var cfg := {"id": "siege_def_%d" % k, "name": names[k], "role": "guard", "home": [p.x, p.z], "mode": "work", "wander": 0.0,
			"face": 90.0, "keep": true, "guard_damage": 16.0, "armor": 0.6,
			"outfit": {"model": "female" if k % 2 else "male", "kit": "ranger", "jacket": [0.58, 0.08, 0.06], "pants": [0.08, 0.08, 0.09],
				"boots": [0.1, 0.08, 0.07], "hair": [0.05, 0.04, 0.03], "accessories": ["helmet", "armor", "sword"]},
			"lines": {"default": ["Stay close! Watch your flanks!"]}}
		var v := story.spawn_villager(cfg, 600 + k)
		v.fallback = at(0, 30)
		defenders.append(v)


func _stand_down() -> void:
	for v in defenders:
		if is_instance_valid(v):
			story.remove_villager(v.id)
	defenders.clear()
	for g in _guards():
		g.recover()
		g.fallback = Vector3.INF
		var h: Array = g.cfg.home
		g.home = Vector3(h[0], 0, h[1])
	hud.hide_boss()


func _guards() -> Array[Villager]:
	var out: Array[Villager] = []
	for v in story.villagers:
		if is_instance_valid(v) and v.role == "guard" and v.global_position.distance_to(fortress.global_position) < 90.0:
			out.append(v)
	return out


func _post_archers() -> void:
	var outfit := {"model": "male", "kit": "ranger", "jacket": Color(0.5, 0.08, 0.06), "pants": Color(0.08, 0.08, 0.09),
		"boots": Color(0.1, 0.08, 0.07), "hair": Color(0.05, 0.04, 0.03), "accessories": ["helmet"]}
	for x in [-30.0, -16.0, 16.0, 30.0]:
		var a := SiegeArcher.new()
		a.siege = self
		var o := outfit.duplicate()
		o["seed"] = int(x * 13.0)
		a.outfit = o
		fortress.add_child(a)
		a.global_position = fortress.to_global(Vector3(x, fortress._g(x, 39.6) + 4.25, 39.6))
		a.rotation.y = fortress.global_rotation.y   # facing out over the shore (keep +z)
		archers.append(a)


# ---------- The battle ----------

## Raiders on the keep this night (alive).
func raiders() -> Array:
	var out := []
	for c in get_tree().get_nodes_in_group("creatures"):
		if c is Creature and c.alive() and str(c.quest_tag).contains(QUEST):
			out.append(c)
	return out


func _battle() -> void:
	var guards := _guards()
	for c: Creature in raiders():
		# Go for whoever is closest: you, a guard still standing, or the gate.
		var best: Node3D = player if not player.dead else null
		var bd := c.global_position.distance_to(player.global_position) - 2.0 if best else INF   # you draw them a little more
		for g in guards:
			if not g.wounded and g.visible:
				var d := c.global_position.distance_to(g.global_position)
				if d < bd:
					bd = d
					best = g
		if step() == S_GATE and gate_hp > 0.0:
			var dg := c.global_position.distance_to(gate.global_position) + 4.0
			if dg < bd:
				best = gate
		if best and c.threat != best:
			c.threat = best
			if c.state in [Creature.State.IDLE, Creature.State.WALK, Creature.State.GRAZE, Creature.State.RETURN]:
				c.state = Creature.State.CHASE
				c.timer = 60.0
	if step() == S_GATE:
		hud.show_boss("The main gate", gate_hp / GATE_HP)


func gate_hit(amount: float) -> void:
	if gate_hp <= 0.0:
		return
	gate_hp = maxf(0.0, gate_hp - amount)
	_sound("gate_hit", -6.0)
	if gate_hp <= 0.0:
		hud.toast("The gate is down! Hold them in the passage!", "warn")
	elif gate_hp / GATE_HP < _gate_said - 0.25:
		_gate_said = gate_hp / GATE_HP
		hud.toast("Captain Rhen: They're at the gate! Drive them off it!", "warn")


func _sound(n: String, db: float) -> void:
	if sfx.is_valid():
		sfx.call(n, db, 1.0)


## The barred gate, as something raiders can attack.
class SiegeGate:
	extends Node3D
	var siege: Siege
	var dead: bool:
		get:
			return siege == null or siege.gate_hp <= 0.0

	func take_damage(amount: float, _from_pos: Vector3, _burn := false, _element := "") -> void:
		siege.gate_hit(amount)

	func hit_radius() -> float:
		return 2.5


## An archer on the wall: draws, aims at the nearest raider in range and
## looses a real arrow that flies to it (and hits it if it's still there).
class SiegeArcher:
	extends Node3D
	var siege: Siege
	var outfit: Dictionary = {}
	var body: ExplorerBody
	var _cd := 1.0
	var rng := RandomNumberGenerator.new()
	const RANGE := 42.0
	const DAMAGE := 22.0

	func _ready() -> void:
		rng.seed = hash(outfit.get("seed", 1))
		body = ExplorerBody.new()
		body.outfit = outfit
		add_child(body)
		body.hold("bow")
		body.play("Bow_Aim", 0.2)
		_cd = rng.randf_range(0.5, 2.0)

	func _process(delta: float) -> void:
		if siege == null or not siege.step() in [Siege.S_GATE, Siege.S_COURT, Siege.S_BOSS]:
			body.play("Idle", 0.4)
			return
		_cd -= delta
		var target: Creature = null
		var best := RANGE
		for c in siege.raiders():
			var d: float = c.global_position.distance_to(global_position)
			if d < best:
				best = d
				target = c
		if target == null:
			body.play("Idle", 0.4)
			return
		var to := target.global_position - global_position
		body.rotation.y = lerp_angle(body.rotation.y, atan2(to.x, to.z) - rotation.y, 1.0 - exp(-6.0 * delta))
		body.play("Bow_Aim", 0.2)
		if _cd <= 0.0:
			_cd = rng.randf_range(1.8, 2.8)
			body.play_once("Bow_Shoot", 0.05)
			_loose(target)

	func _loose(target: Creature) -> void:
		var from := global_position + Vector3(0, 1.45, 0)
		var aim := target.global_position + Vector3(0, 0.6 * target.size_scale, 0)
		var arrow := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.012
		m.bottom_radius = 0.012
		m.height = 0.8
		m.radial_segments = 4
		arrow.mesh = m
		arrow.material_override = Structures.plain(Color(0.35, 0.25, 0.15))
		siege.add_child(arrow)
		arrow.global_position = from
		var flight := clampf(from.distance_to(aim) / 32.0, 0.2, 1.4)
		var arc := from.distance_to(aim) * 0.12
		var tw := arrow.create_tween()
		tw.tween_method(func(t: float) -> void:
			var p := from.lerp(aim, t) + Vector3(0, sin(t * PI) * arc, 0)
			var ahead := from.lerp(aim, minf(t + 0.05, 1.0)) + Vector3(0, sin(minf(t + 0.05, 1.0) * PI) * arc, 0)
			arrow.global_position = p
			if ahead.distance_to(p) > 0.001:
				arrow.look_at(ahead, Vector3.UP)
				arrow.rotate_object_local(Vector3.RIGHT, PI * 0.5), 0.0, 1.0, flight)
		tw.tween_callback(func() -> void:
			if is_instance_valid(target) and target.alive() and target.global_position.distance_to(aim) < 1.8 + target.hit_radius():
				target.take_hit(DAMAGE, global_position)
				if siege.player and siege.player.global_position.distance_to(aim) < 25.0:
					siege._sound("arrow_hit", -10.0)
			arrow.queue_free())
		if siege.player and siege.player.global_position.distance_to(global_position) < 30.0:
			siege._sound("arrow_loose", -12.0)
