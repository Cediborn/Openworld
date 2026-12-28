class_name Travellers
extends Node
## People out on the island beyond the towns (data/travellers.json,
## data/factions.json).
##
## Merchants: every journey the Economy sends along the roads becomes a real
## merchant (with guards, sometimes) while you are within ~130 m of where
## they have got to, walking the same road; out of sight they carry on as
## numbers. On some roads, more so near a bandit camp, the Red Wolves fall
## on them: guards and brave travellers fight, you can step in, and if the
## merchant dies they lie there with what they carried, the load never
## arrives, and the towns at both ends grow dearer and warier. Far from you
## merchants passing a camp can be robbed too (you hear about it).
##
## Road folk: pilgrims walking to the church, messengers between towns,
## keep patrols, hunters and herb-gatherers in open country, travellers
## camped by the road, adventurers bound for the ruins. Each kind only where
## it makes sense (roads for travellers, meadows for hunters, nobody
## ordinary in the lava fields), a few at a time, more on trade routes, and
## gone again once you have left them behind.
##
## Bandit camps: each faction's camps are lived in as you come near (a fire,
## tents, men keeping watch and a leader). Cleared, a camp stays empty for
## a few days, then someone else moves in.

var cfg: Dictionary = {}
var fcfg: Dictionary = {}
var world: Node
var story: Story
var data: WorldData
var player: Player
var economy: Economy
var state: GameState
var hud: Hud
var mobile := false
var rng := RandomNumberGenerator.new()
## Physical groups near you: [{"kind", "people": [Villager], "nodes": [Node], "journey": {}, "bandits": [Bandit], "dest": Vector3}]
var groups: Array = []
## Bandit camps made real: id -> {"nodes": [...], "bandits": [Bandit], "at": Vector3}
var camps := {}
var _spawn_t := 10.0
var _tick := 0.0
var _serial := 0
var _last_hour := -1.0
## Something happened worth telling (a merchant lost on the road): (text).
signal news(text: String)


func setup(w: Node) -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/travellers.json"))
	fcfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/factions.json"))
	world = w
	story = w.story
	data = w.data
	player = w.player
	economy = w.economy
	state = w.state
	hud = w.hud
	mobile = w.get("lite") == true
	rng.randomize()
	if economy:
		economy.journey_ended.connect(_on_journey_ended)


func _process(delta: float) -> void:
	if player == null or economy == null:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var p := player.global_position
	_caravans(p)
	_camps(p)
	_road_folk(p, 0.5)
	_far_ambushes()
	for g in groups.duplicate():
		_update_group(g, p)


# ---------- Merchants ----------

func _caravans(p: Vector3) -> void:
	for j: Dictionary in economy.journeys:
		if j.get("physical", false):
			continue
		var at: Vector2 = economy.journey_pos(j)[0]
		if Vector2(p.x, p.z).distance_to(at) < float(cfg.near) and economy.settlement_at(Vector3(at.x, 0, at.y)) == "":
			_spawn_caravan(j, at)


func _spawn_caravan(j: Dictionary, at: Vector2) -> void:
	var g := {"kind": "merchant", "people": [], "nodes": [], "journey": j, "bandits": []}
	j["physical"] = true
	j["held"] = true
	var path := _rest_of_road(j)
	var good: String = economy.cfg.goods[j.good].name
	var m := _person({"id": "%s_m" % j.id, "name": j.name, "role": "traveller", "mode": "travel", "occupation": "merchant",
		"traits": ["greedy", "cowardly"] if rng.randf() < 0.5 else ["friendly", "brave"], "keep": true, "walk_speed": float(economy.cfg.caravans.speed),
		"mortal": float(cfg.merchant_hp), "outfit": cfg.merchant_outfit,
		"loot": {"coins": rng.randi_range(25, 70), "items": _cargo_items(j.good)},
		"lines": {"default": ["%s for %s. Prices there are something terrible, so here I am." % [good.capitalize(), economy.cfg.settlements[j.to].name],
			"The roads are worse every year. Walk with me a while?"]}}, at, path)
	g.people.append(m)
	m.died.connect(func(_v: Villager) -> void: _merchant_killed(g))
	if j.get("guards", false):
		for k in 1 + int(rng.randf() < 0.4):
			var off := Vector2(1.4 * (k + 1), -1.0)
			g.people.append(_person({"id": "%s_g%d" % [j.id, k], "name": ["Hired Sword Tam", "Hired Sword Vel"][k], "role": "guard", "mode": "travel", "keep": true,
				"guard_damage": 16.0, "walk_speed": float(economy.cfg.caravans.speed), "outfit": cfg.guard_outfit,
				"lines": {"default": ["I'm paid to keep the goods moving. Move along."]}}, at + off, path))
	groups.append(g)
	# Bandits on this stretch? More likely near a Red Wolves camp or on a road already known to be dangerous.
	var chance := float(cfg.ambush_chance)
	if _camp_near(at, 350.0) != "":
		chance = float(cfg.ambush_near_camp)
	chance *= IronCrown.roads(world.state, _on_ground(at)) * ActTwo.roads(world.state, _on_ground(at)) * ActThree.roads(world.state, _on_ground(at)) * ActFour.roads(world.state, _on_ground(at))      # it depends on who has the west, and what is in the book in the east
	if rng.randf() < chance and not world.get("in_title"):
		g["ambush_ready"] = true


