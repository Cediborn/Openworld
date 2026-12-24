class_name Interiors
extends Node3D
## Furnishes Brickton's walk-in houses and works their doors. Each building
## gets a room that fits what it is: homes (bed, table, hearth, chests),
## Tilly's shop (counter, shelves of goods), the Brickton Arms tavern (bar,
## kegs, tables, guest rooms), Bram's smithy (forge, anvil, tools), the
## carpenter's and tanner's workshops and the town hall. Layout details vary
## per house (seeded). Furniture and the room light are built only while you
## are near (and freed when you leave) so phones keep their memory and only a
## few lights are ever on. Doors: walk up and use the prompt to open or close.
## Rooms are lit by warm lamps spread over the floor plan plus cool daylight
## from the windows by day, so faces read clearly. Things to use: sit on
## chairs, benches and pews, lie on beds, browse bookshelves (read a book,
## take it), search barrels, crates, jars and pots (once each, refilled every
## morning), draw ale from tavern kegs. Tuning: game_config.json "interiors".

const NEAR := 28.0
const FAR := 45.0
const WARM := Color(1.0, 0.78, 0.55)

var data: WorldData
var village: Village
var player: Node3D
## Plays a sound effect (name, dB), wired by the world.
var play_sfx: Callable = Callable()
## Called as on_rest.call(hour) when the player sleeps in their own bed until
## that hour (see Expansion.sleep); awaited.
var on_rest: Callable = Callable()
## Inventory, for the storage chests in your house (set by Expansion).
var state: GameState
## Opens a dialogue box ({"speaker", "lines", "choices", "on_choice"}); set by Expansion.
var open_text: Callable = Callable()
var cfg := {}
## kind per building index ("house", "inn", "shop", "hall", "workshop", "smithy").
var kinds: Array[String] = []
var _built := {}          # building index -> interior root
var _check := 0.0
var _night := 0.0


func setup(world_data: WorldData, v: Village, p: Node3D) -> void:
	data = world_data
	village = v
	player = p
	# Bram works at the anvil in the street; the house behind him is his smithy.
	var smith_at := Vector2(-255, -6)
	var smithy := -1
	var best := INF
	for i in village.buildings.size():
		var h: Dictionary = village.buildings[i].h
		kinds.append(str(h.get("kind", "house")))
		var dd := Vector2(h.x, h.z).distance_to(smith_at)
		if kinds[i] == "house" and dd < best:
			best = dd
			smithy = i
	if smithy >= 0:
		kinds[smithy] = "smithy"
		village.buildings[smithy].h["name"] = "Bram's Smithy"
	for i in village.buildings.size():
		_add_door_prompt(i)
	Furniture.handler = use


func set_night(amount: float) -> void:
	# Dawn: barrels, crates and jars fill up again.
	if _night > 0.5 and amount <= 0.5 and state:
		state.flags.erase("searched")
	_night = amount
	for i in _built:
		_light_levels(_built[i])


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or player == null:
		return
	_check = 0.5
	for i in village.buildings.size():
		var root: Node3D = village.buildings[i].root
		var d := root.global_position.distance_to(player.global_position)
		if d < NEAR and not _built.has(i):
			_built[i] = furnish(i)
		elif d > FAR and _built.has(i):
			_built[i].queue_free()
			_built.erase(i)
		if _built.has(i):
			_built[i].visible = seen_into(i)


## Is there anything to be seen of its inside? The windows are dark glass: only through an open
## door, or when you are in there (or at the stair behind the house).
func seen_into(i: int) -> bool:
	var b: Dictionary = village.buildings[i]
	if b.get("open", false) or Time.get_ticks_msec() < int(b.get("shut_at", 0)):
		return true
	var at := (b.root as Node3D).to_local(player.global_position)
	return absf(at.x) < float(b.w) * 0.5 + 3.5 and absf(at.z) < float(b.d) * 0.5 + 3.5


# ---------- Doors ----------

