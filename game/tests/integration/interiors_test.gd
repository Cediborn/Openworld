extends SceneTree
## Things to use indoors (run: godot --headless --path game -s res://tests/integration/interiors_test.gd).
## Boots the real world and checks, in the Brickton Arms, Tilly's shop and the
## town hall: rooms get warm lamps plus window daylight that goes out at
## night; you can sit on a bench (and moving gets you up where you stood) and
## lie on a bed (on your back, on the mattress); bookshelves open a book you
## can read and take, and the next one offered is one you don't have; a barrel
## can be searched once and fills up again in the morning; ale heals.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 240000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game()
	var p: Player = world.player
	var st: GameState = world.state
	var ins: Interiors = world.expansion.interiors

	# --- The tavern: light, benches, beds, ale. ---
	var inn := ins.find("inn")
	var room := await _enter(p, ins, inn)
	check(room != null, "walking into the inn furnishes it")
	var warm: Array = room.get_meta("warm", [])
	var day: OmniLight3D = room.get_meta("day")
	check(warm.size() >= 2, "the big tavern room has several lamps (%d)" % warm.size())
	ins.set_night(0.0)
	check(day.light_energy > 1.0, "by day window light comes in (%.1f)" % day.light_energy)
	ins.set_night(1.0)
	check(day.light_energy < 0.01 and (warm[0] as OmniLight3D).light_energy > 2.0, "at night the daylight is gone and the lamps are brighter")

	var stood := p.global_position
	var bench := _find(room, "Sit down")
	check(bench != null, "the inn has somewhere to sit")
	bench.action.call(bench)
	await create_timer(0.8).timeout
	check(p.seat == bench and p.global_position.distance_to(bench.global_position) < 1.2, "using it sits you down on it")
	check(absf(angle_difference(p.body.global_rotation.y, bench.global_rotation.y)) < 0.05, "upright, facing the way the seat faces")
	await _frames(10)
	check(p.seat == bench, "you stay seated while you don't move")
	p.move_input = Vector2(0, -1)
	await _frames(3)
	p.move_input = Vector2.ZERO
	check(p.seat == null, "pushing the stick gets you up")
	await create_timer(0.8).timeout
	check(p.global_position.distance_to(stood) < 1.0, "back where you stood (%.2f m off)" % p.global_position.distance_to(stood))
	check(is_zero_approx(p.body.rotation.x) and p.body.position.length() < 0.01, "standing upright again")

	var bed := _find(room, "Lie down")
	check(bed != null, "the guest rooms have beds")
	bed.action.call(bed)
	await create_timer(1.9).timeout
	check(p.seat == bed and p.lying and (p.body.global_transform.basis.z).y > 0.95, "using a bed lays you on your back")
	var floor_y: float = room.global_position.y
	check(p.body.global_position.y - floor_y > 0.6, "on top of the mattress, not under it (%.2f m up)" % (p.body.global_position.y - floor_y))
	bed.action.call(bed)
	await create_timer(1.9).timeout
	check(p.seat == null and not p.lying, "using it again gets you up")

	p.health = 10.0
	var keg := _find(room, "Draw a mug of ale")
	check(keg != null, "the tavern kegs can be used")
	keg.action.call(keg)
	check(p.health > 10.0, "a mug of ale heals (%.0f)" % p.health)

	# --- The shop: barrels refill each morning. ---
	room = await _enter(p, ins, ins.find("shop"))
	var barrel := _find(room, "Search the barrel")
	check(barrel != null and _find(room, "Search the crate") != null, "the shop's barrels and crates can be searched")
	var notes: Array[String] = []
	st.notify.connect(func(t: String, _k: String) -> void: notes.append(t))
	barrel.action.call(barrel)
	notes.clear()
	barrel.action.call(barrel)
	check(notes.any(func(t: String) -> bool: return t.contains("Already searched")), "the same barrel can't be emptied twice")
	ins.set_night(1.0)
	ins.set_night(0.0)
	notes.clear()
	barrel.action.call(barrel)
	check(not notes.any(func(t: String) -> bool: return t.contains("Already searched")), "after the night it can be searched again")

	# --- The hall: books. ---
	room = await _enter(p, ins, ins.find("hall"))
	var shelf := _find(room, "Browse the books")
	check(shelf != null, "the town hall bookshelves can be browsed")
	var opened: Array[Dictionary] = []
	ins.open_text = func(c: Dictionary) -> void: opened.append(c)
	shelf.action.call(shelf)
	check(opened.size() == 1 and opened[0].lines.size() >= 2, "a book opens to read (%s)" % (opened[0].speaker if opened.size() else "none"))
	check(opened.size() == 1 and opened[0].get("choices", []) == ["Take the book", "Put it back"], "you can take it or put it back")
	var first: String = opened[0].speaker
	var id := ""
	for k in st.items_cfg:
		if st.items_cfg[k].get("name", "") == first:
			id = k
	opened[0].on_choice.call(0)
	check(id != "" and st.count(id) == 1, "taking it puts %s in your bag" % id)
	var other := true
	for i in 20:
		other = other and ins.browse_pick() != id
	check(other, "the shelf then offers books you don't have yet")
	print("RESULT: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)


## Walks in through building i's door and waits for the room to be furnished.
func _enter(p: Player, ins: Interiors, i: int) -> Node3D:
	p.stand_up()
	var at := ins.inside_point(i)
	p.global_position = at + Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	await _frames(70)
	return ins._built.get(i)


func _find(room: Node, label: String) -> Interactable:
	for n in room.get_tree().get_nodes_in_group("interactables"):
		if room.is_ancestor_of(n) and (n as Interactable).label == label and not n.has_meta("taken"):
			return n   # (a seat a villager is sitting on doesn't count)
	return null


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
