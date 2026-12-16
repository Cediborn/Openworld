class_name HorseRace
extends Node3D
## Whitecrest Downs: a horse racing track on the flat below Whitecrest Castle
## (data/horse_race.json). Read the board by the start to enter, ride your
## horse into the starting gate, and race 2 to 6 rivals over two laps.
##
## Rivals follow the track's centre line in lanes. Each has a top speed, a
## bend grip (bend speed = sqrt(grip x radius), the same rule your own horse
## obeys, Player._ride), and how hard it starts and finishes; nobody speeds
## up because you lead (no rubber band). They brake for bends ahead, change
## lane to pass or to get round you, and ease off rather than run into anyone.
## Now and then something odd happens (events): a horse finds a gear, a rider
## nearly comes off, a horse won't start, a barge, a goat on the track, a rider
## waving to the crowd. Positions, laps and times on screen; results at the
## end, with a purse for the first three. Everything spawned for a race is
## freed when it ends, so it can be run again and again.

signal race_finished(place: int, riders: int)

var cfg: Dictionary = {}
var data: WorldData
var player: Player
var state: GameState
var hud: Hud
var sfx: Callable = Callable()
var rng := RandomNumberGenerator.new()

## Track centre line, a point every metre (x, z), anticlockwise from the start line.
var pts := PackedVector2Array()
var total := 0.0
var centre := Vector2.ZERO
var fwd := Vector2.RIGHT
var side := Vector2.DOWN
var half_w := 8.0

## "idle", "waiting" (entered: ride into the gate), "countdown", "racing", "results".
var phase := "idle"
var riders: Array = []          # AI riders: Dictionary (see _spawn_rivals)
var you := {}                   # {s, idx, laps, done, time, off_t, dnf}
var clock := 0.0
var events: Array = []          # [{kind, at, who, done}]
var said: Array[String] = []    # event lines shown this race (tests)
var results: Array = []         # [[name, time or -1]] in finishing order
var gate: Area3D
var board: Interactable
var _root: Node3D               # everything spawned for one race
var _ui: CanvasLayer
var _label: Label
var _big: Label
var _panel: PanelContainer
var _goat: Node3D
var _goat_t := 0.0
var _crowd: Array[ExplorerBody] = []
var _finish_wait := 0.0


## Builds the track and its fittings. Call before the grass is laid (WorldData
## already keeps trees and grass off it: WorldData.load_data reads the track).
func setup(d: WorldData) -> void:
	data = d
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/horse_race.json"))
	rng.randomize()
	pts = centre_line(cfg)
	total = float(pts.size())
	centre = Vector2(cfg.centre[0], cfg.centre[1])
	fwd = Vector2(cos(cfg.yaw), sin(cfg.yaw))
	side = Vector2(-fwd.y, fwd.x)
	half_w = float(cfg.width) * 0.5
	_build_track()
	_build_gate()
	_build_stand()


## The centre line as a closed loop, 1 m apart: the home straight (at +side,
## start in its middle, running along +fwd), the far bend, the back straight,
## the near bend. Also used by WorldData to clear the ground.
static func centre_line(c: Dictionary) -> PackedVector2Array:
	var ctr := Vector2(c.centre[0], c.centre[1])
	var f := Vector2(cos(c.yaw), sin(c.yaw))
	var s := Vector2(-f.y, f.x)
	var L: float = c.straight
	var R: float = c.radius
	var out := PackedVector2Array()
	var perim := 2.0 * L + TAU * R
	var n := int(round(perim))
	for i in n:
		var d := float(i) / n * perim
		var p: Vector2
		if d < L * 0.5:
			p = ctr + s * R + f * d
		elif d < L * 0.5 + PI * R:
			var a := (d - L * 0.5) / R          # 0..PI round the far end
			p = ctr + f * (L * 0.5) + (s * cos(a) + f * sin(a)) * R
		elif d < L * 1.5 + PI * R:
			p = ctr - s * R + f * (L * 0.5 - (d - L * 0.5 - PI * R))
		elif d < L * 1.5 + TAU * R:
			var a := (d - L * 1.5 - PI * R) / R
			p = ctr - f * (L * 0.5) + (-s * cos(a) - f * sin(a)) * R
		else:
			p = ctr + s * R + f * (d - L * 1.5 - TAU * R - L * 0.5)
		out.append(p)
	return out


