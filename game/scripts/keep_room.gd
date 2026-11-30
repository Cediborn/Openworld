class_name KeepRoom
extends RefCounted
## Your room in the Vermilion Keep's west wing, granted by the castellan after
## the siege (Fortress locks its door until flag "keep_room"). Room space:
## floor at y 0, the door at +z (onto the court).
##
## A bed of your own (lie down, sleep to morning or evening: Furniture.bed
## "own"), a storage chest (the same store as your house chests), a wardrobe
## (change outfits), a weapon rack and armour stand showing your gear (pick
## what to carry and wear), a desk with a chair, letters and your quest
## papers, and a window looking out over the keep.

## Fills `root` (size from its "size" meta). ins: Interiors (bed, storage, text).
static func furnish(root: Node3D, ins: Interiors, w_node: Node) -> void:
	var size: Vector2 = root.get_meta("size", Vector2(8.0, 8.0))
	var w := size.x
	var d := size.y
	var back := -d * 0.5
	var oak := Structures.wood(Color(0.5, 0.33, 0.2))
	var dark := Structures.wood(Color(0.3, 0.18, 0.11))
	var red := Structures.plain(Color(0.6, 0.1, 0.07), 0.8)
	var gold := Structures.plain(Color(0.85, 0.65, 0.25), 0.35, 0.7)
	var state: GameState = ins.state
	# Bed against the back wall, a chest at its foot.
	Furniture.bed(root, Vector3(-w * 0.5 + 1.1, 0, back + 1.2), 0.0, Color(0.6, 0.12, 0.08), oak, 1.15, "own")
	var chest := Vector3(-w * 0.5 + 1.1, 0, back + 2.65)
	Furniture.chest(root, chest, 0.0, dark)
	root.add_child(_use("Store materials in the chest", chest + Vector3(-0.75, 0, 0.1), func() -> void: ins._stash(true)))
	root.add_child(_use("Take stored materials", chest + Vector3(0.75, 0, 0.1), func() -> void: ins._stash(false)))
	Furniture.rug(root, Vector3(0.3, 0, 0.2), Vector2(3.0, 2.0), Color(0.55, 0.12, 0.1))
	# Wardrobe in the back corner.
	var wr := Vector3(w * 0.5 - 0.35, 0, back + 0.75)
	Structures.box(root, Vector3(0.6, 2.1, 1.3), wr + Vector3(0, 1.05, 0), dark, Vector3.ZERO, true)
	for sz in [-1.0, 1.0]:
		Structures.box(root, Vector3(0.02, 1.8, 0.6), wr + Vector3(-0.31, 1.05, sz * 0.32), oak)
		Structures.sphere(root, 0.03, wr + Vector3(-0.33, 1.1, sz * 0.06), gold)
	root.add_child(_use("Open the wardrobe", wr + Vector3(-0.85, 0, 0), func() -> void:
		if ins.open_text.is_valid():
			ins.open_text.call(wardrobe(state))))
	# Weapon rack on the side wall, the armour stand by it.
	var rack := Vector3(w * 0.5 - 0.1, 0, back + 2.55)
	Structures.box(root, Vector3(0.12, 1.4, 1.6), rack + Vector3(0, 1.5, 0), dark)
	var weapons := _rack_items(state, "weapon")
	for k in mini(weapons.size(), 3):
		Structures.box(root, Vector3(0.05, 0.05, 1.0), rack + Vector3(-0.12, 1.15 + k * 0.35, 0), Structures.plain(Color(0.75, 0.76, 0.8), 0.3, 0.8))
		Structures.box(root, Vector3(0.06, 0.06, 0.25), rack + Vector3(-0.12, 1.15 + k * 0.35, 0.62), dark)
	var stand := Vector3(w * 0.5 - 0.6, 0, d * 0.5 - 0.7)
	Structures.cyl(root, 0.04, 0.04, 1.3, stand + Vector3(0, 0.65, 0), dark)
	Structures.box(root, Vector3(0.5, 0.6, 0.28), stand + Vector3(0, 1.45, 0), red)
	Structures.box(root, Vector3(0.62, 0.08, 0.3), stand + Vector3(0, 1.75, 0), gold)
	Structures.cyl(root, 0.25, 0.3, 0.06, stand + Vector3(0, 0.03, 0), dark)
	root.add_child(_use("Look over your weapons and armour", rack + Vector3(-0.95, 0, 0.3), func() -> void:
		if ins.open_text.is_valid():
			ins.open_text.call(armoury(state))))
	# Desk against the other wall under the window, a chair, letters.
	var desk := Vector3(-w * 0.5 + 0.45, 0, d * 0.5 - 1.1)
	Structures.box(root, Vector3(0.7, 0.08, 1.4), desk + Vector3(0, 0.76, 0), oak, Vector3.ZERO, true)
	for sz in [-0.6, 0.6]:
		Structures.box(root, Vector3(0.6, 0.74, 0.08), desk + Vector3(0, 0.37, sz), oak)
	Structures.box(root, Vector3(0.24, 0.01, 0.32), desk + Vector3(0.05, 0.805, -0.25), Structures.plain(Color(0.92, 0.88, 0.76)), Vector3(0, 0.2, 0))
	Structures.box(root, Vector3(0.2, 0.01, 0.28), desk + Vector3(-0.05, 0.81, 0.15), Structures.plain(Color(0.88, 0.84, 0.7)), Vector3(0, -0.15, 0))
	Structures.cyl(root, 0.03, 0.04, 0.1, desk + Vector3(-0.15, 0.85, 0.5), dark)
	Furniture.chair(root, desk + Vector3(0.75, 0, 0), -PI * 0.5, oak, 0.7)
	root.add_child(_use("Read the letters on the desk", desk + Vector3(0.9, 0, -0.85), func() -> void:
		if ins.open_text.is_valid():
			ins.open_text.call(letters(state, w_node))))
	# The window above the desk, with a red lattice and a sill.
	var win := Vector3(-w * 0.5 + 0.04, 0, d * 0.5 - 1.1)
	Structures.box(root, Vector3(0.04, 1.2, 1.5), win + Vector3(0, 1.85, 0), Structures.glow_mat(Color(0.75, 0.82, 0.95), 0.6))
	for k in 4:
		Structures.box(root, Vector3(0.06, 1.2, 0.05), win + Vector3(0.03, 1.85, -0.56 + k * 0.37), red)
	Structures.box(root, Vector3(0.06, 0.05, 1.5), win + Vector3(0.03, 1.85, 0), red)
	root.add_child(_use("Look out of the window", win + Vector3(1.4, 0, 0.9), func() -> void: window_view(root, w_node)))
	Furniture.candles(root, Vector3(w * 0.5 - 0.4, 0, d * 0.5 - 1.5), 3)
	Furniture.banner(root, Vector3(0, 2.4, back + 0.07), Color(0.62, 0.1, 0.07))
	var sign := Structures.label(root, "Quarters of the Keep's friend", Vector3(0, 3.2, back + 0.08), 26, Color(0.95, 0.85, 0.55))
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED


static func _use(label: String, pos: Vector3, act: Callable) -> Interactable:
	var it := Interactable.new(label, 1.5, func(_n: Interactable) -> void: act.call())
	it.position = pos
	return it


static func _rack_items(state: GameState, kind: String) -> Array:
	var out := []
	if state == null:
		return out
	for id in state.items_cfg:
		if str(state.items_cfg[id].get("kind", "")) == kind and (state.count(id) > 0 or id == "iron_sword"):
			out.append(id)
	return out


## Change clothes: every outfit you own.
static func wardrobe(state: GameState) -> Dictionary:
	var ids := (state.items_cfg.keys() as Array).filter(func(id: String) -> bool:
		return str(state.items_cfg[id].get("kind", "")) == "outfit" and (state.count(id) > 0 or id in GameState.OUTFITS))
	var names := ids.map(func(id: String) -> String: return state.item_name(id) + ("  (wearing)" if state.outfit == id else ""))
	return {"speaker": "Wardrobe", "lines": ["Your clothes hang here, brushed and folded."], "choices": names + ["Close it"],
		"on_choice": func(i: int) -> Dictionary:
			if i < ids.size():
				state.equip(ids[i])
				return {"lines": ["You change into the %s." % state.item_name(ids[i])]}
			return {}}


## Your weapons and armour on display: take one down to use.
static func armoury(state: GameState) -> Dictionary:
	var ids := _rack_items(state, "weapon") + _rack_items(state, "armor")
	var names := ids.map(func(id: String) -> String:
		var it := state.item(id)
		var on: bool = state.weapon == id or state.armor == id
		return "%s%s: %s" % [it.name, "  (in use)" if on else "", str(it.get("desc", "")).get_slice(".", 0)])
	return {"speaker": "Weapon rack", "lines": ["Your blades on the rack, your armour on the stand."], "choices": names + ["Leave them"],
		"on_choice": func(i: int) -> Dictionary:
			if i < ids.size():
				state.equip(ids[i])
				return {"lines": ["You take down the %s." % state.item_name(ids[i])]}
			return {}}


## Letters from the keep, and your notes on what's still to do.
static func letters(state: GameState, w_node: Node) -> Dictionary:
	var pages := ["From Lord Castellan Yeun: 'These rooms are yours by right of the night you held our gate. The kitchen will feed you, the quartermaster will trade with you as with one of our own, and the Pit will no doubt find you.'",
		"From Captain Ilsa Rhen: 'Patrols report the shore quiet for the first time in weeks. Whatever drove them here is still out there. When you are rested, find me. And thank you.'"]
	var qs: Quests = w_node.quests if w_node else null
	if qs:
		for id in qs.active_ids():
			var step := qs.current_step(id)
			pages.append("Your notes, %s: %s." % [qs.defs[id].title, qs.step_text(step)])
	if pages.size() == 2:
		pages.append("Your notes: nothing pressing. Elder Tobin in Brickton may still have work for you.")
	return {"speaker": "Letters", "lines": pages}


## Looks out over the keep from the window for a few seconds (any input ends it).
static func window_view(room: Node3D, w_node: Node) -> void:
	var p: Player = w_node.player
	var cam := Camera3D.new()
	room.add_child(cam)
	var fort: Node3D = room.get_parent()
	cam.global_position = room.to_global(Vector3(-6.0, 3.2, 1.0))
	cam.look_at(fort.to_global(Vector3(0.0, 4.0, -20.0)), Vector3.UP)
	cam.fov = 60.0
	cam.current = true
	p.in_conversation = true
	var t := 0.0
	while t < 5.0 and is_instance_valid(cam):
		await room.get_tree().process_frame
		t += room.get_process_delta_time()
		cam.rotate_y(room.get_process_delta_time() * 0.04)
		if t > 0.6 and (p.move_input.length() > 0.3 or Input.is_anything_pressed()):
			break
	p.in_conversation = false
	if is_instance_valid(cam):
		cam.queue_free()
	p.camera.current = true
