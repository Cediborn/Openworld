extends SceneTree
## Up on to the Bearer while it walks (run: godot --headless --path game -s res://tests/integration/bearer_ride_test.gd).
## From the ground and out of the saddle you take hold of a chain, climb it and pull yourself up on to the steps; standing
## still up there you go where it goes; the porch, the room, the stairs and the terrace can be walked; the king's seat
## shakes you off and you live; the driver's seat makes it kneel, and it gets up again when you have gone.

var world: Node
var p: Player
var b: Bearer
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## Where you are on its back.
func here() -> Vector3:
	return b.back.global_transform.affine_inverse() * p.global_position


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


## Walks to a place on its back, wherever that is by now.
func walk_to(to: Vector3, secs := 14.0, near := 0.2) -> bool:
	for i in int(secs * 60.0):
		var d := (b.back.global_transform * to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < near:
			p.move_input = Vector2.ZERO
			return true
		p.yaw = atan2(-d.x, -d.z)
		p.move_input = Vector2(0, -minf(1.0, 0.35 + d.length() * 0.3))
		while world.story.in_dialogue():
			world.story._finish({})
		await physics_frame
	p.move_input = Vector2.ZERO
	print("  (stuck at %s on its back, short of %s)" % [here(), to])
	return false


func route(pts: Array) -> bool:
	for q: Vector3 in pts:
		if not await walk_to(q):
			return false
	return true


func grip(i: int) -> Interactable:
	return b._grips[i]


## Beside the foot of chain i, on the ground.
func beside(i: int, off := 1.4) -> Vector3:
	var at := grip(i).global_position
	var out := (at - b.global_position) * Vector3(1, 0, 1)
	out = out.normalized() * off
	at += out
	at.y = world.data.height(at.x, at.z) + 0.1
	return at


func up_the_chain() -> bool:
	p.move_input = Vector2(0, -1)
	for i in 60 * 14:
		await physics_frame
		if not p.climbing:
			break
	p.move_input = Vector2.ZERO
	return not p.climbing and here().y > 7.5


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game("Bearer test")
	for i in 10:
		await process_frame
	p = world.player
	p.max_health = 1000.0
	p.health = 1000.0
	world.expansion.encounters.set_process(false)
	world.expansion.director.set_process(false)
	b = world.expansion.bearer
	check(b != null, "the Bearer is in the world")
	p.respawn(b.global_position + Vector3(12, 1.5, 0))
	await ticks(90)

	# ---- From the ground, on both sides ----
	for i in [2, 0, 3]:
		p.respawn(beside(i))
		await ticks(20)
		check(grip(i).enabled and p.global_position.distance_to(grip(i).global_position) < grip(i).radius, "the chain is in reach (%.1f m)" % p.global_position.distance_to(grip(i).global_position))
		grip(i).use()
		await ticks(30)
		check(p.climbing and p.global_position.y - world.data.height(p.global_position.x, p.global_position.z) > 0.3, "you hang on it")
		await ticks(30)
		var hung := here()
		var from := p.global_position
		await ticks(120)
		check(here().distance_to(hung) < 1.8 and p.global_position.distance_to(from) > 1.0, "and go along with it (%.1f m, swinging %.2f m)" % [p.global_position.distance_to(from), here().distance_to(hung)])
		check(await up_the_chain(), "up the chain and on to the steps %s, stamina %.0f" % [here(), p.stamina_climb])
		var was := here()
		var far := p.global_position
		await ticks(360)
		check(here().distance_to(was) < 0.12 and p.global_position.distance_to(far) > 4.0, "standing still for six seconds you are carried %.1f m and slip %.2f m" % [p.global_position.distance_to(far), here().distance_to(was)])

	# ---- Through the palace ----
	var s := signf(here().x)
	p.respawn(b.back.global_transform * Vector3(s * b._steps, 8.3, 2.2))
	await ticks(30)
	check(await route([Vector3(s * b._steps, 0, 0.5), Vector3(s * b._steps, 0, -2.4), Vector3(s * 2.8, 0, -3.25)]), "all the way up the steps to the porch %s" % here())
	check(absf(here().y - 11.55) < 0.25, "on the porch (%.2f)" % here().y)
	check(await route([Vector3(0, 0, -3.4), Vector3(0, 0, -2.3), Vector3(0, 0, -0.6)]) and absf(here().y - 12.25) < 0.25, "through the door into the room (%.2f)" % here().y)
	var up_there := await route([Vector3(-1.6, 0, 0.0), Vector3(-1.6, 0, 1.66), Vector3(1.68, 0, 1.66), Vector3(2.35, 0, 1.2), Vector3(2.35, 0, 0.5)])
	check(up_there and absf(here().y - 15.1) < 0.25, "up the stairs on to the terrace %s" % here())
	check(await route([Vector3(2.35, 0, -1.7), Vector3(1.25, 0, -1.72), Vector3(0, 0, -1.0)]), "round to the front of the throne %s" % here())

	# ---- The king's seat ----
	var seats := []
	b.sat.connect(func(n: String) -> void: seats.append(n))
	var life := p.health
	b._sit("king")
	await ticks(70)
	check(p.seat == b._seats.king and "king" in seats, "you sit where the king sat")
	check(p.body.global_position.distance_to(b.back.global_transform * b.spots.king) < 1.0, "and stay in it while it walks")
	await ticks(240)
	check(p.seat == null and p.global_position.y < b.global_position.y + 3.0, "it shakes you off: you are %.1f m from it, on the ground" % ((p.global_position - b.global_position) * Vector3(1, 0, 1)).length())
	check(not p.dead and p.health > life * 0.5, "and you live (%.0f of %.0f)" % [p.health, life])

	# ---- Out of the saddle ----
	var horse: Horse = world.stable.horses.values()[0] if world.stable.horses is Dictionary else world.stable.horses[0]
	horse.global_position = beside(2, 1.3)
	p.respawn(horse.global_position + Vector3(0, 0.5, 0))
	p.mount(horse)
	await ticks(5)
	check(p.horse != null, "on a horse beside it")
	grip(2).use()
	await ticks(20)
	check(p.horse == null and p.climbing, "from the saddle on to the chain")
	check(await up_the_chain(), "and up %s" % here())

	# ---- Letting go ----
	p.respawn(beside(3))
	await ticks(10)
	grip(3).use()
	await ticks(40)
	p.dodge_pressed = true
	await ticks(60)
	check(not p.climbing and p.is_on_floor(), "roll lets go")

	# ---- The driver's seat ----
	p.respawn(b.spot("porch") + Vector3(0, 0.3, 0))
	await ticks(30)
	check(await walk_to(Vector3(0, 0, -4.3)), "over the edge of the porch on to its neck %s" % here())
	b._sit("driver")
	await ticks(60)
	check(p.seat == b._seats.driver, "in the driver's seat")
	var high := b.spot("porch").y
	for i in 60 * 14:                 # (it stops, puts its feet down, and then it goes down)
		await physics_frame
		if b._low == 1.0:
			break
	check(b._low == 1.0 and b.speed == 0.0, "it has stopped and gone down on its knees")
	check(high - b.spot("porch").y > 1.5, "%.2f m lower" % (high - b.spot("porch").y))
	check(p.seat == b._seats.driver and p.body.global_position.distance_to(b._seats.driver.global_position) < 0.8, "with you on it")
	p.stand_up()
	await ticks(30)
	check(p.is_on_floor() and here().y > 10.5, "you get up and stand on its neck %s" % here())
	b.rest_after = 1.0
	await ticks(60 * 7)
	check(b._low == 0.0 and b.speed > 1.0, "left alone it gets up and walks on")
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