func _add_door_prompt(i: int) -> void:
	var b: Dictionary = village.buildings[i]
	var it := Interactable.new("Open the door", 2.4)
	b.root.add_child(it)
	it.position = b.door_local + Vector3(0, 0, 0.5)
	it.action = func(_n: Interactable) -> void: toggle_door(i)
	b["prompt"] = it


## Opens or closes building i's door (swings into the room). Returns true when now open.
func toggle_door(i: int, quiet := false) -> bool:
	var b: Dictionary = village.buildings[i]
	var hinge: Node3D = b.door
	var open := not bool(b.get("open", false))
	b["open"] = open
	b["shut_at"] = 0 if open else Time.get_ticks_msec() + 800      # (until it has swung to)
	if open and _built.has(i):
		_built[i].visible = true
	var tw := create_tween()
	tw.tween_property(hinge, "rotation:y", deg_to_rad(100.0) if open else 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	(b.prompt as Interactable).label = "Close the door" if open else "Open the door"
	if play_sfx.is_valid() and not quiet:
		play_sfx.call("door", -8.0)
	return open


## Building index of each townsfolk door (Villager.doors order).
var villager_doors: Array[int] = []


## Villager.door_use: townsperson door di opened or shut.
func villager_door(di: int, open: bool) -> void:
	if di >= 0 and di < villager_doors.size():
		set_door(villager_doors[di], open)


func _exit_tree() -> void:
	if Villager.door_use.is_valid() and Villager.door_use.get_object() == self:
		Villager.door_use = Callable()


## Opens or shuts building i's door if it isn't already (townsfolk coming and going).
func set_door(i: int, open: bool) -> void:
	var b: Dictionary = village.buildings[i]
	if b.get("open", false) != open:
		toggle_door(i, player == null or (b.root as Node3D).global_position.distance_to(player.global_position) > 18.0)


## World point just inside building i's door (floor level).
func inside_point(i: int) -> Vector3:
	var b: Dictionary = village.buildings[i]
	return b.root.to_global(b.door_local + Vector3(0, 0.05, -1.4))


## Index of the building whose name (or kind) matches, or -1.
func find(name_or_kind: String) -> int:
	for i in village.buildings.size():
		if str(village.buildings[i].h.get("name", "")) == name_or_kind or kinds[i] == name_or_kind:
			return i
	return -1


# ---------- Furnishing ----------

## Builds the furniture and light inside building i. Returns its root.
func furnish(i: int) -> Node3D:
	var b: Dictionary = village.buildings[i]
	var root := Node3D.new()
	root.name = "Interior"
	b.root.add_child(root)
	root.position.y = Village.FLOOR_Y
	var w: float = b.w - Village.WALL * 2.0
	var d: float = b.d - Village.WALL * 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(b.h.x) + str(b.h.z))
	var door_x: float = b.door_local.x
	match kinds[i]:
		"inn":
			_tavern(root, w, d, door_x, rng)
		"shop":
			_shop(root, w, d, door_x, rng)
		"smithy":
			_smithy(root, w, d, door_x, rng)
		"workshop":
			_workshop(root, w, d, door_x, rng, str(b.h.get("name", "")))
		"hall":
			_hall(root, w, d, door_x, rng)
		"player_house":
			_player_house(root, w, d, door_x, rng)
		_:
			_home(root, w, d, door_x, rng)
	_light_room(root, w, d)
	if int(b.floors) > 1:
		_upstairs(root, w, d, rng, kinds[i])
	return root


