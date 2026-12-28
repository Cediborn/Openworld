extends SceneTree
## The Bearer (scripts/bearer.gd): it gets round its round, its feet stay where they are put down, no leg is pulled out of
## its socket, what you stand on goes with it, and working it out costs a phone little.
## godot --headless --path game -s res://tests/unit/bearer_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	fails += 0 if ok else 1


func _init() -> void:
	var land := WorldData.new()
	land.load_data()
	var b := Bearer.new()
	root.add_child(b)
	await process_frame
	b.setup(land, true)
	b.set_physics_process(false)
	check(b.line.size() > 700 and b.line[0].distance_to(b.line[b.line.size() - 1]) < 3.0, "its round is closed, %d m long" % b.line.size())
	check(b.back.get_child_count() > 60, "%d solid pieces on its back" % b.back.get_child_count())
	for n: String in ["porch", "room", "terrace", "king", "driver"]:
		check(b.spots.has(n), "it knows its " + n)

	var slid := 0.0
	var off_ground := 0.0
	var torn := 0.0
	var lean := 0.0
	var jump := 0.0
	var steps := [0, 0, 0, 0]
	var was: Array[Vector3] = []
	var top_was := b.spot("terrace")
	for f in b._feet:
		was.append(f.at)
	var t0 := Time.get_ticks_usec()
	var many := 60 * 240
	for k in many:
		b.gone = fposmod(b.gone + b.speed / 60.0, float(b.line.size()))
		b.step(1.0 / 60.0)
		for i in 4:
			var f := b._feet[i]
			if not f.up and k > 1:
				if (f.at as Vector3).distance_to(was[i]) > 0.001:
					steps[i] += 1       # (just set down)
				else:
					slid = maxf(slid, (f.at as Vector3).distance_to(was[i]))
				off_ground = maxf(off_ground, absf((f.at as Vector3).y - land.terrain_height(f.at.x, f.at.z)))
			was[i] = f.at
			# (is the leg long enough?)
			var hip: Vector3 = b.global_transform * (b._at * (f.hip as Vector3))
			var ankle: Vector3 = (f.at as Vector3) + ((f.ankle as Vector3) - (f.home as Vector3))
			if not f.up and k > 300:
				torn = maxf(torn, hip.distance_to(ankle) - float(f.a) - float(f.b))
		lean = maxf(lean, rad_to_deg((b.global_basis * b._at.basis).y.angle_to(Vector3.UP)))
		var top := b.spot("terrace")
		if k > 60:
			if top.distance_to(top_was) > maxf(jump, 0.07):
				print("  %.3f m at %.1f m of the round, moment %d" % [top.distance_to(top_was), b.gone, k])
			jump = maxf(jump, top.distance_to(top_was))
		top_was = top
	var each := (Time.get_ticks_usec() - t0) / 1000.0 / many
	check(slid < 0.001 and off_ground < 0.02, "standing feet stand (%.3f m), on the ground (%.3f m)" % [slid, off_ground])
	check(steps.min() > 60, "every foot has been lifted: %s" % [steps])
	check(torn < 0.35, "no leg is pulled out by more than %.2f m" % torn)
	check(lean < 9.0, "it never leans further than %.1f degrees" % lean)
	check(jump < 0.075, "the terrace moves at most %.3f m from one moment to the next" % jump)
	check(each < 1.2, "one moment of it takes %.2f ms" % each)
	var far := b._at.origin
	check(b.back.transform.is_equal_approx(b._at) and far.length() < 2.0, "the palace goes with the back")
	print("bearer_test: ", "all passed" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)
