class_name OathPowers
extends Node3D
## What the mark on your arm can do, once somebody has taught you: Oathguard (a dome that stops
## what comes at you and breaks what holds you), Binding Law (a ring that runs out along the
## ground and holds what it reaches), and the Edict of the First King (a field where foes are
## slow and weak and wounds close). Honour has its own: Phantom Step (gone from here, and there),
## Perfect Counter (their blow doesn't land, and yours does) and Heaven's Judgement (lightning on
## everybody you have marked). Pride: Golden Touch, Avarice, King's Dominion. Kinship: Spirit
## Companion (KinSpirit), Life Drain (KinTie), Ancestral Awakening (KinRow). Numbers:
## data/skills.json, "powers". The player makes the move (Player.use_oath); this node is what
## comes of it.

signal used(id: String)
## The dome stopped a blow; something that was holding you let go.
signal turned(from: Vector3)
signal broke_free
## A blow has been answered (Perfect Counter).
signal answered(who: Node3D)
## Golden Touch: whatever gold is round you (a cage of it) is brittle now.
signal free_from_gold

const GOLD := Color(1.0, 0.72, 0.3)
const PALE := Color(0.72, 0.86, 1.0)
const COIN := Color(1.0, 0.66, 0.16)
const DOME := preload("res://shaders/spatial_oath_dome.gdshader")
const GROUND := preload("res://shaders/spatial_oath_ground.gdshader")

var player: Player
## The powers known and the one on the button (Gear sets both).
var known: Array = []
var current := ""
## Seconds until each can be used again.
var cd := {}
## Something is on its way that asks for it (a lesson, an order): the button calls to you.
var wanted := false
## > 0: a dome holds only this long (Aldric's lesson: "say it when it's needed").
var brief := 0.0
## Seconds the dome still stands, and the field; where the field lies.
var guard_t := 0.0
var field_t := 0.0
var field_at := Vector3.ZERO
var _guard_full := 4.0
var _field_full := 9.0
var _done := false
var _dome: MeshInstance3D
var _dome_mat: ShaderMaterial
var _hit_t := 1.0
var _run := {}                # the ring of Binding Law on its way out
var _bound: Array = []        # [foe, seconds left, the ring at its feet]
var _slowed: Array = []
var _field: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	set_physics_process(true)
	_light = OmniLight3D.new()
	_light.light_color = GOLD
	_light.omni_range = 7.0
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)


## What a power is, as a move for Player: its clip, its pace, when it happens.
static func move(id: String) -> Dictionary:
	var p := Skills.power(id)
	var m := {"anim": p.anim, "live": [float(p.at), float(p.at) + 0.12], "limb": "", "speed": float(p.pace), "hits": 0, "kind": "oath", "damage": 0.0, "step": 0.0, "oath": true}
	if p.has("dash"):
		m.merge({"dash": p.dash, "damage": float(p.damage), "through_guard": true, "soft": true, "live": [float(p.at), float(p.at) + 0.22]}, true)
	return m


## Why the power on the button can't be used now ("" = it can).
func block() -> String:
	if current == "":
		return "The mark on your arm is warm, and that is all."
	var left := float(cd.get(current, 0.0))
	if left <= 0.0 and current == "heavens_judgement" and _to_judge().is_empty():
		return "Nobody is marked."
	return "%s: %d s" % [Skills.power(current).name, ceili(left)] if left > 0.0 else ""


## Seconds left, and how long the whole wait is (the button draws it).
func wait(id := "") -> float:
	return float(cd.get(current if id == "" else id, 0.0))


func whole_wait(id := "") -> float:
	return maxf(1.0, float(Skills.power(current if id == "" else id).get("cooldown", 20.0)) * player.perk("cooldown"))


## The next power you know, for the button. Returns its name.
func next() -> String:
	if known.size() < 2:
		return ""
	current = known[(known.find(current) + 1) % known.size()]
	return str(Skills.power(current).name)


## The move has begun (Player.use_oath).
func begin() -> void:
	_done = false
	cd[current] = whole_wait()
	player._sfx(str(Skills.power(current).sound), -2.0)
	if current == "phantom_step":
		_leave_behind()