## The upper floor of a two-storey building (reached by the back stair, see
## Village._back_stair): bedrooms over homes and the inn, an archive over the
## hall, the owner's room and stores over shops and workshops. The doorway is
## at the back-left corner, so that corner stays clear. Lit by one lamp.
func _upstairs(root: Node3D, w: float, d: float, rng: RandomNumberGenerator, kind: String) -> void:
	var up := Node3D.new()
	up.name = "Upstairs"
	up.position.y = Village.UPPER_Y - Village.FLOOR_Y
	root.add_child(up)
	var back := -d * 0.5
	var front := d * 0.5
	var quilt: Color = [Color(0.5, 0.22, 0.2), Color(0.25, 0.34, 0.55), Color(0.35, 0.45, 0.28), Color(0.6, 0.48, 0.3)][rng.randi() % 4]
	match kind:
		"inn":
			for k in 3:
				Furniture.bed(up, Vector3(w * 0.5 - 1.1, 0, back + 1.2 + k * 2.3), 0.0 if k == 0 else -PI * 0.5, quilt if k % 2 == 0 else quilt.darkened(0.25), _wood(), 0.9)
			Furniture.bed(up, Vector3(-w * 0.1, 0, front - 1.2), PI, quilt.lightened(0.1), _wood(), 0.9)
			Furniture.chest(up, Vector3(-w * 0.5 + 0.6, 0, front - 1.0), PI * 0.5, _wood(Color(0.45, 0.3, 0.2)))
			Structures.label(up, "Guest rooms", Vector3(0, 2.3, back + 0.05), 28)
		"hall":
			for x in [-w * 0.15, w * 0.15, w * 0.4]:
				Furniture.shelf(up, Vector3(x, 0, front - 0.3), PI, _wood(), rng, "books")
			Furniture.table(up, Vector3(w * 0.1, 0, 0), 0.0, _wood(Color(0.42, 0.28, 0.18)), 2)
			Furniture.chest(up, Vector3(w * 0.5 - 0.6, 0, back + 0.8), -PI * 0.5, _wood(Color(0.45, 0.3, 0.2)))
		"shop", "smithy", "workshop":
			Furniture.bed(up, Vector3(w * 0.5 - 1.1, 0, back + 1.2), 0.0, quilt, _wood())
			for k in 3:
				_crate(up, Vector3(-w * 0.5 + 0.7, 0, front - 0.8 - k * 0.9), rng.randf())
			_barrel(up, Vector3(w * 0.5 - 0.6, 0, front - 0.7))
			Furniture.chest(up, Vector3(w * 0.1, 0, front - 0.6), PI, _wood(Color(0.45, 0.3, 0.2)))
		_:
			Furniture.bed(up, Vector3(w * 0.5 - 1.1, 0, back + 1.2), 0.0, quilt, _wood())
			if w > 8.0:
				Furniture.bed(up, Vector3(w * 0.5 - 1.1, 0, front - 1.2), PI, quilt.darkened(0.2), _wood(), 0.8)
			Furniture.chest(up, Vector3(-w * 0.5 + 0.6, 0, front - 1.0), PI * 0.5, _wood(Color(0.45, 0.3, 0.2)))
			Furniture.shelf(up, Vector3(-w * 0.5 + 0.3, 0, d * 0.05), PI * 0.5, _wood(), rng, ["cloth", "books"][rng.randi() % 2])
			Furniture.candles(up, Vector3(w * 0.5 - 2.3, 0, back + 0.4), 1)
	Furniture.rug(up, Vector3(w * 0.05, 0, d * 0.05), Vector2(2.2, 1.5), quilt.lightened(0.15))
	var warm: Array = root.get_meta("warm", [])
	warm.append(_omni(up, Vector3(0, 2.0, 0), maxf(w, d) * 0.95, WARM))
	root.set_meta("warm", warm)
	_light_levels(root)


# Material shortcuts (cached by Structures/village).
func _wood(tint := Color(0.55, 0.4, 0.28)) -> Material:
	return village._tex_mat("weathered_brown_planks", tint, 0.9)


func _cloth(c: Color) -> Material:
	return Structures.plain(c, 0.95)


## Barrels and crates you can search.
func _barrel(root: Node3D, pos: Vector3) -> void:
	Structures.barrel(root, pos)
	Furniture.usable(root, pos, 0.0, "Search the barrel", "barrel", 1.2)


