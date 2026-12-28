class_name Bearer
extends Node3D
## The Bearer: an elephant of red sandstone, 22 metres to the point of the little palace on its back
## (tools/creatures/bearer/bearer.py, tools/blender/howdah.py). It carried the stone of Pride for a thousand years; since
## somebody took it, it walks its round through the desert (data/desert.json "round") without lying down.
##
## Walking is worked out here, step by step: each foot is set down on the ground in front of it and stays there until it
## is lifted again; the body goes where its feet let it, and head, trunk, ears, tail and chains follow the body late.
## What you can stand on (data/howdah.json) moves with the back, as one solid body.

signal foot_down(at: Vector3, near: float)
## You sat down: "king" (it won't have that) or "driver" (it kneels).
signal sat(where: String)
## It has got down on its knees, or up again.
signal knelt(down: bool)

const MODEL := "res://assets/creatures/Bearer.glb"
const HOWDAH := "res://assets/creatures/howdah.glb"
const LEGS := ["Hind1_L", "Fore1_L", "Hind1_R", "Fore1_R"]      ## in the order they are lifted
const SPEED := 1.15           ## metres a second
const STRIDE := 3.6           ## metres it gets on with one step of each foot
const DUTY := 0.74            ## how much of the time a foot stands
const LIFT := 0.50
const SINK := 0.13            ## how much lower it carries itself walking than standing
const SEEN := 620.0
const KNEEL := 1.9            ## how far it lets itself down for its driver

var data: WorldData
var player: Node3D
var speed := SPEED
var line := PackedVector2Array()    ## its round, metre by metre
var gone := 0.0                     ## how far along it
var back: AnimatableBody3D          ## all of the palace, the steps and the porch
var skel: Skeleton3D
var body_mat: ShaderMaterial
var spots := {}
var _bone := {}
var _rest := {}                     ## bone -> where its joint is in the model
var _feet: Array[Dictionary] = []
var _clock := 0.0
var _at := Transform3D()            ## the body, as it stands on its feet
var _swing := Vector2.ZERO          ## how the hanging things lag behind
var _swing_v := Vector2.ZERO
var _was := Vector3.ZERO
var _was_v := Vector3.ZERO
var _yaw_was := 0.0
var _turn := 0.0
var _slope := Vector2.ZERO
var _carpet: Node3D
var _chains: Array[Dictionary] = []
var _links: MultiMeshInstance3D
var _dust: Array[GPUParticles3D] = []
var _next_dust := 0
var _asleep := false
var kneel := false                  ## get down, and stay down
var rest_after := 25.0              ## seconds it waits on its knees after its driver has got up (INF: it stays)
var _alone := 0.0
var _aboard := false                ## you are up on it
var _steps := 0.0                   ## how far out from the middle the steps go up
var _low := 0.0                     ## 0 standing .. 1 on its knees
var crown_body: AnimatableBody3D     ## the top of its head, in front of the porch: the driver's place
var _seats := {}                    ## "king", "driver" -> where one sits
var _grips: Array[Interactable] = []
var _thrown := 0.0


func setup(world_data: WorldData, lite := false) -> void:
	data = world_data
	name = "Bearer"
	assert(is_inside_tree())
	var cfg: Dictionary = Desert.config().get("round", {})
	line = _smooth(cfg.get("line", []))
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/howdah.json"))
	_make_body()
	_make_back(info)
	_make_chains(info)
	for i in (2 if lite else 4):
		_dust.append(_make_dust(lite))
	put(0.0)


## Puts it at a place along its round, standing still for a moment.
func put(along: float) -> void:
	gone = fposmod(along, float(line.size()))
	var here := _on_line(gone)
	global_position = Vector3(here.x, _ground(here.x, here.y), here.y)
	rotation.y = here.z
	_yaw_was = here.z
	_was = global_position
	_was_v = Vector3.ZERO
	for i in 4:
		var f := _feet[i]
		f.down = _foothold(i, 0.0)
		f.from = f.down
		f.at = f.down
		f.up = false
	_pose(0.0)