## Where the road goes from the merchant's spot on it to the end.
func _rest_of_road(j: Dictionary) -> Array:
	var path: PackedVector2Array = j.path
	var left := float(j.d)
	var out := []
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if left <= seg:
			for k in range(i + 1, path.size()):
				out.append(_on_ground(path[k]))
			return out
		left -= seg
	return [_on_ground(path[path.size() - 1])]


func _on_ground(q: Vector2) -> Vector3:
	return Vector3(q.x, data.height(q.x, q.y), q.y)


func _cargo_items(good: String) -> Dictionary:
	match good:
		"herbs":
			return {"potion": 2}
		"iron":
			return {"iron_ore": 3}
		"fish":
			return {"bait_worms": 4}
		"grain":
			return {"honey_cake": 2}
		"meat":
			return {"hearty_stew": 2}
		"tools":
			return {"shotgun_shell": 4}
	return {}


func _merchant_killed(g: Dictionary) -> void:
	var j: Dictionary = g.journey
	economy.lose(j)
	hud.toast("The merchant %s is dead. Their goods will never reach %s." % [j.name, economy.cfg.settlements[j.to].name], "warn")
	g["dead"] = true


func _on_journey_ended(j: Dictionary) -> void:
	if j.state == "lost" and not j.get("physical", false):
		var text := "Word on the road: %s was robbed on the way to %s." % [j.name, economy.cfg.settlements[j.to].name]
		news.emit(text)
		if state:
			state.add_note("rumour", "A merchant robbed", text)


## Far from you, merchants passing a camp may be robbed (once an hour a chance per merchant).
func _far_ambushes() -> void:
	var h: float = world.sky.time_of_day if world.get("sky") else 0.0
	if _last_hour < 0.0 or fposmod(h - _last_hour, 24.0) >= 1.0:
		var first := _last_hour < 0.0
		_last_hour = h
		if first:
			return
		for j: Dictionary in economy.journeys.duplicate():
			if not j.get("physical", false) and _camp_near(economy.journey_pos(j)[0], 300.0) != "" and rng.randf() < float(cfg.far_ambush_per_hour) * IronCrown.roads(world.state, _on_ground(economy.journey_pos(j)[0])) * ActTwo.roads(world.state, _on_ground(economy.journey_pos(j)[0])):
				economy.lose(j, true)


# ---------- Road folk ----------

func _road_folk(p: Vector3, dt: float) -> void:
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	_spawn_t = rng.randf_range(cfg.spawn_every[0], cfg.spawn_every[1])
	var limit := int(cfg.limit_mobile if mobile else cfg.limit)
	if groups.size() >= limit or economy.settlement_at(p) != "":
		return
	var kind := _pick_kind(p)
	if kind != "":
		spawn_kind(kind, p)


## A kind that fits where you are (roads, open country, the zone, the hour), weighted.
## Zone lists come from JSON as floats.
static func _has_zone(list: Array, zone: int) -> bool:
	return list.any(func(x) -> bool: return int(x) == zone)


