class_name StoneHart
extends Boss
## The first guardian: a stag of living rock, nine metres to the tips of its antlers, set to
## watch over the First Oath and sick with violet crystal. You do not kill it. You break the
## three growths out of it and pull the last shard, and the gold wakes in its joints again.
##
## The fight: the growth on its foreleg can be reached standing. Break it and the Hart goes
## down on its knees, and the one on its shoulder can be reached. Then it charges: lead it
## into a standing stone and it lies stunned with the one on its neck laid open. Everything
## else on it is stone. Numbers: data/stone_hart.json. Its ring: HartRing.
##
## Posing: the body is set by a handful of numbers (`p`), eased from pose to pose, and the
## legs follow by two-bone IK in their own plane, so the hooves stay where they stand.

signal broke(part: String)
signal fell                       ## all three are gone: it waits for the last shard
signal freed
signal noise(kind: String, at: Vector3)
signal hoof(at: Vector3, hard: float)

const PARTS := ["leg", "shoulder", "neck"]
const HANG := {"leg": ["F2_L", Vector3(0.69, 2.06, -0.1)], "shoulder": ["Chest", Vector3(0.83, 3.65, -0.29)], "neck": ["Neck", Vector3(0.5, 4.3, -1.07)]}
## Where the last shard sits in its brow (rest pose), and which way it points.
const BROW := Vector3(0.0, 6.22, -1.60)
const BROW_WAY := Vector3(0.10, 0.74, -0.66)
const REST := {"F1": Vector3(0.53, 3.9, -0.29), "F3": Vector3(0.54, 1.59, -0.21), "H1": Vector3(0.51, 3.96, 1.66), "H3": Vector3(0.54, 1.92, 2.06)}
const HOOF := {"F": Vector3(0.55, 0.0, -0.2), "H": Vector3(0.55, 0.0, 2.0)}

static var _hart: Dictionary = {}

var mode := "asleep"              ## asleep, waking, stalk, attack, charge, stunned, kneel, fallen, freed, peace, rest
var mt := 0.0                     ## seconds in this mode
var stage := 0                    ## crystals broken
var crystals := {}                ## part -> HartCrystal (while it lives)
var player: Player
## The standing stones: Callable(from, to) -> the one hit first, or null (HartRing).
var stone_hit: Callable = Callable()
## How many of them can still stop it: Callable() -> int.
var stones_left: Callable = Callable()
var centre := Vector3.ZERO
var gold := 0.0
## Pose numbers, and where they are going.
var p := {}
var p_to := {}
var p_rate := 4.0
var hoof_off := {}                ## leg -> Vector3 off its resting place
var _a: Dictionary = {}           ## the attack in hand (data) ...
var _an := ""                     ## ... and its name
var _hit_done := false
var _rest := 1.0
var _charge_dir := Vector3.ZERO
var _charge_from := Vector3.ZERO
var _relief := 0.0
var _runes: Array = []
var _rune_mat: ShaderMaterial
var _crystal_mats := {}
var _head_was := Vector3.ZERO
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _wounds := Vector3.ONE
var _step_was := {}
var _last := ""
var _shard: Node3D


static func data() -> Dictionary:
	if _hart.is_empty():
		_hart = JSON.parse_string(FileAccess.get_file_as_string("res://data/stone_hart.json"))
	return _hart


const STAND := {"drop": 0.0, "front": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0, "shift": 0.0, "bend": 0.0, "neck": 0.0, "neck_yaw": 0.0, "head": 0.0, "head_yaw": 0.0,
	"fold_f": 0.0, "fold_h": 0.0, "up_l": 0.0, "up_r": 0.0, "up_h": 0.0, "back_h": 0.0}
const POSES := {
	"asleep": {"drop": 2.62, "pitch": -0.03, "fold_f": 1.0, "fold_h": 1.0, "neck": -0.95, "head": 0.35, "head_yaw": 0.25, "neck_yaw": 0.3},
	"kneel": {"drop": 0.62, "pitch": -0.44, "fold_f": 1.0, "neck": -0.35, "head": 0.45, "neck_yaw": -0.25, "roll": -0.05},
	"stunned": {"drop": 0.95, "pitch": -0.42, "fold_f": 1.0, "neck": -1.05, "head": 0.55, "neck_yaw": -0.45, "roll": -0.10},
	"fallen": {"drop": 1.15, "pitch": -0.40, "fold_f": 1.0, "neck": -1.30, "head": 0.52, "roll": 0.0},   # (its brow comes down to your chest)
	"rear": {"drop": 0.30, "pitch": 0.46, "shift": 0.25, "up_l": 1.9, "up_r": 1.5, "neck": 0.15, "head": -0.35},
	"slam": {"drop": 0.22, "pitch": -0.13, "shift": -0.15, "neck": -0.35, "head": 0.1},
	"low_l": {"drop": 0.30, "pitch": -0.14, "bend": 0.30, "neck": -1.20, "neck_yaw": 0.75, "head": -0.20},
	"low_r": {"drop": 0.30, "pitch": -0.14, "bend": -0.30, "neck": -1.20, "neck_yaw": -0.75, "head": -0.20},
	"gather": {"drop": 0.42, "pitch": -0.10, "shift": 0.35, "neck": -1.05, "head": -0.35},
	"kick_up": {"drop": -0.05, "pitch": -0.20, "neck": -0.25, "up_h": 0.9, "shift": -0.2},
	"kick": {"drop": 0.10, "pitch": -0.32, "neck": -0.45, "up_h": 1.7, "back_h": 2.1, "shift": -0.35},
	"bellow": {"drop": 0.05, "pitch": 0.10, "neck": 0.42, "head": -0.55},
	"bow": {"drop": 0.20, "pitch": -0.22, "neck": -1.10, "head": 0.55},
	"proud": {"neck": 0.10, "head": 0.02},
	"lying": {"drop": 2.62, "pitch": -0.03, "fold_f": 1.0, "fold_h": 1.0, "neck": -0.32, "head": 0.22},
}


