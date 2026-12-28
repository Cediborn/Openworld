class_name MidasFight
extends Node3D
## The auction in the Weighing Court of Kesargarh (act 3), and what comes of it: Jagat Soneri in his gold (Midas), at noon,
## among eight fire baskets that nobody needed.
##
##   He reaches for everything that is loose. If a fire stands between you and him it goes to him instead of you, his gold
##   gets hot, and a piece of it cracks off. While he is hot he can be struck. Four pieces.
##   Midas Prison: a ring round your feet and then a cage. Out of the ring in time; or Golden Touch; or four good blows.
##   Kingdom of Gold: he buys the floor, a patch at a time, and always the one you stand on. Keep moving.
##
## Numbers and words: data/act_three.json ("fight", "scenes", "barks").

const GOLD := Color(1.0, 0.70, 0.22)

var act: ActThree
var cfg: Dictionary = {}
var man: Midas
## Is it being fought?
var on := false
var _flying := -1                     # the basket that is on its way to him
var _dark := {}                       # basket -> seconds until it burns again
var _cage: Node3D
var _cage_body: StaticBody3D
var _cage_at := Vector3.ZERO
var _cage_t := 0.0
var _cage_blows := 0
var _last_swing := -1
var _ring: MeshInstance3D
var _ring_t := -1.0
var _ring_at := Vector3.ZERO
var _patches: Array[Dictionary] = []
var _buy_t := 0.0
var _next_patch := 0.0
var _buy_in := -1.0
var _away_t := 0.0
var _bark_t := 9.0
var _reaches := 0


func setup(a: ActThree) -> void:
	act = a
	cfg = a.cfg.fight
	a.player.oath.free_from_gold.connect(func() -> void: _open_cage(true))
	a.player.oath.broke_free.connect(func() -> void: _open_cage(true))


func going() -> bool:
	return on


func bar() -> Array:
	return ["JAGAT SONERI", clampf(man.health / man.max_health, 0.0, 1.0)] if on and is_instance_valid(man) else []


# ---------- The auction ----------

func auction(t: int) -> void:
	var p := act.player
	var l := act.lines("auction")
	p.in_conversation = true
	p.body.set_sword_drawn(false)
	p.velocity = Vector3.ZERO
	p.body.rotation.y = act.facing("court", 0.0)
	p.yaw = p.body.rotation.y + PI
	_party_stands()
	act.cam.shot(act.court.place(-7.5, 1.0, 4.4), act.court.place(0.6, 14.0, 1.6), 2.4, 50.0, Vector3(0.10, 0.0, 0.04))
	if not await act.wait(t, 2.6):
		return
	if not await act.talk(t, l.slice(0, 2), {"no_camera": true}):
		return
	act.cam.done(1.2)
	if not await act.talk(t, l.slice(2)):
		return
	if not await act.talk(t, act.lines("priced_west") + act.lines("priced_east")):
		return
	if not await act.talk(t, act.lines("aldric")):
		return
	# He turns gold: from his shoes up, and glad of it.
	p.in_conversation = true
	var v := act.who("soneri")
	if v == null:
		return
	v.driver = Callable()
	v.rotation.y = act.yaw_to(v.global_position, p.global_position)
	var fwd := Vector3(sin(v.rotation.y), 0, cos(v.rotation.y))
	act.cam.shot(v.global_position + fwd * 3.3 + Vector3.UP * 1.0, v.global_position + Vector3.UP * 1.15, 0.5, 42.0, fwd * -0.12)
	act.sound("gold_rise", v.global_position, 4.0, 120.0, 0.8)
	v.body.play("Fight_Idle", 0.3)
	if not await act.wait(t, 0.5):
		return
	Gilded.climb(v.body, 1.9)
	if not await act.wait(t, 2.1):
		return
	act.state.set_flag("auction_begun")
	_he_rises(v)
	if not await act.talk(t, act.lines("armour"), {"no_camera": true}):
		return
	act.cam.done(0.8)
	_begin()