func _pick_kind(p: Vector3) -> String:
	var zone := data.dominant_zone(p.x, p.z)
	var road := _road_near(p, 70.0)
	var night: bool = world.get("sky") and world.sky.night > 0.5
	var pool := []
	var total := 0.0
	for k in cfg.kinds:
		var c: Dictionary = cfg.kinds[k]
		if _has_zone(c.get("avoid_zones", []), zone) or (c.has("zones") and not _has_zone(c.zones, zone)):
			continue
		if c.where in ["road", "roadside"] and road == Vector3.INF:
			continue
		if c.where == "wild" and road != Vector3.INF and road.distance_to(p) < 25.0:
			continue
		if night and k in ["hunter", "gatherer", "pilgrim"]:
			continue
		if c.has("crown") and IronCrown.ruler(world.state) != c.crown:
			continue      # whose men walk these roads
		if c.has("near_towns") and not c.near_towns.any(func(t: String) -> bool: return _dist_town(p, t) < 450.0):
			continue
		var w := float(c.weight)
		if zone in [1, 2, 3]:
			w *= 0.4    # fewer ordinary folk where it's dangerous
		pool.append([k, w])
		total += w
	var r := rng.randf() * total
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return ""


## Spawns a group of road folk of this kind near `p` (out of sight, ahead on the road or off in the country). Returns the group or {}.
func spawn_kind(kind: String, p: Vector3) -> Dictionary:
	var c: Dictionary = cfg.kinds[kind]
	_serial += 1
	var g := {"kind": kind, "people": [], "nodes": [], "bandits": []}
	var at := Vector2.INF
	var path: Array = []
	var dest_name := ""
	if c.where in ["road", "roadside"]:
		var road := _road_near(p, 70.0)
		if road == Vector3.INF:
			return {}
		# Somewhere along the road a little way from you, already on the way.
		var dest := _destination(str(c.get("dest", "town")), p)
		dest_name = dest[1]
		var full := economy.road_path(Vector2(road.x, road.z), dest[0])
		var along := 0.0
		var want := rng.randf_range(40.0, 90.0)
		var k0 := full.size() - 1
		for k in range(1, full.size()):
			along += full[k - 1].distance_to(full[k])
			if along >= want:
				k0 = k
				break
		at = full[k0]
		if c.where == "roadside":
			var off := _clear_off_road(_on_ground(at))
			if off == Vector3.INF:
				return {}
			at = Vector2(off.x, off.z)
		else:
			for q in full.slice(k0 + 1):
				path.append(_on_ground(q))
	else:
		var spot := _wild_spot(p, c)
		if spot == Vector3.INF:
			return {}
		at = Vector2(spot.x, spot.z)
		for k in 4:
			var a2 := rng.randf() * TAU
			path.append(_on_ground(at + Vector2(cos(a2), sin(a2)) * rng.randf_range(8.0, 20.0)))
	var names: Array = c.names
	var lines := []
	for l: String in c.lines:
		lines.append(l % dest_name if "%s" in l else l)
	var n := 2 if c.get("pair", false) else 1
	for k in n:
		var outfit: Dictionary = (c.outfit if c.has("outfit") else cfg.guard_outfit).duplicate()
		if k == 1 and outfit.get("model", "") == "male":
			outfit.model = "female"
		var v := _person({"id": "road_%s_%d_%d" % [kind, _serial, k], "name": names[(_serial + k) % names.size()], "role": "guard" if c.get("guard", false) else "traveller",
			"mode": "travel", "keep": true, "walk_speed": float(c.speed), "walk_anim": c.anim, "idle_anim": c.get("idle", "Idle"),
			"mortal": 60.0, "outfit": outfit, "loot": {"coins": rng.randi_range(3, 15)}, "lines": {"default": lines}},
			at + Vector2(k * 1.3, k * 0.7), path)
		g.people.append(v)
		if c.has("armour"):
			v.body.set_armour(c.armour)
		if c.get("camp", false):
			v.cfg.mode = "sit"
			v.walking = false
			v.path = []
			v.body.play("Sitting_Idle")
	if c.get("camp", false):
		var root := Node3D.new()
		world.add_child(root)
		var cp := _on_ground(at + Vector2(0.9, -1.6))
		Structures.campfire(root, cp)
		Structures.tent(root, cp + Vector3(3.0, 0, 1.5), rng.randf() * TAU, Color(0.55, 0.45, 0.3))
		Structures.bedroll(root, cp + Vector3(-2.0, data.height(cp.x - 2.0, cp.z) - cp.y + 0.02, 0.8), 0.4, Color(0.4, 0.2, 0.15))
		g.nodes.append(root)
		for v: Villager in g.people:
			var to := cp - v.global_position
			v.rotation.y = atan2(to.x, to.z)
	groups.append(g)
	return g