func setup_hart(hero: Player, at: Vector3) -> void:
	player = hero
	threat = hero
	centre = at
	boss_id = "stone_hart"
	title = data().name
	setup({"model": "res://assets/creatures/StoneHart.glb", "glow_map": "res://assets/creatures/StoneHart_glow.png", "temper": "threaten", "health": 1.0, "radius": 1.5, "mass": 1000.0,
		"walk_speed": data().walk, "run_speed": data().run, "walk_stride": data().stride, "run_stride": data().gallop, "swing": 0.42, "lift": 0.75, "bob": 0.05, "scale": [1.0, 1.0],
		"flee_radius": 0.0, "calm_radius": 0.0, "wander_radius": 0.0, "respawn_time": 1.0e9, "roughness": 0.9, "tactics": false, "blighted": true,
		"shine": {"gold": 0.0, "gold_energy": 3.2, "violet_energy": 2.6, "detail_scale": 9.0, "pulse_speed": 1.1}}, 7)
	unique = true
	max_health = _all_health()
	add_to_group("bosses")
	home = at
	p = STAND.duplicate()
	p.merge(POSES.asleep, true)
	p_to = p.duplicate()
	for l in ["F_L", "F_R", "H_L", "H_R"]:
		hoof_off[l] = Vector3.ZERO
	_hang_parts()


func _all_health() -> float:
	var h := 0.0
	for k in PARTS:
		h += float(data().crystals[k])
	return h


## The crystals, the rope between the antlers, its four stones and the cord with nothing on it.
func _hang_parts() -> void:
	var from: Node3D = load("res://assets/creatures/StoneHart_parts.glb").instantiate()
	_rune_mat = ShaderMaterial.new()
	_rune_mat.shader = preload("res://shaders/spatial_rune_stone.gdshader")
	_rune_mat.set_shader_parameter("runes", load("res://assets/creatures/StoneHart_runes.png"))
	var head := BoneAttachment3D.new()
	skeleton.add_child(head)
	head.bone_name = "Head"
	var head_rest := skeleton.get_bone_global_rest(bone["Head"]).origin
	for n: Node3D in from.get_children().duplicate():
		var id := String(n.name)
		var at := n.position
		from.remove_child(n)
		n.owner = null
		if HANG.has(id):
			if stage > PARTS.find(id):
				n.free()
				continue
			var c := HartCrystal.new()
			c.hart = self
			c.part = id
			c.health = float(data().crystals[id])
			c.full = c.health
			var ba := BoneAttachment3D.new()
			skeleton.add_child(ba)
			ba.bone_name = HANG[id][0]
			ba.add_child(c)
			c.position = at - skeleton.get_bone_global_rest(bone[HANG[id][0]]).origin
			n.position = Vector3.ZERO
			c.add_child(n)
			c.mesh = n
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/spatial_blight_crystal.gdshader")
			_crystal_mats[id] = m
			for mi: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = m
			crystals[id] = c
		else:
			head.add_child(n)
			n.position = at - head_rest
			for mi: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = _rune_mat if id.begins_with("rune") else _rope()
			if id.begins_with("rune") or id == "cord":
				_runes.append([n, 0.8 + 0.11 * _runes.size()])
	from.free()
	mat.set_shader_parameter("wounds", _wounds)
	# The one that started it: a long splinter somebody drove into its brow.
	_shard = Node3D.new()
	head.add_child(_shard)
	_shard.position = BROW - head_rest
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/spatial_blight_crystal.gdshader")
	_crystal_mats["shard"] = sm
	var b: Node3D = load("res://assets/sites/crowns/blight.glb").instantiate()
	var mi2 := MeshInstance3D.new()
	mi2.mesh = (b.find_child("Shard", true, false) as MeshInstance3D).mesh
	b.free()
	mi2.material_override = sm
	_shard.add_child(mi2)
	mi2.basis = Basis(Quaternion(Vector3.UP, BROW_WAY.normalized())).scaled(Vector3.ONE * 1.35)


## The last shard, on its brow (what HartRing hangs its prompt on).
func shard_node() -> Node3D:
	return _shard


## It is out: broken violet for a breath, then nothing.
func lose_shard() -> void:
	for c in _shard.get_children():
		if c is MeshInstance3D:
			c.queue_free()


static var _rope_mat: StandardMaterial3D

static func _rope() -> StandardMaterial3D:
	if _rope_mat == null:
		_rope_mat = StandardMaterial3D.new()
		_rope_mat.vertex_color_use_as_albedo = true
		_rope_mat.roughness = 1.0
	return _rope_mat


# ---------- What Player asks: the stone itself ----------