## Once more, after a death or a walk.
func again(t: int) -> void:
	var p := act.player
	p.in_conversation = true
	_party_stands()
	var v := act.who("soneri")
	if v == null:
		return
	if not await act.talk(t, act.lines("again")):
		return
	p.in_conversation = true
	act.sound("gold_rise", v.global_position, 4.0, 120.0, 0.9)
	Gilded.climb(v.body, 1.1)
	if not await act.wait(t, 1.3):
		return
	_he_rises(v)
	_begin()


## Whoever came with you, at your shoulders.
func _party_stands() -> void:
	var with := Companion.party()
	var p := act.player.global_position
	var yaw := act.facing("court", 0.0)
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	for i in with.size():
		var at := p + side * (1.7 if i % 2 else -1.7) - Vector3(sin(yaw), 0, cos(yaw)) * 0.6
		at.y = p.y
		act.stage(with[i].who_id(), at, yaw, "Idle")


## Where the treasurer stood there is somebody a head taller, and he shines.
func _he_rises(v: Villager) -> void:
	var at := v.global_position
	var yaw := v.rotation.y
	if act.player.fx:
		act.player.fx.wave(at + Vector3.UP * 0.1, 6.0, 0.8, Color(GOLD, 0.9))
		act.player.fx.ring(at + Vector3.UP * 1.2, 2.2, Color(GOLD, 0.9))
	Gilded.undo(v.body)
	v.driver = act._drive.bind("soneri")
	act.hide_person("soneri", true)
	man = Midas.new()
	man.f = cfg
	man.fight = self
	man.setup("midas", act.player, at + Vector3.UP * 0.05, yaw, 1)
	add_child(man)
	man.state = "aside"
	man.body.play("Taunt", 0.1)
	man.noise.connect(_noise)
	man.spent.connect(_spent)
	man.reaching.connect(_he_reaches)
	man.wants.connect(func(what: String) -> void:
		if what == "prison":
			_lay_ring())
	man.cracked.connect(_cracked)


func _begin() -> void:
	on = true
	_away_t = 0.0
	_reaches = 0
	_buy_in = -1.0
	_dark.clear()
	act.player.in_conversation = false
	act.player.oath.brief = 0.0
	man.state = "fight"
	man._think = 0.8
	act.hud.toast("His gold turns every blade. Stand behind a fire when he reaches for you.", "quest")


## All of it as it was (a death, a load, walking off).
func clear() -> void:
	on = false
	_open_cage(false)
	_drop_ring()
	_clear_patches()
	_buy_t = 0.0
	_buy_in = -1.0
	_flying = -1
	if is_instance_valid(man):
		man.queue_free()
	man = null
	if act.court:
		for i in act.court.fires.size():
			_put_back(i)
			act.court.set_fire(i, true)


const VOICES := {"ring": ["clang_gold", -3.0], "crack": ["gold_crack", -6.0], "plate": ["plate_falls", 3.0], "grasp": ["grasp", 2.0], "step": ["oathless_step", -9.0], "swing": ["sword_swing_1", -4.0], "tell": ["gold_tell", 0.0], "slam": ["quake", 1.0]}

func _noise(kind: String) -> void:
	if VOICES.has(kind) and is_instance_valid(man):
		act.sound(VOICES[kind][0], man.global_position + Vector3.UP * 1.3, VOICES[kind][1], 70.0, randf_range(0.92, 1.08))


# ---------- Every frame ----------

func tick(delta: float) -> void:
	_run_ring(delta)
	_run_cage(delta)
	_run_patches(delta)
	if not on or not is_instance_valid(man):
		return
	_relight(delta)
	_bark_t -= delta
	if _bark_t <= 0.0:
		_bark_t = randf_range(13.0, 20.0)
		if man.state == "fight" and man.hot_t <= 0.0:
			act.bark("fight")
	if _buy_in >= 0.0:
		_buy_in -= delta
		if _buy_in < 0.0:
			_buys_the_floor()
	if _buy_t > 0.0:
		_buy(delta)
	# He doesn't come after you. He waits.
	if act.court == null or not act.near_far(act.on_plan("court", 0, 0), float(cfg.leave)):
		_away_t += delta
		if _away_t > 3.0 or act.court == null:
			clear()
			act.hide_person("soneri", false)
	else:
		_away_t = 0.0


