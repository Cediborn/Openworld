class_name WeaverHunt
extends Node3D
## The hunt for the Weaver (act 4): at night, with the twins, through the forest of Kwaeso. His thread runs out of the
## reeds at the ford and shines; Asare follows it as the wolf, Osei shoots through the webs he hangs across the way, and you
## run. Half way round there are two of him, and one of them doesn't weigh anything. In the end he goes up into the great
## tree, and forgets to take his rope with him.
##
## Nobody can lose it: he waits for whoever falls behind, and says what he thinks of them. Numbers and the way he takes:
## data/act_four.json, "hunt". Lines: "barks", weaver_*.

const GOLD := Color(1.0, 0.72, 0.26)
const HIGH := 13.2                       ## where he hangs, over the old town's ground
const SPOT := Vector2(-6.4, 7.4)         ## and before what (old_town.py's x, y)

var act: ActFour
var cfg: Dictionary = {}
var weaver: Weaver
var twin: Weaver
## "" nobody is hunting; "see", "run", "two", "tree", "caught".
var stage := ""
var way: Array[Vector3] = []
var _i := 0
var _trail: MeshInstance3D
var _trail_pts := PackedVector3Array()
var _spin := 0.0
var _mat: ShaderMaterial
var _webs := {}                          # number -> {"node", "body", "at", "t"}
var _bark_t := 4.0
var _wait_t := 0.0
var _near_t := 0.0
var _real := 1.0
var _apart: Array[Vector3] = []
var _rope: MeshInstance3D
var _grip: Interactable
var _rope_pts := PackedVector3Array()
var _hang: MeshInstance3D
var _step_n := 0
var _lamp: OmniLight3D


func setup(a: ActFour) -> void:
	act = a
	cfg = a.cfg.hunt
	for p: Array in cfg.way:
		way.append(a.ground(p[0], p[1]))


func on() -> bool:
	return stage != ""


# ---------- Beginning, and leaving off ----------

## He is on the other side of the ford, and has been watching.
func begin() -> void:
	clear()
	stage = "see"
	_i = 1
	weaver = _make(false)
	weaver.stand(way[1], act.yaw_to(way[2], way[1]) + PI)
	weaver.look = act.player
	_mat = GoldenThread.material(0.012, 1.1)
	_mat.set_shader_parameter("day", 0.0)
	_trail = MeshInstance3D.new()
	_trail.material_override = _mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.top_level = true
	add_child(_trail)
	var ford := act.ground(cfg.way[0][0], cfg.way[0][1])
	_trail_pts = PackedVector3Array([ford + Vector3(-3.0, 0.5, -4.0), ford + Vector3(-0.6, 0.9, -0.8), way[1].lerp(ford, 0.4) + Vector3.UP * 1.3, way[1] + Vector3.UP * 2.6])
	_draw_trail()


func _make(golden: bool) -> Weaver:
	var w := Weaver.new(golden)
	w.top_level = true
	w.height_at = func(x: float, z: float) -> float: return act.data.height(x, z)
	add_child(w)
	w.stepped.connect(func(at: Vector3) -> void:
		_step_n += 1
		if not golden and _step_n % 2 == 0:
			act.sound("weaver_step", at, -9.0, 45.0, randf_range(0.8, 1.15)))
	if not golden:
		_lamp = OmniLight3D.new()
		_lamp.light_color = GOLD
		_lamp.omni_range = 12.0
		_lamp.light_energy = 2.6
		_lamp.shadow_enabled = false
		_lamp.position = Vector3(0, 3.4, 1.4)
		w.add_child(_lamp)
	return w


func run() -> void:
	stage = "run"
	_i = 2
	_bark_t = 3.0


func clear() -> void:
	stage = ""
	for n in [weaver, twin, _trail, _rope, _grip, _hang]:
		if is_instance_valid(n):
			n.queue_free()
	weaver = null
	twin = null
	_trail = null
	_rope = null
	_grip = null
	_hang = null
	for k: int in _webs:
		if is_instance_valid(_webs[k].node):
			_webs[k].node.queue_free()
	_webs.clear()


## Where the hunt has got to (for the marker).
func at() -> Vector3:
	if stage == "tree" and _grip:
		return _grip.global_position
	return weaver.global_position if is_instance_valid(weaver) else act.ground(cfg.way[0][0], cfg.way[0][1])


# ---------- Every frame ----------

