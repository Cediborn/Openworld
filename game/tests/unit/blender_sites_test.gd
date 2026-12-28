extends SceneTree
## The Blender-built sites' data (run: godot --headless --path game -s res://tests/unit/blender_sites_test.gd).
## Each blender_site landmark has its model, its JSON (colliders with real sizes, rooms each over
## a registered floor at its level), a levelling pad turned like the site that keeps clear of the
## island (r < 560 stays as it was), and a discovery.

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


## True when a floor rectangle (site space) covers point (x, z) at height y.
func on_floor(floors: Array, x: float, z: float, y: float) -> bool:
	for f: Dictionary in floors:
		var d := Vector2(x - f.c[0], z - f.c[1]).rotated(float(f.yaw))
		if absf(d.x) <= f.s[0] * 0.5 + 0.3 and absf(d.y) <= f.s[1] * 0.5 + 0.3 and absf(float(f.y) - y) < 0.3:
			return true
	return false


## The least number of solid pieces in each of the smaller places (they have no rooms with names either).
const SMALL := {"bazaar": 300, "weighing_court": 100, "foundry": 20, "old_town": 80}


func _init() -> void:
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	var feats: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_features.json"))
	var n := 0
	for e: Dictionary in lm.landmarks:
		if e.kind != "blender_site":
			continue
		n += 1
		check(ResourceLoader.exists("res://assets/sites/%s.glb" % e.site), "%s: its model exists" % e.name)
		var site: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s.json" % e.site))
		var sized := true
		for c: Dictionary in site.colliders:
			sized = sized and c.s[0] > 0.0 and c.s[1] > 0.0 and c.s[2] > 0.0
		check(site.colliders.size() > int(SMALL.get(e.id, 1000)) and sized, "%s: %d colliders, all with a size" % [e.name, site.colliders.size()])
		var loose := []
		for r: Dictionary in site.rooms:
			if not on_floor(site.floors, r.c[0], r.c[2], r.c[1]):
				loose.append(r.name)
		check((site.rooms.size() > 30 or SMALL.has(e.id)) and loose.is_empty(), "%s: all %d rooms stand on a floor %s" % [e.name, site.rooms.size(), loose])
		if e.has("ground"):          # (its land is made with the desert's or the savanna's: desert_test, savanna_test)
			var made := {}
			for q: Dictionary in Desert.config().level + Savanna.config().level:
				var off := (Vector2(e.x, e.z) - Vector2(q.at[0], q.at[1])).rotated(float(q.get("rot", 0.0)))
				if q.has("y") and (Vector2(e.x, e.z).distance_to(Vector2(q.at[0], q.at[1])) < 1.0 or q.has("half") and absf(off.x) < q.half[0] and absf(off.y) < q.half[1]):
					made = q
			check(not made.is_empty() and absf(float(made.y) - float(e.ground)) < 0.01, "%s: the ground is level for it at %.1f m" % [e.name, float(e.ground)])
			if SMALL.has(e.id):
				check(made.has("r") or absf(sin(float(made.rot) - float(e.rot))) < 0.001, "%s: turned like its ground" % e.name)
				continue
			check(absf(float(Desert.config().well.rot) - float(e.rot)) < 0.001, "%s: the hole for its well is turned like it" % e.name)
			var met := false
			for d: Dictionary in feats.discoveries:
				met = met or Vector2(d.pos[0], d.pos[1]).distance_to(Vector2(e.x, e.z)) < 1.0
			check(met, "%s: it can be discovered" % e.name)
			continue
		var pad := {}
		for p: Dictionary in feats.pads:
			if absf(float(p.get("rot", 0.0)) - float(e.rot)) < 0.001 and Vector2(p.x, p.z).distance_to(Vector2(e.x, e.z)) < 10.0:
				pad = p
		check(not pad.is_empty() and absf(float(pad.y) - float(e.y)) < 0.01, "%s: a pad turned like it levels its ground at %.1f m" % [e.name, float(e.y)])
		if not pad.is_empty():
			var inner := INF
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var corner := Vector2(pad.x, pad.z) + Vector2(sx * (pad.rx + pad.blend), sz * (pad.rz + pad.blend)).rotated(-float(pad.rot))
					inner = minf(inner, corner.length())
			check(inner > 560.0, "%s: its pad keeps off the island (nearest corner %.0f m out)" % [e.name, inner])
		var found := false
		for d: Dictionary in feats.discoveries:
			found = found or Vector2(d.pos[0], d.pos[1]).distance_to(Vector2(e.x, e.z)) < 1.0
		check(found, "%s: it can be discovered" % e.name)
	check(n == 7, "seven Blender-built sites (Kesargarh, its bazaar, its Weighing Court and foundry, Whitecrest Castle, Jharna, the first Kwaeso)")
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