func _person(c: Dictionary, at: Vector2, path: Array) -> Villager:
	c["home"] = [at.x, at.y]
	var v := story.spawn_villager(c, hash(c.id))
	v.global_position = _on_ground(at)
	v.path = path.duplicate()
	v.walking = not path.is_empty()
	if v.walking:
		var to: Vector3 = path[0] - v.global_position
		v.rotation.y = atan2(to.x, to.z)
	return v


## [where to (Vector2), its name] for a kind's destination.
func _destination(kind: String, p: Vector3) -> Array:
	match kind:
		"church":
			var ch: Vector3 = Villager.places.get("church", Vector3(-290, 0, 148))
			return [Vector2(ch.x, ch.z), "the church"]
		"ruin":
			var best := [Vector2(-166, -305), "the Frostbound Ruins"]
			for c in fcfg.camps:
				if c.get("ruin", false):
					best = [Vector2(c.at[0], c.at[1]) + Vector2(60, 0), "the old ruin to the south"]
			return best
	# A town other than the one nearest you.
	var towns: Array = economy.cfg.settlements.keys()
	towns.sort_custom(func(a: String, b: String) -> bool: return _dist_town(p, a) > _dist_town(p, b))
	var t: String = towns[rng.randi() % maxi(1, towns.size() - 2)]
	var at: Array = economy.cfg.settlements[t].at
	return [Vector2(at[0], at[1]), economy.cfg.settlements[t].name]


func _dist_town(p: Vector3, t: String) -> float:
	var at: Array = economy.cfg.settlements[t].at
	return Vector2(p.x, p.z).distance_to(Vector2(at[0], at[1]))


## The nearest road point to `p` within `r` (world, on the ground), or INF.
func _road_near(p: Vector3, r: float) -> Vector3:
	var q := economy.road_path(Vector2(p.x, p.z), Vector2(p.x, p.z))
	if q.size() < 2:
		return Vector3.INF
	var n: Vector2 = q[1]
	return _on_ground(n) if n.distance_to(Vector2(p.x, p.z)) < r else Vector3.INF


func _clear_off_road(road: Vector3) -> Vector3:
	for k in 8:
		var a := rng.randf() * TAU
		var q := road + Vector3(cos(a), 0, sin(a)) * rng.randf_range(8.0, 13.0)
		q.y = data.height(q.x, q.z)
		if data.normal(q.x, q.z).y > 0.93 and not data.is_water(q.x, q.z) and data.on_path(q.x, q.z) < 0.3:
			return q
	return Vector3.INF


func _wild_spot(p: Vector3, c: Dictionary) -> Vector3:
	for k in 30:
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(60.0, 100.0)
		if absf(q.x) > 950.0 or absf(q.z) > 950.0:
			continue
		var z := data.dominant_zone(q.x, q.z)
		if c.has("zones") and not _has_zone(c.zones, z):
			continue
		if data.normal(q.x, q.z).y > 0.8 and not data.is_water(q.x, q.z) and economy.settlement_at(q) == "":
			return _on_ground(Vector2(q.x, q.z))
	return Vector3.INF


func _update_group(g: Dictionary, p: Vector3) -> void:
	var alive: Array = g.people.filter(func(v) -> bool: return is_instance_valid(v) and not v.wounded)
	var anchor: Vector3 = alive[0].global_position if not alive.is_empty() else (g.people[0].global_position if is_instance_valid(g.people[0]) else p)
	var j: Dictionary = g.get("journey", {})
	# A merchant on the move: the journey follows them.
	if not j.is_empty() and not alive.is_empty() and not g.get("dead", false):
		var m: Villager = g.people[0]
		if is_instance_valid(m) and not m.wounded:
			var last: Vector3 = g.get("last", m.global_position)
			j.d = minf(float(j.d) + (m.global_position * Vector3(1, 0, 1)).distance_to(last * Vector3(1, 0, 1)), float(j.len) - 0.01)
			g["last"] = m.global_position
			if m.path.is_empty() and not m.walking and g.bandits.is_empty():
				j.d = float(j.len)    # at the gates
				j.held = false
				_dissolve(g)
				return
		# The ambush: when you are near enough to see it.
		if g.get("ambush_ready", false) and p.distance_to(anchor) < 70.0:
			g.ambush_ready = false
			_ambush(g)
	if not g.bandits.is_empty():
		_ambush_update(g)
	if p.distance_to(anchor) > float(cfg.far) and g.bandits.all(func(b) -> bool: return not is_instance_valid(b) or b.dead or b.fled):
		_dissolve(g)
	elif not j.is_empty() and g.get("dead", false) and p.distance_to(anchor) > float(cfg.far):
		_dissolve(g)
	elif j.is_empty() and alive.all(func(v: Villager) -> bool: return v.path.is_empty() and not v.walking) and g.kind != "campers" and p.distance_to(anchor) > 60.0:
		_dissolve(g)   # got where they were going


