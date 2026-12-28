class_name Townsfolk
extends Node
## The people of Hanakawa, Kwaeso, Kesargarh's bazaar, Lantern Bay and the two castles,
## Swanmere and Valcourt (data/townsfolk.json):
## shopkeepers behind their counters, neighbours talking in the street,
## people walking the main street, a watchman, fisherfolk on the shore. Each
## lives somewhere real: at night they walk to their own door by the town's
## street and lanes, go in, and are inside when you call (Villager's "home"
## routine, with their door's approach path). Lantern Bay gets two fishers'
## cottages (the Blender cottage), net racks, fish crates, an upturned boat
## and the shore lanterns that give the bay its name.
##
## Placement is computed from the towns' own layouts (Hanakawa.buildings,
## Kwaeso.stalls / houses), so it follows them if they change.

## Spawned people by town ("hanakawa", "kwaeso", "kesargarh", "lantern_bay", "swanmere", "valcourt").
var people := {}
## Lantern Bay's fishers' cottages.
var cottages: Array[Cottage] = []
var _bay_props: Node3D


## Places everyone. `ex` has the towns, the story and the data; call after
## Brickton's doors are registered and Mira's cottage stands.
func populate(ex: Expansion) -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/townsfolk.json"))
	for town: String in FROM:
		for p: Dictionary in cfg.get(town, []):
			p.outfit["from"] = FROM[town]
	if ex.hanakawa:
		people.hanakawa = _hanakawa(ex, cfg.get("hanakawa", []))
	if ex.kwaeso:
		people.kwaeso = _kwaeso(ex, cfg.get("kwaeso", []))
	for s: BlenderSite in ex.sites:
		if str(s.info.site) == "bazaar":
			people.kesargarh = _bazaar(ex, s, cfg.get("kesargarh", []))
	if ex.mira:
		people.lantern_bay = _lantern_bay(ex, cfg.get("lantern_bay", []))
	if ex.chateau:
		people.swanmere = _castle(ex, ex.chateau, cfg.get("swanmere", []))
	if ex.palace:
		people.valcourt = _castle(ex, ex.palace, cfg.get("valcourt", []))


## A door for someone to live behind: its outside point, a spot inside, the
## way to it from the main street, and what opens it (a method, or Callable()).
static func add_home(door: Vector3, inside: Vector3, approach: Array, hook: Callable = Callable()) -> int:
	Villager.doors.append(door * Vector3(1, 0, 1))
	Villager.insides.append(inside * Vector3(1, 0, 1))
	while Villager.approaches.size() < Villager.doors.size() - 1:
		Villager.approaches.append([])
	Villager.approaches.append(approach)
	while Villager.door_hooks.size() < Villager.doors.size() - 1:
		Villager.door_hooks.append(Callable())
	Villager.door_hooks.append(hook)
	return Villager.doors.size() - 1


## The facing (degrees, as npcs.json "face") that looks along world direction `dir`.
static func face_along(dir: Vector3) -> float:
	return rad_to_deg(atan2(-dir.x, -dir.z))


## Which faces belong to a town (Wardrobe).
const FROM := {"hanakawa": "east", "kwaeso": "south", "kesargarh": "desert"}


func _spawn(ex: Expansion, p: Dictionary, at: Vector3, face: float, mode: String, extra := {}) -> Villager:
	var v := {"id": p.id, "name": p.name, "role": "guard" if p.kind == "guard" else "villager", "home": [at.x, at.z],
		"mode": mode, "wander": 0.0, "outfit": p.outfit, "lines": p.get("lines", {}), "face": face, "streets": false}
	v.merge(extra, true)
	if p.has("sells"):
		v["role"] = "merchant"
		v["shop"] = p.sells
		v["keeps_hours"] = true      # (and goes home at night like everybody else)
	var vil: Villager = ex.world.story.spawn_villager(v, hash(p.id))
	vil.town = null   # no Brickton street graph here: they walk their own town's ways
	return vil


# ---------- Hanakawa ----------