func _crate(root: Node3D, pos: Vector3, yaw: float) -> void:
	Structures.crate(root, pos, yaw, 0.7)
	Furniture.usable(root, pos, 0.0, "Search the crate", "crate", 1.2)


func _home(root: Node3D, w: float, d: float, door_x: float, rng: RandomNumberGenerator) -> void:
	var back := -d * 0.5
	var quilt: Color = [Color(0.55, 0.2, 0.18), Color(0.25, 0.35, 0.55), Color(0.35, 0.45, 0.28), Color(0.6, 0.5, 0.3)][rng.randi() % 4]
	Furniture.fireplace(root, Vector3(-w * 0.2, 0, back + 0.45), 0.0, village)
	Furniture.bed(root, Vector3(w * 0.5 - 1.1, 0, back + 1.2), 0.0, quilt, _wood())
	if w > 8.0 and rng.randf() < 0.6:
		Furniture.bed(root, Vector3(w * 0.5 - 1.1, 0, back + 3.4), 0.0, quilt.darkened(0.2), _wood(), 0.8)
	Furniture.table(root, Vector3(-w * 0.15, 0, d * 0.05), rng.randf_range(-0.2, 0.2), _wood(), rng.randi_range(2, 4))
	Furniture.chest(root, Vector3(w * 0.5 - 0.6, 0, d * 0.5 - 1.6), -PI * 0.5, _wood(Color(0.45, 0.3, 0.2)))
	Furniture.shelf(root, Vector3(-w * 0.5 + 0.3, 0, -d * 0.1), PI * 0.5, _wood(), rng, ["jars", "pots"][rng.randi() % 2])
	Furniture.rug(root, Vector3(0, 0, d * 0.05), Vector2(2.4, 1.6), quilt.lightened(0.15))
	if rng.randf() < 0.5:
		_barrel(root, Vector3(-w * 0.5 + 0.6, 0, d * 0.5 - 0.8))


func _tavern(root: Node3D, w: float, d: float, door_x: float, rng: RandomNumberGenerator) -> void:
	var back := -d * 0.5
	# Guest rooms behind a timber partition across the back third.
	var part_z := back + d * 0.36
	var timber := _wood(Color(0.42, 0.3, 0.2))
	for seg in [[-w * 0.5, -w * 0.12], [-w * 0.12 + 1.1, w * 0.18], [w * 0.18 + 1.1, w * 0.5]]:
		var len: float = seg[1] - seg[0]
		Structures.box(root, Vector3(len, 2.6, 0.12), Vector3(seg[0] + len * 0.5, 1.3, part_z), timber, Vector3.ZERO, true)
	Structures.box(root, Vector3(0.12, 2.6, part_z - back), Vector3(w * 0.03, 1.3, (part_z + back) * 0.5), timber, Vector3.ZERO, true)
	Furniture.bed(root, Vector3(-w * 0.5 + 1.0, 0, back + 1.0), PI * 0.5, Color(0.5, 0.22, 0.2), _wood())
	Furniture.bed(root, Vector3(w * 0.5 - 1.0, 0, back + 1.0), -PI * 0.5, Color(0.25, 0.32, 0.5), _wood())
	Structures.label(root, "Rooms", Vector3(-w * 0.12 + 0.55, 2.45, part_z + 0.08), 28)
	# The bar along the right wall, kegs and bottles behind it.
	Furniture.bar(root, Vector3(w * 0.5 - 1.4, 0, part_z + 2.2), PI * 0.5, 3.6, _wood(Color(0.4, 0.26, 0.16)))
	for k in 3:
		Furniture.keg(root, Vector3(w * 0.5 - 0.45, 0, part_z + 0.8 + k * 1.1))
	Furniture.shelf(root, Vector3(w * 0.5 - 0.25, 0, part_z + 3.8), -PI * 0.5, timber, rng, "bottles")
	Furniture.fireplace(root, Vector3(-w * 0.5 + 0.45, 0, part_z + 2.0), PI * 0.5, village)
	# Tables for the patrons.
	for t in [Vector3(-w * 0.18, 0, part_z + 2.0), Vector3(-w * 0.2, 0, d * 0.5 - 1.6), Vector3(w * 0.1, 0, d * 0.5 - 2.0)]:
		Furniture.table(root, t, rng.randf_range(-0.3, 0.3), _wood(), 4, true)
	Furniture.banner(root, Vector3(0, 2.2, back + 0.05), Color(0.55, 0.15, 0.12))


