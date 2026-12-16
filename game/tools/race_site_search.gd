extends SceneTree
## Finds a flat, dry stretch near Whitecrest Castle for the race track
## (an oval: straights `L`, bend radius `R`, track width `W`). Prints the best
## few centres and headings. Run: godot --headless --path game -s res://tools/race_site_search.gd
const L := 120.0
const R := 32.0
const W := 16.0

func _init() -> void:
	var d := WorldData.new()
	d.load_data()
	var lm: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var castle := Vector2(-387.94, -533.95)
	var others: Array[Vector2] = []
	for e in lm:
		if e is Dictionary and e.has("pos"):
			others.append(Vector2(e.pos[0], e.pos[1]))
	var best := []
	for r in range(140, 460, 15):
		for k in 48:
			var a := k * TAU / 48.0
			var c := castle + Vector2(cos(a), sin(a)) * r
			for h in 12:
				var yaw := h * PI / 12.0
				var s := _score(d, c, yaw, others)
				if s < INF:
					best.append([s, c, yaw])
	best.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(8, best.size()):
		print("site %d: score %.2f centre (%.1f, %.1f) yaw %.3f dist %.0f" % [i, best[i][0], best[i][1].x, best[i][1].y, best[i][2], best[i][1].distance_to(castle)])
	quit()

func _score(d: WorldData, c: Vector2, yaw: float, others: Array[Vector2]) -> float:
	var hs := PackedFloat32Array()
	var fwd := Vector2(cos(yaw), sin(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	for o in others:
		if o.distance_to(c) < 150.0:
			return INF
	for i in range(-9, 10):
		for j in range(-4, 5):
			var p := c + fwd * (i / 9.0) * (L * 0.5 + R + W * 0.5) + side * (j / 4.0) * (R + W * 0.5)
			if d.is_water(p.x, p.y) or d.is_lava(p.x, p.y) or absf(p.x) > 1000.0 or absf(p.y) > 1000.0:
				return INF
			var n := d.normal(p.x, p.y)
			if n.y < cos(deg_to_rad(9.0)):
				return INF
			hs.append(d.height(p.x, p.y))
	var lo := 1e9
	var hi := -1e9
	for v in hs:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return hi - lo