## f: how far the move has come. At its moment the power happens.
func at(f: float) -> void:
	if _done or f < float(player.swing_live[0]):
		return
	_done = true
	var id := player.move_id.trim_prefix("oath:")
	match id:
		"oathguard":
			raise_dome(brief)
		"binding_law":
			bind()
		"edict":
			decree()
		"phantom_step":
			step_t = float(Skills.power(id).window)
		"perfect_counter":
			counter_t = float(Skills.power(id).window)
		"heavens_judgement":
			judge()
		"golden_touch":
			touch_t = float(Skills.power(id).time) * player.perk("touch")
			_gild_hands()
			free_from_gold.emit()
		"avarice":
			greed_t = float(Skills.power(id).time)
			greed = 0
			player.fx.ring(player.global_position + Vector3.UP * 1.0, 1.7, Color(COIN, 0.9))
		"spirit_companion":
			_call_spirit()
		"life_drain":
			_tie()
		"ancestral_awakening":
			_wake_the_row()
		"kings_dominion":
			_crown_t = 0.0
			_crowned.clear()
			_crown_at = _under(player.global_position)
			player.fx.wave(_crown_at + Vector3.UP * 0.12, float(Skills.power(id).radius), float(Skills.power(id).run) + 0.25, Color(COIN, 1.0))
			player.fx.slam(_crown_at, 2.2)
			player.shake = maxf(player.shake, 0.4)
	used.emit(id)


# ---------- Oathguard ----------

func raise_dome(secs := 0.0) -> void:
	var p := Skills.power("oathguard")
	_guard_full = (float(p.time) if secs <= 0.0 else secs) * player.perk("dome")
	guard_t = _guard_full
	if player.bound_t > 0.0:
		player.bound_t = 0.0
		broke_free.emit()
	player.stagger_t = 0.0
	if _dome == null:
		_dome = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.is_hemisphere = true
		sm.radius = 1.0
		sm.height = 1.0
		sm.radial_segments = 40
		sm.rings = 14
		_dome.mesh = sm
		_dome_mat = ShaderMaterial.new()
		_dome_mat.shader = DOME
		_dome.material_override = _dome_mat
		_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_dome)
	_dome.visible = true
	_dome.scale = Vector3.ONE * float(p.radius)
	_hit_t = 1.0
	# Whoever stands inside when it goes up is thrown out of it.
	for cr in player._foes():
		var to: Vector3 = (cr.global_position - player.global_position) * Vector3(1, 0, 1)
		if to.length() - cr.hit_radius() < float(p.reel):
			if cr.has_method("stagger"):
				cr.stagger()
			_push(cr, to.normalized(), float(p.shove))
	_light.visible = true
	player.shake = maxf(player.shake, 0.12)


func _push(cr: Node3D, way: Vector3, hard: float) -> void:
	if cr is Creature:
		cr.shove += way * hard / maxf(float(cr.cfg.get("mass", 1.0)), 0.5)
	elif "velocity" in cr:
		cr.velocity += way * hard


## Nobody who means you harm walks in under it.
func _keep_out(delta: float) -> void:
	var r := _dome.scale.x
	for cr in player._foes():
		if cr is Boss or cr is StoneHart:
			continue
		var to: Vector3 = (cr.global_position - _dome.global_position) * Vector3(1, 0, 1)
		var gap: float = r + cr.hit_radius() * 0.6 - to.length()
		if gap > 0.0 and absf(cr.global_position.y - _dome.global_position.y) < 3.0:
			var way := to.normalized() if to.length() > 0.05 else Vector3.FORWARD
			cr.global_position += way * minf(gap, 5.0 * delta)


## Is this place under the dome (yours, or somebody you are standing by)?
func shelters(at: Vector3) -> bool:
	return guard_t > 0.0 and _dome != null and (at - _dome.global_position).length() < _dome.scale.x


## A blow on its way to you: true if the dome stops it.
func stops(from: Vector3) -> bool:
	if guard_t <= 0.0:
		return false
	var way := (from - player.global_position) * Vector3(1, 0, 1) if from != Vector3.INF else Vector3.UP
	_dome_mat.set_shader_parameter("hit_dir", (way.normalized() + Vector3.UP * 0.55).normalized() if way.length() > 0.01 else Vector3.UP)
	_hit_t = 0.0
	player._sfx("oath_turn", -4.0)
	player.shake = maxf(player.shake, 0.08)
	turned.emit(from)
	return true


# ---------- Binding Law ----------

func bind() -> void:
	var p := Skills.power("binding_law")
	var at := _under(player.global_position)
	var disc := circle(self, at, float(p.radius), "oath_seal", GOLD, player.data)
	_run = {"t": 0.0, "at": at, "disc": disc, "hit": {}, "p": p}
	player.shake = maxf(player.shake, 0.3)


