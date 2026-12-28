class_name BadSupper
extends Node3D
## What the man in the black coat lets out into Auntie Yaa's yard (act 4): the three you have beaten, as you are still
## afraid of them. They can't be beaten again. Five people stand there and can't move: go to each and send them to the hall.
## When the last is out he has seen what he wanted to see. Numbers: data/act_four.json, "yard".

var act: ActFour
var cfg: Dictionary = {}
var on := false
var dreams: Array[BadDream] = []
var _ways := {}                       # who is still here -> what you use to send them off
var _out: Array[String] = []
var _count_t := 0.0
var _counts := 0
var _held_back := false
var _leave_t := 0.0


func setup(a: ActFour) -> void:
	act = a
	cfg = a.cfg.yard


func bar() -> Array:
	if not on:
		return []
	var n: int = cfg.out.size()
	return ["GET THEM OUT: %d LEFT" % (n - _out.size()), 1.0 - _out.size() / float(n)]


## The three of them stand up out of the ground, and nobody can move.
func let_out() -> void:
	for i in cfg.shades.size():
		var at := act.on_plan("yard", [-1.6, 1.4, -4.6][i], [-4.4, 3.2, -3.0][i])
		var b := BadDream.make(self, act.player, cfg.shades[i], at + Vector3.UP * 0.05, act.yaw_to(at, act.player.global_position), 70 + i)
		b.noise.connect(act.foe_noise.bind(b))
		dreams.append(b)
	act.sound("lost_feet", act.on_plan("yard", 0, 0), -4.0, 90.0)


func begin() -> void:
	on = true
	_out.clear()
	_counts = 0
	_count_t = 5.0
	_held_back = false
	_leave_t = 0.0
	act.player.in_conversation = false
	for b in dreams:
		if is_instance_valid(b):
			b.state = "fight"
			b._think = 0.8
	for id: String in cfg.out:
		var it := Interactable.new("Send %s to the hall" % act.short_name(id), float(cfg.reach), func(_i: Interactable) -> void: _send(id))
		add_child(it)
		_ways[id] = it
	act.hud.toast("They can't be beaten. Get everybody out: go to them, and send them to the hall.", "quest")


func clear() -> void:
	on = false
	for b in dreams:
		if is_instance_valid(b):
			b.queue_free()
	dreams.clear()
	for id: String in _ways:
		if is_instance_valid(_ways[id]):
			_ways[id].queue_free()
	_ways.clear()


## "Run!"
func _send(id: String) -> void:
	if not on or id in _out:
		return
	_out.append(id)
	_ways[id].queue_free()
	_ways.erase(id)
	act.player.body.play_once("Command", 0.1, 1.5)
	var i := _out.size() - 1
	var to := act.on_plan("kw", 180.0 + 9.0 * (i - 2), 9.4)
	act.run_to(id, to)
	if id == "kw_yaa":
		act.call_out(act.cfg.barks.yard_push[0])
		get_tree().create_timer(2.2, false).timeout.connect(func() -> void:
			if on:
				act.call_out(act.cfg.barks.yard_push[1]))
	if _out.size() == 3 and not _held_back:
		# Now those who wouldn't come in do.
		_held_back = true
		act.dead_come_in()
		act.bark("yard_dead")
		for b in dreams:
			if is_instance_valid(b):
				b.slow = 0.6
	if _out.size() >= cfg.out.size():
		on = false
		act.play("leaves", act.he_leaves)


func fold() -> void:
	for b in dreams:
		if is_instance_valid(b):
			b.fold()
	dreams.clear()


func tick(delta: float) -> void:
	if not on:
		return
	for id: String in _ways:
		var v := act.who(id)
		if is_instance_valid(v):
			_ways[id].global_position = v.global_position + Vector3.UP * 0.9
	_count_t -= delta
	if _count_t <= 0.0 and _counts < act.cfg.barks.count.size():
		_count_t = float(cfg.count)
		act.call_out(act.cfg.barks.count[_counts])
		_counts += 1
	_leave_t = _leave_t + delta if not act.near_far(act.on_plan("yard", 0, 0), float(cfg.leave)) else 0.0
	if _leave_t > 3.0:
		clear()