func _shop(root: Node3D, w: float, d: float, door_x: float, rng: RandomNumberGenerator) -> void:
	var back := -d * 0.5
	Furniture.counter(root, Vector3(0, 0, back + 1.6), 0.0, w * 0.55, _wood(Color(0.5, 0.34, 0.22)))
	for x in [-w * 0.3, 0.0, w * 0.3]:
		Furniture.shelf(root, Vector3(x, 0, back + 0.25), 0.0, _wood(), rng, ["jars", "cloth", "goods"][rng.randi() % 3])
	Furniture.shelf(root, Vector3(-w * 0.5 + 0.25, 0, d * 0.1), PI * 0.5, _wood(), rng, "goods")
	Furniture.shelf(root, Vector3(w * 0.5 - 0.25, 0, d * 0.1), -PI * 0.5, _wood(), rng, "cloth")
	for c in 3:
		_crate(root, Vector3(w * 0.5 - 0.7, 0, d * 0.5 - 0.9 - c * 0.9), rng.randf())
	_barrel(root, Vector3(-w * 0.5 + 0.6, 0, d * 0.5 - 0.8))
	_barrel(root, Vector3(-w * 0.5 + 1.3, 0, d * 0.5 - 0.7))


func _smithy(root: Node3D, w: float, d: float, door_x: float, rng: RandomNumberGenerator) -> void:
	var back := -d * 0.5
	Furniture.forge(root, Vector3(-w * 0.15, 0, back + 0.9), village)
	Furniture.anvil(root, Vector3(-w * 0.15, 0, back + 2.6))
	Furniture.workbench(root, Vector3(w * 0.5 - 0.6, 0, -d * 0.05), -PI * 0.5, _wood())
	Furniture.tool_rack(root, Vector3(w * 0.25, 1.5, back + 0.08))
	_barrel(root, Vector3(-w * 0.5 + 0.6, 0, back + 2.8))   # quench barrel
	Furniture.chest(root, Vector3(w * 0.5 - 0.6, 0, d * 0.5 - 1.0), -PI * 0.5, _wood(Color(0.35, 0.25, 0.18)))
	for c in 2:
		_crate(root, Vector3(-w * 0.5 + 0.6, 0, d * 0.5 - 0.8 - c * 0.85), rng.randf())


func _workshop(root: Node3D, w: float, d: float, door_x: float, rng: RandomNumberGenerator, name: String) -> void:
	var back := -d * 0.5
	Furniture.workbench(root, Vector3(0, 0, back + 0.6), 0.0, _wood())
	Furniture.tool_rack(root, Vector3(-w * 0.3, 1.5, back + 0.08))
	if name == "Tannery":
		for x in [-w * 0.3, w * 0.25]:
			Furniture.hide_rack(root, Vector3(x, 0, d * 0.1), rng.randf_range(-0.3, 0.3))
		Furniture.vat(root, Vector3(w * 0.5 - 0.9, 0, d * 0.5 - 1.0))
	else:
		for k in 4:
			Structures.box(root, Vector3(2.6, 0.08, 0.3), Vector3(-w * 0.5 + 1.6, 0.06 + k * 0.09, d * 0.3 - k * 0.05), _wood(Color(0.7, 0.55, 0.38)))
		Furniture.workbench(root, Vector3(w * 0.5 - 0.6, 0, 0), -PI * 0.5, _wood())
	_barrel(root, Vector3(w * 0.5 - 0.6, 0, back + 0.6))