func _run_out(delta: float) -> void:
	var p: Dictionary = _run.p
	_run.t += delta
	var k := clampf(_run.t / float(p.run), 0.0, 1.0)
	var r := float(p.radius) * (1.0 - pow(1.0 - k, 1.7))
	var m := (_run.disc as MeshInstance3D).material_override as ShaderMaterial
	m.set_shader_parameter("grow", r / float(p.radius))
	m.set_shader_parameter("turn", _run.t * 0.15)
	m.set_shader_parameter("fade", clampf((float(p.run) + 1.1 - _run.t) / 0.9, 0.0, 1.0))
	if k < 1.0 or not _run.has("over"):
		for cr in player._foes():
			if _run.hit.has(cr):
				continue
			var to: Vector3 = (cr.global_position - _run.at) * Vector3(1, 0, 1)
			if to.length() - cr.hit_radius() < r and absf(cr.global_position.y - _run.at.y) < 3.5:
				_run.hit[cr] = true
				hold(cr)
		if k >= 1.0:
			_run["over"] = true
	if _run.t > float(p.run) + 1.1:
		(_run.disc as Node).queue_free()
		_run = {}


## Holds one foe where it stands. The big ones not for long.
func hold(cr: Node3D) -> void:
	var p := Skills.power("binding_law")
	var big := cr is Boss or cr is StoneHart or cr.has_meta("big") or (cr is Creature and float(cr.cfg.get("mass", 1.0)) > 2.5)
	var secs := float(p.time_big) if big else float(p.time)
	cr.take_hit(player.combat.get("sword_damage", 34.0) * player.damage_mult * float(p.damage), player.global_position)
	if not cr.alive():
		return
	if cr.has_method("stagger"):
		cr.stagger()
	var ring := circle(self, _under(cr.global_position), 0.75 + cr.hit_radius(), "oath_seal", GOLD, player.data, 4)
	_bound.append([cr, secs, ring])


func _keep_bound(delta: float) -> void:
	for b in _bound.duplicate():
		b[1] -= delta
		var cr = b[0]
		if not is_instance_valid(cr) or not cr.alive() or b[1] <= 0.0:
			if is_instance_valid(b[2]):
				(b[2] as Node).queue_free()
			_bound.erase(b)
			continue
		if "stagger_t" in cr:
			cr.stagger_t = maxf(cr.stagger_t, 0.2)
		if is_instance_valid(b[2]):
			b[2].global_position = Vector3(cr.global_position.x, b[2].global_position.y, cr.global_position.z)
			var m := (b[2] as MeshInstance3D).material_override as ShaderMaterial
			m.set_shader_parameter("turn", -b[1] * 1.4)
			m.set_shader_parameter("fade", clampf(b[1] / 0.5, 0.0, 1.0))


func is_bound(cr: Node3D) -> bool:
	return _bound.any(func(b: Array) -> bool: return is_same(b[0], cr))


# ---------- Edict of the First King ----------

func decree() -> void:
	var p := Skills.power("edict")
	_field_full = float(p.time)
	field_t = _field_full
	field_at = _under(player.global_position)
	if is_instance_valid(_field):
		_field.queue_free()
	_field = circle(self, field_at, float(p.radius), "oath_seal", GOLD, player.data)
	(_field.material_override as ShaderMaterial).set_shader_parameter("field", 0.16)
	player.shake = maxf(player.shake, 0.25)


func in_field(at: Vector3) -> bool:
	return field_t > 0.0 and ((at - field_at) * Vector3(1, 0, 1)).length() < float(Skills.power("edict").radius) and absf(at.y - field_at.y) < 4.0


## What a blow from there does to you now (foes in the field are weaker).
func weaken(from: Vector3) -> float:
	return float(Skills.power("edict").weaker) if from != Vector3.INF and field_t > 0.0 and in_field(from) else 1.0


func _keep_field(delta: float) -> void:
	var p := Skills.power("edict")
	field_t -= delta
	var m := _field.material_override as ShaderMaterial
	var age := _field_full - field_t
	m.set_shader_parameter("grow", clampf(age / 0.5, 0.0, 1.0))
	m.set_shader_parameter("turn", age * 0.12)
	m.set_shader_parameter("fade", clampf(field_t / 0.8, 0.0, 1.0))
	for cr in _slowed:
		if is_instance_valid(cr):
			cr.slow = 1.0
	_slowed.clear()
	if field_t <= 0.0:
		_field.queue_free()
		_field = null
		return
	for cr in player._foes():
		if "slow" in cr and in_field(cr.global_position):
			cr.slow = float(p.slow)
			_slowed.append(cr)
	if in_field(player.global_position) and not player.dead and player.health < player.max_health:
		player._mend(player.max_health * float(p.heal) * delta)