## Point, direction and the outward normal at distance s along the loop.
func at(s: float) -> Array:
	var u := fposmod(s, total)
	var i := int(u)
	var k := u - i
	var a := pts[i]
	var b := pts[(i + 1) % pts.size()]
	var p := a.lerp(b, k)
	var dir := (b - a).normalized()
	return [p, dir, Vector2(-dir.y, dir.x)]   # this normal points out of the loop


## Radius of the bend at s (INF on a straight).
func bend_radius(s: float) -> float:
	var u := fposmod(s, total)
	var L: float = cfg.straight
	var R: float = cfg.radius
	if (u > L * 0.5 and u < L * 0.5 + PI * R) or (u > L * 1.5 + PI * R and u < L * 1.5 + TAU * R):
		return R
	return INF


## Nearest centre-line distance to a point, searching near `hint` (or everywhere).
func project(p: Vector2, hint := -1) -> Array:
	var best := INF
	var bi := 0
	if hint < 0:
		for i in pts.size():
			var d := pts[i].distance_squared_to(p)
			if d < best:
				best = d
				bi = i
	else:
		for o in range(-30, 31):
			var i := posmod(hint + o, pts.size())
			var d := pts[i].distance_squared_to(p)
			if d < best:
				best = d
				bi = i
	var info := at(bi)
	var lateral: float = (p - info[0]).dot(info[2])
	return [bi, lateral]


# ---------- Building ----------

func _h(p: Vector2) -> float:
	return data.terrain_height(p.x, p.y)