func _hall(root: Node3D, w: float, d: float, door_x: float, rng: RandomNumberGenerator) -> void:
	var back := -d * 0.5
	Furniture.table(root, Vector3(0, 0, 0), PI * 0.5, _wood(Color(0.42, 0.28, 0.18)), 6, false, 1.7)
	Furniture.shelf(root, Vector3(-w * 0.5 + 0.25, 0, -d * 0.15), PI * 0.5, _wood(), rng, "books")
	Furniture.shelf(root, Vector3(-w * 0.5 + 0.25, 0, d * 0.2), PI * 0.5, _wood(), rng, "books")
	Furniture.chair(root, Vector3(0, 0, back + 0.9), 0.0, _wood(Color(0.35, 0.2, 0.12)), 1.4)
	for x in [-w * 0.3, w * 0.3]:
		Furniture.banner(root, Vector3(x, 2.1, back + 0.05), Color(0.2, 0.3, 0.55))
	Furniture.fireplace(root, Vector3(w * 0.5 - 0.45, 0, 0), -PI * 0.5, village)


## Your house: a living room at the front (hearth, table, cupboards, a
## bookshelf and a rug) and a bedroom behind a partition, with the bed you
## can sleep in, a wardrobe chest and a wash stand.
func _player_house(root: Node3D, w: float, d: float, door_x: float, rng: RandomNumberGenerator) -> void:
	var back := -d * 0.5
	var part_z := back + d * 0.42
	var oak := _wood(Color(0.62, 0.46, 0.32))
	var white := village._tex_mat("plastered_stone_wall", Color(0.97, 0.96, 0.93), 0.35)
	# Partition with a doorway into the bedroom.
	Structures.box(root, Vector3(w * 0.5 - 0.6, 2.9, 0.15), Vector3(-w * 0.25 - 0.3, 1.45, part_z), white, Vector3.ZERO, true)
	Structures.box(root, Vector3(w * 0.5 - 0.6, 2.9, 0.15), Vector3(w * 0.25 + 0.3, 1.45, part_z), white, Vector3.ZERO, true)
	Structures.box(root, Vector3(1.2, 0.6, 0.15), Vector3(0, 2.6, part_z), white)
	# Bedroom.
	Furniture.bed(root, Vector3(-w * 0.25, 0, back + 1.25), 0.0, Color(0.2, 0.3, 0.55), oak, 1.25, "own")
	Furniture.chest(root, Vector3(-w * 0.25, 0, back + 2.65), 0.0, oak)
	Furniture.shelf(root, Vector3(w * 0.5 - 0.25, 0, back + 1.4), -PI * 0.5, oak, rng, "cloth")
	Furniture.candles(root, Vector3(-w * 0.25 + 1.3, 0, back + 0.4), 1)
	Furniture.rug(root, Vector3(-w * 0.25, 0, back + 2.0), Vector2(2.6, 1.4), Color(0.55, 0.25, 0.2))
	# Living room.
	Furniture.fireplace(root, Vector3(-w * 0.5 + 0.45, 0, part_z + 2.2), PI * 0.5, village)
	Furniture.table(root, Vector3(w * 0.1, 0, part_z + 2.6), 0.0, oak, 4)
	Furniture.shelf(root, Vector3(w * 0.5 - 0.25, 0, part_z + 2.0), -PI * 0.5, oak, rng, "books")
	Furniture.shelf(root, Vector3(w * 0.5 - 0.25, 0, part_z + 3.7), -PI * 0.5, oak, rng, "jars")
	Furniture.chest(root, Vector3(-w * 0.5 + 0.6, 0, d * 0.5 - 1.0), PI * 0.5, oak)
	Furniture.chest(root, Vector3(-w * 0.5 + 0.6, 0, d * 0.5 - 2.2), PI * 0.5, oak)
	# The two living-room chests are your storage (materials and trophies; kept in the save).
	var store := Interactable.new("Store materials in the chest", 1.6, func(_n: Interactable) -> void: _stash(true))
	store.position = Vector3(-w * 0.5 + 1.3, 0, d * 0.5 - 1.0)
	root.add_child(store)
	var take := Interactable.new("Take stored materials", 1.6, func(_n: Interactable) -> void: _stash(false))
	take.position = Vector3(-w * 0.5 + 1.3, 0, d * 0.5 - 2.2)
	root.add_child(take)
	Furniture.rug(root, Vector3(-w * 0.15, 0, part_z + 2.3), Vector2(3.0, 2.0), Color(0.3, 0.42, 0.6))
	Furniture.chair(root, Vector3(-w * 0.5 + 1.7, 0, part_z + 1.2), PI * 0.6, oak, 0.75)
	Furniture.banner(root, Vector3(w * 0.1, 2.2, part_z + 0.09), Color(0.2, 0.35, 0.6))
	Furniture.candles(root, Vector3(w * 0.5 - 0.6, 0, d * 0.5 - 0.6), 3)