## Out of your sight: the people go (a merchant still on the road carries on as numbers).
func _dissolve(g: Dictionary) -> void:
	groups.erase(g)
	var j: Dictionary = g.get("journey", {})
	if not j.is_empty():
		j.physical = false
		j.held = false
	for v in g.people:
		if is_instance_valid(v) and not v.wounded:
			story.remove_villager(v.id)
	for n in g.nodes:
		if is_instance_valid(n):
			n.queue_free()
	for b in g.bandits:
		if is_instance_valid(b) and not b.dead:
			b.queue_free()


# ---------- Bandits ----------

func _new_bandit(faction: String, is_leader: bool, at: Vector3, seed_value: int) -> Encounters.Bandit:
	var f: Dictionary = fcfg.factions[faction]
	var base: Dictionary = world.expansion.encounters.cfg.bandit.duplicate(true) if world.get("expansion") and world.expansion.encounters else {}
	base.merge(f.fighter, true)
	if is_leader:
		base.merge(f.leader, true)
	var b := Encounters.Bandit.new()
	world.add_child(b)
	b.setup_bandit(base, player, seed_value)
	b.set_faction(faction, f, is_leader)
	b.global_position = at + Vector3(0, 0.2, 0)
	b.demands.connect(_on_demand)
	return b


## Red Wolves fall on the merchant: two or three, from the road ahead.
func _ambush(g: Dictionary) -> void:
	var m: Villager = g.people[0]
	var ahead: Vector3 = m.path[0] if not m.path.is_empty() else m.global_position + Vector3(10, 0, 0)
	var dir := (ahead - m.global_position) * Vector3(1, 0, 1)
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD
	var n := 2 + int(rng.randf() < 0.5)
	for k in n:
		var at := m.global_position + dir * 14.0 + Vector3(-dir.z, 0, dir.x) * (k - 1) * 2.5
		at.y = data.height(at.x, at.z)
		var b := _new_bandit("red_wolves", k == 0 and n == 3, at, _serial * 10 + k)
		b.robs = false   # no asking: they want the cart
		b.alerted = true
		b.body.set_sword_drawn(true)
		b.victim = m
		g.bandits.append(b)
	for b in g.bandits:
		b.allies = g.bandits
	m.path = []
	m.walking = false
	m.cfg.idle_anim = "Crouch_Idle"
	hud.toast("Bandits are attacking a merchant on the road!", "warn")
	if WorldDirector.instance:
		WorldDirector.instance.note_family("bandits")   # the director's own ambushes rest a while
	economy.report_danger(g.journey.from, 0.3)


func _ambush_update(g: Dictionary) -> void:
	var standing: Array = g.bandits.filter(func(b) -> bool: return is_instance_valid(b) and not b.dead and not b.fled)
	if not standing.is_empty() or g.get("ambush_over", false):
		return
	g.ambush_over = true
	var m: Villager = g.people[0]
	if is_instance_valid(m) and not m.wounded:
		# Saved: they thank you and go on.
		m.cfg.idle_anim = "Idle"
		var reward := rng.randi_range(25, 60)
		state.add_coins(reward)
		hud.toast("%s gives you %d coins for the rescue." % [m.display_name, reward], "level")
		m.cfg.lines = {"default": ["You saved my life, and my load. I won't forget it."]}
		m.path = _rest_of_road(g.journey)
		m.walking = true
		var rep = world.get("expansion").rep if world.get("expansion") else null
		if rep:
			rep.add("brickton", 3, "saved a merchant")


