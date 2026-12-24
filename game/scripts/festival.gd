class_name Festival
extends Node3D
## The Lantern Festival at the Vermilion Keep (data/festival.json). Every few
## days (SkyCycle.day) from late afternoon until midnight the keep's outer
## court fills with strings of red paper lanterns, food stalls and a
## festival trader, villagers dancing round a drummer, and fireworks over
## Lantern Bay after dark; people have festival things to say, and the Pit's
## exhibition bouts pay triple on bets.
##
## Things to do, each paying festival tokens (swapped at the trader for rare
## things): the archery contest in the training yard (five arrows, a swaying
## aim you can steady by holding), arm-wrestling at the table by the stalls
## (tap faster than they push), and the lantern hunt (five floating lanterns
## hidden round the keep). Everything put up for the night is taken down
## again when it ends.

## True while the festival is on (villagers' festival lines, Pit bets).
static var active := false
static var instance: Festival

var cfg: Dictionary = {}
var fortress: Fortress
var player: Player
var state: GameState
var hud: Hud
var story: Story
var sky: SkyCycle
var sfx: Callable = Callable()
var mobile := false
var _root: Node3D            # everything put up for the night
var _spawned: Array[String] = []
var _check := 0.0
var _fw := 2.0
var rng := RandomNumberGenerator.new()
var targets: Array[Node3D] = []
var wrestle_seat: Interactable
var hunt: Array[Interactable] = []


func setup(f: Fortress, w: Node) -> void:
	instance = self
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/festival.json"))
	fortress = f
	player = w.player
	state = w.state
	hud = w.hud
	story = w.story
	sky = w.sky
	mobile = w.mobile
	rng.randomize()


## Is the festival on at this day and hour?
func is_on(day: int, hour: float) -> bool:
	return day % int(cfg.period) == int(cfg.offset) and hour >= float(cfg.start_hour) and hour < float(cfg.end_hour)


## Days until the next festival (0 = today).
func days_until(day: int) -> int:
	return posmod(int(cfg.offset) - day, int(cfg.period))


func _process(delta: float) -> void:
	if sky == null:
		return
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		var on := is_on(sky.day, sky.time_of_day)
		if on and not active:
			begin()
		elif not on and active:
			end()
		elif not active and days_until(sky.day) == 0 and sky.time_of_day > 7.0 and not state.has_flag("fest_told_%d" % sky.day):
			state.set_flag("fest_told_%d" % sky.day)
			hud.toast("Tonight: the Lantern Festival at the Vermilion Keep, from four in the afternoon.", "quest")
	if active:
		_fireworks(delta)


# ---------- Putting it up and taking it down ----------

func at(x: float, z: float, up := 0.0) -> Vector3:
	return fortress.to_global(Vector3(x, fortress._top(x, z) + up, z))


func begin() -> void:
	active = true
	_root = Node3D.new()
	fortress.add_child(_root)
	_lantern_strings()
	_stalls()
	_dancers()
	_archery_range()
	_wrestling_table()
	_lantern_hunt()
	if player.global_position.distance_to(fortress.global_position) < 250.0:
		hud.show_banner("The Lantern Festival", "The keep is lit for the night.")


func end() -> void:
	active = false
	for id in _spawned:
		story.remove_villager(id)
	_spawned.clear()
	targets.clear()
	hunt.clear()
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null
	if player.controller is Minigame:
		(player.controller as Minigame).finish("The festival is over for tonight.")