## Moves every material and trophy into the house chests (store) or back out.
func _stash(store: bool) -> void:
	if state == null:
		return
	var box: Dictionary = state.flags.get("house_stash", {})
	var moved := 0
	if store:
		for id in state.items.keys():
			if str(state.item(id).get("kind", "")) in ["material", "trophy"]:
				var n := state.count(id)
				box[id] = int(box.get(id, 0)) + n
				state.remove_item(id, n)
				moved += n
	else:
		for id in box.keys():
			state.add_item(id, int(box[id]), true)
			moved += int(box[id])
		box.clear()
	state.flags["house_stash"] = box
	if moved == 0:
		state.notify.emit("Nothing to store." if store else "The chests are empty.", "info")
	else:
		state.notify.emit(("Stored %d items in your chests." if store else "Took %d items from your chests.") % moved, "item")
		if play_sfx.is_valid():
			play_sfx.call("chest", -6.0)


# ---------- Light ----------

## Warm lamps spread over the room (one per ~40 m², up to 3) plus cool
## daylight in from the front windows. Soft falloff, no shadows, so faces are
## lit from more than one side and nobody stands in a black corner.
func _light_room(root: Node3D, w: float, d: float) -> void:
	var n := clampi(ceili(w * d / 40.0), 1, 3)
	var warm: Array[OmniLight3D] = []
	for k in n:
		var z := lerpf(-d * 0.25, d * 0.25, (k + 0.5) / n) if n > 1 else -d * 0.1
		warm.append(_omni(root, Vector3((k % 2 - 0.5) * w * 0.3 if n > 1 else 0.0, 2.5, z), maxf(w, d) * 0.95, WARM))
	root.set_meta("warm", warm)
	root.set_meta("day", _omni(root, Vector3(0, 2.0, d * 0.5 - 0.8), maxf(w, d) * 1.1, Village.DAYLIGHT))
	_light_levels(root)


func _light_levels(root: Node3D) -> void:
	for l in root.get_meta("warm", []):
		(l as OmniLight3D).light_energy = lerpf(float(cfg.get("room_day", 2.0)), float(cfg.get("room_night", 2.6)), _night)
	if root.has_meta("day"):
		var day: OmniLight3D = root.get_meta("day")
		day.light_energy = float(cfg.get("window_day", 1.6)) * (1.0 - _night)
		day.visible = _night < 0.95


func _omni(root: Node3D, at: Vector3, reach: float, c: Color) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.omni_attenuation = 0.55
	l.light_specular = 0.25
	l.shadow_enabled = false
	l.position = at
	root.add_child(l)
	return l


# ---------- Your bed ----------

## The choices at your own bed. Sleeping moves the clock on (on_rest is
## Expansion.sleep(hour)); just lying down doesn't.
func bed_menu(spot: Interactable) -> Dictionary:
	return {"lines": ["Your own bed, made up and waiting."],
		"choices": ["Just lie down", "Sleep until morning", "Sleep until evening", "Not now"],
		"on_choice": func(i: int) -> Dictionary:
			match i:
				0:
					player.lie_on(spot)
				1:
					sleep_in(spot, 7.0)
				2:
					sleep_in(spot, 18.0)
			return {}}