func _hanakawa(ex: Expansion, list: Array) -> Array:
	var h: Hanakawa = ex.hanakawa
	var w := func(t: Vector3) -> Vector3: return h.to_global(Vector3(t.x, h.base, t.z))
	var shops: Array = h.buildings.filter(func(b: Dictionary) -> bool: return not str(b.kind) in ["house", "kura", "tower"])
	var houses: Array = h.buildings.filter(func(b: Dictionary) -> bool: return str(b.kind) == "house")
	var out: Array = []
	var next_house := 0
	var pairs := {}
	for p: Dictionary in list:
		match str(p.kind):
			"shop":
				var b: Dictionary = shops[int(p.shop) % shops.size()]
				var xf: Transform3D = b.xf
				var back := -float(b.d) * 0.5 + Hanakawa.WT + 0.3
				var front_dir := (xf.basis * Vector3(0, 0, 1)).normalized()
				out.append(_spawn(ex, p, w.call(xf * Vector3(1.0, 0, back + 0.65)), face_along(h.global_transform.basis * front_dir), "work", {"idle_anim": "Idle"}))
			"street", "stroll":
				var b: Dictionary = houses[next_house % houses.size()]
				next_house += 1
				var xf: Transform3D = b.xf
				var approach: Array = []
				for q: Vector3 in b.approach:
					approach.append(w.call(q))
				# Home: just inside the entrance (the room beyond is furnished, tight to walk).
				var di := add_home(approach[-1], w.call(xf * Vector3(Hanakawa.SDOOR_X, 0, float(b.d) * 0.5 - 1.6)), approach)
				if str(p.kind) == "stroll":
					var route := []
					for z in [Hanakawa.STREET_Z.x + 4.0, Hanakawa.CROSS[0], Hanakawa.CROSS[1], Hanakawa.STREET_Z.y - 3.0]:
						var q: Vector3 = w.call(Vector3(-2.0 if out.size() % 2 == 0 else 2.0, 0, z))
						route.append([q.x, q.z])
					var start: Vector3 = w.call(Vector3(0, 0, Hanakawa.STREET_Z.x + 4.0))
					out.append(_spawn(ex, p, start, 0.0, "patrol", {"route": route, "house": di}))
				else:
					# Pairs stand facing each other in the main street (one pair in the square).
					var k := int(p.get("pair", 0))
					var z: float = [-34.0, -8.0, 16.0][k % 3] if k != 2 else Hanakawa.SQUARE.get_center().y
					var side := -1.0 if not pairs.has(k) else 1.0
					pairs[k] = true
					var at: Vector3 = w.call(Vector3(side * 0.7 + (3.0 if k % 2 == 0 else -3.0), 0, z))
					var other: Vector3 = w.call(Vector3(-side * 0.7 + (3.0 if k % 2 == 0 else -3.0), 0, z))
					out.append(_spawn(ex, p, at, face_along(other - at), "chat", {"house": di}))
			"guard":
				# At the foot of the bridge, looking across the river.
				var at: Vector3 = w.call(Vector3(3.0, 0, Hanakawa.SQUARE.position.y + 1.2))
				out.append(_spawn(ex, p, at, face_along(h.global_transform.basis * Vector3(0, 0, -1)), "work", {"idle_anim": "Idle"}))
	return out


# ---------- Swanmere and Valcourt ----------

## Castle staff at work in their rooms (room-local spots, off the doorway
## lines), and the gate guards (castle-local). They live in, so no night walk.
func _castle(ex: Expansion, c: Chateau, list: Array) -> Array:
	var defs := {}
	for d: Array in c._room_defs():
		defs[d[0]] = Transform3D(Basis(Vector3.UP, float(d[3])), Vector3(d[2].x, 0, d[2].y))
	var out: Array = []
	for p: Dictionary in list:
		if p.has("room") and not defs.has(p.room):
			push_error("townsfolk: %s has no room %s" % [c.name, p.room])
		var xf: Transform3D = defs.get(p.get("room", ""), Transform3D.IDENTITY)
		var l := xf * Vector3(p.at[0], 0, p.at[1])
		var dir := c.global_transform.basis * (xf.basis * Vector3(p.face[0], 0, p.face[1]))
		out.append(_spawn(ex, p, c.to_global(c._p(l.x, 0.06, l.z)), face_along(dir), "work", {"idle_anim": "Idle"}))
	return out


# ---------- Kwaeso ----------