## Strings of red paper lanterns on poles across the outer court (one multimesh).
func _lantern_strings() -> void:
	var wood := Structures.wood(Color(0.35, 0.22, 0.12))
	var pts: Array[Vector3] = []
	var lines := [[Vector2(-30, 14), Vector2(30, 14)], [Vector2(-30, 24), Vector2(30, 24)], [Vector2(-30, 34), Vector2(30, 34)],
		[Vector2(-30, 14), Vector2(-30, 34)], [Vector2(30, 14), Vector2(30, 34)], [Vector2(-8, 14), Vector2(8, 34)], [Vector2(8, 14), Vector2(-8, 34)]]
	var poles := {}
	for l in lines:
		for e in l:
			poles[e] = true
		var a := at(l[0].x, l[0].y, 5.0)
		var b := at(l[1].x, l[1].y, 5.0)
		var n := int(a.distance_to(b) / (2.4 if not mobile else 3.2))
		for k in range(1, n):
			var t := float(k) / n
			pts.append(a.lerp(b, t) - Vector3(0, sin(t * PI) * 1.4, 0))
	var cord := Structures.plain(Color(0.15, 0.1, 0.08))
	for l in lines:
		var a := fortress.to_local(at(l[0].x, l[0].y, 5.0))
		var b := fortress.to_local(at(l[1].x, l[1].y, 5.0))
		for k in 8:
			var p0 := a.lerp(b, k / 8.0) - Vector3(0, sin(k / 8.0 * PI) * 1.4, 0)
			var p1 := a.lerp(b, (k + 1) / 8.0) - Vector3(0, sin((k + 1) / 8.0 * PI) * 1.4, 0)
			var seg := Structures.box(_root, Vector3(0.025, 0.025, p0.distance_to(p1)), (p0 + p1) * 0.5, cord)
			seg.look_at_from_position(fortress.to_global((p0 + p1) * 0.5), fortress.to_global(p1), Vector3.UP)
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for e in poles:
		var p := fortress.to_local(at(e.x, e.y))
		Structures.cyl(_root, 0.08, 0.1, 5.2, p + Vector3(0, 2.6, 0), wood)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var s := SphereMesh.new()
	s.radius = 0.13
	s.height = 0.34
	s.radial_segments = 8
	s.rings = 4
	mm.mesh = s
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), fortress.to_local(pts[i])))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Structures.glow_mat(Color(1.0, 0.3, 0.12), 1.4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	# Two warm lights over the court (phones: one).
	for k in (1 if mobile else 2):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.3)
		l.light_energy = 2.0
		l.omni_range = 26.0
		_root.add_child(l)
		l.global_position = at(-12.0 + k * 24.0, 24.0, 6.0)


func _stall(x: float, z: float, yaw: float, cloth: Color) -> void:
	var wood := Structures.wood(Color(0.4, 0.26, 0.15))
	var n := Node3D.new()
	_root.add_child(n)
	n.global_position = at(x, z)
	n.rotation.y = yaw
	Structures.box(n, Vector3(2.4, 0.9, 0.8), Vector3(0, 0.45, 0.4), wood, Vector3.ZERO, true)
	for sx in [-1.1, 1.1]:
		for sz in [0.0, 1.2]:
			Structures.cyl(n, 0.05, 0.05, 2.3, Vector3(sx, 1.15, sz - 0.2), wood)
	Structures.box(n, Vector3(2.7, 0.06, 1.9), Vector3(0, 2.35, 0.35), Structures.plain(cloth, 0.9), Vector3(0.15, 0, 0))
	for k in 3:
		Structures.sphere(n, 0.15, Vector3(-0.8 + k * 0.8, 2.05, 1.1), Structures.glow_mat(Color(1.0, 0.4, 0.15), 2.5), Vector3(1, 1.3, 1))


func _stalls() -> void:
	_stall(-22.0, 20.0, PI * 0.5, Color(0.75, 0.15, 0.1))
	_stall(22.0, 20.0, -PI * 0.5, Color(0.85, 0.65, 0.2))
	_spawn({"id": "festival_cook", "name": "Auntie Mei-Lin", "role": "merchant", "shop": "festival", "home": _xz(-23.3, 20.0), "face_local": PI * 0.5,
		"outfit": {"model": "female", "kit": "peasant", "jacket": [0.75, 0.15, 0.1], "pants": [0.2, 0.15, 0.12], "boots": [0.1, 0.08, 0.07], "hair": [0.6, 0.6, 0.62], "accessories": ["apron", "headscarf"]},
		"lines": {"default": ["Dumplings! Skewers! Moon buns! Festival prices, festival smiles!"]}})
	_spawn({"id": "festival_trader", "name": "Trader Quan", "role": "festival", "festival_kind": "trader", "home": _xz(23.3, 20.0), "face_local": -PI * 0.5,
		"outfit": {"model": "male", "kit": "peasant", "jacket": [0.55, 0.42, 0.12], "pants": [0.15, 0.1, 0.08], "boots": [0.1, 0.07, 0.05], "hair": [0.08, 0.06, 0.05], "accessories": ["hat"]},
		"lines": {"default": ["Tokens! Bring me festival tokens, I have things you won't see again until next festival."]}})