## Lie down, sleep until `hour` o'clock, wake up and get out of bed.
func sleep_in(spot: Interactable, hour: float) -> void:
	var p := player as Player
	await p.lie_on(spot)
	if p.seat != spot:
		return
	if on_rest.is_valid():
		await on_rest.call(hour)
	if p.seat == spot:
		await p.stand_up()


# ---------- Using things ----------

## Furniture.handler: what happens when you use a chair, bed, shelf, keg, barrel...
func use(kind: String, spot: Interactable) -> void:
	var p := player as Player
	match kind:
		"sit", "lie":
			if p == null or p.pose_busy > 0.0:
				return
			if p.seat:
				p.stand_up()
			elif kind == "sit":
				var who = spot.get_meta("taken", "")
				if who != "" and open_text.is_valid():
					open_text.call({"lines": ["Someone's already sitting there."]})
				else:
					p.sit_on(spot)
			else:
				match str(spot.get_meta("access", "rest")):
					"own":
						if open_text.is_valid():
							open_text.call(bed_menu(spot))
						else:
							p.lie_on(spot)
					"private":
						if open_text.is_valid():
							open_text.call({"lines": [str(spot.get_meta("private_line", "Somebody else's bed, in somebody else's room. Better not."))]})
					_:
						p.lie_on(spot)
		"books":
			_browse()
		"keg":
			_drink("You draw a mug of ale from the keg. Warm, malty, a little flat. You feel better.", float(cfg.get("ale_heal", 20)))
		"bottles":
			_drink("You pour a small glass from one of the bottles. Something herby and strong.", float(cfg.get("drink_heal", 12)))
		_:
			_search(kind, spot)


## Picks a book (one you haven't taken, if any are left) and opens it.
func browse_pick() -> String:
	var all: Array[String] = []
	for id in state.items_cfg:
		if state.items_cfg[id].get("book", false):
			all.append(id)
	var left := all.filter(func(id: String) -> bool: return state.count(id) == 0)
	var pool := left if not left.is_empty() else all
	return pool[randi() % pool.size()] if not pool.is_empty() else ""


func _browse() -> void:
	if state == null or not open_text.is_valid():
		return
	var id := browse_pick()
	if id == "":
		return
	var book := state.item(id)
	var have := state.count(id) > 0
	var c := {"speaker": book.name, "lines": book.get("pages", [book.desc]), "lore": book.name}
	if not have:
		c["choices"] = ["Take the book", "Put it back"]
		c["on_choice"] = func(i: int) -> void:
			if i == 0:
				state.add_item(id)
	open_text.call(c)
	if play_sfx.is_valid():
		play_sfx.call("page_turn", -8.0)


func _drink(text: String, heal: float) -> void:
	var p := player as Player
	if p:
		p.health = minf(p.max_health, p.health + heal)
		p.health_changed.emit(p.health, p.max_health)
	if state:
		state.notify.emit(text, "info")


## Each barrel, crate, jar shelf or pot shelf can be searched once; they fill up again each morning.
func _search(kind: String, spot: Interactable) -> void:
	if state == null:
		return
	var key := str(Vector3i(spot.global_position.round()))
	var done: Dictionary = state.flags.get("searched", {})
	if done.has(key):
		state.notify.emit("Already searched. Come back tomorrow.", "info")
		return
	done[key] = true
	state.flags["searched"] = done
	var table: Array = cfg.get("search", {}).get(kind, [["", 0]])
	var pick: Array = table[randi() % table.size()]
	if play_sfx.is_valid():
		play_sfx.call("chest", -10.0)
	if str(pick[0]) == "":
		state.notify.emit("Nothing useful in there.", "info")
	elif pick[0] == "coins":
		state.add_coins(int(pick[1]))
	else:
		state.add_item(str(pick[0]), int(pick[1]))