# ---------- Fires ----------

func _he_reaches() -> void:
	_reaches += 1
	act.bark("grasp")
	if _reaches in [1, 2, 4]:
		get_tree().create_timer(1.5, false).timeout.connect(func() -> void:
			if on:
				act.call_out(act.cfg.barks.zeenat[2 if _reaches == 1 else 0]))


## Is there a fire between him and you? Then it comes loose, and it is on its way to him already.
func fire_between(his: Vector3, yours: Vector3) -> bool:
	if _flying >= 0:
		return true
	if act.court == null:
		return false
	var line := (yours - his) * Vector3(1, 0, 1)
	var best := -1
	var near := float(cfg.grasp.basket)
	for i in act.court.fires.size():
		var b: Dictionary = act.court.fires[i]
		if not b.lit:
			continue
		var to: Vector3 = ((b.node as Node3D).global_position - his) * Vector3(1, 0, 1)
		var k := to.dot(line) / maxf(line.length_squared(), 0.01)
		if k < 0.08 or k > 1.0:
			continue
		var d := (to - line * k).length()
		if d < near:
			near = d
			best = i
	if best < 0:
		return false
	_tear(best)
	return true


## It rattles, and lets go of the ground.
func _tear(i: int) -> void:
	_flying = i
	var n: Node3D = act.court.fires[i].node
	var from := n.global_position
	for b in n.find_children("*", "CollisionObject3D", true, false):
		(b as CollisionObject3D).collision_layer = 0
	act.sound("rubble", from, -2.0, 60.0, 1.5)
	var tw := n.create_tween()
	tw.tween_method(func(k: float) -> void:
		n.global_position = from + Vector3(sin(k * 60.0) * 0.03, 0.05 * k, cos(k * 47.0) * 0.03), 0.0, 1.0, 0.45)
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(man):
			return
		var to := man.global_position + Vector3.UP * 0.5
		n.global_position = from.lerp(to, k * k) + Vector3.UP * 0.9 * sin(PI * k)
		n.rotation.x = 1.9 * k, 0.0, 1.0, 0.42)
	tw.tween_callback(func() -> void:
		_flying = -1
		if act.court == null:
			return
		act.court.set_fire(i, false)
		act.court.fires[i].size = 0.0
		_put_back(i)
		n.visible = false
		_dark[i] = float(cfg.fires_again)
		if is_instance_valid(man) and on:
			act.sound("fire_burst", man.global_position + Vector3.UP, 4.0, 110.0)
			if act.player.fx:
				act.player.fx.slam(man.global_position, 1.8)
				act.player.fx.hit(man.global_position + Vector3.UP * 1.2, Vector3.UP, "gold", 0.9)
			act.player.shake = maxf(act.player.shake, 0.3)
			man.burn()
			act.bark("burn")
			if _reaches <= 2:
				get_tree().create_timer(1.9, false).timeout.connect(func() -> void:
					if on:
						act.call_out(act.cfg.barks.zeenat[1])))


func _put_back(i: int) -> void:
	var b: Dictionary = act.court.fires[i]
	var n: Node3D = b.node
	n.position = b.home
	n.rotation = Vector3(0, b.home.x * 1.7, 0)
	n.visible = true
	for c in n.find_children("*", "CollisionObject3D", true, false):
		(c as CollisionObject3D).collision_layer = 1


## Zeenat has more of them than he has thought.
func _relight(delta: float) -> void:
	if act.court == null:
		return
	var lit: int = act.court.fires.filter(func(b: Dictionary) -> bool: return b.lit).size()
	for i: int in _dark.keys():
		_dark[i] -= delta * (1.0 if lit > 4 else 2.0)
		var n: Node3D = act.court.fires[i].node
		if _dark[i] <= 0.0 and n.global_position.distance_to(act.player.global_position) > 2.2:
			_dark.erase(i)
			_put_back(i)
			act.court.set_fire(i, true)


# ---------- Midas Prison ----------

func _lay_ring() -> void:
	_drop_ring()
	_ring_at = act.player.oath._under(act.player.global_position)
	_ring = OathPowers.circle(self, _ring_at, float(cfg.prison.radius) * 1.15, "order_seal", GOLD, act.data, 6)
	_ring_t = 0.0
	act.bark("prison")
	act.sound("gold_tell", _ring_at, 0.0, 50.0, 0.8)


