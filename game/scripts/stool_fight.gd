class_name StoolFight
extends Node3D
## The fight before the stool house (act 4): at night, eleven stools upright in a ring, and Opanyin Boadu in the middle of
## it with the stone of Kinship in his hand.
##
##   Ancestor Calling: he calls them by name, two and three at a time, and they come and stand between you and him (Called).
##   Life Leech: a grey thread from you to him. It holds while you are near; get away from him and it lets go.
##   Give each of them what they left behind, and while they look at it lay their stool on its side: one less for him.
##   The grandfather is Osei's. When only Serwaa's stool stands he calls everybody (Uninvited), and can't send them away.
##
## Nobody hits the old man. Numbers: data/act_four.json, "fight" and "given".

var act: ActFour
var cfg: Dictionary = {}
var on := false
## "ring", "wave", "nana", "lost", "last".
var part := "ring"
var dead := {}                        # id -> Called
var laid: Array[String] = []
var lost: Array[Uninvited] = []
var _wave := 0
var _give := {}                       # id -> Interactable
var _lay := {}                        # id -> Interactable (at the stool)
var _marks := {}                      # id -> the light over a stool that may be laid down
var _ties := {}                       # id -> KinTie (to him)
var _leech: KinTie
var _leech_t := 6.0
var _leech_on := 0.0
var _tell := -1.0
var _lost_left := 0
var _lost_t := 0.0
var _bark_t := 6.0
var _away_t := 0.0
var _hint := 0
var _laying := false
var _held := 0.0


func setup(a: ActFour) -> void:
	act = a
	cfg = a.cfg.fight


func going() -> bool:
	return on


func bar() -> Array:
	return ["OPANYIN BOADU", 1.0 - laid.size() / float(ActFour.WHOSE.size())] if on else []


## Where stool i stands out here: round the open ground, facing its middle.
static func stool_spot(i: int, r: float) -> Array:
	var a := deg_to_rad(24.0 + 312.0 * i / 10.0)
	return [Vector2(-sin(a) * r, -8.0 + cos(a) * r), a + PI]


## They are all carried out, and stand in a ring; those that were laid down stay so.
func set_ring() -> void:
	var t := act.town()
	if t == null:
		return
	for i in ActFour.WHOSE.size():
		var s := stool_spot(i, float(cfg.ring))
		t.stand_stool(i, s[0], s[1])
		t.lay_stool(i, 1.0 if ActFour.WHOSE[i] in laid else 0.0)
		t.stools[i].visible = true


func begin() -> void:
	on = true
	part = "ring"
	_wave = 0
	_away_t = 0.0
	_leech_t = 9.0
	_hint = 0
	act.player.in_conversation = false
	_call(cfg.waves[0])
	act.hud.toast("Don't strike them, and don't strike him. Give each of them what they left behind.", "quest")


## Everything as it was: a death, a load, walking off.
func clear() -> void:
	on = false
	part = "ring"
	for id: String in dead:
		if is_instance_valid(dead[id]):
			dead[id].queue_free()
			act.hide_person(id, false)
	dead.clear()
	for u in lost:
		if is_instance_valid(u):
			u.queue_free()
	lost.clear()
	for d: Dictionary in [_give, _lay, _marks, _ties]:
		for id: String in d:
			if is_instance_valid(d[id]):
				d[id].queue_free()
		d.clear()
	_drop_leech()
	_laying = false
	if not act.state.has_flag("boadu_down"):
		laid.clear()


# ---------- He calls them ----------

func _call(names: Array) -> void:
	part = "wave"
	act.sound("kin_beat", act.who("boadu").global_position + Vector3.UP, 4.0, 70.0, 0.8)
	var his := act.who("boadu")
	if his:
		his.body.play_once("Fist_Raise", 0.2, 1.0)
	for i in names.size():
		var id: String = names[i]
		if id in laid:
			continue
		var s := stool_spot(ActFour.WHOSE.find(id), float(cfg.ring) + 1.3)
		var at := act.on_plan("old", s[0].x, s[0].y)
		var c := Called.new()
		c.who = id
		c.outfit_ = act.look_of(id)
		c.size = float(act.cfg.people[id].get("scale", 1.0))
		c.setup("called", act.player, at + Vector3.UP * 0.05, act.yaw_to(at, act.player.global_position), 40 + i)
		add_child(c)
		c.state = "fight"
		c._think = 1.0 + 0.8 * i
		c.noise.connect(act.foe_noise.bind(c))
		dead[id] = c
		var tie := KinTie.new()
		add_child(tie)
		_ties[id] = tie
		_offer(id)


