extends SceneTree
## The 2 km world (run: godot --headless --path game -s res://tests/unit/world/outer_lands_test.gd).
## Beyond the island's mountain wall lie the outer lands: reached through
## passes from the east, south and west trail ends, ringed by a road and by an
## outer wall of mountains; meadow, gentle enough to ride.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	var data := WorldData.new()
	check(data.load_data(), "world data loads")
	check(data.heights.size() == WorldData.RES * WorldData.RES and WorldData.SIZE == 2048.0, "the world is 2 km across (%d samples)" % data.heights.size())
	# The passes: through the wall to the ring road, no step a horse can't climb.
	for e in [Vector2(360, 0), Vector2(0, 360), Vector2(-330, 0)]:
		var worst := 1.0
		var top := -INF
		for k in 101:
			var p: Vector2 = (e.normalized() * 430.0).lerp(e.normalized() * 760.0, k / 100.0)   # from where the wall begins
			worst = minf(worst, data.normal(p.x, p.y).y)
			top = maxf(top, data.height(p.x, p.y))
		check(worst > HorseNav.MAX_SLOPE_NORMAL, "the pass out from %s is rideable (steepest normal %.2f, top %.0f m)" % [e, worst, top])
	# The north has no pass: the old wall still stands there.
	check(data.height(0, -480) > 120.0, "the wall still stands in the north (%.0f m)" % data.height(0, -480))
	# The outer lands: meadow, mostly rideable, ringed by high mountains.
	var open := 0
	for k in 72:
		var a := TAU * k / 72.0
		var p := Vector2(cos(a), sin(a)) * 720.0
		if data.normal(p.x, p.y).y > HorseNav.MAX_SLOPE_NORMAL:
			open += 1
		var outer := Vector2(cos(a), sin(a)) * 1018.0   # just inside the world's edge
		if data.height(outer.x, outer.y) < 60.0:
			check(false, "the outer wall is high at %s (%.0f m)" % [outer, data.height(outer.x, outer.y)])
	check(open >= 68, "the outer lands are open ground (%d of 72 spots rideable)" % open)
	check(float(data.zone(700, 0)[0]) > 0.99 and float(data.zone(0, 700)[0]) > 0.99, "the outer lands are meadow")
	check(data.on_path(760, 0) > 0.5 or data.on_path(762, 0) > 0.5 or data.on_path(758, 0) > 0.5, "the ring road runs past the east pass")
	# The island itself is the one you knew: zones unchanged inside the wall.
	check(float(data.zone(0, -300)[1]) > 0.9 and float(data.zone(300, 0)[2]) > 0.9, "Frost Peaks and the Ember Wastes are where they were")
	print("outer_lands_test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