## A closed curve through the points, a point every metre.
static func _smooth(raw: Array) -> PackedVector2Array:
	var c := Curve2D.new()
	var n := raw.size()
	for i in n + 1:
		var a := Vector2(raw[(i - 1 + n) % n][0], raw[(i - 1 + n) % n][1])
		var p := Vector2(raw[i % n][0], raw[i % n][1])
		var b := Vector2(raw[(i + 1) % n][0], raw[(i + 1) % n][1])
		c.add_point(p, -(b - a) / 6.0, (b - a) / 6.0)
	var out := PackedVector2Array()
	var many := int(c.get_baked_length())
	for i in many:
		out.append(c.sample_baked(c.get_baked_length() * i / many))
	return out


## (x, z, which way it looks there)
func _on_line(d: float) -> Vector3:
	var n := line.size()
	var i := int(floorf(d))
	var p := line[posmod(i, n)].lerp(line[posmod(i + 1, n)], d - i)
	var way := line[posmod(i + 6, n)].lerp(line[posmod(i + 7, n)], d - i) - line[posmod(i - 6, n)].lerp(line[posmod(i - 5, n)], d - i)
	return Vector3(p.x, p.y, atan2(-way.x, -way.y))


func _ground(x: float, z: float) -> float:
	return data.terrain_height(x, z) if data else 0.0


# ---------- What it is made of ----------

func _make_body() -> void:
	var from: Node3D = (Preloader.fetch(MODEL) as PackedScene).instantiate()
	add_child(from)
	skel = from.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = from.find_children("*", "MeshInstance3D", true, false)[0]
	var was := mi.mesh.surface_get_material(0) as BaseMaterial3D
	body_mat = ShaderMaterial.new()
	body_mat.shader = load("res://shaders/spatial_bearer.gdshader")
	body_mat.set_shader_parameter("skin", was.albedo_texture)
	body_mat.set_shader_parameter("carving", was.normal_texture)
	body_mat.set_shader_parameter("eyes", load("res://assets/creatures/Bearer_glow.png"))
	body_mat.set_shader_parameter("grain", LightPictures.half("res://assets/ground/sandstone_rough.jpg"))
	body_mat.set_shader_parameter("grain_normal", LightPictures.half("res://assets/ground/sandstone_rough_normal.jpg"))
	mi.material_override = body_mat
	mi.custom_aabb = AABB(Vector3(-7, -2, -12), Vector3(14, 16, 20))
	mi.visibility_range_end = SEEN
	for b in skel.get_bone_count():
		var n := skel.get_bone_name(b)
		_bone[n] = b
		_rest[n] = skel.get_bone_global_rest(b).origin
	for i in 4:
		var hip: Vector3 = _rest[LEGS[i]]
		var knee: Vector3 = _rest[LEGS[i].replace("1", "2")]
		var ankle: Vector3 = _rest[LEGS[i].replace("1", "3")]
		_feet.append({"hip": hip, "knee": knee, "ankle": ankle, "a": hip.distance_to(knee), "b": knee.distance_to(ankle),
			"home": Vector3(ankle.x, 0.0, ankle.z), "phase": i * 0.25, "up": false, "since": 0.0, "down": Vector3.ZERO, "from": Vector3.ZERO, "at": Vector3.ZERO, "tip": 0.0})


func _make_back(info: Dictionary) -> void:
	for n: String in info.spots:
		spots[n] = Vector3(info.spots[n][0], info.spots[n][1], info.spots[n][2])
	back = AnimatableBody3D.new()
	back.name = "Back"
	back.sync_to_physics = false
	add_child(back)
	var parts := []
	for c: Dictionary in info.colliders:
		parts.append([Vector3(c.s[0], c.s[1], c.s[2]), Transform3D(Basis.from_euler(Vector3(c.r[0], c.r[1], 0.0)), Vector3(c.c[0], c.c[1], c.c[2]))])
	for p: Array in parts:
		var s := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = p[0]
		s.shape = box
		s.transform = p[1]
		back.add_child(s)
	var from: Node3D = (Preloader.fetch(HOWDAH) as PackedScene).instantiate()
	Sandstone.dress(from)
	for mi: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.visibility_range_end = SEEN
		match str(mi.name):
			"Link":
				_links = MultiMeshInstance3D.new()
				_links.multimesh = MultiMesh.new()
				_links.multimesh.transform_format = MultiMesh.TRANSFORM_3D
				_links.multimesh.mesh = mi.mesh
				_links.material_override = Sandstone.material("Chain")
				_links.visibility_range_end = 220.0
				mi.free()
			"Carpet":
				_carpet = mi
				mi.visibility_range_end = 160.0
				add_child(mi)
			"Palace_inside":
				mi.visibility_range_end = 120.0
				back.add_child(mi)
			_:
				back.add_child(mi)
	from.free()
	# The top of its head, with the driver's bit of carpet on it.
	crown_body = AnimatableBody3D.new()
	crown_body.name = "Crown"
	crown_body.sync_to_physics = false
	add_child(crown_body)
	var pts := PackedVector3Array()
	for q: Array in info.crown:
		pts.append(Vector3(q[0], q[1], q[2]))
		pts.append(Vector3(q[0] * 0.9, 10.2, q[2]))
	var crown := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	crown.shape = hull
	crown_body.add_child(crown)
	_make_seats()