func fraction() -> float:
	var h := 0.0
	for k in crystals:
		h += maxf(0.0, crystals[k].health)
	return clampf(h / _all_health(), 0.0, 1.0)


func alive() -> bool:
	return mode in ["waking", "stalk", "attack", "charge", "stunned", "kneel"]


func is_hostile_to_player() -> bool:
	return alive()


func hunting() -> bool:
	return alive()


func is_staggered() -> bool:
	return false


func stagger() -> void:
	pass


func hit_radius() -> float:
	return 1.15


## Nose to rump, wherever the pose has put it.
func body_axis() -> Array:
	var x := skeleton.global_transform
	return [x * skeleton.get_bone_global_pose(bone["Chest"]).origin, x * skeleton.get_bone_global_pose(bone["Hips"]).origin]


var _clang_said := false

## A blade on the rock of it: sparks, and hardly a mark.
func take_hit(amount: float, from_pos: Vector3) -> void:
	if not alive():
		return
	engaged = true
	noise.emit("clang", from_pos)
	# In the bare wound of the foreleg it still feels something.
	if stage >= 1 and mode in ["stalk", "attack"]:
		_feel(amount * 0.25)
	if not _clang_said and player:
		_clang_said = true
		player.said.emit("The blade skids off the rock. It's the crystal that has to break.")


## Pain in a wound that is already open: enough of it and the Hart goes down on its knees again.
func _feel(amount: float) -> void:
	_relief += amount
	if _relief >= float(data().relief) and stage in [1, 2] and mode in ["stalk", "attack"]:
		# With no stone left standing to run into, pain alone has to bring its neck down.
		_go("stunned" if stage == 2 and stones_left.is_valid() and stones_left.call() == 0 else "kneel")


func hit_crystal(c: HartCrystal, amount: float) -> void:
	if not alive():
		if mode == "asleep":
			wake()
		return
	engaged = true
	var open := laid_open(c.part)
	c.health -= amount * (1.0 if open else float(data().bare))
	_crystal_mats[c.part].set_shader_parameter("hit_flash", 0.8)
	noise.emit("chip", c.global_position)
	if c.health <= 0.0:
		_break(c)


## Can this growth be struck for its full worth now?
func laid_open(part: String) -> bool:
	match part:
		"leg":
			return stage == 0
		"shoulder":
			return mode in ["kneel", "stunned"]
		_:
			return mode == "stunned"


func _break(c: HartCrystal) -> void:
	crystals.erase(c.part)
	var i := PARTS.find(c.part)
	_wounds[i] = 0.0
	stage = maxi(stage, i + 1) if crystals.is_empty() else PARTS.size() - crystals.size()
	mat.set_shader_parameter("wounds", _wounds)
	flinch = 1.0
	Shatter.of(self, c)
	noise.emit("break", c.global_position)
	broke.emit(c.part)
	phase_changed.emit(stage)
	c.queue_free()
	gold = maxf(gold, 0.12 * stage)
	if crystals.is_empty():
		_go("fallen")
		fell.emit()
	else:
		_go("kneel" if mode != "stunned" else "stunned")


# ---------- Moods ----------

func _go(m: String) -> void:
	mode = m
	mt = 0.0
	_a = {}
	_an = ""
	_show_telegraph(false)
	_show_line(false)
	speed = 0.0
	match m:
		"asleep", "stunned", "kneel", "fallen":
			_pose_to(m, 3.0 if m != "kneel" else 4.0)
			if m == "kneel":
				_relief = 0.0
				noise.emit("fall", global_position)
			elif m != "asleep":
				noise.emit("crash", global_position)
		"stalk":
			_pose_to("", 2.4)
			var r: Array = data().rest[clampi(stage, 0, 2)]
			_rest = rng.randf_range(r[0], r[1])


func _pose_to(name: String, rate := 4.0) -> void:
	p_to = STAND.duplicate()
	if name != "":
		p_to.merge(POSES[name], true)
	p_rate = rate


## It opens its eyes.
func wake() -> void:
	if mode != "asleep":
		return
	engaged = true
	_go("waking")
	noise.emit("wake", global_position)


func _process(delta: float) -> void:
	if skeleton == null:
		return
	if hold_t > 0.0:
		hold_t -= delta
		delta *= 0.05
	delta *= slow
	t += delta
	mt += delta
	var before := global_position
	match mode:
		"asleep":
			if player and not player.dead and not player.in_conversation and player.global_position.distance_to(global_position) < float(data().wake):
				wake()
		"waking":
			if mt > 0.9 and p_to.fold_h > 0.5:
				_pose_to("", 1.5)
			if mt > 2.6 and mt < 4.2:
				p_to = STAND.duplicate()
				p_to.merge(POSES.bellow, true)
				if mt - delta <= 2.6:
					noise.emit("bellow", global_position)
			if mt > 4.4:
				_go("stalk")
		"stalk":
			_stalk(delta)
		"attack":
			_attack(delta)
		"charge":
			_charge(delta)
		"kneel":
			if mt > float(data().kneel):
				_go("stalk")
		"stunned":
			if mt > float(data().stunned):
				_go("stalk")
		"freed":
			_free(delta)
		"peace":
			_peace(delta)
		"rest":
			_rest_there(delta)
	if player and (player.dead or (alive() and mode != "waking" and player.global_position.distance_to(centre) > float(data().arena) + 14.0)):
		_calm_down()
	global_position.y = height_at.call(global_position.x, global_position.z)
	speed = (global_position - before).length() / maxf(delta, 0.0001) if mode in ["stalk", "charge", "peace", "rest"] else 0.0
	_shine(delta)
	_pose_body(delta)
	_swing_runes(delta)
	_shove_player()


