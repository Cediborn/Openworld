extends SceneTree
## The terraced hill behind Hanakawa (scripts/terraces.gd): the land really is in steps, the water lies on it, the
## town and the ring road are where they were, the stair can be walked, and it costs a phone little.
## godot --headless --path game -s res://tests/unit/terraces_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	fails += 0 if ok else 1


func _init() -> void:
	var land := WorldData.new()
	check(land.load_data(), "the land loads")
	var c := Terraces.config()
	var base := float(c.base)
	var s := float(c.step)

	# In steps.
	var off := 0.0
	var levels := {}
	for z in range(-60, 31, 5):
		for i in 180:
			var p := Vector2(-52.0 - i * 0.5, z)
			var f := Terraces.lift(p) / s
			if f - floorf(f) > 0.3 and f - floorf(f) < 0.45 and int(f) >= 1:
				var at := Terraces.out(p)
				levels[int(f)] = true
				off = maxf(off, absf(land.height(at.x, at.y) - base - int(f) * s))
	check(levels.size() >= 6 and off < 0.12, "%d terraces, level to within %.2f m" % [levels.size(), off])

	# The town, its river and the ring road are as they were.
	var was := land.as_before(land.raised)
	var moved := 0.0
	for x in range(-50, 59, 4):
		for z in range(-80, 86, 4):
			var at := Terraces.out(Vector2(x, z))
			moved = maxf(moved, absf(land.height(at.x, at.y) - was.height(at.x, at.y)))
	check(moved < 0.01, "nothing under the town has moved (%.3f m)" % moved)
	var on_road := 0
	for i in range(0, land.raised.size(), 4):
		if land.raised[i + 3] > 60:
			on_road += 1
	check(on_road == 0, "and no road runs over the hill (%d cells)" % on_road)
	check(land.raised.size() / 4 > 3000, "the land remembers what was there (%d cells)" % (land.raised.size() / 4))

	# The stair.
	var steepest := 0.0
	for i in Terraces._stair.size() - 1:
		var a := Terraces._stair[i]
		var b := Terraces._stair[i + 1]
		var n := int(a.distance_to(b))
		for k in n:
			var p := Terraces.out(a.lerp(b, float(k) / n))
			var q := Terraces.out(a.lerp(b, float(k + 1) / n))
			steepest = maxf(steepest, absf(land.height(p.x, p.y) - land.height(q.x, q.y)) / p.distance_to(q))
	check(steepest < 0.95, "the stair climbs no more than %.0f degrees" % rad_to_deg(atan(steepest)))
	var top := Terraces.out(Vector2(c.top[0], c.top[1]))
	check(land.height(top.x, top.y) > base + 11.0, "%.1f m above the town at the top" % (land.height(top.x, top.y) - base))

	# What stands on it.
	for lite: bool in [false, true]:
		var t := Terraces.new()
		root.add_child(t)
		t.setup(land, lite)
		t._work()
		var wet: PackedVector3Array = t._got.water.v
		var dry := 0
		var deepest := 0.0
		for i in range(0, wet.size(), 3):
			var mid := (wet[i] + wet[i + 1] + wet[i + 2]) / 3.0
			var d := mid.y - land.terrain_height(mid.x, mid.z)
			dry += 1 if d < -0.05 else 0
			deepest = maxf(deepest, d)
		check(wet.size() > 6000 and dry < wet.size() / 3 / 25 and deepest < 0.6, "water on the paddies: %d of %d pieces under the bank, %.2f m at the deepest" % [dry, wet.size() / 3, deepest])
		var near_stair := 0
		for v in wet:
			if Terraces.off_stair(Terraces.in_here(v.x, v.z)) < 1.0:
				near_stair += 1
		check(near_stair == 0, "you get up without wet feet")
		var tris: int = (wet.size() + t._got.bank.v.size() + t._got.tea.v.size()) / 3
		var rice := 0
		for key in t._got.rice:
			rice += t._got.rice[key].size()
		var twigs := 0
		var most := 0
		for key in t._twigs:
			twigs += t._twigs[key].size()
			most = maxi(most, t._twigs[key].size())
		check(tris < 40000 and rice > 2500 and twigs > 4000 and most * 9 < (30000 if lite else 90000), "%s: %d thousand triangles, %d seedlings, %d sprays of leaves" % ["phone" if lite else "PC", tris / 1000, rice, twigs])
		t._build()
		check(t.built != null and t.built.get_child_count() > 8, "and it is drawn (%d things)" % t.built.get_child_count())
		t.queue_free()

	# No wild tree on the farmed side.
	var a := Terraces.out(Vector2(-90, 0))
	var b := Terraces.out(Vector2(0, 0))
	check(Terraces.on(a.x, a.y) and not Terraces.on(b.x, b.y), "trees keep off it, and only it")
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
