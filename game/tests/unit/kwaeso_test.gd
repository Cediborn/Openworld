extends SceneTree
## Kwaeso test (run: godot --headless --path game -s res://tests/unit/kwaeso_test.gd).
## The palm-forest village where landmarks.json says, south-east in the outer
## lands, on level ground; the Blender models load; every house has an open
## doorway facing the hall with wall beside it, a floor and a lit hearth;
## the hall's four doorways are open and its lattice walls solid; every stall
## is open at the front; the palms stand clear of buildings and paths.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))


func _init() -> void:
	await process_frame
	var data := WorldData.new()
	check(data.load_data(), "world data loads")
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var entry: Dictionary = {}
	for e: Dictionary in lm.landmarks:
		if e.kind == "african_village":
			entry = e
	check(not entry.is_empty(), "Kwaeso is listed in landmarks.json")
	var c := Vector2(float(entry.x), float(entry.z))
	check(c.length() > WorldData.RING_INNER + 60.0 and c.length() < WorldData.RING_OUTER, "it stands in the outer lands (%.0f m out)" % c.length())
	check(c.x > 0.0 and c.y > 0.0, "to the south-east")
	for f in ["roundhouse", "roundhall", "pavilion", "palm"]:
		check(ResourceLoader.exists(Kwaeso.ASSETS + f + ".glb"), "the Blender model %s.glb is there" % f)
	var village := Village.new()
	root.add_child(village)
	var k := Kwaeso.new()
	root.add_child(k)
	k.setup_village(data, entry, village)
	await physics_frame
	await physics_frame
	var space := k.get_world_3d().direct_space_state
	var spread := 0.0
	for r in [0.0, 20.0, 40.0, 57.0]:
		for b in range(0, 360, 30):
			var g := k.to_global(Vector3(sin(deg_to_rad(b)) * r, 0, cos(deg_to_rad(b)) * r))
			spread = maxf(spread, absf(data.terrain_height(g.x, g.z) - k.base))
	check(spread < 0.3, "the village stands on level ground (worst %.2f m)" % spread)
	check(k.houses.size() == 7 and k.stalls.size() == 8, "seven round houses and eight stalls")
	# Houses: open at the door (a ray from outside reaches the fire pit), walled beside it.
	for h in k.houses:
		var xf: Transform3D = h.xf
		var g := k.global_transform * xf
		var hit := ray(space, g * Vector3(0, 1.2, Kwaeso.R_OUT + 3.0), g * Vector3(0, 1.2, 1.2))
		check(hit.is_empty(), "%s: its doorway is open" % h.name)
		var side := ray(space, g * Vector3(2.5, 1.2, Kwaeso.R_OUT + 3.0), g * Vector3(1.5, 1.2, 0.0))
		check(not side.is_empty(), "%s: wall beside the doorway" % h.name)
		var down := ray(space, g * Vector3(0, 1.0, -2.0), g * Vector3(0, -1.0, -2.0))
		check(not down.is_empty() and absf(down.position.y - (g.origin.y + Kwaeso.FLOOR)) < 0.03, "%s: a floor at the door step's height" % h.name)
		var to_hall := (k.global_transform * Vector3(0, 0, 0) - g.origin) * Vector3(1, 0, 1)
		check((g.basis.z * Vector3(1, 0, 1)).normalized().dot(to_hall.normalized()) > 0.99, "%s: faces the hall" % h.name)
	check(k.lights.size() == 9, "a hearth light in every house, two in the hall (%d)" % k.lights.size())
	k.set_night(1.0)
	check(k.lights.all(func(l: Light3D) -> bool: return l.visible), "lit at night")
	# The hall: four open doorways, a solid lattice wall between them.
	var hg := k.global_transform
	for q in 4:
		var a := deg_to_rad(q * 90.0)
		var d := Vector3(sin(a), 0, cos(a))
		check(ray(space, hg * (d * 17.0 + Vector3.UP * (k.base + 1.2)), hg * (d * 9.0 + Vector3.UP * (k.base + 1.2))).is_empty(), "the hall's doorway %d is open" % q)
		var b := deg_to_rad(q * 90.0 + 45.0)
		var e := Vector3(sin(b), 0, cos(b))
		check(not ray(space, hg * (e * 17.0 + Vector3.UP * (k.base + 1.2)), hg * (e * 9.0 + Vector3.UP * (k.base + 1.2))).is_empty(), "its lattice wall %d is solid" % q)
	check(not ray(space, hg * Vector3(0, k.base + 0.3, 5.6), hg * Vector3(0, k.base + 0.3, 0)).is_empty(), "the courtyard pool has its stone rim")
	# Stalls: open at the front.
	for s in k.stalls:
		var g := k.global_transform * (s.xf as Transform3D)
		check(ray(space, g * Vector3(1.2, 1.2, 4.5), g * Vector3(1.2, 1.2, -1.0)).is_empty(), "the %s's stall is open at the front" % s.name)
	# Palms: plenty, all clear of the buildings and paths.
	var n := k.palm_spots.size()
	check(n >= 120, "a palm forest (%d palms)" % n)
	var bad := 0
	for i in n:
		var o := k.palm_spots[i]
		if not k.clear_of_buildings(Vector2(o.x, o.z), 1.0):
			if bad == 0:
				print("  palm at ", o)
			bad += 1
	check(bad == 0, "no palm in a building or on a path (%d)" % bad)
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