## You ran, or fell: it goes back to the middle and lies down. What is broken stays broken.
func _calm_down() -> void:
	if not alive() or mode == "waking" and mt < 1.0:
		return
	engaged = false
	_go("asleep")
	global_position = centre
	for k in crystals:
		crystals[k].health = crystals[k].full


# ---------- The fight ----------

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _fwd() -> Vector3:
	return -global_transform.basis.z


func _turn_to(dir: Vector3, delta: float, rate: float) -> float:
	var want := atan2(-dir.x, -dir.z)
	var off := angle_difference(rotation.y, want)
	rotation.y += clampf(off, -rate * delta, rate * delta)
	return absf(off)


func _stalk(delta: float) -> void:
	var to := _flat(player.global_position - global_position)
	var d := to.length()
	var off := _turn_to(to.normalized(), delta, float(data().turn) * (1.0 + 0.25 * stage))
	var want := 0.0
	if d > 6.5 and off < 0.9:
		want = float(data().walk)
	if want > 0.0:
		var step := _fwd() * want * delta
		if _flat(global_position + step - centre).length() < float(data().arena) - 4.0:
			global_position += step
			phase = fposmod(phase + want * delta / float(data().stride), 1.0)
	elif off > 0.15:
		phase = fposmod(phase + 0.32 * delta, 1.0)     # the feet mark time as it turns
	_rest -= delta
	if _rest <= 0.0:
		_choose(d, to.normalized())


func _choose(d: float, dir: Vector3) -> void:
	var ahead := _fwd().dot(dir)
	var pool := []
	var total := 0.0
	for id in data().attacks:
		var a: Dictionary = data().attacks[id]
		if d < float(a.when[0]) or d > float(a.when[1]) or stage < int(a.get("from", 0)):
			continue
		if (a.side == "front" and ahead < 0.25) or (a.side == "back" and ahead > -0.2):
			continue
		var w := float(a.weight) * (0.35 if id == _last else 1.0)
		pool.append([id, w])
		total += w
	if pool.is_empty():
		_rest = 0.25
		return
	var r := rng.randf() * total
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			_begin(e[0])
			return


func _begin(id: String) -> void:
	_an = id
	_a = data().attacks[id]
	_last = id
	mode = "charge" if id == "charge" else "attack"
	mt = 0.0
	_hit_done = false
	atk = {"reach": _a.get("reach", 5.0), "aoe": _a.get("aoe", 0.0), "windup": _a.windup, "lunge": 26.0}
	atk_dir = _fwd()
	match id:
		"stomp":
			_pose_to("rear", 3.2)
			_show_telegraph(true)
		"sweep":
			_pose_to("low_l", 3.4)
		"kick":
			_pose_to("kick_up", 6.0)
		"charge":
			_pose_to("gather", 3.0)
			_charge_dir = _fwd()
			_charge_from = global_position
			noise.emit("paw", global_position)
		"rain":
			_pose_to("bellow", 3.0)
	noise.emit("tell_" + id, global_position)


func _impact_point() -> Vector3:
	return global_position + _fwd() * float(_a.get("ahead", 0.0))


func _attack(delta: float) -> void:
	var w := float(_a.windup)
	var s := float(_a.strike)
	var to := _flat(player.global_position - global_position)
	if mt < w * 0.7 and _a.side == "front":
		_turn_to(to.normalized(), delta, 0.7)
	if telegraph and telegraph.visible:
		telegraph.global_position = _impact_point()
		telegraph.global_position.y = height_at.call(telegraph.global_position.x, telegraph.global_position.z) + 0.06
		telegraph.scale = Vector3(float(_a.aoe), 1, float(_a.aoe))
		(telegraph.material_override as ShaderMaterial).set_shader_parameter("fill", clampf(mt / (w + s * 0.5), 0.0, 1.0))
	if mt >= w and mt - delta < w:
		match _an:
			"stomp":
				_pose_to("slam", 16.0)
			"sweep":
				_pose_to("low_r", 6.5)
				noise.emit("swing", global_position)
			"kick":
				_pose_to("kick", 18.0)
				noise.emit("swing", global_position)
	if not _hit_done and mt >= w + s * (0.75 if _an == "stomp" else 0.5):
		_hit_done = true
		_land(to)
	if mt > w + s + 0.35 and p_rate > 5.0:
		_pose_to("", 2.4)
	if mt >= w + s + float(_a.recover):
		_go("stalk")


func _land(to: Vector3) -> void:
	_show_telegraph(false)
	var d := to.length()
	match _an:
		"stomp":
			var at := _impact_point()
			at.y = height_at.call(at.x, at.z)
			hoof.emit(at, 1.0)
			if player.fx:
				player.fx.slam(at, float(_a.aoe))
			player.shake = maxf(player.shake, 0.5 * clampf(1.0 - _flat(player.global_position - at).length() / 18.0, 0.0, 1.0))
			if _flat(player.global_position - at).length() < float(_a.aoe) and player.global_position.y - at.y < 1.2:
				_hurt(at)
		"sweep", "kick":
			var way := _fwd() * (1.0 if _an == "sweep" else -1.0)
			if d < float(_a.reach) and (d < 1.0 or way.dot(to.normalized()) > cos(deg_to_rad(float(_a.arc) * 0.5))) and d > (1.7 if _an == "sweep" else 0.0):
				_hurt(global_position + way * maxf(0.0, d - 1.5))
		"rain":
			_rain()