func tick(delta: float) -> void:
	if stage == "" or not is_instance_valid(weaver):
		return
	for k: int in _webs.keys():
		_keep_web(k, delta)
	_bark_t -= delta
	_near_t -= delta
	var p := act.player.global_position
	var d := ((weaver.global_position - p) * Vector3(1, 0, 1)).length()
	match stage:
		"run":
			_run(delta, d)
		"two":
			_two(delta)
		"tree":
			_tree(delta)
	if stage in ["run", "two"]:
		if d > float(cfg.lost) and act.scene == "":
			_wait_t += delta
			if _wait_t > 6.0:
				_wait_t = 0.0
				act.bark("weaver_far")
		_spin += weaver.speed * delta
		if _spin > 2.2:
			_spin = 0.0
			_trail_pts.append(weaver.global_position + Vector3(randf_range(-0.6, 0.6), randf_range(0.7, 1.9), randf_range(-0.6, 0.6)))
			while _trail_pts.size() > 60:
				_trail_pts.remove_at(0)
			_draw_trail()


func _draw_trail() -> void:
	if _trail_pts.size() < 2:
		return
	var st := GoldenThread.begin()
	for i in _trail_pts.size() - 1:
		GoldenThread.strand(st, _trail_pts[i], _trail_pts[i + 1], 0.16, 4)
	_trail.mesh = st.commit()


## He keeps so far in front of you that you nearly have him.
func _run(delta: float, d: float) -> void:
	var lead: Array = cfg.lead
	var pace: float = float(cfg.run) * clampf(1.0 + (float(lead[0]) - d) * 0.09, 0.0, 1.55) if d < float(lead[1]) else 0.0
	if _held_up():
		pace = 0.0
	if d < float(cfg.touch) and _near_t <= 0.0:
		_near_t = 6.0
		act.bark("weaver_near")
		weaver.speed = float(cfg.run) * 1.7
	if pace > 0.4:
		if weaver.walk(way[_i], pace, delta, 1.6):
			_reached(_i)
		weaver.look = null
	else:
		weaver.speed = move_toward(weaver.speed, 0.0, delta * 14.0)
		weaver.look = act.player
	if _bark_t <= 0.0 and act.scene == "":
		_bark_t = randf_range(7.0, 11.0)
		if d > float(lead[1]) * 1.6:
			act.bark("weaver_far")
		elif randf() < 0.22:
			act.bark("asare_nose")
		else:
			act.sound("weaver_laugh", weaver.global_position + Vector3.UP * 2.0, 0.0, 90.0, randf_range(0.92, 1.1))
			act.bark("weaver_run")


func _reached(i: int) -> void:
	for w: Array in cfg.webs:
		if int(w[0]) == i:
			_hang_web(i, float(w[1]))
	if i == int(cfg.two) and not act.state.has_flag("weaver_two"):
		_i += 1
		_split()
		return
	if i >= way.size() - 1:
		_up_the_tree()
		return
	_i += 1


# ---------- The webs across the way ----------