# ---------- Phantom Step ----------

## Seconds in which your next blow counts for more.
var step_t := 0.0
var _decoy: Node3D
var _decoy_t := 0.0
var _fooled: Array = []

## What stays where you stood: the look of you, going out like breath on a window. With True Trace it
## stays for a while, and your foes go for it.
func _leave_behind() -> void:
	var secs := 0.55 + player.perk("trace", 0.0)
	AfterImage.leave(player.body, secs, PALE)
	player.fx.ring(player.global_position + Vector3.UP * 1.0, 1.5, Color(PALE, 0.7))
	_forget_decoy()
	if player.perk("trace", 0.0) <= 0.0:
		return
	_decoy = Node3D.new()
	add_child(_decoy)
	_decoy.global_position = player.global_position
	_decoy_t = secs
	for cr in player._foes():
		if cr.has_meta("big") or cr is Boss or cr is StoneHart or cr.global_position.distance_to(player.global_position) > 16.0:
			continue
		if "quarry" in cr and cr.quarry == null:
			cr.quarry = _decoy
			_fooled.append(cr)
		elif cr is Creature and cr.threat == player:
			cr.threat = _decoy
			_fooled.append(cr)


func _forget_decoy() -> void:
	for cr in _fooled:
		if not is_instance_valid(cr):
			continue
		if "quarry" in cr and is_same(cr.quarry, _decoy):
			cr.quarry = null
		elif cr is Creature and is_same(cr.threat, _decoy):
			cr.threat = player
	_fooled.clear()
	if is_instance_valid(_decoy):
		_decoy.queue_free()
	_decoy = null


## What your next blow is worth after a step (Player.blow_mult asks once).
func after_step() -> float:
	if step_t <= 0.0 or player.move.has("dash"):
		return 1.0
	step_t = 0.0
	return float(Skills.power("phantom_step").after)


# ---------- Pride: brittle things, and what a beaten foe is worth ----------

var touch_t := 0.0            # your hands have the touch
var greed_t := 0.0            # Avarice
var greed := 0                # how many have paid so far
var _brittle := {}            # foe -> [seconds left, the gold on it]
var _crown_t := -1.0          # King's Dominion on its way out
var _crown_at := Vector3.ZERO
var _crowned: Array = []
var _hands: Array = []


## A blow of yours is about to land: with the touch on your hands whatever it hits turns brittle. Answers with what the
## blow is worth (Player.blow_mult).
func against(cr: Node3D) -> float:
	if touch_t > 0.0:
		gild(cr)
	var m := 1.0 + float(Skills.power("avarice").blow) * greed if greed_t > 0.0 else 1.0
	return m * float(Skills.power("golden_touch").worth) if is_brittle(cr) else m


func is_brittle(cr: Node3D) -> bool:
	return _brittle.has(cr)


## Gold runs over somebody, and cracks.
func gild(cr: Node3D) -> void:
	if not is_instance_valid(cr) or not cr.alive():
		return
	var secs := float(Skills.power("golden_touch").brittle) * player.perk("touch")
	if "guard_t" in cr:
		cr.guard_t = 0.0
	if "guard_left" in cr:
		cr.guard_left = minf(cr.guard_left, 1.0)
	if _brittle.has(cr):
		_brittle[cr][0] = secs
		return
	var skins := []
	for mi: MeshInstance3D in cr.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.is_visible_in_tree() and mi.material_overlay == null and skins.size() < 14 and not Gilded._hair(mi):
			var m := Gilded.material(mi.material_override if mi.material_override else mi.get_active_material(0), {"own": true, "level": 0.0, "heat": 0.35})
			mi.material_overlay = m
			skins.append([mi, m])
	_brittle[cr] = [secs, skins, 0.0]
	player._sfx("gold_crack", -4.0)
	if cr.has_method("turned_brittle"):
		cr.turned_brittle()


func _keep_brittle(delta: float) -> void:
	for cr in _brittle.keys():
		var e: Array = _brittle[cr]
		var here: bool = is_instance_valid(cr) and cr.alive()
		e[0] -= delta if here else 99.0
		e[2] += delta
		var tall: float = maxf(0.8, cr.body_axis()[0].y - cr.global_position.y + 1.6) if here else 2.0
		var level := minf(e[2] / 0.35, 1.0) * tall if e[0] > 0.6 else maxf(0.0, e[0]) / 0.6 * tall
		for s: Array in e[1]:
			if is_instance_valid(s[0]):
				if e[0] <= 0.0:
					s[0].material_overlay = null
				else:
					(s[1] as ShaderMaterial).set_shader_parameter("level", level)
		if e[0] <= 0.0:
			_brittle.erase(cr)