func _dancers() -> void:
	var n := 4 if mobile else 7
	for k in n:
		var a := k * TAU / n
		var outfit := {"model": "female" if k % 2 == 0 else "male", "kit": "peasant",
			"jacket": [[0.75, 0.15, 0.1], [0.85, 0.7, 0.2], [0.2, 0.35, 0.6], [0.9, 0.85, 0.8]][k % 4],
			"pants": [0.2, 0.15, 0.12], "boots": [0.1, 0.08, 0.07], "hair": [[0.1, 0.07, 0.05], [0.5, 0.3, 0.12], [0.06, 0.05, 0.04]][k % 3]}
		_spawn({"id": "festival_dancer_%d" % k, "name": ["Ling", "Toma", "Hesper", "Oru", "Saffi", "Bram", "Ilka"][k], "role": "villager",
			"home": _xz(-12.0 + cos(a) * 3.0, 30.0 + sin(a) * 3.0), "face_local": a + PI, "idle_anim": "Dance",
			"outfit": outfit, "lines": {"default": ["Dance with us! No? Then at least clap!", "Lanterns up, worries down!"]}})
	_spawn({"id": "festival_drummer", "name": "Drummer Kael", "role": "villager", "home": _xz(-12.0, 30.0), "face_local": 0.0, "idle_anim": "Interact",
		"outfit": {"model": "male", "kit": "peasant", "jacket": [0.6, 0.1, 0.08], "pants": [0.1, 0.08, 0.07], "boots": [0.1, 0.08, 0.07], "hair": [0.05, 0.04, 0.03]},
		"lines": {"default": ["*boom* *boom* *ba-boom*"]}})
	Structures.cyl(_root, 0.35, 0.35, 0.6, fortress.to_local(at(-12.0, 30.6, 0.3)), Structures.plain(Color(0.6, 0.12, 0.08)))


func _spawn(c: Dictionary) -> Villager:
	var face: float = rad_to_deg(float(c.get("face_local", 0.0)) + fortress.global_rotation.y)
	c.erase("face_local")
	c["face"] = face
	c["mode"] = "work"
	c["wander"] = 0.0
	c["keep"] = true
	var v := story.spawn_villager(c, 900 + _spawned.size())
	_spawned.append(c.id)
	return v


func _xz(x: float, z: float) -> Array:
	var p := at(x, z)
	return [p.x, p.z]


# ---------- Fireworks over the bay ----------