func _kwaeso(ex: Expansion, list: Array) -> Array:
	var k: Kwaeso = ex.kwaeso
	var w := func(t: Vector3) -> Vector3: return k.to_global(t)
	var homes := {}
	var out: Array = []
	var pairs := {}
	for p: Dictionary in list:
		match str(p.kind):
			"shop":
				var s: Dictionary = k.stalls[int(p.shop) % k.stalls.size()]
				var xf: Transform3D = s.xf
				var at: Vector3 = w.call(xf * Vector3(-Kwaeso.STALL_SIZE.x * 0.5 + 1.1, 0, Kwaeso.STALL_SIZE.y * 0.5 - 1.25))
				out.append(_spawn(ex, p, at, face_along(k.global_transform.basis * (xf.basis * Vector3(0, 0, 1))), "work", {"idle_anim": "Idle"}))
			"street", "stroll":
				var hi := int(p.get("house", 0)) % k.houses.size()
				if not homes.has(hi):
					var hx: Transform3D = k.houses[hi].xf
					var phi: float = k.houses[hi].phi
					var door: Vector3 = w.call(hx * Vector3(0, 0, Kwaeso.R_OUT + 1.0))
					var inside: Vector3 = w.call(hx * Vector3(0, 0, 2.5))   # between the doorway and the fire
					homes[hi] = add_home(door, inside, [w.call(k.at(phi, 25.0)), door])
				var di: int = homes[hi]
				if str(p.kind) == "stroll":
					var route := []
					for j in 8:
						var q: Vector3 = w.call(k.at(22.5 + 45.0 * j + (0.0 if out.size() % 2 == 0 else 22.5), 24.5))
						route.append([q.x, q.z])
					var start: Vector3 = w.call(k.at(0.0, 24.5))
					out.append(_spawn(ex, p, start, 0.0, "patrol", {"route": route, "house": di}))
				else:
					# Pairs on the grass between the hall and the ring path; one alone
					# by the hall, off the doorway axes (people walk in along those).
					var pk := int(p.get("pair", 0))
					var bearing := 10.0 + 120.0 * pk
					var side := -1.0 if not pairs.has(pk) else 1.0
					pairs[pk] = true
					var at: Vector3 = w.call(k.at(bearing + side * 2.2, 19.0)) if pk > 0 else w.call(k.at(45.0, 17.5))
					var other: Vector3 = w.call(k.at(bearing - side * 2.2, 19.0)) if pk > 0 else w.call(k.at(45.0, 10.0))
					out.append(_spawn(ex, p, at, face_along(other - at), "chat", {"house": di}))
	return out


# ---------- The bazaar of Kesargarh ----------

## Sellers behind their tables, buyers before them, neighbours in the middle of the street and people walking it from
## the old arch to the fort. The places are the model's own (tools/blender/bazaar.py: "stall_e_-7", "buyer_e_-7",
## "home_e1_0" with its "inside_e1_0"). They live behind the shops.
func _bazaar(ex: Expansion, s: BlenderSite, list: Array) -> Array:
	var out: Array = []
	var homes: Array = s.site.spots.keys().filter(func(k: String) -> bool: return k.begins_with("home_"))
	var middle := s.spot("middle")
	var along: Vector3 = (s.spot("fort_end") - s.spot("gate_out")).normalized()
	var across := along.cross(Vector3.UP)
	for i in list.size():
		var p: Dictionary = list[i]
		var h: String = homes[i % homes.size()]
		var door := s.spot(h)
		var street: Vector3 = middle + along * (door - middle).dot(along)
		var home := add_home(door, s.spot(h.replace("home_", "inside_")), [street, door])
		match str(p.kind):
			"shop":
				var at := s.spot("stall_" + str(p.stall))
				out.append(_spawn(ex, p, at, face_along(s.spot("buyer_" + str(p.stall)) - at), "work", {"idle_anim": "Idle", "house": home}))
			"buyer":
				var at := s.spot("buyer_" + str(p.stall))
				out.append(_spawn(ex, p, at, face_along(s.spot("stall_" + str(p.stall)) - at), "work", {"idle_anim": "Idle", "house": home}))
			"street":
				# Two and two, face to face.
				var c: Vector3 = middle + along * float(p.along) + across * float(p.get("across", 0.0))
				var side := 0.62 if int(p.get("side", 0)) == 0 else -0.62
				out.append(_spawn(ex, p, c + along * side, face_along(-along * side), "chat", {"house": home}))
			"stroll":
				var off := across * float(p.get("across", 0.0))
				var route := []
				for q: float in [-22.0, -8.0, 6.0, 22.0]:
					var g: Vector3 = middle + along * q + off
					route.append([g.x, g.z])
				out.append(_spawn(ex, p, middle + along * float(p.get("along", 0.0)) + off, 0.0, "patrol", {"route": route, "house": home}))
	return out