func _hurt(from: Vector3) -> void:
	player.take_damage(float(_a.damage), from)
	attack_landed.emit(true, _an)


## Violet splinters shaken out of the sky, each with its circle on the ground.
func _rain() -> void:
	noise.emit("rain", global_position)
	for i in int(_a.count):
		var at := player.global_position + player.velocity * Vector3(0.5, 0, 0.5) if i == 0 else player.global_position + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
		at.y = height_at.call(at.x, at.z)
		var s := Shard.new()
		s.from = at + Vector3(rng.randf_range(-3, 3), 16.0, rng.randf_range(-3, 3))
		s.to = at
		s.delay = i * 0.16
		s.radius = float(_a.aoe)
		s.damage = float(_a.damage)
		s.threat = player
		s.color = Color(0.6, 0.25, 1.0)
		get_parent().add_child(s)


## Head down and at you. A standing stone in the way stops it, and that is your chance.
func _charge(delta: float) -> void:
	var w := float(_a.windup)
	if mt < w:
		if mt < w * 0.75:
			_turn_to(_flat(player.global_position - global_position).normalized(), delta, 1.7)
		_charge_dir = _fwd()
		_charge_from = global_position
		atk_dir = _charge_dir
		atk_t = mt
		_show_line(true)
		return
	_show_line(false)
	var v: float = float(data().run) * smoothstep(0.0, 0.5, mt - w) * (1.0 + 0.12 * (stage - 1))
	var ran := _flat(global_position - _charge_from).length()
	var over := mt > w + float(_a.strike) or ran > 30.0
	if over:
		v *= maxf(0.0, 1.0 - (mt - w - float(_a.strike)) * 1.6) if mt > w + float(_a.strike) else 0.4
		if p_to.neck < -0.5:
			_pose_to("", 2.6)
	var step := _charge_dir * v * delta
	if v > 4.0:
		if stone_hit.is_valid():
			var stone: Node3D = stone_hit.call(global_position, global_position + _charge_dir * 3.4)
			if stone:
				player.shake = maxf(player.shake, 0.6)
				noise.emit("crash", stone.global_position)
				_go("stunned")
				return
		var to := _flat(player.global_position - global_position)
		var along := to.dot(_charge_dir)
		if not _hit_done and along > -1.0 and along < 4.4 and (to - _charge_dir * along).length() < 1.7:
			_hit_done = true
			_hurt(global_position)
	if _flat(global_position + step - centre).length() > float(data().arena):
		step = Vector3.ZERO
		if mt < w + float(_a.strike):
			mt = w + float(_a.strike)
	global_position += step
	phase = fposmod(phase + step.length() / float(data().gallop) * 1.9, 1.0)
	if mt > w + float(_a.strike) + float(_a.recover):
		_go("stalk")


## Nobody stands inside a leg of stone.
func _shove_player() -> void:
	if player == null or mode in ["asleep"] and player.global_position.distance_to(global_position) > 6.0:
		return
	var x := skeleton.global_transform
	for l in ["F", "H"]:
		for s in ["_L", "_R"]:
			for b in ["3", "4"]:
				var at: Vector3 = x * skeleton.get_bone_global_pose(bone[l + b + s]).origin
				if at.y - player.global_position.y > 2.2:
					continue
				var off := _flat(player.global_position - at)
				var r := 0.72
				if off.length() < r and off.length() > 0.01:
					player.global_position += off.normalized() * (r - off.length()) * 0.5


# ---------- The last shard ----------

## The shard is out: the light goes, and then the other light comes.
func set_free() -> void:
	_go("freed")
	remove_from_group("bosses")
	freed.emit()


func _free(delta: float) -> void:
	if mt > 0.6:
		gold = move_toward(gold, 1.0, delta * 0.26)
	if mt > 3.2 and mt - delta <= 3.2:
		_pose_to("", 0.9)
		noise.emit("rise", global_position)
	if mt > 6.6 and mt - delta <= 6.6:
		p_to = STAND.duplicate()
		p_to.merge(POSES.bow, true)
		p_rate = 1.4
	if mt > 6.0:
		_turn_to(_flat(player.global_position - global_position).normalized(), delta, 0.5)
	if mt > 11.0:
		_go("peace")
		_pose_to("proud", 1.4)


## Watching over its ring again: it looks at you now and then, and walks a slow round.
func _peace(delta: float) -> void:
	gold = move_toward(gold, 0.85, delta * 0.1)
	var near := player != null and player.global_position.distance_to(global_position) < 16.0
	if near:
		_turn_to(_flat(player.global_position - global_position).normalized(), delta, 0.35)
		return
	var a := t * 0.02
	var to := _flat(centre + Vector3(cos(a), 0, sin(a)) * 11.0 - global_position)
	if to.length() > 1.5 and fmod(t, 50.0) < 26.0:
		_turn_to(to.normalized(), delta, 0.5)
		global_position += _fwd() * 1.3 * delta
		phase = fposmod(phase + 1.3 * delta / float(data().stride), 1.0)