## Two seats: the king's, under the gold roof, and the driver's.
func _make_seats() -> void:
	for n: String in ["king", "driver"]:
		var seat := Marker3D.new()
		seat.name = "Seat_" + n
		seat.position = spots[n]
		seat.rotation.y = PI                       # (whoever sits there looks the way it walks)
		seat.set_meta("rides", true)
		seat.set_meta("pose", "Sit_Throne" if n == "king" else "Sit_Neck")
		seat.set_meta("seat_h", 0.04 if n == "king" else 0.0)
		seat.set_meta("seat_c", 0.07 if n == "king" else 0.10)
		(back if n == "king" else crown_body).add_child(seat)
		_seats[n] = seat
		var it := Interactable.new("Sit down", 1.9)
		it.position = spots[n] + Vector3(0, -0.4, 0)
		it.action = func(_n: Interactable) -> void: _sit(n)
		(back if n == "king" else crown_body).add_child(it)


func _sit(n: String) -> void:
	var p := player as Player
	if p == null or p.seat != null:
		return
	await p.sit_on(_seats[n])
	if p.seat != _seats[n]:
		return
	sat.emit(n)
	if n == "driver":
		kneel = true
		return
	# A thousand years it has carried kings. Not one of them ever asked where it wanted to go.
	await get_tree().create_timer(1.6).timeout
	if p.seat == _seats[n]:
		throw_off(p)


## It shakes itself, and whoever sits up there flies, and lands in the sand.
func throw_off(p: Player) -> void:
	_thrown = 1.0
	_swing_v += Vector2(2.5, 0.8)
	p.stand_up(true)
	var side := (global_basis * _at.basis).x * (1.0 if randf() < 0.5 else -1.0)
	p.global_position = spot("terrace") + side * 3.6 + Vector3.UP * 1.3
	p.velocity = side * 6.5 + Vector3.UP * 5.0


## What a chain is for somebody who hangs on it (Player.grab_rope).
func rope(i: int) -> Dictionary:
	var c := _chains[i]
	var top: Vector3 = c.top
	var s := signf(top.x)
	return {"ride": back, "length": float(c.n) * LINK - 0.15, "top": Vector3(s * _steps, 7.98 + (2.75 - top.z) / 5.5 * 3.65, top.z),
		"at": func(d: float) -> Vector3:
			var p: PackedVector3Array = c.p
			var k := clampf(d / LINK, 0.0, float(c.n) - 0.001)
			return p[int(k)].lerp(p[int(k) + 1], k - floorf(k)),
		"out": func() -> Vector3: return ((global_basis * _at.basis).x * s * Vector3(1, 0, 1)).normalized()}


## Four chains, two to a side; every link after the first follows the one above it.
func _make_chains(info: Dictionary) -> void:
	_steps = absf(float(info.foot[0][0]))
	var many := 0
	for c: Array in info.chains:
		var top := Vector3(c[0], c[1], c[2])
		var n := int((top.y - float(c[3])) / LINK)
		var pts := PackedVector3Array()
		for i in n + 1:
			pts.append(top + Vector3(0, -i * LINK, 0))
		_chains.append({"top": top, "n": n, "p": pts, "was": pts.duplicate(), "first": many})
		many += n
	for i in _chains.size():
		var it := Interactable.new("Grab the chain", 3.1)
		it.top_level = true
		it.action = func(_n: Interactable) -> void:
			if player is Player:
				(player as Player).grab_rope(rope(i))
		add_child(it)
		_grips.append(it)
	_links.multimesh.instance_count = many
	_links.custom_aabb = AABB(Vector3(-7, 0, -8), Vector3(14, 14, 16))
	add_child(_links)