# ---------- Lantern Bay ----------

func _lantern_bay(ex: Expansion, list: Array) -> Array:
	var data: WorldData = ex.data
	var mira: Mira = ex.mira
	var bay := Vector2(-50.0, 145.0)   # Lantern Bay's centre (data/landmarks.json bay.center)
	_bay_props = Node3D.new()
	add_child(_bay_props)
	var stall := Vector2(mira.cfg.stall[0], mira.cfg.stall[1])
	var taken: Array = [Vector2(mira.cfg.cottage[0], mira.cfg.cottage[1]), stall, Vector2(-55.0, 136.5)]
	# Two fishers' cottages on free, dry, fairly level shore ground, doors to the water.
	for spot in _free_spots(ex, bay, 34.0, 70.0, 2, taken, 9.0, 0.9):
		var c := Cottage.new()
		_bay_props.add_child(c)
		var to_bay: Vector2 = (bay - spot).normalized()
		c.play_sfx = Callable(ex.world.audio, "sfx") if ex.world.audio else Callable()
		c.build(data, spot, atan2(to_bay.x, to_bay.y), "fisher")
		cottages.append(c)
		taken.append(spot)
	var homes: Array[int] = []
	for c in cottages:
		homes.append(add_home(c.door_out, c.spot, [c.door_out], c.set_door))
	# Each fisher works at a net rack by their own cottage (a short, dry walk home).
	var out: Array = []
	var work: Array = []
	for p: Dictionary in list:
		var hi := clampi(int(p.get("house", 0)), 0, cottages.size() - 1)
		if cottages.is_empty():
			break
		var c: Cottage = cottages[hi]
		var near := Vector2(c.door_out.x, c.door_out.z)
		var found := _free_spots(ex, near, 3.0, 16.0, 1, taken + work, 3.0, 0.8)
		if found.is_empty():
			continue
		var at2: Vector2 = found[0]
		work.append(at2)
		var to_bay: Vector2 = (bay - at2).normalized()
		var at := Vector3(at2.x, data.height(at2.x, at2.y), at2.y)
		var rack := at + Vector3(to_bay.x, 0, to_bay.y) * 1.4
		_net_rack(data, rack, atan2(to_bay.x, to_bay.y))
		out.append(_spawn(ex, p, at, face_along(rack - at), "work", {"idle_anim": "Interact", "house": homes[hi]}))
	_shore_dressing(ex, bay, taken + work)
	return out


## Dry shore ground between r0 and r1 of the bay centre, sloping gently, clear
## of paths, colliders and the `taken` spots by `gap`: the first `n` found (in
## a fixed order round the bay, so it's the same every time).
func _free_spots(ex: Expansion, bay: Vector2, r0: float, r1: float, n: int, taken: Array, gap: float, flat: float) -> Array:
	var data: WorldData = ex.data
	var out: Array = []
	var space := ex.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = gap * 0.55
	q.shape = shape
	for ri in 6:
		var r := r0 + (r1 - r0) * ri / 5.0
		for k in 36:
			var a := k * TAU / 36.0
			var p := bay + Vector2(cos(a), sin(a)) * r
			if data.is_water(p.x, p.y) or data.normal(p.x, p.y).y < flat or data.on_path(p.x, p.y) > 0.25:
				continue
			if data.terrain_height(p.x, p.y) < -3.2:
				continue   # the wet margin
			if taken.any(func(t: Vector2) -> bool: return t.distance_to(p) < gap) or out.any(func(t: Vector2) -> bool: return t.distance_to(p) < gap):
				continue
			q.transform = Transform3D(Basis(), Vector3(p.x, data.height(p.x, p.y) + gap * 0.6, p.y))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			out.append(p)
			if out.size() >= n:
				return out
	return out


