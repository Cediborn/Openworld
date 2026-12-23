extends SceneTree
## Mounting test (run: godot --headless --path game -s res://tests/integration/mount_test.gd).
## Getting on and off a horse is animated with no teleport: the explorer walks to
## the stirrup from wherever he stands, climbs on, rides, stops and climbs off.
## Checked from 8 directions rnd the horse and with the horse turned 4 ways:
## the body never jumps more than a stride in one frame, the input is ignored
## during the animation, the rider ends in the saddle (on) or standing beside
## the horse (off), and nothing is left over after repeating it.

var world: Node
var fails := 0
var p: Player


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


## World position of the explorer's hips (what the eye follows).
func hips() -> Vector3:
	var sk: Skeleton3D = p.body.find_children("*", "Skeleton3D", true, false)[0]
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin


## Runs physics frames until done() or the limit; returns the biggest jump of the hips
## (per sixtieth of a second) and whether done() came true. The game is held up for a
## moment at physics frame `stall`, as on a busy machine: the pose then makes up for the
## lost time in one go, and that is not a jump. (Counted as one until 23 Dec 2026, which
## failed this test on the build server and left everybody without a build.)
func watch(done: Callable, limit: int, stall := -1) -> Array:
	var last := hips()
	var worst := 0.0
	var shown := [0.0]          # seconds of picture since the last look
	var count := func() -> void: shown[0] += world.get_process_delta_time()
	process_frame.connect(count)
	var ended := false
	for i in limit:
		if i == stall:
			OS.delay_msec(70)
		await physics_frame
		var h := hips()
		worst = maxf(worst, h.distance_to(last) / maxf(1.0, shown[0] * 60.0))
		if h != last:
			shown[0] = 0.0
		last = h
		if done.call():
			ended = true
			break
	process_frame.disconnect(count)
	return [worst, ended]


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game("Mount test")
	for i in 10:
		await physics_frame
	p = world.player
	var st: Stable = world.stable
	var h: Horse = st.horses[0]
	# Open ground a little way from the rail and the other horses.
	var base := h.global_position + Vector3(0, 0, 9)
	base.y = world.data.height(base.x, base.z)
	p.said.connect(func(t: String) -> void: print("  (said: %s)" % t))
	var n0 := root.get_child_count()
	var rnd := 0
	for turn in 4:
		for k in 2:
			# 8 approach directions over the 4 horse headings.
			var a := (turn * 2 + k) * TAU / 8.0
			h.rotation.y = turn * PI * 0.5
			h.global_position = base
			h.home = base
			var from := base + Vector3(cos(a), 0, sin(a)) * 3.0
			from.y = world.data.height(from.x, from.z) + 0.1
			p.respawn(from)
			for i in 5:
				await physics_frame
			rnd += 1
			st._use(h)
			check(p.is_mounting(), "rnd %d: pressing use starts getting on (not instant)" % rnd)
			p.move_input = Vector2(1, 0)   # pushing the stick does nothing meanwhile
			var r: Array = await watch(func() -> bool: return p.horse == h and not p.is_mounting(), 400)
			p.move_input = Vector2.ZERO
			check(r[1], "rnd %d: ends up riding" % rnd)
			check(r[0] < 0.25, "rnd %d: getting on never jumps (biggest step %.3f m)" % [rnd, r[0]])
			var seat: float = p.body.position.y
			check(absf(seat - (float(p.ride.saddle_height) - float(p.ride.rider_hips))) < 0.2, "rnd %d: sitting in the saddle" % rnd)
			# Ride forward a little, then get off while moving: the horse stops first.
			p.move_input = Vector2(0, -1)
			for i in 40:
				await physics_frame
			p.move_input = Vector2.ZERO
			st._use(h)
			r = await watch(func() -> bool: return p.horse == null and not p.is_mounting(), 400, 77)   # (when he swings down)
			check(r[1], "rnd %d: ends up on foot" % rnd)
			check(r[0] < 0.25, "rnd %d: getting off never jumps (biggest step %.3f m)" % [rnd, r[0]])
			var side := Vector2(p.global_position.x - h.global_position.x, p.global_position.z - h.global_position.z).length()
			check(side > 0.5 and side < 1.2, "rnd %d: standing beside the horse (%.2f m)" % [rnd, side])
			check(h.rider == null and absf(h.speed) < 0.01, "rnd %d: the horse is free and standing" % rnd)
			check(absf(p.body.position.y) < 0.01, "rnd %d: feet back on the ground" % rnd)
	check(root.get_child_count() == n0, "nothing left over after %d rounds" % rnd)
	print("mount_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