const LINK := 0.36            ## metres from link to link


func _make_dust(lite: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 14 if lite else 34
	p.lifetime = 2.6
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.92
	p.top_level = true
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 6, 12))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_height = 0.1
	m.emission_ring_radius = 1.25
	m.emission_ring_inner_radius = 0.8
	m.direction = Vector3(0, 0.35, 0)
	m.spread = 60.0
	m.radial_velocity_min = 0.9
	m.radial_velocity_max = 2.4
	m.initial_velocity_min = 0.1
	m.initial_velocity_max = 0.6
	m.gravity = Vector3(0, -0.12, 0)
	m.damping_min = 1.0
	m.damping_max = 1.8
	m.scale_min = 0.8
	m.scale_max = 1.9
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	m.scale_curve = CurveTexture.new()
	m.scale_curve.curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.80, 0.62, 0.44, 0.42))
	fade.set_color(1, Color(0.82, 0.68, 0.52, 0.0))
	m.color_ramp = GradientTexture1D.new()
	m.color_ramp.gradient = fade
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = _puff()
	look.roughness = 1.0
	look.disable_receive_shadows = true
	q.material = look
	p.draw_pass_1 = q
	add_child(p)
	return p


static func _puff() -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = 64
	g.height = 64
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 1, 1, 0.8))
	g.gradient.set_color(1, Color(1, 1, 1, 0.0))
	return g


# ---------- Walking ----------

func _physics_process(delta: float) -> void:
	if line.is_empty():
		return
	# Nobody near: it goes on, but nobody works out its knees.
	var far := player != null and player.global_position.distance_to(global_position) > SEEN + 40.0
	if far != _asleep:
		_asleep = far
		visible = not far
		if not far:
			put(gone)
	sink(delta)
	gone = fposmod(gone + speed * delta, float(line.size()))
	if far:
		var p := _on_line(gone)
		global_position = Vector3(p.x, _ground(p.x, p.y), p.y)
		rotation.y = p.z
		return
	step(delta)


## Down on its knees when it is to kneel, up again when it isn't. It stops first, and puts all its feet down.
func sink(delta: float) -> void:
	if kneel:
		_alone = 0.0 if player is Player and (player as Player).seat == _seats.driver else _alone + delta
		if _alone > rest_after:
			kneel = false
	var was_low := _low
	if not kneel:
		_low = move_toward(_low, 0.0, delta / 4.5)
		speed = move_toward(speed, SPEED if _low == 0.0 else 0.0, delta * 0.5)
	else:
		speed = move_toward(speed, 0.0, delta * 0.6)
		if speed == 0.0 and not _feet.any(func(f: Dictionary) -> bool: return f.up):
			_low = move_toward(_low, 1.0, delta / 4.5)
	if _low != was_low and (_low == 0.0 or _low == 1.0):
		knelt.emit(_low == 1.0)


func step(delta: float) -> void:
	var was := [back.global_transform, crown_body.global_transform]
	var here := _on_line(gone)
	var y := 0.0
	for f in _feet:
		y += (f.down as Vector3).y * 0.25
	global_position = Vector3(here.x, lerpf(global_position.y, y, 1.0 - exp(-1.6 * delta)), here.y)
	rotation.y = here.z
	# (a foot in the air is always put down again, also when it stops; standing still it lifts none)
	var going := speed > 0.05
	var in_the_air := _feet.any(func(f: Dictionary) -> bool: return f.up)
	var period := STRIDE / maxf(speed, 0.6 * SPEED if in_the_air else 0.05)
	if going or in_the_air:
		_clock = fposmod(_clock + delta / period, 1.0)
	for i in 4:
		var f := _feet[i]
		var t := fposmod(_clock - float(f.phase), 1.0)
		if t < 1.0 - DUTY and (going or f.up):
			var k := t / (1.0 - DUTY)
			if not f.up:
				f.up = true
				f.from = f.at
				f.since = minf(k, 0.9)
			k = (k - float(f.since)) / (1.0 - float(f.since))
			# (the ground it will come down on, a little further with every moment)
			f.down = _foothold(i, (1.0 - k) * (1.0 - DUTY) * period)
			var go := smoothstep(0.0, 1.0, k)
			f.at = (f.from as Vector3).lerp(f.down, go) + Vector3.UP * sin(PI * pow(k, 0.85)) * LIFT
			f.tip = sin(PI * minf(1.0, k * 1.35)) * 0.34
		else:
			if f.up:
				f.up = false
				f.at = f.down
				_footfall(f.down)
			f.tip = 0.0
	_pose(delta)
	_take_along(was)