## A robber asks for your purse: pay and they let you go, or draw and fight.
func _on_demand(b: Encounters.Bandit) -> void:
	if not b.robs or b.paid or b.has_meta("refused"):
		return
	var crew: Array = b.allies if not b.allies.is_empty() else [b]
	var ask := clampi(int(state.coins * 0.3), 10, 150)
	story.open({"speaker": "Red Wolf", "lines": ["Easy, traveller. This is Red Wolf road. Toll's %d coins, or we take it off your body." % ask],
		"choices": ["Pay the toll (%d coins)" % ask, "Draw your sword"],
		"on_choice": func(i: int) -> Dictionary:
			if i == 0 and state.coins >= ask:
				state.add_coins(-ask)
				for x in crew:
					if is_instance_valid(x):
						x.paid = true
						x.body.set_sword_drawn(false)
				return {"lines": ["Pleasure doing business. Stay off our road."]}
			for x in crew:
				if is_instance_valid(x):
					x.set_meta("refused", true)
			return {"lines": ["Wrong answer."]}})


func _camp_near(at: Vector2, r: float) -> String:
	for c in fcfg.camps:
		if Vector2(c.at[0], c.at[1]).distance_to(at) < r and not _camp_cleared(c.id):
			return c.id
	return ""


func _camp_cleared(id: String) -> bool:
	var d = state.flags.get("camp_cleared_" + id) if state else null
	return d != null and world.get("sky") and int(world.sky.day) - int(d) < int(fcfg.retake_days)


func _camps(p: Vector3) -> void:
	for c in fcfg.camps:
		var at := _on_ground(Vector2(c.at[0], c.at[1]))
		var d := Vector2(p.x, p.z).distance_to(Vector2(at.x, at.z))
		var live: Dictionary = camps.get(c.id, {})
		if live.is_empty():
			if d < float(fcfg.spawn_radius) and not _camp_cleared(c.id):
				camps[c.id] = _build_camp(c, at)
			continue
		var standing: Array = live.bandits.filter(func(b) -> bool: return is_instance_valid(b) and not b.dead and not b.fled)
		if standing.is_empty() and not live.get("cleared", false):
			live.cleared = true
			if state:
				state.flags["camp_cleared_" + c.id] = world.sky.day if world.get("sky") else 0
			hud.toast("%s is cleared." % c.name.capitalize(), "level")
		var busy: bool = standing.any(func(b) -> bool: return b.alerted)
		if d > float(fcfg.despawn_radius) and not busy:
			for n in live.nodes:
				if is_instance_valid(n):
					n.queue_free()
			for b in live.bandits:
				if is_instance_valid(b) and not b.dead:
					b.queue_free()
			camps.erase(c.id)


func _build_camp(c: Dictionary, at: Vector3) -> Dictionary:
	var root := Node3D.new()
	world.add_child(root)
	var faction: String = c.faction
	Structures.campfire(root, at)
	var col := Color(0.5, 0.12, 0.08) if faction == "red_wolves" else Color(0.25, 0.25, 0.25)
	for k in 2 + int(c.men > 2):
		var a := k * 2.3 + 0.4
		var tp := at + Vector3(cos(a), 0, sin(a)) * 6.0
		tp.y = data.height(tp.x, tp.z)
		Structures.tent(root, tp, a + PI, col)
	Structures.crate(root, at + Vector3(2.5, data.height(at.x + 2.5, at.z + 2.0) - at.y, 2.0))
	Structures.barrel(root, at + Vector3(3.2, data.height(at.x + 3.2, at.z + 1.2) - at.y, 1.2))
	if c.get("ruin", false):
		var ruin := AncientSite.new()
		root.add_child(ruin)
		ruin.global_position = _on_ground(Vector2(at.x + 12.0, at.z - 8.0))
		ruin.rotation.y = 0.4
		ruin.setup("ruin_ashen", mobile, data)
		ruin.load_now()
	var bandits := []
	var men := int(c.men) - (1 if mobile and int(c.men) > 2 else 0)
	for k in men + 1:
		var a := k * TAU / (men + 1)
		var bp := at + Vector3(cos(a), 0, sin(a)) * 3.5
		bp.y = data.height(bp.x, bp.z)
		var b := _new_bandit(faction, k == 0, bp, hash(c.id) + k)
		b.camp = at
		b.leash = 45.0
		bandits.append(b)
	for b in bandits:
		b.allies = bandits
	return {"nodes": [root], "bandits": bandits, "at": at}
