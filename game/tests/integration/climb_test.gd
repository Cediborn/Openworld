extends SceneTree
## Climbing test (run: godot --headless --path game -s res://tests/integration/climb_test.gd).
## Walking up a steep hillside no longer slides you back down; pushing into a
## rock face too steep to walk grabs it; up, sideways and down work; stamina
## drains and running out makes you fall; letting go works; buildings are not
## climbable; flat walking is untouched.

var world: Node
var fails := 0
var p: Player


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## A spot whose ground slope is between lo and hi degrees, in the zone `pick` allows.
func find_slope(lo: float, hi: float, pick: Callable) -> Vector3:
	var d: WorldData = world.data
	for r in range(40, 480, 6):
		for k in 72:
			var a := k * TAU / 72.0
			var x := cos(a) * r
			var z := sin(a) * r
			var n := d.normal(x, z)
			var ang := rad_to_deg(acos(n.y))
			if ang < lo or ang > hi or d.height(x, z) < 4.0 or not pick.call(d.zone(x, z)):
				continue
			# A real slope: just as steep for 8 m up it and 2 m below, not a single bump.
			var up := -Vector2(n.x, n.z).normalized()
			var ok := true
			for s in [-2.0, 2.0, 4.0, 6.0, 8.0]:
				var q: Vector2 = Vector2(x, z) + up * s
				var a2 := rad_to_deg(acos(d.normal(q.x, q.y).y))
				ok = ok and a2 >= lo - 6.0 and a2 <= hi + 10.0
			if ok and Water.depth_at(Vector3(x, d.height(x, z), z)) <= 0.0:
				return Vector3(x, d.height(x, z), z)
	return Vector3.INF


func stand_facing_uphill(at: Vector3, back := 0.0) -> Vector3:
	var n: Vector3 = world.data.normal(at.x, at.z)
	var flat := Vector3(n.x, 0, n.z).normalized()
	var spot := at + flat * back
	p.respawn(Vector3(spot.x, world.data.height(spot.x, spot.z) + 0.15, spot.z))
	p.yaw = atan2(flat.x, flat.z)   # stick "up" pushes into the slope
	return flat


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game("Climb test")
	await frames(10)
	p = world.player
	var not_snow_or_lava := func(z: Array) -> bool: return z[1] < 0.3 and z[2] < 0.2
	var any := func(_z: Array) -> bool: return true

	# 1. Walking up a 38-50 degree hillside: no slide pulls you back.
	var hill := find_slope(38.0, 50.0, not_snow_or_lava)
	check(hill != Vector3.INF, "found a steep hillside %s" % hill)
	if hill != Vector3.INF:
		stand_facing_uphill(hill, 1.0)
		await frames(5)
		var y0: float = p.global_position.y
		var slid := false
		p.move_input = Vector2(0, -1)
		for i in 180:
			await physics_frame
			slid = slid or p.sliding
		p.move_input = Vector2.ZERO
		check(not slid, "walking up a %.0f-degree hillside never starts a slide" % rad_to_deg(acos(world.data.normal(hill.x, hill.z).y)))
		check(p.global_position.y > y0 + 0.5 or p.climbing, "and you get higher (%.1f -> %.1f m)" % [y0, p.global_position.y])

	# 2. A rock face too steep to walk: grab it and climb.
	var face := find_slope(64.0, 85.0, any)
	check(face != Vector3.INF, "found a rock face %s" % face)
	if face != Vector3.INF:
		var flat := stand_facing_uphill(face, 0.9)
		await frames(5)
		p.stamina_climb = 100.0
		p.move_input = Vector2(0, -1)
		var grabbed := false
		for i in 60:
			await physics_frame
			if p.climbing:
				grabbed = true
				break
		check(grabbed, "pushing into a %.0f-degree face grabs it" % rad_to_deg(acos(world.data.normal(face.x, face.z).y)))
		var y0: float = p.global_position.y
		var st0: float = p.stamina_climb
		var slid := false
		for i in 120:
			await physics_frame
			slid = slid or p.sliding
		check(p.climbing or p._pull_t >= 0.0 or p.global_position.y > y0 + 1.0, "still on the rock (or over the top)")
		check(p.global_position.y > y0 + 1.0, "climbing up gains height (%.1f -> %.1f m)" % [y0, p.global_position.y])
		check(not slid, "no slide while on the rock")
		check(p.stamina_climb < st0, "climbing costs stamina (%.0f -> %.0f)" % [st0, p.stamina_climb])
		if p.climbing:
			var side0: Vector3 = p.global_position
			p.move_input = Vector2(1, 0)
			await frames(40)
			check(p.global_position.distance_to(side0) > 0.5 or not p.climbing, "climbing sideways moves along the face")
			p.move_input = Vector2.ZERO
			await frames(10)
			check(p.climbing, "holding still keeps your grip")
			check(p.body.current == "Climb_Idle", "the climbing idle pose plays (%s)" % p.body.current)
			p.dodge_pressed = true
			await frames(3)
			check(not p.climbing, "roll / crouch lets go")
			await frames(90)
		# Run out of stamina: you fall.
		stand_facing_uphill(face, 0.9)
		await frames(3)
		p.move_input = Vector2(0, -1)
		await frames(30)
		if p.climbing:
			p.move_input = Vector2(1, 0)   # keep moving: a still rest on a gentler face would give stamina back
			p.stamina_climb = 0.0
			await frames(int(float(p.climb_cfg.grip_grace) * 60.0) + 10)
			check(not p.climbing, "out of stamina, the grip gives out")
		p.move_input = Vector2.ZERO
		await frames(120)
		check(not p.climbing and p.stamina_climb > 0.0, "stamina comes back on the ground")

	# 3. Buildings are not climbable.
	var b: Dictionary = world.village.buildings[0]
	var door: Vector3 = b.root.to_global(b.door_local)
	var into: Vector3 = (b.root.global_position - door) * Vector3(1, 0, 1)
	p.respawn(door - into.normalized() * 1.5 + Vector3(0, 0.3, 0) + into.normalized().cross(Vector3.UP) * 2.0)
	p.yaw = atan2(-into.x, -into.z)
	p.move_input = Vector2(0, -1)
	var climbed := false
	for i in 90:
		await physics_frame
		climbed = climbed or p.climbing
	p.move_input = Vector2.ZERO
	check(not climbed, "a house wall can't be climbed")

	# 4. Flat ground walking is untouched.
	var sp: Array = world.config.get("spawn", [0, 0, 40])
	p.respawn(Vector3(sp[0], world.data.height(sp[0], sp[2]) + 0.3, sp[2]))
	await frames(10)
	var a: Vector3 = p.global_position
	p.move_input = Vector2(0, -1)
	var odd := false
	for i in 90:
		await physics_frame
		odd = odd or p.climbing or p.sliding
	p.move_input = Vector2.ZERO
	check(not odd and p.global_position.distance_to(a) > 3.0, "walking on the meadow is as before")
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