## Whoever is up on it goes where it goes, exactly: on their feet, and in the middle of a jump. (Left to the physics
## you slip backwards a few centimetres every second.)
func _take_along(was: Array) -> void:
	var p := player as Player
	if p == null:
		return
	var at: Vector3 = (was[0] as Transform3D).affine_inverse() * p.global_position
	var up := absf(at.x) < _steps + 0.85 and at.z > -7.2 and at.z < 3.7 and at.y > 7.3
	if up != _aboard:
		_aboard = up
		p.platform_floor_layers = 0 if up else 0xFFFFFFFF
	if not up or p.seat != null or p.climbing or p.horse != null:
		return
	var on := crown_body if at.z < -3.85 else back
	var by: Transform3D = on.global_transform * (was[1 if on == crown_body else 0] as Transform3D).affine_inverse()
	p.global_position = by * p.global_position
	var turn := by.basis.get_euler().y
	p.yaw += turn
	p.body.rotation.y += turn


## Where foot i is to stand, `in_a_moment` seconds before it does: so far ahead that the body passes over it halfway.
func _foothold(i: int, in_a_moment: float) -> Vector3:
	var period := STRIDE / maxf(speed, 0.05)
	var ahead := speed * (in_a_moment + DUTY * period * 0.5) if speed > 0.05 else 0.0
	var home: Vector3 = _feet[i].home
	# (the feet come nearer the middle when it walks)
	var at := _on_line(gone + ahead - home.z)
	var side := Vector2(cos(at.z), -sin(at.z)) * home.x * 0.93
	return Vector3(at.x + side.x, _ground(at.x + side.x, at.y + side.y), at.y + side.y)


func _footfall(at: Vector3) -> void:
	var near := 0.0
	if player:
		near = clampf(1.0 - player.global_position.distance_to(at) / 45.0, 0.0, 1.0)
	foot_down.emit(at, near)
	var p := _dust[_next_dust]
	_next_dust = (_next_dust + 1) % _dust.size()
	p.global_position = at + Vector3(0, 0.1, 0)
	p.restart()