# ---------- Where a story has it (ActOne) ----------

## Whom it looks at while it rests (null: nobody).
var eyes: Node3D
var _bed := Vector3.ZERO
var _bed_yaw := 0.0
var _lying := false
var _shuffle := 0.0


## Goes to this place and lies down, its head this way. now: it is lying there already.
func lie_at(at: Vector3, yaw: float, now := false) -> void:
	if not mode in ["peace", "rest"]:
		return
	mode = "rest"
	mt = 0.0
	_bed = at
	_bed_yaw = yaw
	_lying = now
	if now:
		global_position = at
		rotation.y = yaw
		_pose_to("lying")
		p = p_to.duplicate()
	else:
		_pose_to("", 1.2)


## Gets up, turns round, and lies down again with its back to them.
func turn_its_back(on: Vector3) -> void:
	var away := _flat(global_position - on)
	eyes = null
	lie_at(global_position, atan2(-away.x, -away.z))
	noise.emit("rise", global_position)


## Its own again.
func let_go() -> void:
	if mode != "rest":
		return
	mode = "peace"
	mt = 0.0
	eyes = null
	_shuffle = 0.0
	_pose_to("proud", 1.4)


func resting() -> bool:
	return mode == "rest" and _lying and mt > 1.8


func _rest_there(delta: float) -> void:
	gold = move_toward(gold, 0.85, delta * 0.1)
	_shuffle = move_toward(_shuffle, 0.0, delta * 1.6)
	if _lying or float(p.drop) > 0.35:
		return      # down, or still getting up
	var to := _flat(_bed - global_position)
	if to.length() > 1.0:
		_turn_to(to.normalized(), delta, 0.6)
		global_position += _fwd() * 1.3 * delta
		phase = fposmod(phase + 1.3 * delta / float(data().stride), 1.0)
		return
	if absf(angle_difference(rotation.y, _bed_yaw)) > 0.04:
		_turn_to(Vector3(-sin(_bed_yaw), 0, -cos(_bed_yaw)), delta, 0.75)
		_shuffle = move_toward(_shuffle, 0.55, delta * 3.2)
		phase = fposmod(phase + delta * 0.5, 1.0)
		return
	_lying = true
	mt = 0.0
	_pose_to("lying", 1.5)
	noise.emit("fall", global_position)


## Puts it back as it was left (a load): healed and at peace, or with so many growths gone.
func restore(broken: int, is_free: bool) -> void:
	for i in clampi(broken, 0, 3):
		if crystals.has(PARTS[i]):
			crystals[PARTS[i]].queue_free()
			crystals.erase(PARTS[i])
		_wounds[i] = 0.0
	stage = broken
	mat.set_shader_parameter("wounds", _wounds)
	if is_free:
		lose_shard()
		gold = 0.85
		mode = "peace"
		remove_from_group("bosses")
		_pose_to("proud", 4.0)
		p = p_to.duplicate()
	elif broken >= 3:
		mode = "fallen"
		_pose_to("fallen", 4.0)
		p = p_to.duplicate()


# ---------- Light ----------

func _shine(delta: float) -> void:
	var awake := 0.0 if mode == "asleep" else 1.0
	mat.set_shader_parameter("gold", gold)
	mat.set_shader_parameter("violet_energy", move_toward(float(mat.get_shader_parameter("violet_energy")), 1.0 + 1.8 * awake, delta * 1.5))
	_rune_mat.set_shader_parameter("glow", clampf(gold * 1.2, 0.0, 1.0) if mode in ["freed", "peace", "rest"] else 0.10 * stage + (0.25 if mode == "charge" else 0.0))
	(_crystal_mats.shard as ShaderMaterial).set_shader_parameter("energy", 1.0 + (3.0 + 1.6 * sin(t * 4.0) if mode == "fallen" else 0.8 * awake))
	for k in crystals:
		var m: ShaderMaterial = _crystal_mats[k]
		var f := float(m.get_shader_parameter("hit_flash")) if m.get_shader_parameter("hit_flash") != null else 0.0
		m.set_shader_parameter("hit_flash", maxf(0.0, f - delta * 4.0))
		m.set_shader_parameter("energy", 2.6 + 1.4 * sin(t * 5.0) if laid_open(k) and awake > 0.0 else 1.1)


## The stones on the rope swing as the head goes: a loose pendulum each.
func _swing_runes(delta: float) -> void:
	var now := skeleton.global_transform * skeleton.get_bone_global_pose(bone["Head"]).origin
	var v := (now - _head_was) / maxf(delta, 0.001) if _head_was != Vector3.ZERO else Vector3.ZERO
	_head_was = now
	var l := global_transform.basis.inverse() * v
	var push := Vector2(clampf(l.x, -8, 8), clampf(l.z, -8, 8))
	_sway_v += (-_sway * 22.0 - _sway_v * 1.6 - push * 0.9) * minf(delta, 0.05)
	_sway += _sway_v * minf(delta, 0.05)
	_sway = _sway.limit_length(0.9)
	# They hang down whatever way the head is turned.
	var up := (skeleton.global_transform.basis * skeleton.get_bone_global_pose(bone["Head"]).basis).orthonormalized().inverse() * Vector3.UP
	for r in _runes:
		var n: Node3D = r[0]
		var hang := Basis(Quaternion(Vector3.UP, up)) if up.dot(Vector3.UP) > -0.99 else Basis()
		n.basis = hang * Basis.from_euler(Vector3(_sway.y * r[1] + 0.03 * sin(t * 1.3 + r[1] * 9.0), 0.0, -_sway.x * r[1]))