func _drop_ring() -> void:
	_ring_t = -1.0
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


func _run_ring(delta: float) -> void:
	if _ring_t < 0.0 or not is_instance_valid(_ring):
		return
	_ring_t += delta
	var tell := float(cfg.prison.tell)
	if _ring_t < float(cfg.prison.follow):
		_ring_at = _ring_at.lerp(act.player.oath._under(act.player.global_position), 1.0 - exp(-10.0 * delta))
		_ring.global_position = _ring_at
	var m := _ring.material_override as ShaderMaterial
	m.set_shader_parameter("grow", clampf(_ring_t / 0.3, 0.0, 1.0))
	m.set_shader_parameter("turn", _ring_t * 1.4)
	m.set_shader_parameter("field", 0.5 * _ring_t / tell)
	if _ring_t < tell:
		return
	var p := act.player
	var inside: bool = ((p.global_position - _ring_at) * Vector3(1, 0, 1)).length() < float(cfg.prison.radius) * 0.95 and absf(p.global_position.y - _ring_at.y) < 1.8 and not p.dead
	_drop_ring()
	if inside:
		_shut_cage(_ring_at)
	elif p.fx:
		p.fx.hit(_ring_at + Vector3.UP * 0.2, Vector3.UP, "gold", 0.4)


static var _bars: ArrayMesh

## Twelve bars that lean together at the top, and two hoops.
static func bars() -> ArrayMesh:
	if _bars:
		return _bars
	var st := SurfaceTool.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.030
	c.bottom_radius = 0.040
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	for i in 12:
		var a := TAU * i / 12.0
		var pts := [Vector3(1.0, 0, 0), Vector3(1.03, 0.9, 0), Vector3(0.96, 1.75, 0), Vector3(0.66, 2.35, 0), Vector3(0.05, 2.72, 0)]
		for k in 4:
			var p: Vector3 = (pts[k] as Vector3).rotated(Vector3.UP, a)
			var q: Vector3 = (pts[k + 1] as Vector3).rotated(Vector3.UP, a)
			var up := q - p
			var b := Basis(Quaternion(Vector3.UP, up.normalized()))
			st.append_from(c, 0, Transform3D(b.scaled_local(Vector3(1, up.length() * 1.03, 1)), (p + q) * 0.5))
	for e: Array in [[1.03, 0.92], [0.80, 2.08]]:
		var t := TorusMesh.new()
		t.inner_radius = float(e[0]) - 0.035
		t.outer_radius = float(e[0]) + 0.035
		t.rings = 28
		t.ring_segments = 7
		st.append_from(t, 0, Transform3D(Basis.IDENTITY, Vector3(0, e[1], 0)))
	_bars = st.commit()
	return _bars


func _shut_cage(at: Vector3) -> void:
	_open_cage(false)
	var r := float(cfg.prison.radius)
	_cage = Node3D.new()
	add_child(_cage)
	_cage.global_position = at
	var mi := MeshInstance3D.new()
	mi.mesh = bars()
	mi.material_override = Gilded.material(null, {"level": 100.0})
	_cage.add_child(mi)
	mi.scale = Vector3(r, 0.02, r)
	mi.create_tween().tween_property(mi, "scale", Vector3(r, 1.0, r), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cage_body = StaticBody3D.new()
	_cage.add_child(_cage_body)
	for i in 10:
		var a := TAU * i / 10.0
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.16, 3.0, r * 0.72)
		cs.shape = b
		cs.position = Vector3(cos(a) * (r + 0.10), 1.5, sin(a) * (r + 0.10))
		cs.rotation.y = -a
		_cage_body.add_child(cs)
	_cage_at = at
	_cage_t = 0.0
	_cage_blows = 0
	_last_swing = act.player.swing
	act.sound("cage_shut", at + Vector3.UP, 3.0, 80.0)
	act.player.shake = maxf(act.player.shake, 0.2)
	act.player.oath.wanted = true
	if not act.state.has_flag("cage_told"):
		act.state.set_flag("cage_told")
		act.hud.toast("Golden Touch makes the bars brittle. Or strike them, and keep striking.", "quest")