func _pose(delta: float) -> void:
	var inv := global_transform.affine_inverse()
	var w := _clock * TAU
	var go := clampf(speed / SPEED, 0.0, 1.0)
	# The body over its feet: leaning over the two that stand, dipping as each takes the weight.
	var fore := 0.0
	var hind := 0.0
	var left := 0.0
	var right := 0.0
	for i in 4:
		var y: float = (inv * (_feet[i].down as Vector3)).y
		if i % 2 == 0:
			hind += y * 0.5
		else:
			fore += y * 0.5
		if (_feet[i].home as Vector3).x < 0.0:
			left += y * 0.5
		else:
			right += y * 0.5
	# (it feels a slope slowly: a foot set down higher does not throw it up)
	var slope := Vector2(atan2(fore - hind, 6.2) * 0.9, atan2(right - left, 3.4) * 0.55)
	_slope = slope if delta <= 0.0 else _slope.lerp(slope, 1.0 - exp(-1.3 * delta))
	var pitch := _slope.x + 0.014 * sin(w * 2.0 + 0.6) * go
	var roll := _slope.y + 0.030 * sin(w + 0.9) * go
	if _thrown > 0.0:           # (it shakes itself)
		roll += 0.16 * sin(_thrown * 22.0) * _thrown
		_thrown = maxf(0.0, _thrown - maxf(delta, 0.0) / 1.3)
	var shift := Vector3(-0.20 * sin(w + 0.75), 0.075 * sin(w * 2.0 - 0.4), 0.07 * sin(w * 2.0 + 0.5)) * go
	var centre: Vector3 = _rest["Body"]
	var turn := Basis.from_euler(Vector3(pitch, 0.018 * sin(w + 0.2) * go, roll))
	_at = Transform3D(turn, centre - turn * centre + shift + Vector3(0, -SINK - KNEEL * smoothstep(0.0, 1.0, _low), 0))
	# How everything that hangs is left behind.
	if delta > 0.0:
		var top := global_transform * (_at * Vector3(0, 11, 0))
		var v := (top - _was) / delta
		var push := global_basis.inverse() * ((v - _was_v) / delta)
		_was = top
		_was_v = v
		_swing_v += (Vector2(-push.x, -push.z).limit_length(4.0) * 0.10 - _swing * 7.0 - _swing_v * 1.6) * delta
		_swing += _swing_v * delta
		_turn = lerpf(_turn, clampf(wrapf(global_rotation.y - _yaw_was, -PI, PI) / delta * 14.0, -0.35, 0.35), 1.0 - exp(-0.8 * delta))
		_yaw_was = global_rotation.y
	var t := Time.get_ticks_msec() * 0.001
	_carry("Body", _at)
	var nod := 0.045 * sin(w * 2.0 - 0.9) * go + 0.012 * sin(t * 0.7)
	var neck := _hang("Neck", _at, Basis.from_euler(Vector3(nod * 0.6 - 0.02, _turn * 0.45, 0.02 * sin(w + 1.5) * go)))
	var head := _hang("Head", neck, Basis.from_euler(Vector3(nod - 0.03, _turn * 0.55 + 0.03 * sin(t * 0.31), 0.03 * sin(w + 1.1) * go)))
	# The trunk: a slow wave runs down it.
	var up := head
	for i in range(1, 7):
		var late := i * 0.55
		var fall := 0.35 + i * 0.13
		up = _hang("Trunk%d" % i, up, Basis.from_euler(Vector3(
			0.055 * sin(w * 2.0 - 1.2 - late) * fall * go + 0.05 * sin(t * 0.55 - late) * fall - nod * (0.8 if i == 1 else 0.0) - _swing.y * 0.10 + 0.10 * _low,
			0.0, 0.085 * sin(w - 0.6 - late) * fall * go + 0.05 * sin(t * 0.43 - late * 1.2) * fall + _swing.x * 0.12)))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		# Its ears: a slow fan, and now and then a real one.
		var fan := 0.10 * sin(t * 0.9 + (0.4 if side == "L" else 0.0)) + 0.26 * pow(maxf(0.0, sin(t * 0.21 + s * 0.3)), 6.0) * sin(t * 2.3)
		var ear := _hang("Ear1_" + side, head, Basis(Vector3.UP, s * (fan - 0.05)) * Basis(Vector3.BACK, s * 0.03 * sin(w * 2.0)))
		_hang("Ear2_" + side, ear, Basis(Vector3.UP, s * (0.16 * sin(t * 0.9 - 0.9) + fan * 0.6)))
	up = _at
	for i in range(1, 5):
		up = _hang("Tail%d" % i, up, Basis.from_euler(Vector3(0.05 * sin(w * 2.0 - i * 0.7), 0.0, (0.10 * sin(w - i * 0.6) * go + 0.10 * sin(t * 0.8 - i * 0.5)) * (0.5 + i * 0.25))))
	for i in 4:
		_leg(i, inv)
	back.transform = _at
	if _carpet:
		_carpet.transform = head
	crown_body.transform = head
	for i in _grips.size():
		var c := _chains[i]
		_grips[i].global_position = (c.p as PackedVector3Array)[int(c.n)] + Vector3(0, -1.2, 0)
		_grips[i].enabled = player is Player and not (player as Player).climbing and player.global_position.y < global_position.y + 4.0
	# (from far off nobody sees a chain swing)
	_hang_chains(0.0 if player and player.global_position.distance_squared_to(global_position) > 140.0 * 140.0 else delta)


## Sets a bone by where the model's space goes with it.
func _carry(bone: String, carried: Transform3D) -> void:
	var b: int = _bone[bone]
	var par := skel.get_bone_parent(b)
	var mine := carried * skel.get_bone_global_rest(b)
	var over := skel.get_bone_global_pose(par) if par >= 0 else Transform3D()
	var pose := over.affine_inverse() * mine
	skel.set_bone_pose_position(b, pose.origin)
	skel.set_bone_pose_rotation(b, pose.basis.get_rotation_quaternion())