func _hang_web(i: int, wide: float) -> void:
	if _webs.has(i):
		return
	var a := way[i]
	var fwd := ((way[mini(i + 1, way.size() - 1)] - a) * Vector3(1, 0, 1)).normalized()
	var at := a - fwd * 1.0
	var side := fwd.cross(Vector3.UP)
	var node := Node3D.new()
	node.top_level = true
	add_child(node)
	node.global_position = act.ground(at.x, at.z)
	var one := PackedVector3Array()
	var two := PackedVector3Array()
	for k in 6:
		var h := 0.1 + 4.6 * k / 5.0
		one.append(-side * wide * (0.5 + 0.03 * k) + Vector3.UP * h)
		two.append(side * wide * (0.5 + 0.03 * k) + Vector3.UP * h)
	var st := GoldenThread.begin()
	GoldenThread.web(st, one, two, 15, 17, 0.55, 31 + i)
	for s: float in [-1.0, 1.0]:      # what it hangs on
		GoldenThread.strand(st, side * s * wide * 0.52 + Vector3.UP * 4.8, side * s * wide * 0.62 + Vector3.UP * 11.0 + fwd * s, 0.2, 5)
		GoldenThread.strand(st, side * s * wide * 0.5, side * s * wide * 0.56 + Vector3.UP * 4.8, 0.05, 5)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := GoldenThread.material(0.013, 1.0)
	m.set_shader_parameter("day", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	var wall := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(wide + 3.0, 5.0, 0.4)
	c.shape = b
	c.position.y = 2.4
	wall.add_child(c)
	wall.rotation.y = atan2(fwd.x, fwd.z)
	node.add_child(wall)
	_webs[i] = {"node": node, "mesh": mi, "wall": wall, "at": node.global_position, "t": 0.0, "seen": false, "gone": -1.0, "m": m}
	act.sound("thread_hum", node.global_position + Vector3.UP * 2.0, 0.0, 70.0)


## He won't go on while you hang in his web: he would miss it.
func _held_up() -> bool:
	for k: int in _webs:
		if _webs[k].gone < 0.0 and act.near_far(_webs[k].at, 14.0):
			return true
	return false


func _keep_web(k: int, delta: float) -> void:
	var w: Dictionary = _webs[k]
	if w.gone >= 0.0:
		w.gone += delta
		(w.m as ShaderMaterial).set_shader_parameter("glow", maxf(0.0, 1.6 - w.gone * 2.4))
		w.node.position.y -= delta * (0.6 + 5.0 * w.gone)
		if w.gone > 0.8:
			w.node.queue_free()
			_webs.erase(k)
		return
	if not act.near_far(w.at, 13.0):
		return
	if not w.seen:
		w.seen = true
		act.bark("weaver_web")
	w.t += delta
	var o := Companion.of("osei")
	if o == null or not o.on or not is_instance_valid(o.v):      # (without him: your own blade)
		if act.player.swing >= 0 or w.t > 7.0:
			_cut(k)
		return
	var there := o.v.global_position.distance_to(w.at) < 24.0
	if w.t > 0.5 and o.post == Vector3.INF and there:
		o.stand(o.v.global_position, act.yaw_to(o.v.global_position, w.at), "Pistol_Aim")
		o.v.body.set_gun_drawn(true)
		act.bark("osei_web")
	if w.t > float(cfg.shoot) + (0.0 if there else 3.0):
		if there:
			o.v.body.play_once("Pistol_Shoot", 0.04)
			var muzzle: Vector3 = o.v.body.muzzle_position()
			(o as Osei)._flash_at(muzzle, Osei.SPARK)
			act.sound("rifle_shot", muzzle, 0.0, 120.0)
			if act.player.fx:
				act.player.fx.streak(muzzle, w.at + Vector3.UP * 2.2, Osei.SPARK)
		o.v.body.set_gun_drawn(false)
		o.let_go()
		_cut(k)


func _cut(k: int) -> void:
	var w: Dictionary = _webs[k]
	w.gone = 0.0
	(w.wall as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED
	for c in w.wall.get_children():
		(c as CollisionShape3D).set_deferred("disabled", true)
	act.sound("web_snap", w.at + Vector3.UP * 2.0, 2.0, 80.0)


# ---------- Two of him ----------

func _split() -> void:
	stage = "two"
	_wait_t = 0.0
	act.sound("weaver_laugh", weaver.global_position + Vector3.UP * 2.0, 3.0, 90.0)
	act.call_out(act.lines("two")[0], 5.0)
	twin = _make(true)
	twin.stand(weaver.global_position, weaver.rotation.y)
	var fwd := ((way[_i] - weaver.global_position) * Vector3(1, 0, 1)).normalized()
	var side := fwd.cross(Vector3.UP)
	_real = 1.0 if randf() < 0.5 else -1.0
	var from := weaver.global_position
	_apart = [act.ground(from.x + fwd.x * 5.0 + side.x * 8.0 * _real, from.z + fwd.z * 5.0 + side.z * 8.0 * _real), act.ground(from.x + fwd.x * 5.0 - side.x * 8.0 * _real, from.z + fwd.z * 5.0 - side.z * 8.0 * _real)]


func _two(delta: float) -> void:
	weaver.walk(_apart[0], 5.0, delta, 0.8)
	twin.walk(_apart[1], 5.0, delta, 0.8)
	weaver.look = act.player
	twin.look = act.player
	_wait_t += delta
	if _wait_t > 5.0 and _bark_t <= 0.0:
		_bark_t = 14.0
		act.call_out(act.cfg.barks.asare_nose[1])
	var p := act.player.global_position
	if ((twin.global_position - p) * Vector3(1, 0, 1)).length() < float(cfg.touch):
		# (that one was only thread)
		act.sound("web_snap", twin.global_position + Vector3.UP * 2.0, 3.0, 90.0, 0.8)
		if act.player.fx:
			for h: float in [0.8, 1.8, 2.8]:
				act.player.fx.hit(twin.global_position + Vector3.UP * h, Vector3.UP, "gold", 0.8)
		act.bark("weaver_fooled")
		_on_again()
	elif ((weaver.global_position - p) * Vector3(1, 0, 1)).length() < float(cfg.touch):
		act.bark("weaver_near")
		_on_again()


func _on_again() -> void:
	act.state.set_flag("weaver_two")
	if is_instance_valid(twin):
		twin.queue_free()
	twin = null
	stage = "run"
	_near_t = 5.0


# ---------- The tree ----------

func _up_the_tree() -> void:
	var town := act.town()
	if town == null:
		return
	stage = "tree"
	act.sound("weaver_laugh", weaver.global_position + Vector3.UP * 2.0, 2.0, 90.0)
	act.bark("weaver_climb")
	_wait_t = 0.0
	# He hangs over the open ground before the low bough, on one thread.
	weaver.hanging = true
	weaver.speed = 0.0
	var to := town.place(SPOT.x, SPOT.y, HIGH - 1.4)
	var bough := town.place(-6.9, 12.24, 11.4)
	var tw := create_tween()
	tw.tween_property(weaver, "global_position", to, 2.4).set_trans(Tween.TRANS_SINE)
	weaver.rotation.y = act.yaw_to(to, bough) + PI
	weaver.look = null
	var st := GoldenThread.begin()
	GoldenThread.strand(st, Vector3(0, 3.2, 0.9), Vector3(0.6, 14.0, 0.4), 0.0, 6)
	_hang = MeshInstance3D.new()
	_hang.mesh = st.commit()
	_hang.material_override = _mat
	weaver.add_child(_hang)
	_rope_down(town)


## The rope he has forgotten: from the end of the low bough to the ground.
func _rope_down(town: OldTown) -> void:
	var w: Array = town.tree.walk
	var e: Array = w[-2]
	var top := Vector3(e[0], e[1] + 0.02, e[2] + 0.42)
	var foot := town.to_local(act.level(town.to_global(Vector3(top.x, 0.2, top.z))))
	var n := 22
	_rope_pts = PackedVector3Array()
	for i in n + 1:
		var u := i / float(n)
		_rope_pts.append(town.to_global(top.lerp(Vector3(top.x, foot.y + 0.7, top.z), u) + Vector3(0.05 * sin(u * 7.0), 0, 0.05 * cos(u * 5.0) - 0.05)))
	var st := GoldenThread.begin()
	for k in 3:
		var pts := PackedVector3Array()
		for i in _rope_pts.size():
			pts.append(_rope_pts[i] + Vector3(cos(i * 1.1 + k * 2.1), 0, sin(i * 1.1 + k * 2.1)) * 0.022)
		GoldenThread.line(st, pts)
	_rope = MeshInstance3D.new()
	_rope.top_level = true
	_rope.mesh = st.commit()
	var m := GoldenThread.material(0.016, 1.2)
	m.set_shader_parameter("day", 0.0)
	_rope.material_override = m
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rope)
	var length := (_rope_pts[0] - _rope_pts[-1]).length()
	_grip = Interactable.new("Climb his rope", 3.0, func(_i2: Interactable) -> void:
		act.player.grab_rope({"ride": town, "length": length - 0.2, "top": Vector3(top.x + 0.5, top.y + 0.05, e[2]),
			"at": func(d: float) -> Vector3:
				var f := clampf(d / length, 0.0, 1.0) * (_rope_pts.size() - 1.001)
				return _rope_pts[int(f)].lerp(_rope_pts[int(f) + 1], f - floorf(f)),
			"out": func() -> Vector3: return (town.global_basis * Vector3(0, 0, 1)).normalized()}))
	add_child(_grip)
	_grip.global_position = _rope_pts[-1] + Vector3.UP * 0.3


func _tree(delta: float) -> void:
	_wait_t += delta
	weaver.rotation.z = 0.05 * sin(_wait_t * 0.9)
	if _bark_t <= 0.0 and act.scene == "":
		_bark_t = randf_range(10.0, 15.0)
		act.bark("weaver_climb")
	_grip.enabled = not act.player.climbing and act.player.global_position.y < act.town().global_position.y + 6.0
	# Along the bough, until you can put a hand on his foot.
	var town := act.town()
	var here := town.to_local(act.player.global_position)
	if here.y > 10.0 and absf(here.x + 6.9) < 1.5 and act.player.is_on_floor() and act.scene == "":
		stage = "caught"
		_grip.enabled = false
		act.play("caught", act.caught)