# ---------- Pose ----------

## Sets the bones from the pose numbers; walking comes from Creature's own legs.
func _pose_body(delta: float) -> void:
	var k := 1.0 - exp(-p_rate * delta)
	for n in p:
		p[n] = lerpf(p[n], p_to[n], k)
	var walking := clampf(speed / float(data().walk), 0.0, 1.0) if mode in ["stalk", "charge", "peace", "rest"] else 0.0
	if mode == "rest":
		walking = maxf(walking, _shuffle)
	run_mix = move_toward(run_mix, 1.0 if mode == "charge" and speed > 4.0 else 0.0, delta * 2.5)
	flinch = maxf(0.0, flinch - delta * 1.6)
	var breath := sin(t * 0.9) * (0.018 if mode != "asleep" else 0.03)
	var bob := 0.09 * walking * absf(sin(phase * TAU)) * (1.0 + 2.5 * run_mix)
	var gallop := run_mix * walking * sin(phase * TAU)
	var ph := Vector3(p.pitch + breath * 0.5 + 0.09 * gallop + 0.12 * flinch, p.yaw, p.roll + 0.03 * walking * sin(phase * TAU))
	_bone_rot("Hips", ph)
	skeleton.set_bone_pose_position(bone["Hips"], hips_rest + Vector3(0, -p.drop + bob, p.shift))
	_bone_rot("Spine", Vector3(0, p.bend * 0.5, 0))
	_bone_rot("Chest", Vector3(breath, p.bend * 0.5, 0))
	var look := 0.0
	var seen: Node3D = player if mode in ["stalk", "peace"] else (eyes if mode == "rest" and is_instance_valid(eyes) else null)
	if seen:
		var to := global_transform.basis.inverse() * _flat(seen.global_position - global_position)
		look = clampf(atan2(-to.x, -to.z), -0.8, 0.8)
	_bone_rot("Neck", Vector3(p.neck + 0.05 * walking * sin(phase * TAU * 2.0) + 0.3 * flinch - 0.12 * run_mix, p.neck_yaw + look * 0.55, 0))
	_bone_rot("Head", Vector3(p.head + 0.04 * sin(t * 0.7), p.head_yaw + look * 0.35, 0.06 * sin(t * 0.43)))
	for l in ["F_L", "F_R", "H_L", "H_R"]:
		_leg(l, walking)


func _bone_rot(n: String, e: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bone[n], Quaternion.from_euler(e))


## One leg: where its hoof should be, then thigh and shank to reach it. The knee of a
## foreleg bends forward, the hock of a hind leg back.
func _leg(l: String, walking: float) -> void:
	var g := l.left(1)
	var side := l.right(2)
	var sx := 1.0 if side == "_L" else -1.0
	var off: float = lerpf(QUAD_WALK[l], QUAD_RUN[l], run_mix)
	var c := phase + off
	var s := sin(c * TAU)
	var up := maxf(cos(c * TAU), 0.0)
	var reach := (1.25 + 1.3 * run_mix) * walking
	var foot: Vector3 = HOOF[g] * Vector3(sx, 1, 1) + Vector3(0, up * (0.5 + 0.7 * run_mix) * walking, -s * reach)
	if g == "F":
		foot += Vector3(0, p.up_l if side == "_L" else p.up_r, -0.25 * (p.up_l if side == "_L" else p.up_r))
		foot += Vector3(0.05 * sx, 0.22, 1.62) * p.fold_f
	else:
		foot += Vector3(0, p.up_h, p.back_h)
		foot += Vector3(0.12 * sx, 0.18, -1.45) * p.fold_h
	_mark_step(l, foot.y, walking)
	var a: Vector3 = REST[g + "1"] * Vector3(sx, 1, 1)
	var b: Vector3 = REST[g + "3"] * Vector3(sx, 1, 1)
	var h: Vector3 = HOOF[g] * Vector3(sx, 1, 1)
	var l1 := Vector2(b.z - a.z, b.y - a.y).length()
	var l2 := Vector2(h.z - b.z, h.y - b.y).length()
	var top := skeleton.get_bone_global_pose(bone[g + "1" + side]).origin
	var to := Vector2(foot.z - top.z, foot.y - top.y)
	var d := clampf(to.length(), absf(l1 - l2) + 0.05, l1 + l2 - 0.01)
	var base := to.angle()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var bend := acos(ca) * (-1.0 if g == "F" else 1.0)       # which way the joint goes
	var up_ang := base + bend
	var knee := Vector2.from_angle(up_ang) * l1
	var low_ang := (to.normalized() * d - knee).angle()
	var rest1 := Vector2(b.z - a.z, b.y - a.y).angle()
	var rest2 := Vector2(h.z - b.z, h.y - b.y).angle()
	# In the plane of (z, y) a turn of +angle is a turn of -x.
	var t1 := -(up_ang - rest1)
	var t2 := -(low_ang - rest2)
	var parent := skeleton.get_bone_parent(bone[g + "1" + side])
	var pr := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var lean := atan2(foot.x - top.x, top.y - foot.y) if top.y - foot.y > 0.3 else 0.0
	var world1 := Quaternion(Vector3(0, 0, 1), lean * 0.6) * Quaternion(Vector3(1, 0, 0), t1)
	skeleton.set_bone_pose_rotation(bone[g + "1" + side], pr.inverse() * world1)
	skeleton.set_bone_pose_rotation(bone[g + "2" + side], Quaternion.IDENTITY)
	skeleton.set_bone_pose_rotation(bone[g + "3" + side], Quaternion(Vector3(1, 0, 0), t2 - t1))
	# The hoof stays level on the ground, and hangs when it is off it.
	var flat := clampf(1.0 - foot.y * 1.6, 0.0, 1.0)
	skeleton.set_bone_pose_rotation(bone[g + "4" + side], Quaternion(Vector3(1, 0, 0), lerpf(-0.5 * signf(t2 - t1) * minf(absf(t2 - t1), 0.8), -t2, flat)))