func _gild_hands() -> void:
	player.fx.ring(player.global_position + Vector3.UP * 1.1, 1.3, Color(COIN, 0.9))
	if _hands.is_empty() and player.body and not player.body.gold_hand:
		Gilded.hand_of(player.body, 3.0)
		_hands = [true]


func _gain() -> void:
	var p := Skills.power("avarice")
	greed = mini(greed + 1, int(p.most))
	greed_t = minf(greed_t + float(p.more), float(p.time) * 2.0)
	player._mend(player.max_health * float(p.heal))
	player.stamina = player.max_stamina
	player.fx.ring(player.global_position + Vector3.UP * 1.1, 1.0 + 0.25 * greed, Color(COIN, 0.9))
	player._sfx("coins_pour", -6.0)


func _keep_pride(delta: float) -> void:
	if touch_t > 0.0:
		touch_t -= delta
		if touch_t <= 0.0 or player.dead:
			touch_t = 0.0
			if not _hands.is_empty():
				_hands.clear()
				Gilded.drop_hand(player.body)
	if greed_t > 0.0:
		greed_t -= delta
		if greed_t <= 0.0 or player.dead:
			greed_t = 0.0
			greed = 0
	if not _brittle.is_empty():
		_keep_brittle(delta)
	if _crown_t >= 0.0:
		_crown_t += delta
		var p := Skills.power("kings_dominion")
		var r := float(p.radius) * minf(1.0, _crown_t / float(p.run))
		for f in player._foes():
			if f in _crowned or not f.alive() or absf(f.global_position.y - _crown_at.y) > 3.0:
				continue
			var way: Vector3 = (f.global_position - _crown_at) * Vector3(1, 0, 1)
			if way.length() - f.hit_radius() > r:
				continue
			_crowned.append(f)
			var big: bool = f is Boss or f is StoneHart or f.has_meta("big")
			gild(f)
			f.take_hit(player.combat.get("sword_damage", 34.0) * player.damage_mult * float(p.damage_big if big else p.damage), _crown_at)
			if is_instance_valid(f) and f.alive():
				if f.has_method("stagger"):
					f.stagger()
					if "stagger_t" in f:
						f.stagger_t *= float(p.reel)
				if f is Creature:
					f.shove += way.normalized() * float(p.shove) / maxf(float(f.cfg.get("mass", 1.0)), 0.5)
				elif f is CharacterBody3D:
					f.velocity += way.normalized() * float(p.shove)
		if _crown_t > float(p.run):
			_crown_t = -1.0


# ---------- Kinship: whoever is yours comes ----------

var spirit: KinSpirit
var drain_t := 0.0            # the threads hold
var _ties: Array = []         # [foe, its thread]
var _row: KinRow

const ASH := Color(0.70, 0.74, 0.70)


## He was never far away.
func _call_spirit() -> void:
	if is_instance_valid(spirit):
		spirit.go()
	var p := Skills.power("spirit_companion")
	var r := player.body.rotation.y
	var at := player.global_position - Vector3(sin(r), 0, cos(r)) * 1.0 - Vector3(cos(r), 0, -sin(r)) * 1.2
	spirit = KinSpirit.come(player, self, _under(at), r)
	spirit.secs = float(p.time) * player.perk("kin")
	spirit.blow = player.combat.get("sword_damage", 34.0) * player.damage_mult * float(p.blow) * (1.25 if player.perk("kin") > 1.0 else 1.0)
	spirit.every = p.every
	spirit.reach = float(p.reach)
	player.fx.ring(spirit.global_position + Vector3.UP * 0.9, 1.6, Color(KinSpirit.GREEN, 0.9))


## A grey thread from your hand to each of the nearest.
func _tie() -> void:
	var p := Skills.power("life_drain")
	_untie()
	drain_t = float(p.time)
	var near := player._foes().filter(func(cr: Node3D) -> bool: return cr.global_position.distance_to(player.global_position) - cr.hit_radius() < float(p.reach))
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	for cr in near.slice(0, int(p.most)):
		var tie := KinTie.new()
		add_child(tie)
		_ties.append([cr, tie])
	player.fx.ring(player.global_position + Vector3.UP * 1.1, 1.3, Color(ASH, 0.9))


func _untie() -> void:
	for t: Array in _ties:
		if is_instance_valid(t[1]):
			t[1].let_go()
	_ties.clear()