## The thing is in your hand; they have only to come near enough.
func _offer(id: String) -> void:
	var g: Dictionary = act.cfg.given[id]
	var it := Interactable.new(str(g.ask), 2.7, func(_i: Interactable) -> void: _hand_over(id))
	add_child(it)
	_give[id] = it


func _hand_over(id: String) -> void:
	if not on or not dead.has(id) or dead[id].looking > 0.0:
		return
	var g: Dictionary = act.cfg.given[id]
	act.player.body.play_once("Reach_Out", 0.1, 1.5)
	dead[id].give(str(g.thing) if g.thing != "song" else "", float(cfg.look))
	if g.thing == "song":
		act.sound("song_end", dead[id].global_position + Vector3.UP, 4.0, 60.0)
	if is_instance_valid(_give.get(id)):
		_give[id].queue_free()
	_give.erase(id)
	if is_instance_valid(_ties.get(id)):
		_ties[id].let_go()
	_ties.erase(id)
	act.call_out(g.say, 5.0)
	_open_stool(id)


## Now their stool may be laid down.
func _open_stool(id: String) -> void:
	if _lay.has(id):
		return
	var i := ActFour.WHOSE.find(id)
	var t := act.town()
	if t == null:
		return
	var it := Interactable.new("Lay the stool down", 2.0, func(_i: Interactable) -> void: _lay_down(id))
	add_child(it)
	it.global_position = t.stools[i].global_position + Vector3.UP * 0.5
	_lay[id] = it
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.42
	c.bottom_radius = 0.42
	c.height = 5.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 20
	m.mesh = c
	m.material_override = ActFour.beam_mat()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = t.stools[i].global_position + Vector3.UP * 2.5
	_marks[id] = m


func _lay_down(id: String) -> void:
	if not on or _laying or id in laid:
		return
	_laying = true
	var t := act.town()
	var i := ActFour.WHOSE.find(id)
	act.player.body.play_once("PickUp_Table", 0.1, 1.5)
	act.sound("stool_down", t.stools[i].global_position, 2.0, 60.0)
	var tw := create_tween()
	tw.tween_interval(0.18)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(t):
			t.lay_stool(i, k * k), 0.0, 1.0, float(cfg.lay) * 0.5)
	laid.append(id)
	for d: Dictionary in [_lay, _marks]:
		if is_instance_valid(d.get(id)):
			d[id].queue_free()
		d.erase(id)
	if dead.has(id) and is_instance_valid(dead[id]):
		var e := act.edge_spot(id)
		dead[id].edge = e.at
		dead[id].edge_yaw = e.yaw
		dead[id].let_go()
	if act.player.fx:
		act.player.fx.ring(t.stools[i].global_position + Vector3.UP * 0.4, 1.4, Color(KinSpirit.GREEN, 0.9))
	await get_tree().create_timer(float(cfg.lay), false).timeout
	_laying = false
	if on:
		_next()


func _next() -> void:
	if part == "wave" and cfg.waves[_wave].all(func(id: String) -> bool: return id in laid):
		_wave += 1
		if _wave < cfg.waves.size():
			act.bark("keeper")
			_call(cfg.waves[_wave])
		else:
			_nanas_turn()


# ---------- The grandfather ----------

## He is Osei's. Osei goes to him; you hold the rest of it together.
func _nanas_turn() -> void:
	part = "nana"
	act.play("nana_lets_go", act.nana_lets_go)


func nana_laid() -> void:
	laid.append("nana_asare")


# ---------- Everybody nobody remembers ----------

func call_the_lost() -> void:
	part = "lost"
	_lost_left = int(cfg.forgotten.all_mobile if act.world.mobile else cfg.forgotten.all)
	_lost_t = 0.6
	act.player.in_conversation = false