func _run_cage(delta: float) -> void:
	if not is_instance_valid(_cage):
		return
	_cage_t += delta
	var p := act.player
	var mi := _cage.get_child(0) as MeshInstance3D
	# Every blow of yours rings on it.
	if p.swing >= 0 and p.swing != _last_swing:
		_cage_blows += 1
		act.sound("clang_gold", _cage_at + Vector3.UP * 1.2, 0.0, 60.0, 1.0 + 0.08 * _cage_blows)
		if p.fx:
			var way := Vector3(sin(p.body.rotation.y), 0, cos(p.body.rotation.y))
			p.fx.hit(_cage_at + way * float(cfg.prison.radius) + Vector3.UP * 1.2, -way, "gold", 0.3)
		if p.oath.touch_t > 0.0 or _cage_blows >= int(cfg.prison.blows):
			_last_swing = p.swing
			_open_cage(true)
			return
	_last_swing = p.swing
	var left := float(cfg.prison.hold) - _cage_t
	if left < 1.4 and mi:
		var r := float(cfg.prison.radius) * lerpf(0.42, 1.0, clampf(left / 1.4, 0.0, 1.0))
		mi.scale = Vector3(r, 1.0, r)
	if left <= 0.0:
		_open_cage(true)
		p.take_damage(float(cfg.prison.damage), _cage_at - Vector3(sin(p.body.rotation.y), 0, cos(p.body.rotation.y)))
	elif p.dead:
		_open_cage(false)


## burst: it goes to pieces, and he feels it.
func _open_cage(burst: bool) -> void:
	if not is_instance_valid(_cage):
		return
	if burst:
		act.sound("plate_falls", _cage_at + Vector3.UP, 4.0, 90.0, 1.2)
		if act.player.fx:
			for i in 6:
				var a := TAU * i / 6.0
				act.player.fx.hit(_cage_at + Vector3(cos(a), 0.9 + 0.3 * (i % 3), sin(a)) * Vector3(1.4, 1, 1.4), Vector3(cos(a), 0.4, sin(a)), "gold", 0.4)
		if is_instance_valid(man):
			man.shaken()
	_cage.queue_free()
	_cage = null
	act.player.oath.wanted = false


# ---------- Kingdom of Gold ----------

func _cracked(_piece: String) -> void:
	if is_instance_valid(man) and man.off in (cfg.kingdom.after as Array).map(func(n: Variant) -> int: return int(n)):
		_buy_in = float(cfg.open) - 0.4


func _buys_the_floor() -> void:
	if man.state in ["spent", "grasp", "burn"]:
		_buy_in = 1.0
		return
	man.buy()
	_buy_t = float(cfg.kingdom.time)
	_next_patch = 1.1
	act.bark("kingdom")
	act.sound("gold_rise", man.global_position, 3.0, 120.0, 0.7)
	if act.player.fx:
		act.player.fx.wave(man.global_position + Vector3.UP * 0.1, 14.0, 1.4, Color(GOLD, 0.8))


func _buy(delta: float) -> void:
	_buy_t -= delta
	if man.state != "buy" and _buy_t > 0.0 and man.state == "spent":
		_buy_t = 0.0
	_next_patch -= delta
	if _next_patch <= 0.0 and _buy_t > 1.0:
		_next_patch = float(cfg.kingdom.every)
		var p := act.player
		var at := p.global_position
		if _patches.size() % 3 == 1:
			at += Vector3(p.velocity.x, 0, p.velocity.z) * 0.8
		elif _patches.size() % 3 == 2:
			at += Vector3(randf_range(-4.5, 4.5), 0, randf_range(-4.5, 4.5))
		at = p.oath._under(at)
		var c := OathPowers.circle(self, at, float(cfg.kingdom.radius), "order_seal", GOLD, act.data, 6)
		(c.material_override as ShaderMaterial).set_shader_parameter("grow", 0.0)
		_patches.append({"at": at, "node": c, "t": 0.0, "done": false})
	if _buy_t <= 0.0:
		man.done_buying()


