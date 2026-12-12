extends SceneTree
## Horse racing test (run: godot --headless --path game -s res://tests/integration/horse_race_test.gd).
## Whitecrest Downs exists by Whitecrest Castle on clear ground; entering from
## the board and riding into the gate starts a countdown; a bot rides your
## horse round the track; rivals stay on the track, never run backwards, and
## finish; every forced event fires; results list every rider; closing frees
## everything; three races in a row with 3, 7 and a random number of riders.

var world: Node
var fails := 0
var p: Player
var race: HorseRace


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Steers your horse at a point 14 m further round the track, at a gallop.
func steer() -> void:
	if p.horse == null or race.you.is_empty():
		return
	var a := race.at(float(race.you.get("idx", 0)) + 14.0)
	var target: Vector2 = a[0] + a[2] * 1.0
	var d := target - Vector2(p.global_position.x, p.global_position.z)
	p.yaw = atan2(-d.x, -d.y)
	p.move_input = Vector2(0, -1)
	p.sprint_held = true


func run_race(count: int, force: Array) -> Dictionary:
	var stable: Stable = world.stable
	var h: Horse = stable.horses[0]
	if p.horse:
		p.dismount()
	await frames(2)
	# Walk to the board and enter.
	p.respawn(race.board.global_position + Vector3(0.5, 0.3, 0.5))
	await frames(3)
	race.board.use()
	check(race.phase == "waiting", "the board enters you (phase %s)" % race.phase)
	# Bring the horse into the gate and get on.
	var g := race._grid(0)
	h.global_position = Vector3(g.x, world.data.height(g.x, g.y), g.y)
	p.respawn(h.global_position + Vector3(0.8, 0.3, 0))
	await frames(2)
	p.mount(h)
	if count > 0:
		race.phase = "idle"
		race.start(count)
	else:
		await frames(5)
	check(race.phase == "countdown", "riding into the gate starts the countdown")
	var n := race.riders.size() + 1
	check(n >= 3 and n <= 7, "%d riders (3..7)" % n)
	for f in force:
		race.force_event(f, 0, 2.0 + force.find(f) * 4.0)
	var start := p.global_position
	await frames(60)
	check(p.global_position.distance_to(start) < 1.0, "held at the line during the countdown")
	var last_s := {}
	var off := 0.0
	var backwards := false
	var t := 0
	while race.phase == "racing" or race.phase == "countdown":
		steer()
		await physics_frame
		t += 1
		for r in race.riders:
			var pr := race.project(Vector2(r.horse.global_position.x, r.horse.global_position.z))
			off = maxf(off, absf(float(pr[1])) - race.half_w)
			if last_s.has(r.name) and float(r.s) < float(last_s[r.name]) - 0.01:
				backwards = true
			last_s[r.name] = r.s
		if t > 60 * 200:
			break
	p.move_input = Vector2.ZERO
	p.sprint_held = false
	check(race.phase == "results", "the race ends with results (%.1f s)" % race.clock)
	check(off < 0.5, "rivals stay on the track (worst %.2f m outside)" % off)
	check(not backwards, "rivals never run backwards")
	check(race.results.size() == n, "results list every rider (%d/%d)" % [race.results.size(), n])
	var best_rival := INF
	for r in race.results:
		if r[0] != "You" and float(r[1]) >= 0.0:
			best_rival = minf(best_rival, float(r[1]))
	var out := {"place": race.place_of_player(), "n": n, "you": race.you.duplicate(), "said": race.said.duplicate(),
		"winner_t": race.results[0][1], "you_t": race.you.get("time", -1.0), "rival_t": best_rival}
	race.close()
	await frames(3)
	check(race.phase == "idle" and race.riders.is_empty() and race._root == null, "closing frees the race")
	return out


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game("Race test")
	await frames(10)
	p = world.player
	race = world.expansion.race
	check(race != null, "Whitecrest Downs is built")
	var castle := Vector2(-387.94, -533.95)
	check(race.centre.distance_to(castle) < 300.0, "it is by Whitecrest Castle (%.0f m)" % race.centre.distance_to(castle))
	check(absf(race.total - (2.0 * float(race.cfg.straight) + TAU * float(race.cfg.radius))) < 2.0, "the loop is %.0f m" % race.total)
	check(race.pts[0].distance_to(race.pts[race.pts.size() - 1]) < 1.5, "the loop closes")
	var clear := true
	for i in range(0, race.pts.size(), 10):
		var q := race.pts[i]
		clear = clear and world.data.in_floor(q.x, q.y) and not world.data.is_water(q.x, q.y)
	check(clear, "the track is kept clear of trees and grass, and dry")
	var nodes0 := race.get_child_count()
	var a := await run_race(3, ["refusal", "stumble", "wave"])
	var b := await run_race(7, ["surge", "barge", "goat"])
	var c := await run_race(-1, [])
	var all_said: Array = a.said + b.said
	for k in ["won't budge", "nearly comes off", "waves to the crowd", "wind in its tail", "barges", "goat"]:
		check(all_said.any(func(x: String) -> bool: return x.contains(k)), "event fires: " + k)
	for r in [a, b, c]:
		print("  race: %d riders, you %s in %.1f s, winner %.1f s" % [r.n, HorseRace._ordinal(r.place), r.you_t, r.winner_t])
		check(r.you.get("done", false), "the bot rider finishes")
		check(r.you_t - r.winner_t < 15.0, "a fair contest: within 15 s of the winner")
	# Rivals keep up with a near-perfect ride: the best of them within 8 s.
	check([a, b, c].all(func(r): return r.rival_t - r.you_t < 8.0), "rivals stay close to a near-perfect ride")
	check([a, b, c].any(func(r): return r.place <= 3), "a decent ride gets you on the podium")
	check(race.get_child_count() == nodes0 or race.get_child_count() == nodes0 + 0, "no leftovers after three races")
	print("horse_race_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