func _drain(delta: float) -> void:
	var p := Skills.power("life_drain")
	drain_t -= delta
	if drain_t <= 0.0 or player.dead or _ties.is_empty():
		drain_t = 0.0
		_untie()
		return
	var hand := player.global_position + Vector3.UP * 1.25 + Vector3(sin(player.body.rotation.y), 0, cos(player.body.rotation.y)) * 0.35
	for t: Array in _ties.duplicate():
		var cr = t[0]
		if not is_instance_valid(cr) or not cr.alive() or cr.global_position.distance_to(player.global_position) - cr.hit_radius() > float(p.reach) * 1.35:
			if is_instance_valid(t[1]):
				t[1].let_go()
			_ties.erase(t)
			continue
		t[1].between(cr.global_position + Vector3.UP * 1.05, hand)
		t[1].beat -= delta
		if t[1].beat <= 0.0:         # (they pay it out twice a second)
			t[1].beat = 0.5
			var big: bool = cr is Boss or cr is StoneHart or cr.has_meta("big")
			var much: float = player.combat.get("sword_damage", 34.0) * player.damage_mult * float(p.damage_big if big else p.damage) * 0.5
			cr.take_hit(much, player.global_position)
			player._mend(much * float(p.heal))


## A hand on the ground: they get up behind you.
func _wake_the_row() -> void:
	var p := Skills.power("ancestral_awakening")
	var r := player.body.rotation.y
	_row = KinRow.rise(player, self, _under(player.global_position), Vector3(sin(r), 0, cos(r)), p, DisplayServer.is_touchscreen_available())
	player.shake = maxf(player.shake, 0.35)
	player.fx.wave(_under(player.global_position) + Vector3.UP * 0.1, 4.0, 0.6, Color(KinSpirit.GREEN, 0.9))
	_row.met.connect(func(f: Node3D) -> void:
		var big: bool = f is Boss or f is StoneHart or f.has_meta("big")
		if "guard_t" in f:
			f.guard_t = 0.0
		player.fx.hit(f.global_position + Vector3.UP * 1.1, _row.way, ImpactFx.made_of(f), 0.8)
		f.take_hit(player.combat.get("sword_damage", 34.0) * player.damage_mult * float(p.damage_big if big else p.damage), f.global_position - _row.way)
		if is_instance_valid(f) and f.alive():
			if f.has_method("stagger"):
				f.stagger()
			_push(f, _row.way, float(p.shove)))


# ---------- Marks ----------

var _marks := {}               # foe -> [seconds left, the sign over it]
var _blows := {}               # foe -> how many of your blows it has had lately

## Three of your blows mark a foe, or one step through it (for Heaven's Judgement).
func count_blow(cr: Node3D) -> void:
	if greed_t > 0.0 and is_instance_valid(cr) and not cr.alive() and not cr.has_meta("paid_up"):
		cr.set_meta("paid_up", true)
		_gain()
	if not "heavens_judgement" in known or not is_instance_valid(cr) or not cr.alive():
		return
	if player.move_id == "oath:phantom_step":
		mark(cr)
		return
	_blows[cr] = int(_blows.get(cr, 0)) + 1
	if _blows[cr] >= 3:
		_blows.erase(cr)
		mark(cr)


func mark(cr: Node3D) -> void:
	if _marks.has(cr):
		_marks[cr][0] = 14.0
		return
	var l := Label3D.new()
	l.text = "◆"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.pixel_size = 0.0036
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.10, 0.22)
	l.modulate = PALE
	l.shaded = false
	add_child(l)
	_marks[cr] = [14.0, l]


func marked(cr: Node3D) -> bool:
	return _marks.has(cr)


func _unmark(cr: Variant) -> void:
	if _marks.has(cr):
		if is_instance_valid(_marks[cr][1]):
			(_marks[cr][1] as Node).queue_free()
		_marks.erase(cr)


func _keep_marks(delta: float) -> void:
	for cr in _marks.keys():
		_marks[cr][0] -= delta
		if not is_instance_valid(cr) or not cr.alive() or _marks[cr][0] <= 0.0:
			_unmark(cr)
			continue
		var top: Array = cr.body_axis()
		(_marks[cr][1] as Node3D).global_position = Vector3(cr.global_position.x, maxf(top[0].y, top[1].y) + 0.55, cr.global_position.z)


# ---------- Perfect Counter ----------

## Seconds in which a blow is answered.
var counter_t := 0.0