func _keep_lost(delta: float) -> void:
	lost = lost.filter(func(u: Variant) -> bool: return is_instance_valid(u) and u.alive())
	_lost_t -= delta
	var most := int(cfg.forgotten.at_once_mobile if act.world.mobile else cfg.forgotten.at_once)
	if _lost_left > 0 and lost.size() < most and _lost_t <= 0.0:
		_lost_t = 1.3
		_lost_left -= 1
		var a := randf_range(PI * 0.62, PI * 1.38)      # (out of the trees by the river, never out of the house)
		var at := act.on_plan("old", sin(a) * 12.5, -8.0 + cos(a) * 12.5)
		var u := Uninvited.make(self, act.player, at, act.yaw_to(at, act.player.global_position), 300 + _lost_left)
		u.noise.connect(act.foe_noise.bind(u))
		lost.append(u)
	if _lost_left <= 0 and lost.is_empty() and part == "lost":
		part = "last"
		on = false
		act.play("last", act.last_stool)


# ---------- A year, on loan ----------

func _keep_leech(delta: float) -> void:
	var his := act.who("boadu")
	if his == null or part != "wave":
		_drop_leech()
		return
	var p := act.player
	var c: Dictionary = cfg.leech
	var d := ((p.global_position - his.global_position) * Vector3(1, 0, 1)).length()
	if _leech_on > 0.0:
		_leech_on -= delta
		if d > float(c.reach) or _leech_on <= 0.0 or p.dead or p.oath.guard_t > 0.0:
			_drop_leech()
			return
		_leech.between(p.global_position + Vector3.UP * 1.1, his.global_position + Vector3.UP * 1.15)
		_held += delta
		if _held > 0.5:
			_held = 0.0
			p.take_damage(float(c.damage) * 0.5, Vector3.INF)
		return
	if _tell >= 0.0:
		_tell += delta
		if _tell > float(c.tell):
			_tell = -1.0
			if d < float(c.reach):
				_leech = KinTie.new(KinTie.GREY, 0.016, 0.8)
				add_child(_leech)
				_leech_on = float(c.time)
				_held = 0.0
				act.sound("life_drain", p.global_position, 0.0, 50.0)
				if _hint == 0:
					_hint = 1
					act.bark_with("hint", 0)
		return
	_leech_t -= delta
	if _leech_t <= 0.0 and d < float(c.reach):
		_leech_t = randf_range(float(c.every[0]), float(c.every[1]))
		_tell = 0.0
		act.bark("leech")
		his.body.play_once("Reach_Out", 0.12, 1.1)
		act.sound("kin_beat", his.global_position + Vector3.UP, 0.0, 50.0, 1.1)


func _drop_leech() -> void:
	_leech_on = 0.0
	_tell = -1.0
	if is_instance_valid(_leech):
		_leech.let_go()
	_leech = null


# ---------- Every frame ----------

func tick(delta: float) -> void:
	if not on:
		return
	var his := act.who("boadu")
	for id: String in dead:
		var c: Called = dead[id]
		if not is_instance_valid(c):
			continue
		if _give.has(id):
			_give[id].global_position = c.global_position + Vector3.UP * 0.9
		elif not id in laid and c.looking <= 0.0 and not _give.has(id):      # (you were too slow: they are his again)
			if _lay.has(id):
				for d: Dictionary in [_lay, _marks]:
					if is_instance_valid(d.get(id)):
						d[id].queue_free()
					d.erase(id)
			var tie := KinTie.new()
			add_child(tie)
			_ties[id] = tie
			_offer(id)
		if _ties.has(id) and his:
			_ties[id].between(c.global_position + Vector3.UP * (1.1 * c.size), his.global_position + Vector3.UP * 1.15)
	_keep_leech(delta)
	if part == "lost":
		_keep_lost(delta)
	_bark_t -= delta
	if _bark_t <= 0.0:
		_bark_t = randf_range(6.0, 10.0)
		if part == "wave":
			if _hint < 3 and laid.is_empty() and randf() < 0.6:
				_hint = maxi(2, _hint + 1)
				act.bark_with("hint", _hint - 1)
			else:
				act.bark_of_the_called(dead)
		elif part == "lost":
			act.bark("lost")
	if act.town() == null or not act.near_far(act.on_plan("old", 0, -8), float(cfg.leave)):
		_away_t += delta
		if _away_t > 3.0 or act.town() == null:
			clear()
			act._keep_stools(true)
	else:
		_away_t = 0.0