func _run_patches(delta: float) -> void:
	for q in _patches.duplicate():
		q.t += delta
		var tell := float(cfg.kingdom.tell)
		if not is_instance_valid(q.node):
			_patches.erase(q)
			continue
		var m := (q.node as MeshInstance3D).material_override as ShaderMaterial
		if q.t < tell:
			m.set_shader_parameter("grow", q.t / tell)
			m.set_shader_parameter("field", 0.25 + 0.35 * q.t / tell)
			continue
		if not q.done:
			q.done = true
			var p := act.player
			m.set_shader_parameter("grow", 1.0)
			m.set_shader_parameter("light", 3.0)
			m.set_shader_parameter("field", 1.6)
			act.sound("clang_gold", q.at, -4.0, 40.0, randf_range(0.6, 0.75))
			if p.fx:
				p.fx.hit(q.at + Vector3.UP * 0.2, Vector3.UP, "gold", 0.5)
			var d: float = ((p.global_position - q.at) * Vector3(1, 0, 1)).length()
			if d < float(cfg.kingdom.radius) * 0.95 and p.is_on_floor() and not p.dead and not p.invulnerable() and p.oath.guard_t <= 0.0:
				p.take_damage(float(cfg.kingdom.damage), q.at)
				p.bound_t = maxf(p.bound_t, float(cfg.kingdom.hold))
		var k := clampf((q.t - tell) / 0.7, 0.0, 1.0)
		m.set_shader_parameter("fade", 1.0 - k)
		if k >= 1.0:
			q.node.queue_free()
			_patches.erase(q)


func _clear_patches() -> void:
	for q in _patches:
		if is_instance_valid(q.node):
			q.node.queue_free()
	_patches.clear()


# ---------- Eleven silver ----------

func _spent() -> void:
	on = false
	_open_cage(false)
	_drop_ring()
	_clear_patches()
	_buy_t = 0.0
	_buy_in = -1.0
	act.sound("plate_falls", man.global_position + Vector3.UP, 5.0, 120.0, 0.8)
	act.player.shake = maxf(act.player.shake, 0.4)
	if act.scene != "":
		act.cut()
	act.play("down", _down)


func _down(t: int) -> void:
	var p := act.player
	p.in_conversation = true
	if is_instance_valid(man):
		var fwd := (p.global_position - man.global_position) * Vector3(1, 0, 1)
		fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.BACK
		act.cam.shot(man.global_position + fwd * 3.6 + Vector3.UP * 1.3, man.global_position + Vector3.UP * 1.0, 0.7, 42.0, fwd * -0.15)
	if not await act.wait(t, 1.7):
		return
	await act.hud.fade(true, 0.6)
	if not act.on(t):
		act.hud.fade(false, 0.2)
		return
	if is_instance_valid(man):
		man.queue_free()
	man = null
	p.body.set_sword_drawn(false)
	act.hide_person("soneri", false)
	var there := act._spot_named("beaten")
	var v := act.who("soneri")
	if v:
		v.driver = act._drive.bind("soneri")
		act.move_person("soneri", there)
		act.cast.soneri.stage = there.duplicate()
		act._dress("soneri", v.body)
	var me := act.on_plan("court", 0.9, 7.4)
	p.velocity = Vector3.ZERO
	p.global_position = me + Vector3.UP * 0.05
	p.body.rotation.y = act.yaw_to(me, there.at)
	p.yaw = p.body.rotation.y + PI
	_party_stands()
	for i in act.court.fires.size():
		_put_back(i)
		act.court.set_fire(i, true)
	act._keep_court()
	act.cam.shot(act.court.place(-0.9, 5.7, 1.35), there.at + Vector3.UP * 0.30, 0.0, 44.0, Vector3(0.05, 0, 0))
	await get_tree().create_timer(0.5).timeout
	await act.hud.fade(false, 0.9)
	if not act.on(t):
		return
	if not await act.talk(t, act.lines("down").slice(0, 2), {"no_camera": true}):
		return
	act.cam.done(1.0)
	if not await act.talk(t, act.lines("down").slice(2)):
		return
	act.state.set_flag("soneri_beaten")