## Two posts and a pole with a net hung over it to dry, floats along its edge.
func _net_rack(data: WorldData, at: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	_bay_props.add_child(root)
	root.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	var wood := Structures.wood(Color(0.5, 0.42, 0.32))
	var net := Structures.plain(Color(0.5, 0.48, 0.4), 0.95)
	for sx in [-1.2, 1.2]:
		Structures.cyl(root, 0.05, 0.06, 1.9, Vector3(sx, 0.95, 0), wood, Vector3.ZERO, true, 6)
	Structures.cyl(root, 0.035, 0.035, 2.6, Vector3(0, 1.85, 0), wood, Vector3(0, 0, PI * 0.5), false, 6)
	for side in [-1.0, 1.0]:
		for k in 7:
			Structures.box(root, Vector3(2.3, 0.015, 0.015), Vector3(0, 1.8 - k * 0.2, side * (0.05 + k * 0.05)), net)
		for k in 9:
			var b := Structures.box(root, Vector3(0.015, 1.35, 0.015), Vector3(-1.1 + k * 0.275, 1.15, side * 0.2), net, Vector3(side * 0.28, 0, 0))
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 5:
			Structures.sphere(root, 0.06, Vector3(-1.0 + k * 0.5, 0.5, side * 0.38), Structures.plain([Color(0.8, 0.2, 0.15), Color(0.9, 0.85, 0.7)][k % 2], 0.6))


## Fish crates and barrels by the pier, an upturned boat on trestles, and the
## shore lanterns (lit at dusk "so the boats find their way home").
func _shore_dressing(ex: Expansion, bay: Vector2, taken: Array) -> void:
	var data: WorldData = ex.data
	var wood := Structures.wood(Color(0.55, 0.42, 0.3))
	var spots := _free_spots(ex, bay, 26.0, 44.0, 9, taken, 4.0, 0.85)
	var lit := Structures.glow_mat(Color(1.0, 0.72, 0.4), 2.0)
	for k in spots.size():
		var p2: Vector2 = spots[k]
		var p := Vector3(p2.x, data.height(p2.x, p2.y), p2.y)
		var yaw: float = atan2((bay - p2).x, (bay - p2).y)
		match k % 3:
			0:
				Structures.lamp_post(_bay_props, p, lit)
			1:
				# Crates of the morning's catch and a barrel.
				var r := Node3D.new()
				_bay_props.add_child(r)
				r.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
				Structures.box(r, Vector3(0.7, 0.4, 0.5), Vector3(0, 0.2, 0), wood, Vector3.ZERO, true)
				Structures.box(r, Vector3(0.7, 0.4, 0.5), Vector3(0.75, 0.2, 0.1), wood, Vector3(0, 0.2, 0), true)
				Structures.box(r, Vector3(0.7, 0.4, 0.5), Vector3(0.35, 0.6, 0.05), wood, Vector3(0, -0.15, 0), true)
				for f in 4:
					Structures.sphere(r, 0.09, Vector3(-0.2 + f * 0.13, 0.42, 0), Structures.plain(Color(0.6, 0.65, 0.7), 0.35, 0.3), Vector3(2.2, 0.6, 1))
				Structures.cyl(r, 0.3, 0.28, 0.8, Vector3(-0.7, 0.4, 0.2), wood, Vector3.ZERO, true, 10)
			2:
				if k == 2:
					# A rowing boat turned over on trestles for tarring.
					var r := Node3D.new()
					_bay_props.add_child(r)
					r.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
					for sz in [-1.0, 1.0]:
						Structures.box(r, Vector3(1.2, 0.5, 0.1), Vector3(0, 0.25, sz * 1.0), wood, Vector3.ZERO, true)
					var hull := Structures.sphere(r, 1.0, Vector3(0, 0.6, 0), Structures.wood(Color(0.32, 0.22, 0.14)), Vector3(0.65, 0.35, 1.9))
					hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					Structures.collider(r, Vector3(1.3, 0.8, 3.6), Vector3(0, 0.55, 0))
				else:
					Structures.lamp_post(_bay_props, p, lit)