## A hoof coming down: dust and a thud for whoever is listening.
func _mark_step(l: String, y: float, walking: float) -> void:
	var was: float = _step_was.get(l, 0.0)
	_step_was[l] = y
	if walking > 0.3 and was > 0.04 and y <= 0.04:
		var at: Vector3 = skeleton.global_transform * (HOOF[l.left(1)] * Vector3(1.0 if l.ends_with("_L") else -1.0, 1, 1))
		hoof.emit(at, 0.25 + 0.5 * run_mix)


## One of the three growths, struck like any foe.
class HartCrystal extends Node3D:
	var hart: StoneHart
	var part := ""
	var health := 400.0
	var full := 400.0
	var mesh: Node3D
	var blighted := true

	func _ready() -> void:
		add_to_group("foes")

	func alive() -> bool:
		return health > 0.0 and (hart.alive() or hart.mode == "asleep")

	func is_hostile_to_player() -> bool:
		return hart.alive() and global_position.y - hart.player.global_position.y < 3.4

	func is_staggered() -> bool:
		return hart.mode == "stunned" and part == "neck"

	func hit_radius() -> float:
		return 0.42

	## From the points of it down as far as a sword reaches: hitting the limb right under it counts.
	func body_axis() -> Array:
		var x := global_transform.basis.orthonormalized()
		var tip := global_position + x * Vector3(0.12, 0.7, 0.1)
		var low := global_position + Vector3.DOWN * (0.95 if part == "leg" else 0.55)
		return [tip, low]

	func take_hit(amount: float, _from: Vector3) -> void:
		hart.hit_crystal(self, amount)

	func take_damage(amount: float, from: Vector3, _burn := false, _element := "") -> void:
		take_hit(amount, from)


## A growth going to pieces: its shards fall, bounce once and go out.
class Shatter extends Node3D:
	var t := 0.0
	var bits: Array = []

	static func of(hart: StoneHart, c: HartCrystal) -> void:
		burst(hart.get_parent(), c.global_position, hart.player)

	## n splinters of violet from `at`, size times as big as a growth on the Hart throws.
	static func burst(parent: Node, at: Vector3, player: Player, n := 22, size := 1.0) -> void:
		var s := Shatter.new()
		parent.add_child(s)
		s.global_position = at
		var r := RandomNumberGenerator.new()
		for i in n:
			var mi := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.10, 0.26, 0.10) * r.randf_range(0.6, 1.9) * size
			mi.mesh = pm
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(0.36, 0.17, 0.6)
			sm.roughness = 0.2
			sm.emission_enabled = true
			sm.emission = Color(0.52, 0.2, 1.0)
			sm.emission_energy_multiplier = 2.2
			mi.material_override = sm
			s.add_child(mi)
			mi.position = Vector3(r.randf_range(-0.3, 0.3), r.randf_range(-0.2, 0.8), r.randf_range(-0.3, 0.3))
			mi.rotation = Vector3(r.randf(), r.randf(), r.randf()) * TAU
			s.bits.append([mi, Vector3(r.randf_range(-3.5, 3.5), r.randf_range(1.5, 6.0), r.randf_range(-3.5, 3.5)), Vector3(r.randf(), r.randf(), r.randf()) * 9.0, sm])
		var l := OmniLight3D.new()
		l.light_color = Color(0.6, 0.3, 1.0)
		l.light_energy = 8.0
		l.omni_range = 11.0
		s.add_child(l)
		s.create_tween().tween_property(l, "light_energy", 0.0, 0.7)
		if player and player.fx:
			player.fx.hit(at, Vector3.UP, "corrupt", 1.0)
			player.shake = maxf(player.shake, 0.5)

	func _process(delta: float) -> void:
		t += delta
		for b in bits:
			var n: MeshInstance3D = b[0]
			b[1].y -= 14.0 * delta
			n.position += b[1] * delta
			n.rotation += b[2] * delta
			if n.global_position.y < global_position.y - 3.6 and b[1].y < 0.0:
				b[1] = Vector3(b[1].x * 0.4, -b[1].y * 0.25, b[1].z * 0.4)
				b[2] *= 0.3
			(b[3] as StandardMaterial3D).emission_energy_multiplier = 2.2 * maxf(0.0, 1.0 - t / 2.2)
			n.scale = Vector3.ONE * clampf(3.2 - t, 0.01, 1.0)
		if t > 3.2:
			queue_free()