func _fireworks(delta: float) -> void:
	if sky.time_of_day < 19.5 and sky.time_of_day > 6.0:
		return
	_fw -= delta
	if _fw > 0.0:
		return
	_fw = rng.randf_range(2.5, 5.0) * (1.5 if mobile else 1.0)
	var bay := Vector3(-50, 0, 145)
	if player.global_position.distance_to(bay) > 320.0:
		return
	var at3 := bay + Vector3(rng.randf_range(-15, 15), rng.randf_range(22, 32), rng.randf_range(-15, 15))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 28 if mobile else 48
	p.lifetime = 1.6
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -3.0, 0)
	p.damping_min = 2.5
	p.damping_max = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.4)
	var c: Color = [Color(1.0, 0.3, 0.15), Color(1.0, 0.8, 0.3), Color(0.5, 0.8, 1.0), Color(1.0, 0.45, 0.75)][rng.randi() % 4]
	q.material = Structures.glow_mat(c, 6.0)
	(q.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	p.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	add_child(p)
	p.global_position = at3
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
	if sfx.is_valid():
		sfx.call("firework", -10.0 + clampf(30.0 - player.global_position.distance_to(at3) * 0.1, -14.0, 0.0), rng.randf_range(0.9, 1.1))


# ---------- Tokens and the trader ----------

## Called when you win a festival game (keep reputation).
var on_win: Callable = Callable()

func give_tokens(n: int, why: String) -> void:
	state.add_item("festival_token", n)
	if on_win.is_valid():
		on_win.call()
	hud.toast("%s: +%d festival token%s" % [why, n, "s" if n > 1 else ""], "level")


## Conversations for the festival's own people (Services, role "festival").
func menu_for(v: Villager) -> Dictionary:
	match str(v.cfg.get("festival_kind", "")):
		"trader":
			var ex: Array = cfg.exchange
			var names := ex.map(func(e: Dictionary) -> String: return "%s (%d token%s)" % [state.item_name(e.item), int(e.tokens), "s" if int(e.tokens) > 1 else ""])
			return {"lines": v.lines_for("default") + ["You have %d token%s." % [state.count("festival_token"), "" if state.count("festival_token") == 1 else "s"]],
				"choices": names + ["Just looking"], "on_choice": func(i: int) -> Dictionary:
					if i >= ex.size():
						return {}
					var e: Dictionary = ex[i]
					if state.count("festival_token") < int(e.tokens):
						return {"lines": ["That's %d tokens, friend. Win some at the archery, the arm-wrestling or the lantern hunt." % int(e.tokens)]}
					state.remove_item("festival_token", int(e.tokens))
					state.add_item(str(e.item))
					return {"lines": ["A fine choice. The %s is yours." % state.item_name(e.item)]}}
		"archery":
			return {"lines": ["Five arrows, three targets. The aim drifts as you breathe: hold the button to steady it, let go to loose. %d points earns a token, %d earns two." % [int(cfg.archery.token), int(cfg.archery.gold)]],
				"choices": ["Take a bow", "Not now"], "on_choice": func(i: int) -> Dictionary:
					if i == 0:
						start_archery.call_deferred()
					return {}}
		"wrestle":
			var who := _next_wrestler()
			return {"lines": ["Elbow on the table, hand in hand. Tap as fast as you can: whoever's arm goes down loses.", "Next up: %s." % who.name],
				"choices": ["Wrestle %s" % who.name, "Not now"], "on_choice": func(i: int) -> Dictionary:
					if i == 0:
						start_wrestle.call_deferred(who)
					return {}}
		"hunt":
			var found := _hunt_found()
			if found < int(cfg.hunt_lanterns):
				return {"lines": ["Five of my lanterns slipped their strings and drifted off round the keep. Bring them back to me? You've found %d." % found]}
			if state.has_flag(_hunt_key() + "_paid"):
				return {"lines": ["You found them all already. Enjoy the night!"]}
			return _pay_hunt()
	return {}


func _pay_hunt() -> Dictionary:
	state.set_flag(_hunt_key() + "_paid")
	give_tokens(int(cfg.hunt_tokens), "Lantern hunt")
	return {"lines": ["You found every one! Here, as promised."]}


# ---------- The lantern hunt ----------

func _hunt_key() -> String:
	return "fest_hunt_%d" % sky.day


func _hunt_found() -> int:
	var n := 0
	for k in int(cfg.hunt_lanterns):
		if state.has_flag("%s_%d" % [_hunt_key(), k]):
			n += 1
	return n


func _lantern_hunt() -> void:
	_spawn({"id": "festival_lantern_keeper", "name": "Lantern-keeper Sui", "role": "festival", "festival_kind": "hunt", "home": _xz(-4.0, 16.0), "face_local": 0.0,
		"outfit": {"model": "female", "kit": "peasant", "jacket": [0.85, 0.2, 0.15], "pants": [0.2, 0.1, 0.08], "boots": [0.1, 0.07, 0.05], "hair": [0.05, 0.04, 0.03], "accessories": ["bun"]},
		"lines": {"default": ["Oh, my lanterns!"]}})
	var spots := [Vector2(-38, 36), Vector2(38, 8), Vector2(-24, -6), Vector2(30, -48), Vector2(-34, -28)]
	var glow := Structures.glow_mat(Color(1.0, 0.4, 0.15), 3.0)
	for k in mini(spots.size(), int(cfg.hunt_lanterns)):
		if state.has_flag("%s_%d" % [_hunt_key(), k]):
			continue
		var p := at(spots[k].x, spots[k].y, 1.6)
		var it := Interactable.new("Catch the drifting lantern", 2.2)
		_root.add_child(it)
		it.global_position = p - Vector3(0, 1.2, 0)
		var l := Structures.sphere(it, 0.25, Vector3(0, 1.2, 0), glow, Vector3(1, 1.3, 1))
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tw := l.create_tween().set_loops()
		tw.tween_property(l, "position:y", 1.45, 1.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(l, "position:y", 1.2, 1.6).set_trans(Tween.TRANS_SINE)
		var key := "%s_%d" % [_hunt_key(), k]
		it.action = func(n: Interactable) -> void:
			state.set_flag(key)
			hunt.erase(n)
			n.queue_free()
			hud.toast("Lantern caught (%d of %d). Take them back to the lantern-keeper." % [_hunt_found(), int(cfg.hunt_lanterns)], "quest")
		hunt.append(it)


# ---------- Archery ----------

func _archery_range() -> void:
	_spawn({"id": "festival_archer", "name": "Archery Master Ren", "role": "festival", "festival_kind": "archery", "home": _xz(11.0, -10.5), "face_local": PI * 0.5,
		"outfit": {"model": "male", "kit": "ranger", "jacket": [0.25, 0.35, 0.2], "pants": [0.15, 0.12, 0.1], "boots": [0.12, 0.09, 0.07], "hair": [0.3, 0.28, 0.26], "accessories": ["beard"]},
		"lines": {"default": ["Steady breath, steady hand."]}})
	var straw := Structures.plain(Color(0.78, 0.68, 0.42), 0.95)
	var rings := [[0.6, Color(0.92, 0.9, 0.85)], [0.45, Color(0.15, 0.15, 0.18)], [0.3, Color(0.2, 0.4, 0.75)], [0.15, Color(0.8, 0.12, 0.08)], [0.06, Color(0.95, 0.8, 0.2)]]
	targets.clear()
	for k in (cfg.archery.distances as Array).size():
		var d: float = cfg.archery.distances[k]
		var t := Node3D.new()
		_root.add_child(t)
		t.global_position = at(12.0 + d, -8.0 + (k - 1) * 3.0, 1.4)
		t.rotation.y = fortress.global_rotation.y - PI * 0.5   # its face looks back down the range (-x)
		for r in rings.size():
			var disc := Structures.cyl(t, rings[r][0], rings[r][0], 0.08 + r * 0.01, Vector3(0, 0, 0.0), straw if r == 0 else Structures.plain(rings[r][1], 0.9), Vector3(PI * 0.5, 0, 0))
			if r == 0:
				disc.material_override = Structures.plain(rings[0][1], 0.9)
		Structures.cyl(t, 0.05, 0.05, 1.4, Vector3(-0.25, -0.75, -0.1), Structures.wood(Color(0.35, 0.22, 0.12)), Vector3(0.2, 0, 0))
		Structures.cyl(t, 0.05, 0.05, 1.4, Vector3(0.25, -0.75, -0.1), Structures.wood(Color(0.35, 0.22, 0.12)), Vector3(0.2, 0, 0))
		targets.append(t)


func start_archery() -> void:
	if player.controller != null or targets.is_empty():
		return
	var g := Archery.new()
	g.fest = self
	add_child(g)
	g.begin()


func start_wrestle(who: Dictionary) -> void:
	if player.controller != null or wrestle_seat == null:
		return
	var g := Wrestle.new()
	g.fest = self
	g.who = who
	add_child(g)
	g.begin()


func _next_wrestler() -> Dictionary:
	var beaten := int(state.flags.get("fest_wrestle_wins", 0))
	var list: Array = cfg.wrestlers
	return list[mini(beaten, list.size() - 1)]


func _wrestling_table() -> void:
	var wood := Structures.wood(Color(0.42, 0.28, 0.16))
	var n := Node3D.new()
	_root.add_child(n)
	n.global_position = at(-14.0, 18.0)
	n.rotation.y = fortress.global_rotation.y
	Structures.box(n, Vector3(0.8, 0.06, 0.8), Vector3(0, 0.75, 0), wood, Vector3.ZERO, true)
	Structures.cyl(n, 0.08, 0.1, 0.72, Vector3(0, 0.36, 0), wood)
	Furniture.chair(n, Vector3(0, 0, -0.8), 0.0, wood, 0.3)
	Furniture.chair(n, Vector3(0, 0, 0.8), PI, wood, 0.3)
	for it in n.find_children("*", "Interactable", true, false):
		if n.to_local((it as Node3D).global_position).z < 0.0:
			wrestle_seat = it
		else:
			it.queue_free()   # the far chair is the wrestler's
	wrestle_seat.label = "Sit down to arm-wrestle"
	_spawn({"id": "festival_wrestle", "name": "Table-master Bo", "role": "festival", "festival_kind": "wrestle", "home": _xz(-15.6, 18.0), "face_local": PI * 0.5,
		"outfit": {"model": "male", "kit": "peasant", "jacket": [0.45, 0.3, 0.2], "pants": [0.2, 0.16, 0.12], "boots": [0.12, 0.09, 0.07], "hair": [0.1, 0.08, 0.06], "accessories": ["beard"]},
		"lines": {"default": ["Who's next to the table?"]}})


## A festival game that takes over the hero (Player.controller).
class Minigame:
	extends Node
	var fest: Festival

	func finish(msg := "") -> void:
		var p := fest.player
		if p.controller == self:
			p.controller = null
			p.touch_labels = {}
			p.body.hold("")
			p.body.position = Vector3.ZERO
			p.body.rotation = Vector3(0, p.body.global_rotation.y, 0)
			p.body.play("Idle", 0.2)
		if msg != "":
			fest.hud.toast(msg, "")
		queue_free()

	## You are gone from the game (Player.let_go).
	func give_up() -> void:
		finish()


## Five arrows at the three targets: the aim sways with your breathing; hold
## to steady it (a little while), let go to loose.
class Archery:
	extends Minigame
	var arrow := 0
	var score := 0
	var t := 0.0
	var steady := 2.0
	var reticle: MeshInstance3D
	var held_before := false
	## For tests: aim offset override (metres on the target face) or null.
	var aim_override = null

	func begin() -> void:
		var p := fest.player
		p.controller = self
		p.global_position = fest.at(12.0, -8.0) + Vector3(0, 0.1, 0)
		p.velocity = Vector3.ZERO
		p.body.hold("bow")
		p.body.play("Bow_Aim", 0.2)
		p.touch_labels = {"attack": "DRAW", "dodge": "QUIT"}
		reticle = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.07
		tm.outer_radius = 0.1
		reticle.mesh = tm
		reticle.material_override = Structures.glow_mat(Color(1.0, 0.2, 0.1), 4.0)
		reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(reticle)      # (gone with the game, however it ends)
		fest.hud.toast("Hold to draw and steady your aim, release to loose.", "")

	func target() -> Node3D:
		return fest.targets[arrow % fest.targets.size()]

	## Where the aim is on the target's face (metres from the bullseye).
	func aim() -> Vector2:
		if aim_override != null:
			return aim_override
		var d: float = fest.cfg.archery.distances[arrow % fest.targets.size()]
		var amp := float(fest.cfg.archery.sway) * (0.6 + d / 30.0) * (0.35 if held_before and steady > 0.0 else 1.0)
		return Vector2(sin(t * 1.7) * amp, sin(t * 2.3 + 1.0) * amp * 0.7)

	func control(p: Player, _stick: Vector2, delta: float) -> void:
		t += delta
		var tg := target()
		var to := tg.global_position - p.global_position
		p.body.global_transform = Transform3D(Basis(Vector3.UP, atan2(to.x, to.z)), p.global_position)
		p.yaw = lerp_angle(p.yaw, atan2(-to.x, -to.z) + 0.15, 1.0 - exp(-5.0 * delta))
		p.pitch = lerpf(p.pitch, -0.08, 1.0 - exp(-5.0 * delta))
		p.follow_camera(p.global_position + Vector3(0, 1.6, 0), delta)
		p.body.play("Bow_Aim", 0.2)
		var held: bool = p.attack_held or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_F) \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if held:
			steady -= delta
		var a := aim()
		reticle.global_position = tg.global_transform * Vector3(a.x, a.y, 0.12)
		reticle.global_basis = tg.global_basis * Basis(Vector3.RIGHT, PI * 0.5)
		if p.dodge_pressed:
			finish("You put the bow down.")
			return
		# Loose on release (or on a tap if there was no draw).
		if (held_before and not held) or (p.attack_pressed and not held):
			_loose(a)
		held_before = held
		if not held:
			steady = minf(2.0, steady + delta * 0.8)

	func _loose(a: Vector2) -> void:
		var tg := target()
		var r := a.length()
		var pts := 10 if r < 0.08 else (8 if r < 0.17 else (6 if r < 0.32 else (4 if r < 0.47 else (2 if r < 0.62 else 0))))
		score += pts
		arrow += 1
		fest.player.body.play_once("Bow_Shoot", 0.05)
		if fest.sfx.is_valid():
			fest.sfx.call("arrow_loose", -6.0, 1.0)
			fest.sfx.call("target_hit" if pts > 0 else "arrow_hit", -8.0, 1.0)
		var shaft := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.012
		m.bottom_radius = 0.012
		m.height = 0.6
		shaft.mesh = m
		shaft.material_override = Structures.plain(Color(0.35, 0.25, 0.15))
		tg.add_child(shaft)
		shaft.position = Vector3(a.x, a.y, 0.35)
		shaft.rotation = Vector3(PI * 0.5, 0, 0)
		fest.hud.toast("%s · %d points (%d after %d of %d)" % [["Miss", "", "Outer ring", "", "Blue", "", "Black", "", "Red", "", "Bullseye!"][pts], pts, score, arrow, int(fest.cfg.archery.arrows)], "")
		steady = 2.0
		if arrow >= int(fest.cfg.archery.arrows):
			var tokens := 2 if score >= int(fest.cfg.archery.gold) else (1 if score >= int(fest.cfg.archery.token) else 0)
			if tokens > 0:
				fest.give_tokens(tokens, "Archery (%d points)" % score)
			finish("Final score: %d." % score if tokens == 0 else "")


## Arm-wrestling: tap (attack) to push; the opponent pushes back in surges.
class Wrestle:
	extends Minigame
	var who: Dictionary
	var bar := 0.0
	var t := 0.0
	var foe: ExplorerBody
	var ui: CanvasLayer
	var pb: ProgressBar

	func begin() -> void:
		var p := fest.player
		var seat := fest.wrestle_seat
		p.controller = self
		p.global_position = seat.global_position
		p.velocity = Vector3.ZERO
		p.body.global_transform = Furniture.seat_transform(seat, "Sit_Rest")
		p.body.play("Arm_Wrestle", 0.3)
		p.touch_labels = {"attack": "PUSH!", "dodge": "QUIT"}
		foe = ExplorerBody.new()
		foe.outfit = {"model": "male", "kit": "peasant", "jacket": Color(0.4, 0.3, 0.2), "pants": Color(0.2, 0.16, 0.12), "seed": hash(who.name)}
		fest._root.add_child(foe)
		var opp := Transform3D(seat.global_basis * Basis(Vector3.UP, PI), seat.global_transform * Vector3(0, 0, 1.6))
		var tmp := Node3D.new()
		fest._root.add_child(tmp)
		tmp.global_transform = opp
		tmp.set_meta("seat_h", 0.49)
		tmp.set_meta("back", 0.175)
		foe.global_transform = Furniture.seat_transform(tmp, "Sit_Rest")
		tmp.queue_free()
		foe.play("Arm_Wrestle", 0.2)
		ui = CanvasLayer.new()
		ui.layer = 6
		add_child(ui)
		pb = ProgressBar.new()
		pb.min_value = -1.0
		pb.max_value = 1.0
		pb.show_percentage = false
		pb.set_anchors_preset(Control.PRESET_CENTER_TOP)
		pb.position = Vector2(-220, 90)
		pb.custom_minimum_size = Vector2(440, 26)
		ui.add_child(pb)
		fest.hud.show_banner("Arm-wrestling", "against %s · tap as fast as you can!" % who.name)

	func control(p: Player, _stick: Vector2, delta: float) -> void:
		t += delta
		# Watch from the side of the table, both arms in view.
		var side := fest.wrestle_seat.global_rotation.y + PI * 0.5
		p.yaw = lerp_angle(p.yaw, side, 1.0 - exp(-4.0 * delta))
		p.pitch = lerpf(p.pitch, -0.35, 1.0 - exp(-4.0 * delta))
		p.follow_camera(fest.wrestle_seat.global_transform * Vector3(0, 1.0, 0.8), delta)
		p.body.play("Arm_Wrestle", 0.2, 1.0 + clampf(bar, 0.0, 1.0))
		if t < 1.2:
			return   # "Ready... go!"
		var strength := float(who.strength)
		var surge := 1.0 + 0.6 * maxf(0.0, sin(t * 1.3))
		bar -= strength * 0.32 * surge * delta
		if p.attack_pressed:
			bar += 0.075
		pb.value = bar
		if p.dodge_pressed:
			_done(false, "You let go.")
		elif bar >= 1.0:
			_done(true, "")
		elif bar <= -1.0:
			_done(false, "%s slams your hand down. The crowd groans." % who.name)

	func give_up() -> void:
		if is_instance_valid(foe):
			foe.queue_free()
		finish()

	func _done(won: bool, msg: String) -> void:
		if won:
			fest.state.flags["fest_wrestle_wins"] = int(fest.state.flags.get("fest_wrestle_wins", 0)) + 1
			fest.give_tokens(1, "Beat %s at arm-wrestling" % who.name)
			fest.player.body.play_once("Cheer", 0.1)
		if is_instance_valid(foe):
			foe.queue_free()
		finish(msg)