## Turns a bone about its own joint, on top of what it hangs from. Returns what goes with it.
func _hang(bone: String, on: Transform3D, turn: Basis) -> Transform3D:
	var j: Vector3 = _rest[bone]
	var c := on * Transform3D(turn, j - turn * j)
	_carry(bone, c)
	return c


## Hip, knee and ankle, so that the foot is where it stands. All four knees bend forward.
func _leg(i: int, inv: Transform3D) -> void:
	var f := _feet[i]
	var hip: Vector3 = _at * (f.hip as Vector3)
	var sole: Vector3 = inv * (f.at as Vector3)
	var tip: float = f.tip
	# (the foot folds back as it is lifted, and is set down flat)
	var foot := Basis(Vector3.RIGHT, -tip)
	var ankle := sole + foot * ((f.ankle as Vector3) - (f.home as Vector3)) + Vector3(0, 0, 0.25 * tip)
	var way := ankle - hip
	# A leg that stands is a pillar. Left to its bones alone its knee would stand out by half a metre for every hand's
	# breadth the body sinks; so thigh and shin give a little way into each other at the knee first (up to a twelfth).
	var r := way.length() / (float(f.a) + float(f.b))
	var short := minf(r, 1.05) if r > 0.95 else 0.95 - 0.03 * (1.0 - exp(-(0.95 - r) / 0.03))
	var a: float = f.a * short
	var b: float = f.b * short
	var d := clampf(way.length(), absf(a - b) + 0.05, (a + b) * 0.9998)
	way = way.normalized()
	var forward := (Vector3.FORWARD - way * way.dot(Vector3.FORWARD)).normalized()
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var knee := hip + way * along + forward * sqrt(maxf(0.0, a * a - along * along))
	ankle = hip + way * d
	var n: String = LEGS[i]
	_carry(n, _aim(f.hip, f.knee, hip, knee))
	var shin := _aim(f.knee, f.ankle, knee, ankle)
	shin.origin += ankle - shin * (f.ankle as Vector3)       # (hung on its foot, not on the knee)
	_carry(n.replace("1", "2"), shin)
	_carry(n.replace("1", "3"), Transform3D(foot, ankle - foot * (f.ankle as Vector3)))


## The turn that takes the rest line (a0 -> b0) to (a1 -> b1), keeping the leg's own front in front.
static func _aim(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3) -> Transform3D:
	var r0 := _frame(b0 - a0)
	var r1 := _frame(b1 - a1)
	var t := r1 * r0.inverse()
	return Transform3D(t, a1 - t * a0)


static func _frame(down: Vector3) -> Basis:
	var y := -down.normalized()
	var x := y.cross(Vector3.BACK).normalized()
	return Basis(x, y, x.cross(y))


func _hang_chains(delta: float) -> void:
	var world_at := global_transform * _at
	var dt := minf(delta, 1.0 / 30.0)
	for c in _chains:
		var p: PackedVector3Array = c.p
		var was: PackedVector3Array = c.was
		var n: int = c.n
		if delta <= 0.0:
			for i in n + 1:
				p[i] = world_at * (c.top as Vector3) + Vector3(0, -i * LINK, 0)
				was[i] = p[i]
		else:
			for i in range(1, n + 1):
				var q := p[i]
				p[i] = q + (q - was[i]) * 0.985 + Vector3(0, -9.8 * dt * dt, 0)
				was[i] = q
			p[0] = world_at * (c.top as Vector3)
			for k in 5:
				for i in n:
					var d := p[i + 1] - p[i]
					var off := d * (1.0 - LINK / maxf(d.length(), 0.001))
					if i == 0:
						p[1] -= off
					else:
						p[i] += off * 0.5
						p[i + 1] -= off * 0.5
		c.p = p
		c.was = was
		var inv := global_transform.affine_inverse()
		for i in n:
			var a := inv * p[i]
			var b := inv * p[i + 1]
			var up := (a - b).normalized()
			var x := up.cross(Vector3.BACK if i % 2 == 0 else Vector3.RIGHT).normalized()
			_links.multimesh.set_instance_transform(int(c.first) + i, Transform3D(Basis(x, up, x.cross(up)), (a + b) * 0.5))


## Where one of its places (porch, room, terrace, king, driver) is now.
func spot(n: String) -> Vector3:
	return global_transform * (_at * (spots[n] as Vector3))