## A blow on its way to you, said to in time: it doesn't land, and yours does.
func answers(from: Vector3) -> bool:
	if counter_t <= 0.0 or from == Vector3.INF:
		return false
	counter_t = 0.0
	var p := Skills.power("perfect_counter")
	var foe: Node3D
	for cr in player._foes():
		if cr.global_position.distance_to(from) < 2.6 and cr.global_position.distance_to(player.global_position) - cr.hit_radius() < float(p.reach) and (foe == null or cr.global_position.distance_to(from) < foe.global_position.distance_to(from)):
			foe = cr
	player._sfx("counter", 0.0)
	player.shake = maxf(player.shake, 0.35)
	player.since_damage = 0.4
	player.fx.ring(player.global_position + Vector3.UP * 1.2, 2.6, Color(PALE, 0.9))
	cd["perfect_counter"] = float(cd.get("perfect_counter", 0.0)) * 0.6      # (well said: it comes back sooner)
	if foe:
		var way := (foe.global_position - player.global_position) * Vector3(1, 0, 1)
		player._start_move("riposte", way)
		player.swing_hit[foe] = true
		var dmg: float = player.combat.get("sword_damage", 34.0) * player.damage_mult * float(p.damage)
		if "guard_t" in foe:
			foe.guard_t = 0.0
		foe.take_hit(dmg, player.global_position)
		if foe.alive():
			if foe.has_method("stagger"):
				foe.stagger()
			mark(foe)
		player.fx.hit(foe.global_position + Vector3.UP * 1.2, way.normalized(), ImpactFx.made_of(foe), 1.0)
		player.fx.streak(player.global_position + Vector3.UP * 1.2, foe.global_position + Vector3.UP * 1.2)
		player.hit_stop(0.16, foe)
	answered.emit(foe)
	return true


# ---------- Heaven's Judgement ----------

var _judged: Array = []        # [foe, seconds until it falls]

func _to_judge() -> Array:
	var p := Skills.power("heavens_judgement")
	var out := _marks.keys().filter(func(cr: Variant) -> bool: return is_instance_valid(cr) and cr.alive() and cr.global_position.distance_to(player.global_position) < float(p.reach))
	if out.is_empty():
		var near := player._foes().filter(func(cr: Node3D) -> bool: return cr.global_position.distance_to(player.global_position) < float(p.alone))
		near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
		out = near.slice(0, 1)
	return out


func judge() -> void:
	var gap := float(Skills.power("heavens_judgement").gap)
	var i := 0
	for cr in _to_judge():
		_judged.append([cr, 0.12 + gap * i])
		i += 1
	player.shake = maxf(player.shake, 0.3)


func _strike_down(delta: float) -> void:
	for j in _judged.duplicate():
		j[1] -= delta
		if j[1] > 0.0:
			continue
		_judged.erase(j)
		var cr = j[0]
		if not is_instance_valid(cr) or not cr.alive():
			continue
		var p := Skills.power("heavens_judgement")
		var big: bool = cr is Boss or cr is StoneHart or cr.has_meta("big") or (cr is Creature and float(cr.cfg.get("mass", 1.0)) > 2.5)
		Lightning.strike(self, _under(cr.global_position), PALE)
		player._sfx("judgement_bolt", -1.0)
		player.shake = maxf(player.shake, 0.32)
		_unmark(cr)
		if "guard_t" in cr:
			cr.guard_t = 0.0
		cr.take_hit(player.combat.get("sword_damage", 34.0) * player.damage_mult * float(p.damage_big if big else p.damage), player.global_position)
		if is_instance_valid(cr) and cr.alive() and cr.has_method("stagger"):
			cr.stagger()


# ---------- Every frame ----------