func _build_track() -> void:
	# Dirt ribbon following the ground, a little above it; 6 strips across so
	# the ground can't poke up through the middle.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	var cols := 6
	var w := half_w + 0.6
	for i in range(1, n + 1):
		var a := at(i)
		var b := at(i - 1)
		for c in cols:
			var e0 := -w + 2.0 * w * c / cols
			var e1 := -w + 2.0 * w * (c + 1) / cols
			var q: Array[Vector2] = [b[0] + b[2] * e0, b[0] + b[2] * e1, a[0] + a[2] * e0, a[0] + a[2] * e1]
			var v: Array[Vector3] = []
			for k in 4:
				v.append(Vector3(q[k].x, _h(q[k]) + 0.1, q[k].y))
			var u0 := 4.0 * c / cols
			var u1 := 4.0 * (c + 1) / cols
			var uv := [Vector2(u0, (i - 1) * 0.25), Vector2(u1, (i - 1) * 0.25), Vector2(u0, i * 0.25), Vector2(u1, i * 0.25)]
			for tri in [[0, 2, 1], [1, 2, 3]]:
				for k in tri:
					st.set_normal(Vector3.UP)
					st.set_uv(uv[k])
					st.add_vertex(v[k])
	var track := MeshInstance3D.new()
	track.mesh = st.commit()
	track.material_override = Structures.tex_mat_any(["brown_mud_leaves_01", "dirt_floor"], Color(0.78, 0.62, 0.45), 0.25)
	track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(track)
	# White rails on both sides: posts and bars, two MultiMeshes (a few draw calls).
	var post := BoxMesh.new()
	post.size = Vector3(0.12, 1.1, 0.12)
	var bar := BoxMesh.new()
	bar.size = Vector3(1, 0.08, 0.06)
	var posts: Array[Transform3D] = []
	var bars: Array[Transform3D] = []
	var gap := 4
	for edge in [-half_w - 0.9, half_w + 0.9]:
		for i in range(0, n, gap):
			var a := at(i)
			var b := at(i + gap)
			var pa: Vector2 = a[0] + a[2] * edge
			var pb: Vector2 = b[0] + b[2] * edge
			if _in_gate_gap(i, edge):
				continue
			var ya := _h(pa)
			var yb := _h(pb)
			posts.append(Transform3D(Basis(), Vector3(pa.x, ya + 0.55, pa.y)))
			var mid := (pa + pb) * 0.5
			var d := pb - pa
			var yaw := atan2(-d.y, d.x)
			var bs := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(d.length(), 1, 1))
			for hgt in [0.55, 1.0]:
				bars.append(Transform3D(bs, Vector3(mid.x, (ya + yb) * 0.5 + hgt, mid.y)))
	var white := Structures.plain(Color(0.92, 0.91, 0.88), 0.6)
	for pack in [[post, posts], [bar, bars]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pack[0]
		mm.instance_count = pack[1].size()
		for i in pack[1].size():
			mm.set_instance_transform(i, pack[1][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = white
		add_child(mmi)


## Leave a gap in the outer rail by the stand so you can ride in.
func _in_gate_gap(i: int, edge: float) -> bool:
	return edge > 0.0 and (i < 14 or i > pts.size() - 14)


func _build_gate() -> void:
	# Start/finish: two posts across the track and a chequered banner.
	var a := at(0)
	var p: Vector2 = a[0]
	var nrm: Vector2 = a[2]
	var y := _h(p)
	var wood := Structures.wood(Color(0.5, 0.36, 0.22))
	for e in [-half_w - 1.4, half_w + 1.4]:
		var q: Vector2 = p + nrm * e
		Structures.box(self, Vector3(0.35, 5.0, 0.35), Vector3(q.x, _h(q) + 2.5, q.y), wood)
	var yaw := atan2(-nrm.y, nrm.x)
	var span := half_w * 2.0 + 2.8
	for k in 8:
		var o := (k - 3.5) / 8.0 * span
		var q: Vector2 = p + nrm * o
		var col: Color = Color(0.05, 0.05, 0.05) if k % 2 == 0 else Color(0.95, 0.95, 0.93)
		Structures.box(self, Vector3(span / 8.0, 0.8, 0.08), Vector3(q.x, y + 4.6, q.y), Structures.plain(col, 0.8), Vector3(0, yaw, 0))
	# A white line on the ground.
	var line := Structures.box(self, Vector3(half_w * 2.0, 0.02, 0.4), Vector3(p.x, y + 0.08, p.y), Structures.plain(Color(0.95, 0.95, 0.92), 0.7), Vector3(0, yaw, 0))
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The starting gate area: the stretch just behind the line.
	gate = Area3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(half_w * 2.0, 4.0, 14.0)
	cs.shape = bx
	gate.add_child(cs)
	var back: Vector2 = p - a[1] * 8.0
	gate.position = Vector3(back.x, _h(back) + 1.5, back.y)
	gate.rotation.y = yaw
	gate.monitoring = false
	add_child(gate)
	# The entry board by the stand.
	var bp: Vector2 = p + nrm * (half_w + 4.0) - a[1] * 4.0
	var by := _h(bp)
	Structures.box(self, Vector3(0.15, 2.2, 0.15), Vector3(bp.x, by + 1.1, bp.y), wood)
	Structures.box(self, Vector3(1.6, 1.0, 0.08), Vector3(bp.x, by + 1.9, bp.y), Structures.wood(Color(0.62, 0.48, 0.3)), Vector3(0, yaw + PI * 0.5, 0))
	var sign := Label3D.new()
	sign.text = "%s\nHorse racing" % cfg.name
	sign.font_size = 42
	sign.pixel_size = 0.004
	sign.position = Vector3(bp.x, by + 1.95, bp.y)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.modulate = Color(0.18, 0.12, 0.06)
	sign.outline_size = 0
	add_child(sign)
	board = Interactable.new("Enter the race at " + str(cfg.name), 3.0, func(_n: Interactable) -> void: enter())
	board.position = Vector3(bp.x, by + 0.2, bp.y)
	add_child(board)


func _build_stand() -> void:
	# A small wooden grandstand outside the home straight, facing the track.
	var a := at(0)
	var p: Vector2 = a[0] + a[2] * (half_w + 9.0) + a[1] * 10.0
	var y := _h(p)
	var yaw := atan2(a[2].x, a[2].y)   # local +Z points away from the track
	var stand := Node3D.new()
	stand.position = Vector3(p.x, y, p.y)
	stand.rotation.y = yaw
	add_child(stand)
	var wood := Structures.wood(Color(0.55, 0.4, 0.26))
	for k in 4:
		Structures.box(stand, Vector3(16.0, 0.45, 1.2), Vector3(0, 0.3 + k * 0.5, k * 1.2), wood, Vector3.ZERO, true)
	for x in [-7.8, 7.8]:
		for z in [-0.4, 4.4]:
			Structures.box(stand, Vector3(0.2, 4.2, 0.2), Vector3(x, 2.1, z), wood)
	Structures.box(stand, Vector3(16.6, 0.15, 5.6), Vector3(0, 4.25, 2.0), Structures.plain(Color(0.55, 0.12, 0.1), 0.8), Vector3(0.08, 0, 0))
	# Pennants along the roof.
	for k in 7:
		var col: Color = [Color(0.85, 0.75, 0.2), Color(0.2, 0.35, 0.7), Color(0.8, 0.2, 0.15)][k % 3]
		Structures.box(stand, Vector3(0.05, 0.6, 0.5), Vector3(-7.0 + k * 2.33, 4.75, -0.6), Structures.plain(col, 0.8))
	# Spectators on the benches.
	for k in int(cfg.get("spectators", 6)):
		var b := ExplorerBody.new()
		b.outfit = {"model": "male" if k % 2 == 0 else "female", "kit": "peasant", "seed": 700 + k,
			"jacket": Color.from_hsv(rng.randf(), 0.4, 0.55), "pants": Color(0.25, 0.22, 0.2), "boots": Color(0.2, 0.14, 0.1)}
		stand.add_child(b)
		var row := k % 3
		b.position = Vector3(-6.0 + k * 1.9, 0.55 + row * 0.5, row * 1.2 + 0.2)
		b.rotation.y = PI   # facing the track (-Z of the stand)
		b.process_mode = Node.PROCESS_MODE_DISABLED
		_crowd.append(b)


# ---------- Entering ----------

## From the board: ride your horse into the gate to start.
func enter() -> void:
	if phase != "idle":
		return
	phase = "waiting"
	_ui_make()
	_label.text = "Ride your horse into the starting gate (behind the line).\nNo horse? Whistle for it."
	_toast("Bring your horse to the starting gate.")


## Starts at once (tests, or a debug key): `count` riders including you.
func start(count := -1) -> void:
	if phase in ["countdown", "racing"]:
		return
	_clear()
	_ui_make()
	var lo: int = cfg.riders[0]
	var hi: int = cfg.riders[1]
	var n := clampi(count if count > 0 else rng.randi_range(lo, hi), lo, hi)
	_spawn_rivals(n - 1)
	_plan_events()
	you = {"s": 0.0, "idx": 0, "laps": 0, "done": false, "time": -1.0, "off_t": 0.0, "dnf": false, "half": false}
	clock = -float(cfg.countdown)
	results.clear()
	said.clear()
	_finish_wait = 0.0
	phase = "countdown"
	for b in _crowd:
		b.process_mode = Node.PROCESS_MODE_INHERIT
	_place_player()


func _place_player() -> void:
	var slot := _grid(0)
	if player and player.horse:
		player.global_position = Vector3(slot.x, _h(slot) + 0.1, slot.y)
		var a := at(0)
		player.ride_yaw = atan2(-a[1].x, -a[1].y)
		player.ride_speed = 0.0
		player.velocity = Vector3.ZERO


## Start positions side by side behind the line: slot 0 is yours.
func _grid(k: int) -> Vector2:
	var a := at(-3.0)
	var lane := -half_w + 1.5 + k * ((half_w * 2.0 - 3.0) / 6.0)
	return a[0] + a[2] * lane


# ---------- Rivals ----------

func _spawn_rivals(n: int) -> void:
	_root = Node3D.new()
	add_child(_root)
	var pool: Array = cfg.rivals.duplicate()
	pool.shuffle()
	var hcfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/horses.json"))
	for k in n:
		var r: Dictionary = pool[k % pool.size()]
		var h := Horse.new()
		_root.add_child(h)
		var entry := {"id": "race%d" % k, "name": r.name + "'s horse", "model": "res://assets/creatures/%s.glb" % r.horse}
		h.setup_horse(entry, hcfg.gait, hcfg.ride, rng.randi())
		h.remove_from_group("horses")
		h.use_point.enabled = false
		h.rider = h   # never wanders: the race moves it
		var body := ExplorerBody.new()
		body.outfit = {"model": "male" if k % 3 != 1 else "female", "kit": "ranger", "seed": 900 + k + rng.randi() % 50,
			"jacket": Color.from_hsv(float(k) / n, 0.65, 0.6), "pants": Color(0.9, 0.88, 0.84), "boots": Color(0.08, 0.07, 0.07)}
		h.add_child(body)
		body.position.y = float(hcfg.ride.saddle_height) - float(hcfg.ride.rider_hips)
		body.rotation.y = PI
		var slot := _grid(k + 1)
		var lane: float = project(slot, 0)[1]
		var rd := {"name": r.name, "horse": h, "body": body, "top": float(r.top), "grip": float(r.grip),
			"start": float(r.start), "finish": float(r.finish), "lane": lane, "pref": float(r.lane),
			"aggressive": r.get("aggressive", false), "s": -3.0, "v": 0.0, "done": false, "time": -1.0,
			"hold": 0.0, "cap": INF, "boost": 1.0, "boost_t": 0.0, "wave_t": 0.0}
		riders.append(rd)
		_put(rd)


func _put(r: Dictionary) -> void:
	var a := at(r.s)
	var p: Vector2 = a[0] + a[2] * float(r.lane)
	var h: Horse = r.horse
	h.global_position = Vector3(p.x, _h(p), p.y)
	h.rotation.y = atan2(-a[1].x, -a[1].y)
	h.speed = r.v


func _race_len() -> float:
	return total * float(cfg.laps)


## One rival's frame: speed from the plan, brake for bends, keep out of trouble.
func _drive(r: Dictionary, delta: float) -> void:
	if r.done:
		r.v = move_toward(r.v, 3.0, delta * 3.0)   # ease down past the line
		r.s += r.v * delta
		_put(r)
		return
	var frac: float = clampf(r.s / _race_len(), 0.0, 1.0)
	var mult: float = r.start if frac < 0.2 else (r.finish if frac > 0.7 else 1.0)
	var want: float = r.top * mult * r.boost
	# Bends: the speed this lane allows, and braking early enough for the next one.
	var brake: float = cfg.brake
	for ahead in [0.0, 10.0, 20.0, 30.0]:
		var rad := bend_radius(r.s + ahead)
		if rad < INF:
			var lane_r := rad + float(r.lane)
			var vb := sqrt(float(r.grip) * maxf(lane_r, 5.0))
			want = minf(want, sqrt(vb * vb + 2.0 * brake * ahead))
	if r.hold > 0.0:
		r.hold -= delta
		want = 0.0
	want = minf(want, r.cap)
	# Traffic: anyone just ahead in this lane (you included)?
	var block := _blocker(r)
	if not block.is_empty():
		var other_lane: float = block.lane
		var gap: float = block.gap
		var target := _free_lane(r, other_lane)
		if target != INF:
			r.pref_now = target
		else:
			want = minf(want, float(block.v) + gap * 0.5)   # tuck in behind
	var goal_lane: float = r.get("pref_now", r.pref)
	r.lane = move_toward(r.lane, clampf(goal_lane, -half_w + 1.2, half_w - 1.2), delta * 1.6)
	if r.has("pref_now") and absf(r.lane - goal_lane) < 0.2 and block.is_empty():
		r.erase("pref_now")
	var acc: float = cfg.accel if want > r.v else brake
	r.v = move_toward(r.v, want, acc * delta)
	r.s += r.v * delta
	if r.boost_t > 0.0:
		r.boost_t -= delta
		if r.boost_t <= 0.0:
			r.boost = 1.0
	if r.wave_t > 0.0:
		r.wave_t -= delta
		if r.wave_t <= 0.0:
			r.cap = INF
	if _goat and is_instance_valid(_goat):
		var gp := Vector2(_goat.global_position.x, _goat.global_position.z)
		var me := at(r.s)
		if (me[0] + me[2] * float(r.lane)).distance_to(gp) < 6.0:
			r.v = minf(r.v, 5.0)
	if r.s >= _race_len():
		r.done = true
		r.time = clock
		results.append([r.name, clock])
	_put(r)


## The nearest rider in front within 7 m and 1.7 m sideways: {lane, gap, v} or {}.
func _blocker(r: Dictionary) -> Dictionary:
	var best := {}
	var best_gap := 7.0
	for o in riders:
		if o == r:
			continue
		var gap: float = float(o.s) - float(r.s)
		if gap > 0.0 and gap < best_gap and absf(float(o.lane) - float(r.lane)) < 1.7:
			best_gap = gap
			best = {"lane": o.lane, "gap": gap, "v": o.v}
	if not you.is_empty() and player and player.horse:
		var gap: float = float(you.s) - float(r.s)
		var yl: float = you.get("lateral", 0.0)
		if gap > -1.5 and gap < best_gap and absf(yl - float(r.lane)) < 1.9:
			best = {"lane": yl, "gap": maxf(gap, 0.0), "v": player.ride_speed}
	return best


## A lane 2.2 m either side of `around` with nobody alongside, or INF.
func _free_lane(r: Dictionary, around: float) -> float:
	var options := [around - 2.2, around + 2.2]
	if r.aggressive:
		options.reverse()
	for l: float in options:
		if l < -half_w + 1.2 or l > half_w - 1.2:
			continue
		var clear := true
		for o in riders:
			if o != r and absf(float(o.s) - float(r.s)) < 5.0 and absf(float(o.lane) - l) < 1.6:
				clear = false
		if clear and not you.is_empty() and absf(float(you.s) - float(r.s)) < 5.0 and absf(float(you.get("lateral", 0.0)) - l) < 1.8:
			clear = false
		if clear:
			return l
	return INF


# ---------- Events ----------

func _plan_events() -> void:
	events.clear()
	var ec: Dictionary = cfg.events
	if rng.randf() > float(ec.chance) or riders.is_empty():
		return
	var count := 1 + (1 if rng.randf() < 0.35 else 0)
	count = mini(count, int(ec.max))
	var kinds: Array = ec.weights.keys()
	for i in count:
		var total_w := 0.0
		for k in kinds:
			total_w += float(ec.weights[k])
		var pick := rng.randf() * total_w
		var kind: String = kinds[0]
		for k in kinds:
			pick -= float(ec.weights[k])
			if pick <= 0.0:
				kind = k
				break
		kinds.erase(kind)   # never the same thing twice in one race
		var at_t := 0.0 if kind in ["refusal", "surge"] else rng.randf_range(12.0, 45.0)
		events.append({"kind": kind, "at": at_t, "who": rng.randi() % riders.size(), "done": false})


## Forces an event (tests).
func force_event(kind: String, who := 0, at_t := 0.0) -> void:
	events.append({"kind": kind, "at": at_t, "who": who % maxi(riders.size(), 1), "done": false})


func _run_events() -> void:
	for e in events:
		if e.done or clock < float(e.at) or riders.is_empty():
			continue
		var r: Dictionary = riders[int(e.who) % riders.size()]
		if r.done:
			e.done = true
			continue
		e.done = true
		match e.kind:
			"surge":
				r.top *= 1.1
				_say("%s's horse has the wind in its tail today!" % r.name)
			"stumble":
				r.hold = 0.6
				r.v *= 0.35
				_say("%s nearly comes off! Hanging on by the mane..." % r.name)
			"refusal":
				r.hold = 2.6
				_say("%s's horse won't budge from the line!" % r.name)
			"barge":
				r.boost = 1.14
				r.boost_t = 6.0
				r.aggressive = true
				_say("%s barges through the field!" % r.name)
			"goat":
				_spawn_goat()
				_say("A goat has wandered onto the track!")
			"wave":
				r.cap = r.v * 0.75
				r.wave_t = 3.0
				(r.body as ExplorerBody).play_once("Wave", 0.1)
				_say("%s waves to the crowd... and loses ground." % r.name)


func _spawn_goat() -> void:
	var lead := 0.0
	for r in riders:
		lead = maxf(lead, float(r.s))
	if not you.is_empty():
		lead = maxf(lead, float(you.s))
	var a := at(lead + 70.0)
	var p: Vector2 = a[0] + a[2] * (half_w + 1.0)
	var path := "res://assets/creatures/DomesticGoat.glb"
	_goat = (load(path).instantiate() if ResourceLoader.exists(path) else Node3D.new())
	_root.add_child(_goat)
	_goat.global_position = Vector3(p.x, _h(p), p.y)
	_goat.set_meta("dir", -a[2])
	_goat.rotation.y = atan2(a[2].x, a[2].y)
	_goat_t = 12.0


func _move_goat(delta: float) -> void:
	if _goat == null or not is_instance_valid(_goat):
		return
	_goat_t -= delta
	var dir: Vector2 = _goat.get_meta("dir")
	_goat.global_position += Vector3(dir.x, 0, dir.y) * 1.3 * delta
	var g := Vector2(_goat.global_position.x, _goat.global_position.z)
	_goat.global_position.y = _h(g)
	if _goat_t <= 0.0:
		_goat.queue_free()
		_goat = null


# ---------- Every frame ----------

func _process(delta: float) -> void:
	match phase:
		"waiting":
			if player == null or player.dead:
				return
			var pp := Vector2(player.global_position.x, player.global_position.z)
			if pp.distance_to(centre) > 400.0:
				phase = "idle"
				_ui_free()
				return
			if player.horse and _in_gate(player.global_position):
				start()
		"countdown":
			clock += delta
			_hold_player()
			var left := -clock
			_big.text = str(ceili(left)) if left > 0.0 else "GO!"
			if clock >= 0.0:
				phase = "racing"
				_sfx("fight_bell", -4.0)
				for b in _crowd:
					b.play_once("Cheer", 0.2)
		"racing":
			clock += delta
			if clock > 0.8:
				_big.text = ""
			_run_events()
			_move_goat(delta)
			for r in riders:
				_drive(r, delta)
			_track_player(delta)
			_hud_line()
			var all_done := true
			for r in riders:
				all_done = all_done and r.done
			if you.done or you.dnf:
				_finish_wait += delta
			if (you.done or you.dnf) and (all_done or _finish_wait > float(cfg.after_finish)):
				_end()
		"results":
			pass


func _in_gate(p: Vector3) -> bool:
	var l := gate.to_local(p)
	var b := (gate.get_child(0) as CollisionShape3D).shape as BoxShape3D
	return absf(l.x) < b.size.x * 0.5 and absf(l.z) < b.size.z * 0.5 and absf(l.y) < 6.0


## Before GO your horse stands at its place behind the line.
func _hold_player() -> void:
	if player and player.horse:
		var slot := _grid(0)
		player.global_position = Vector3(slot.x, player.global_position.y, slot.y)
		player.ride_speed = 0.0


func _track_player(delta: float) -> void:
	if you.done or you.dnf:
		return
	if player == null or player.horse == null or player.dead:
		you.dnf = true
		_say("You left the race.")
		results.append(["You", -1.0])
		return
	var p := Vector2(player.global_position.x, player.global_position.z)
	var pr := project(p, int(you.idx))
	var idx: int = pr[0]
	var prev: int = you.idx
	if prev > pts.size() * 0.75 and idx < pts.size() * 0.25:
		if you.half:
			you.laps += 1
			you.half = false
			if you.laps < int(cfg.laps):
				_say("Last lap!" if you.laps == int(cfg.laps) - 1 else "Lap %d" % (you.laps + 1))
	elif prev < pts.size() * 0.25 and idx > pts.size() * 0.75:
		pass   # going backwards over the line: no lap
	if idx > pts.size() * 0.4 and idx < pts.size() * 0.6:
		you.half = true
	you.idx = idx
	you.lateral = pr[1]
	you.s = float(you.laps) * total + float(idx)
	if you.laps == 0 and idx > pts.size() * 0.9 and not you.half:
		you.s = float(idx) - total   # still behind the start line
	var off: float = absf(float(pr[1])) - half_w
	if off > float(cfg.off_track_dnf):
		you.off_t += delta
		if you.off_t > float(cfg.dnf_time):
			you.dnf = true
			_say("Disqualified: you left the track.")
			results.append(["You", -1.0])
	else:
		you.off_t = 0.0
		if off > float(cfg.off_track_warn) and int(clock * 2.0) % 6 == 0:
			_label.modulate = Color(1, 0.6, 0.5)
	if you.laps >= int(cfg.laps):
		you.done = true
		you.time = clock
		results.append(["You", clock])
		_say("Finished: %s" % _ordinal(place_of_player()))


## Your place right now (or at the finish): 1 = first.
func place_of_player() -> int:
	if you.is_empty():
		return 0
	if you.done:
		for i in results.size():
			if results[i][0] == "You":
				return i + 1
	var ahead := 0
	for r in riders:
		if r.done or float(r.s) > float(you.s):
			ahead += 1
	return ahead + 1


func _hud_line() -> void:
	if _label == null:
		return
	var lap := mini(int(you.get("laps", 0)) + 1, int(cfg.laps))
	_label.modulate = Color.WHITE
	_label.text = "%s   Lap %d/%d   %s of %d   %s" % [cfg.name, lap, int(cfg.laps), _ordinal(place_of_player()), riders.size() + 1, _time(clock)]


func _end() -> void:
	phase = "results"
	# Anyone still running gets their place by distance covered.
	var still := riders.filter(func(r): return not r.done)
	still.sort_custom(func(a, b): return float(a.s) > float(b.s))
	for r in still:
		results.append([r.name, -1.0])
	var place := place_of_player()
	var purse: Array = cfg.purse
	var won := 0
	if you.done and place <= purse.size():
		won = int(purse[place - 1])
		if state:
			state.add_coins(won)
	if state:
		var best: int = int(state.flags.get("race_best", 99))
		if you.done and place < best:
			state.flags["race_best"] = place
	_sfx("crowd_cheer", -6.0)
	_show_results(place, won)
	race_finished.emit(place if you.done else 0, riders.size() + 1)


## Takes everything down: rivals, goat, screens. Safe to call any time.
func close() -> void:
	_clear()
	_ui_free()
	phase = "idle"


func _clear() -> void:
	for r in riders:
		if is_instance_valid(r.horse):
			r.horse.queue_free()
	riders.clear()
	events.clear()
	you = {}
	if _root and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_goat = null
	for b in _crowd:
		if is_instance_valid(b):
			b.process_mode = Node.PROCESS_MODE_DISABLED


# ---------- Screens ----------

func _ui_make() -> void:
	if _ui:
		return
	_ui = CanvasLayer.new()
	_ui.layer = 6
	add_child(_ui)
	_label = Label.new()
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.offset_left = -420
	_label.offset_right = 420
	_label.offset_top = 70
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_ui.add_child(_label)
	_big = Label.new()
	_big.set_anchors_preset(Control.PRESET_CENTER)
	_big.offset_left = -200
	_big.offset_right = 200
	_big.offset_top = -120
	_big.offset_bottom = 0
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.add_theme_font_size_override("font_size", 110)
	_big.add_theme_color_override("font_outline_color", Color.BLACK)
	_big.add_theme_constant_override("outline_size", 12)
	_ui.add_child(_big)


func _ui_free() -> void:
	if _ui and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null
	_label = null
	_big = null
	_panel = null


func _show_results(place: int, won: int) -> void:
	_ui_make()
	_label.text = ""
	_big.text = ""
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -300
	_panel.offset_right = 300
	_panel.offset_top = -230
	_panel.offset_bottom = 230
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.053, 0.082, 0.096, 0.92)
	sb.border_color = Color(0.75, 0.6, 0.3)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", sb)
	_ui.add_child(_panel)
	var v := VBoxContainer.new()
	_panel.add_child(v)
	var title := Label.new()
	title.text = "%s: results" % cfg.name
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	for i in results.size():
		var l := Label.new()
		var t: float = results[i][1]
		l.text = "%s  %s   %s" % [_ordinal(i + 1), results[i][0], _time(t) if t >= 0.0 else "did not finish"]
		l.add_theme_font_size_override("font_size", 24)
		if results[i][0] == "You":
			l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		v.add_child(l)
	var sum := Label.new()
	if you.dnf:
		sum.text = "You did not finish."
	elif won > 0:
		sum.text = "You came %s and won %d coins!" % [_ordinal(place), won]
	else:
		sum.text = "You came %s. Better luck next time." % _ordinal(place)
	sum.add_theme_font_size_override("font_size", 24)
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sum)
	var ok := Button.new()
	ok.text = "Close"
	ok.add_theme_font_size_override("font_size", 26)
	ok.pressed.connect(close)
	v.add_child(ok)
	get_tree().create_timer(12.0).timeout.connect(func() -> void:
		if phase == "results":
			close())


func _say(t: String) -> void:
	said.append(t)
	_toast(t)


func _toast(t: String) -> void:
	if hud:
		hud.toast(t, "info")


func _sfx(n: String, db := -4.0) -> void:
	if sfx.is_valid():
		sfx.call(n, db)


static func _ordinal(n: int) -> String:
	if n <= 0:
		return "-"
	var suf := "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suf]


static func _time(t: float) -> String:
	if t < 0.0:
		return "0:00.0"
	return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]