func _physics_process(delta: float) -> void:
	for id in cd:
		cd[id] = maxf(0.0, float(cd[id]) - delta)
	if guard_t > 0.0:
		guard_t -= delta
		_hit_t = minf(1.0, _hit_t + delta * 1.9)
		_dome.global_position = _under(player.global_position) - Vector3.UP * 0.1
		_dome.rotation.y += delta * 0.12
		_dome_mat.set_shader_parameter("up", clampf((_guard_full - guard_t) / 0.22, 0.0, 1.0) * 1.1)
		_dome_mat.set_shader_parameter("fade", clampf(guard_t / 0.45, 0.0, 1.0))
		_dome_mat.set_shader_parameter("hit_t", _hit_t)
		_light.global_position = player.global_position + Vector3.UP * 1.6
		_light.light_energy = 1.4 * clampf(guard_t / 0.45, 0.0, 1.0) + 2.0 * (1.0 - _hit_t)
		_keep_out(delta)
		var heal := player.perk("dome_heal", 0.0)
		if heal > 0.0 and not player.dead and player.health < player.max_health:
			player._mend(heal * delta)
		if guard_t <= 0.0 or player.dead:
			guard_t = 0.0
			_dome.visible = false
			_light.visible = false
	step_t = maxf(0.0, step_t - delta)
	counter_t = maxf(0.0, counter_t - delta)
	_keep_pride(delta)
	if drain_t > 0.0:
		_drain(delta)
	if not _marks.is_empty():
		_keep_marks(delta)
	if not _judged.is_empty():
		_strike_down(delta)
	if is_instance_valid(_decoy):
		_decoy_t -= delta
		if _decoy_t <= 0.0:
			_forget_decoy()
	if not _run.is_empty():
		_run_out(delta)
	if not _bound.is_empty():
		_keep_bound(delta)
	if field_t > 0.0 and _field:
		_keep_field(delta)


## Everything over at once (a new save, a death).
func clear() -> void:
	guard_t = 0.0
	field_t = 0.0
	step_t = 0.0
	counter_t = 0.0
	_judged.clear()
	drain_t = 0.0
	_untie()
	if is_instance_valid(spirit):
		spirit.queue_free()
	spirit = null
	if is_instance_valid(_row):
		_row.queue_free()
	touch_t = 0.0
	greed_t = 0.0
	greed = 0
	_crown_t = -1.0
	for cr in _brittle:
		_brittle[cr][0] = 0.0
	_keep_brittle(0.0)
	if not _hands.is_empty():
		_hands.clear()
		Gilded.drop_hand(player.body)
	for cr in _marks.keys():
		_unmark(cr)
	_blows.clear()
	_forget_decoy()
	cd.clear()
	if _dome:
		_dome.visible = false
	_light.visible = false
	for b in _bound:
		if is_instance_valid(b[2]):
			(b[2] as Node).queue_free()
	_bound.clear()
	for cr in _slowed:
		if is_instance_valid(cr):
			cr.slow = 1.0
	_slowed.clear()
	if _run.has("disc") and is_instance_valid(_run.disc):
		(_run.disc as Node).queue_free()
	_run = {}
	if is_instance_valid(_field):
		_field.queue_free()
	_field = null


## The ground under a point, or the floor that is laid over it there (paving, steps, a hall).
func _under(p: Vector3) -> Vector3:
	var y: float = player.data.height(p.x, p.z) if player.data else p.y
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 3.0)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and not hit.collider is CharacterBody3D and not hit.collider.is_in_group("terrain"):
		return Vector3(p.x, hit.position.y + LAID, p.z)
	return Vector3(p.x, y if absf(y - p.y) < 1.6 else p.y, p.z)


## How far above the ground's own height something on a built floor is put at least, so that
## circle() can tell a floor from a field.
const LAID := 0.012
## How high a circle of light lies over the ground: clear of paving and trodden earth, which are laid on it.
const LIFT := 0.12


## A circle of light lying on the ground, over its bumps. seal: a drawing in assets/fx.
static func circle(under: Node3D, at: Vector3, r: float, seal: String, c: Color, data: WorldData, rings := 9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16 if rings < 6 else 36
	var flat := data == null or absf(data.height(at.x, at.z) - at.y) > LAID * 0.5    # a floor over the ground: lay it level
	st.set_uv(Vector2(0.5, 0.5))
	st.add_vertex(Vector3(0, LIFT, 0))
	for i in range(1, rings + 1):
		for k in n:
			var a := TAU * k / n
			var p := Vector2(sin(a), cos(a)) * i / rings
			var y := 0.0 if flat else clampf(data.height(at.x + p.x * r, at.z + p.y * r) - at.y, -2.5, 2.5)
			st.set_uv(p * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(p.x * r, y + LIFT, p.y * r))
	for k in n:
		st.add_index(0)
		st.add_index(1 + k)
		st.add_index(1 + (k + 1) % n)
	for i in range(1, rings):
		var a0 := 1 + (i - 1) * n
		var b0 := 1 + i * n
		for k in n:
			var k2 := (k + 1) % n
			for v in [a0 + k, b0 + k, b0 + k2, a0 + k, b0 + k2, a0 + k2]:
				st.add_index(v)
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = GROUND
	m.set_shader_parameter("seal", load("res://assets/fx/%s.png" % seal))
	m.set_shader_parameter("color", c)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(mi)
	mi.global_position = at
	return mi
