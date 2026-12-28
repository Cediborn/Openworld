class_name WorldDirector
extends Node
## The World Director (data/world_events.json): decides whether something
## should happen in the world right now, which event fits (the place you're
## in, the hour, the weather, what you've done before), where it happens (a
## clear, dry, level spot near you, checked against the physics world), and
## hands it to a WorldEvent to run. Only one major event at a time, never
## during a conversation, a minigame, a boss fight, the siege or the
## festival's games; each event has its cooldown, and the same one doesn't
## come twice in a day. The island's older events (raids, the travelling
## merchant, rare creatures, eruptions, road encounters) are scheduled here
## too, so one Event frequency setting (Low / Normal / High / Chaotic) and
## the category toggles (rare and legendary, combat, ambient and funny)
## govern everything. What happens is remembered (WorldMemory).

static var instance: WorldDirector

var cfg: Dictionary = {}
var events: Dictionary = {}     # id -> event def
var world: Node
var player: Player
var state: GameState
var hud: Hud
var story: Story
var data: WorldData
var rep: Reputation
var memory: WorldMemory
var rng := RandomNumberGenerator.new()
## The running event (WorldEvent) or null.
var active: WorldEvent
## Letters and the like you've agreed to carry: [{"to": role or id, "item", "reward", "rep", "lines"}].
var deliveries: Array = []
var frequency := "normal"
var allow_rare := true
var allow_combat := true
var allow_ambient := true
var _timer := 60.0
var _cooldown := {}             # id -> seconds left (this session)
var _last := ""
## Why the last start() failed ("" when it worked): shown by debug tools and tests.
var last_fail := ""
## Zone names in WorldData.zone order; events may list the zones they belong in ("zones").
const ZONES := ["meadow", "snow", "lava", "glow", "village"]
## Fences mended in events stay mended (GameState.flags "mended_fences": [[x, z, yaw], ...]).
var _mended: Node3D


func setup(w: Node, reputation: Reputation) -> void:
	instance = self
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_events.json"))
	for e: Dictionary in cfg.events:
		events[e.id] = e
	world = w
	player = w.player
	state = w.state
	hud = w.hud
	story = w.story
	data = w.data
	rep = reputation
	memory = WorldMemory.new()
	add_child(memory)
	memory.setup(state, cfg.get("memory", {}))
	rng.randomize()
	_timer = rng.randf_range(40.0, 90.0)
	# The older event systems are scheduled from here now.
	if w.features:
		w.features.auto_events = false
	if w.expansion and w.expansion.encounters:
		w.expansion.encounters.auto = false
	deliveries = state.flags.get("deliveries", []).duplicate(true)
	rebuild_mended()


## The fences you mended, standing whole where the event left them (after a load too).
func rebuild_mended() -> void:
	if _mended:
		_mended.queue_free()
	_mended = Node3D.new()
	add_child(_mended)
	for f in state.flags.get("mended_fences", []):
		var at := Vector3(float(f[0]), data.height(float(f[0]), float(f[1])), float(f[1]))
		EventSetPieces.fence_run(_mended, at, float(f[2]), false, data)


## Takes an event's departing person, animal or prop away only once you
## can't see it happen: far off, or out of view and not close, or after
## three minutes whatever happens. Never in front of you.
func retire(n: Node3D, waited := 0.0) -> void:
	if not is_instance_valid(n):
		return
	var p := player.global_position
	var cam := get_viewport().get_camera_3d()
	var seen := cam != null and not cam.is_position_behind(n.global_position) and n.global_position.distance_to(p) < 70.0
	var dist := n.global_position.distance_to(p)
	if waited > 180.0 or dist > 45.0 or (not seen and dist > 14.0):
		if n is Villager:
			if story.by_id.get((n as Villager).id) == n:
				story.remove_villager((n as Villager).id)
		else:
			n.queue_free()
		return
	get_tree().create_timer(2.0).timeout.connect(retire.bind(n, waited + 2.0))


## The zone a point is in: "meadow", "snow", "lava", "glow" or "village".
func zone_at(p: Vector3) -> String:
	return ZONES[data.dominant_zone(p.x, p.z)]


## Fits this spot: the event's zones (an ordinary errand never in the Ember
## Wastes unless it says so) and, for events that need room ("open_ground"),
## gentle ground all round; then what the event needs around it and what it
## can't have there (context_at: "requires" / "forbids" in the event's data,
## e.g. a farm for farmers, water for a footbridge, no lava for anything
## ordinary even at the edge of the Wastes).
func spot_fits(e: Dictionary, p: Vector3) -> bool:
	var z := zone_at(p)
	if e.has("zones"):
		if not z in e.zones:
			return false
	elif z == "lava" and str(e.get("category", "")) in ["ambient", "funny"] and str(e.get("where", "")) != "bay":
		return false
	if not context_ok(e, context_at(p)):
		return false
	var r := float(e.get("open_ground", 0.0))
	if r > 0.0:
		for k in 8:
			var q := p + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * r
			if data.normal(q.x, q.z).y < 0.88 or data.is_water(q.x, q.z) or data.is_lava(q.x, q.z):
				return false
	return true


## What is around a spot, as tags: zones within 25 m ("desert", "savanna", "deep_forest" for the meadow's parts that are one, "lava" if any of the
## Ember Wastes is that close, not only where it is most of the ground),
## "water", "road", "farm" (the fields and gardens of data/world_events.json
## "farmland"), "settlement", "ruin", "shrine", "cave", "camp" (the island's
## built places within 60 m), "people" (townsfolk within 40 m), "danger"
## (something hostile within 40 m), "night".
func context_at(p: Vector3) -> Dictionary:
	var tags := {}
	for k in 9:
		var q := p if k == 0 else p + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 25.0
		var w := data.zone(q.x, q.z)
		for zi in 5:
			if float(w[zi]) > 0.2:
				var made := Desert.read(q.x, q.z) if zi == 0 else Color(0, 0, 0, 0)
				tags["desert" if made.r > 0.5 else (("deep_forest" if made.b > 0.6 else "savanna") if made.a > 0.5 else ZONES[zi])] = true
		if data.is_lava(q.x, q.z):
			tags["lava"] = true
		if data.is_water(q.x, q.z) or Water.depth_at(Vector3(q.x, data.height(q.x, q.z), q.z)) > 0.2:
			tags["water"] = true
	for k in 5:
		var q := p + Vector3(cos(k * 1.3), 0, sin(k * 1.3)) * (k * 3.0)
		if data.on_path(q.x, q.z) > 0.3:
			tags["road"] = true
	for f in cfg.get("farmland", []):
		if Vector2(p.x - f[0], p.z - f[1]).length() < float(f[2]):
			tags["farm"] = true
	if Economy.instance and Economy.instance.settlement_at(p) != "":
		tags["settlement"] = true
	if world.features:
		for st in world.features.cfg.get("structures", []):
			var at: Array = st.get("pos", st.get("at", [INF, INF]))
			if Vector2(p.x - at[0], p.z - at[1]).length() < 60.0:
				var kind := str(st.get("kind", ""))
				tags[{"ruin": "ruin", "ruined_camp": "camp", "camp": "camp", "cave": "cave", "temple": "shrine", "sanctuary": "shrine", "caldor": "ruin", "stones": "shrine"}.get(kind, kind)] = true
		for sh in world.features.cfg.get("shrines", []):
			var at2: Array = sh.get("pos", sh.get("at", [INF, INF]))
			if Vector2(p.x - at2[0], p.z - at2[1]).length() < 60.0:
				tags["shrine"] = true
	if story:
		var n := 0
		for v in story.villagers:
			if is_instance_valid(v) and v.visible and v.global_position.distance_to(p) < 40.0:
				n += 1
		if n >= 2:
			tags["people"] = true
	for f in get_tree().get_nodes_in_group("foes"):
		if f is Node3D and f.global_position.distance_to(p) < 40.0 and (not f.has_method("is_hostile_to_player") or f.is_hostile_to_player()):
			tags["danger"] = true
	var h: float = Villager.hour
	if h < 5.5 or h > 21.0:
		tags["night"] = true
	return tags


## The event's "requires" (every tag present) and "forbids" (none present).
## Anything ordinary (not supernatural or legendary) forbids lava unless it
## names the Wastes among its zones.
static func context_ok(e: Dictionary, tags: Dictionary) -> bool:
	for t in e.get("requires", []):
		if not tags.has(t):
			return false
	var forbids: Array = e.get("forbids", [])
	if not "lava" in e.get("zones", []) and not str(e.get("category", "")) in ["supernatural", "legendary"] and str(e.get("kind", "")) != "feature":
		forbids = forbids + ["lava"]
	for t in forbids:
		if tags.has(t):
			return false
	return true


## Something like this has just happened (a family of events: "bandits",
## "farm"...): its kin rest a while, so the same story doesn't repeat at once.
func note_family(family: String, secs := 600.0) -> void:
	for id in events:
		if str(events[id].get("family", "")) == family:
			_cooldown[id] = maxf(float(_cooldown.get(id, 0.0)), secs)


## Settings: "low", "normal", "high" or "chaotic", and the three category toggles.
func set_settings(freq: String, rare: bool, combat: bool, ambient: bool) -> void:
	frequency = freq if cfg.get("frequency", {}).has(freq) else "normal"
	allow_rare = rare
	allow_combat = combat
	allow_ambient = ambient


func day() -> int:
	return world.sky.day if world.sky else 0


func sfx(n: String, db := -6.0) -> void:
	if world.audio:
		world.audio.sfx(n, db)


## True while a major event is on (the older systems check this too).
static func busy() -> bool:
	return instance != null and instance.active != null and is_instance_valid(instance.active) and not instance.active.done


func _process(delta: float) -> void:
	if player == null:
		return
	for k in _cooldown.keys():
		_cooldown[k] = float(_cooldown[k]) - delta
		if _cooldown[k] <= 0.0:
			_cooldown.erase(k)
	if busy():
		return
	active = null
	_timer -= delta
	if _timer > 0.0:
		return
	var every: Array = cfg.get("every", [90, 200])
	_timer = rng.randf_range(float(every[0]), float(every[1])) * float(cfg.get("frequency", {}).get(frequency, 1.0))
	if not can_run():
		_timer *= 0.3   # try again soon
		return
	var id := pick()
	if id != "":
		start(id)


## Quiet enough for something to happen? (Not mid-conversation, minigame,
## boss fight, siege or festival game, not riding into it at a gallop.)
func can_run() -> bool:
	if player.dead or player.in_conversation or player.controller != null or not player.brawl.is_empty() or player.seat:
		return false
	if world.features and not world.features.event.is_empty():
		return false
	if world.expansion and world.expansion.encounters and not world.expansion.encounters.active.is_empty():
		return false
	if world.expansion and world.expansion.siege and world.expansion.siege.step() in [Siege.S_GATE, Siege.S_COURT, Siege.S_BOSS]:
		return false
	if Festival.active and player.global_position.distance_to(Vector3(-130, 0, 145)) < 80.0:
		return false
	if FightClub.match_on:
		return false
	if ActStage.playing():
		return false      # the story has the stage
	for b in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(b) and b.alive() and b.global_position.distance_to(player.global_position) < 60.0:
			return false
	if story.in_dialogue() or get_tree().paused:
		return false
	if world.quests:
		for id in world.quests.active_ids():
			for g in Quests.goals_of(world.quests.current_step(id)):
				if g.type in ["defend", "boss"]:
					return false   # a quest battle is on
	return true


## Where you are, as the events see it: town, bay, road, wild, caldor (and always anywhere).
func places(p: Vector3) -> Array:
	var out := ["anywhere"]
	var town := Vector2(p.x - WorldData.VILLAGE_CENTER.x, p.z - WorldData.VILLAGE_CENTER.y).length() < float(cfg.get("town_radius", 75.0))
	if town:
		out.append("town")
	var bay := Vector2(p.x + 45.0, p.z - 150.0).length() < float(cfg.get("bay_radius", 85.0))
	if bay:
		out.append("bay")
	if not town and not bay:
		out.append("wild")
		if data.on_path(p.x, p.z) > 0.3 or player.horse:
			out.append("road")
	if Vector2(p.x + 235.0, p.z - 192.0).length() < 170.0:
		out.append("caldor")
	return out


func near_place(name: String, p: Vector3, r: float) -> bool:
	match name:
		"brickton":
			return Vector2(p.x - WorldData.VILLAGE_CENTER.x, p.z - WorldData.VILLAGE_CENTER.y).length() < r + 30.0
		"keep":
			return Vector2(p.x + 130.0, p.z - 145.0).length() < r + 15.0
	return false


func _hour_ok(h: Array) -> bool:
	var hour: float = Villager.hour
	var a := float(h[0])
	var b := float(h[1])
	return (hour >= a and hour < b) or (b > 24.0 and hour < b - 24.0)


func _weather() -> String:
	return world.weather.kind if world.weather else "clear"


## Can this event happen here and now?
func eligible(e: Dictionary, here: Array) -> bool:
	if not str(e.get("where", "anywhere")) in here:
		return false
	if not spot_fits(e, player.global_position) and str(e.get("kind", "")) != "feature":
		return false
	if memory.last_outcome(e.id) in e.get("resolved", []):
		return false   # settled for good (a mended fence, a hen that chose)
	if e.has("hours") and not _hour_ok(e.hours):
		return false
	if e.has("weather") and not _weather() in e.weather:
		return false
	if e.has("not_weather") and _weather() in e.not_weather:
		return false
	if state.level < int(e.get("min_level", 1)):
		return false
	if _cooldown.has(e.id) or e.id == _last:
		return false
	if memory.last_day(e.id) == day() and frequency != "chaotic":
		return false
	if e.get("once", false) and memory.times(e.id) > 0:
		return false
	var tier := str(e.get("tier", "ordinary"))
	if tier in ["rare", "legendary"]:
		if not allow_rare:
			return false
	elif str(e.get("category", "")) == "combat":
		if not allow_combat:
			return false
	elif not allow_ambient:
		return false
	var needs: Dictionary = e.get("needs", {})
	for k in needs.get("tally", {}):
		if memory.tally(k) < int(needs.tally[k]):
			return false
	for k in needs.get("chain", {}):
		if memory.chain(k) != int(needs.chain[k]):
			return false
	if needs.has("notoriety") and memory.notoriety() < int(needs.notoriety):
		return false
	if needs.get("title", false) and memory.title() == "":
		return false
	if needs.has("item_kind"):
		var has := false
		for id in state.items:
			if state.item(id).get("kind", "") == needs.item_kind and state.count(id) > 0:
				has = true
		if not has:
			return false
	if needs.has("horse_near"):
		var near := false
		if world.stable:
			for h in world.stable.horses:
				if h.global_position.distance_to(player.global_position) < float(needs.horse_near):
					near = true
		if not near:
			return false
	if needs.get("fog_or_night", false):
		var night := Villager.hour < 5.0 or Villager.hour > 21.0
		if not (night or _weather() == "fog"):
			return false
	match str(e.get("kind", "")):
		"feature":
			return world.features != null and world.features.event.is_empty()
		"encounter":
			return world.expansion and world.expansion.encounters and world.expansion.encounters.can_start()
	return true


## Picks an event for here and now: a tier by its share (ordinary 70%,
## unusual 20%, rare 8%, legendary 2%), then an event within it by weight.
func pick() -> String:
	var here := places(player.global_position)
	var by_tier := {}
	for e: Dictionary in cfg.events:
		if eligible(e, here):
			var t := str(e.get("tier", "ordinary"))
			if not by_tier.has(t):
				by_tier[t] = []
			by_tier[t].append(e)
	if by_tier.is_empty():
		return ""
	var tiers: Dictionary = cfg.get("tiers", {})
	var total := 0.0
	for t in by_tier:
		total += float(tiers.get(t, 1.0))
	var r := rng.randf() * total
	var tier := ""
	for t in by_tier:
		r -= float(tiers.get(t, 1.0))
		if r <= 0.0:
			tier = t
			break
	if tier == "":
		tier = by_tier.keys()[0]
	var list: Array = by_tier[tier]
	var wsum := 0.0
	for e in list:
		wsum += _weight(e)
	var r2 := rng.randf() * wsum
	for e in list:
		r2 -= _weight(e)
		if r2 <= 0.0:
			return e.id
	return list[0].id


func _weight(e: Dictionary) -> float:
	var w := float(e.get("weight", 1.0))
	for k in e.get("weight_tally", {}):
		w += float(e.weight_tally[k]) * memory.tally(k)
	return w


## A clear spot `dist` metres ahead of you: dry, level, not lava, nothing solid there.
func clear_spot(dist: float, e: Dictionary = {}) -> Vector3:
	var fwd := player.body.global_transform.basis.z * Vector3(1, 0, 1)
	if Vector2(player.velocity.x, player.velocity.z).length() > 1.0:
		fwd = player.velocity * Vector3(1, 0, 1)
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	for ring: float in [dist, dist * 0.7, dist * 1.3, dist * 2.0, dist * 3.0]:
		for k in 13:
			var dir := fwd.rotated(Vector3.UP, (k - 6) * 0.3 + (PI if k == 12 else 0.0))
			var p := player.global_position + dir * ring
			if spot_ok(p) and (e.is_empty() or spot_fits(e, p)):
				return Vector3(p.x, data.height(p.x, p.z), p.z)
	return Vector3.INF


func spot_ok(p: Vector3) -> bool:
	var g := data.height(p.x, p.z)
	var at := Vector3(p.x, g, p.z)
	if data.is_water(p.x, p.z) or Water.depth_at(at) > 0.1 or data.is_lava(p.x, p.z):
		return false
	if data.normal(p.x, p.z).y < 0.82:
		return false
	if at.distance_to(player.global_position) < 7.0:
		return false   # never on top of you
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.4
	cap.height = 3.2
	q.shape = cap
	q.transform = Transform3D(Basis(), at + Vector3(0, 1.9, 0))
	for h in player.get_world_3d().direct_space_state.intersect_shape(q, 6):
		var n: Node = h.collider
		if n is CharacterBody3D or (n.get_parent() is Villager):
			continue
		return false   # a wall, a house, a tree, a stall
	return true


## Starts an event now (at `at`, or a clear spot near you). False if it can't run here.
func start(id: String, at := Vector3.INF) -> bool:
	var e: Dictionary = events.get(id, {})
	last_fail = "unknown event" if e.is_empty() else ("another event is running" if busy() else "")
	if last_fail != "":
		return false
	_last = id
	_cooldown[id] = float(e.get("cooldown", cfg.get("cooldown", 900)))
	if e.has("family"):
		note_family(str(e.family), 600.0)
		_cooldown[id] = float(e.get("cooldown", cfg.get("cooldown", 900)))
	match str(e.get("kind", "")):
		"feature":
			var ok: bool = world.features.start_event(str(e.feature))
			if ok:
				memory.record(id, "started", day())
			last_fail = "" if ok else "the feature couldn't start here"
			return ok
		"encounter":
			var ok2: bool = world.expansion.encounters.start(str(e.encounter))
			if ok2:
				memory.record(id, "started", day())
			last_fail = "" if ok2 else "the encounter couldn't start here"
			return ok2
	if at == Vector3.INF:
		var dist: Array = cfg.get("spawn_distance", [11, 18])
		at = clear_spot(rng.randf_range(float(dist[0]), float(dist[1])), e)
	if at == Vector3.INF:
		last_fail = "no clear, fitting spot near you"
		return false
	var ev := WorldEvent.new()
	ev.director = self
	ev.def = e
	ev.anchor = at
	var to_me := (player.global_position - at) * Vector3(1, 0, 1)
	ev.facing = Basis(Vector3.UP, atan2(-to_me.x, -to_me.z)) if to_me.length() > 0.1 else Basis()
	var vs: Array = e.get("variants", [])
	if not vs.is_empty():
		var tot := 0.0
		for v in vs:
			tot += float(v.weight)
		var r := rng.randf() * tot
		for v in vs:
			r -= float(v.weight)
			if r <= 0.0:
				ev.variant = v.id
				break
		if ev.variant == "":
			ev.variant = vs[0].id
	add_child(ev)
	ev.global_position = at
	if not ev.begin():
		last_fail = ev.fail_reason if ev.fail_reason != "" else "its set piece couldn't start here"
		ev.abort()
		active = null
		return false
	active = ev
	ev.finished.connect(func(_o: String) -> void:
		if active == ev:
			active = null)
	return true


## The conversation for one of an event's people (Services, role "event").
func talk(v: Villager) -> Dictionary:
	var ev = v.get_meta("event", null)
	if ev and is_instance_valid(ev):
		return ev.talk(v)
	return {"lines": ["..."]}


## A delivery you agreed to make, if this person is who it's for.
func delivery_talk(v: Villager, lines: Array) -> Dictionary:
	for i in deliveries.size():
		var dv: Dictionary = deliveries[i]
		if (v.role == dv.to or v.id == dv.to) and state.count(dv.item) > 0:
			return {"lines": lines, "choices": ["Hand over the %s" % state.item_name(dv.item), "Later"], "on_choice": func(c: int) -> Dictionary:
				if c != 0:
					return {}
				state.remove_item(dv.item)
				deliveries.remove_at(deliveries.find(dv))
				state.flags["deliveries"] = deliveries
				var rw: Dictionary = dv.get("reward", {})
				state.add_coins(int(rw.get("coins", 0)))
				state.add_xp(int(rw.get("xp", 0)))
				if rep:
					for f in dv.get("rep", {}):
						rep.add(f, float(dv.rep[f]), "a delivery")
				memory.add("helped", 1)
				return {"lines": dv.get("lines", ["Thank you."])}}
	return {}


## What a townsperson says on seeing you (WorldMemory), and now and then a small gift.
func react(v: Villager) -> String:
	if v.role in ["event"] or v.has_meta("event"):
		return ""
	var kid := float(v.cfg.get("scale", 1.0)) < 0.85 or v.id == "kid"
	var place := "tavern" if Villager.places.has("tavern") and v.global_position.distance_to(Villager.places.tavern) < 18.0 else ""
	var line := memory.reaction(v.role, kid, place)
	var g := memory.gift(day())
	if not g.is_empty():
		state.add_item(g[0], 1)
		return g[1]
	return line


## Outfits for event people (ExplorerBody outfit dicts), varied by seed.
func outfit(preset: String, seed_value: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var jitter := func(c: Array) -> Array:
		return [clampf(c[0] + r.randf_range(-0.06, 0.06), 0, 1), clampf(c[1] + r.randf_range(-0.06, 0.06), 0, 1), clampf(c[2] + r.randf_range(-0.06, 0.06), 0, 1)]
	var hair: Array = [[0.12, 0.08, 0.05], [0.35, 0.22, 0.1], [0.6, 0.45, 0.25], [0.75, 0.73, 0.7], [0.5, 0.2, 0.08]][r.randi() % 5]
	var o := {"model": "male", "kit": "peasant", "jacket": [0.45, 0.35, 0.25], "pants": [0.25, 0.2, 0.15], "boots": [0.15, 0.1, 0.08], "hair": hair, "skin": r.randi() % 6, "face": r.randi() % 6, "accessories": []}
	var female := preset.ends_with("_f") or preset in ["bride", "bard_f"]
	if female:
		o.model = "female"
	match preset.trim_suffix("_f"):
		"urchin":
			o.jacket = [0.35, 0.3, 0.22]
			o.accessories = ["cap"]
		"drunk":
			o.jacket = [0.5, 0.3, 0.2]
		"merchant":
			o.jacket = [0.25, 0.4, 0.55]
			o.accessories = ["hat"]
		"noble":
			o.kit = "ranger"
			o.jacket = [0.45, 0.12, 0.3]
			o.pants = [0.15, 0.12, 0.18]
		"bride":
			o.jacket = [0.95, 0.93, 0.9]
			o.pants = [0.9, 0.88, 0.85]
			o.accessories = ["headscarf"]
			o["scarf_color"] = [0.98, 0.96, 0.94]
		"bard":
			o.jacket = [0.7, 0.45, 0.15]
			o.accessories = ["hat"]
		"herald":
			o.kit = "ranger"
			o.jacket = [0.58, 0.08, 0.06]
			o.accessories = ["hat"]
		"convict":
			o.jacket = [0.4, 0.38, 0.35]
			o.pants = [0.3, 0.28, 0.26]
		"guard", "soldier", "soldier_drunk":
			o.kit = "ranger"
			o.jacket = [0.58, 0.08, 0.06]
			o.pants = [0.08, 0.08, 0.09]
			o.accessories = ["helmet", "armor", "sword"]
		"fake_guard":
			o.kit = "ranger"
			o.jacket = [0.5, 0.12, 0.08]
			o.pants = [0.2, 0.18, 0.15]
			o.accessories = ["sword"]
		"veteran":
			o.jacket = [0.35, 0.18, 0.14]
			o.hair = [0.72, 0.7, 0.68]
			o.accessories = ["beard", "cane"]
		"traveller", "storyteller", "physician":
			o.jacket = [0.42, 0.38, 0.3]
			o.accessories = ["hood"] if preset == "storyteller" else ["hat"]
		"priest":
			o.jacket = [0.2, 0.2, 0.22]
			o.pants = [0.18, 0.18, 0.2]
			o.accessories = ["hood"]
			o["hood_color"] = [0.2, 0.2, 0.22]
		"child":
			o.jacket = [0.3 + r.randf() * 0.5, 0.3 + r.randf() * 0.4, 0.3]
		"wizard":
			o.jacket = [0.2, 0.15, 0.5]
			o.accessories = ["hood", "beard"]
			o["hood_color"] = [0.2, 0.15, 0.5]
		"strongman", "woodcutter":
			o.jacket = [0.55, 0.25, 0.15]
			o.accessories = ["beard"]
		"swordsman", "swordswoman", "mercenary", "knight", "knight_b", "black_knight", "outlaw", "hunter_bounty", "bandit":
			o.kit = "ranger"
			o.accessories = ["sword"]
			match preset:
				"swordsman", "swordswoman":
					o.jacket = [0.15, 0.2, 0.3]
					o.accessories = ["sword", "hood"]
				"mercenary":
					o.jacket = [0.35, 0.3, 0.2]
					o.accessories = ["sword", "armor"]
				"knight":
					o.jacket = [0.2, 0.3, 0.6]
					o.accessories = ["sword", "armor", "helmet"]
				"knight_b":
					o.jacket = [0.6, 0.55, 0.2]
					o.accessories = ["sword", "armor", "helmet"]
				"black_knight":
					o.jacket = [0.08, 0.08, 0.09]
					o.pants = [0.06, 0.06, 0.07]
					o.boots = [0.05, 0.05, 0.05]
					o.accessories = ["sword", "armor", "helmet"]
				"outlaw":
					o.jacket = [0.6, 0.12, 0.08]
					o.accessories = ["sword", "hood"]
					o["hood_color"] = [0.55, 0.1, 0.06]
				"hunter_bounty":
					o.jacket = [0.25, 0.22, 0.18]
					o.accessories = ["sword", "hat"]
				"bandit":
					o.jacket = [0.2, 0.18, 0.15]
					o.accessories = ["hood", "sword"]
		"hunter":
			o.kit = "ranger"
			o.jacket = [0.3, 0.4, 0.22]
			o.accessories = ["hood"]
		"sailor":
			o.jacket = [0.25, 0.32, 0.45]
			o.accessories = ["cap"]
		"ghost":
			o.jacket = [0.8, 0.85, 0.9]
	o.jacket = jitter.call(o.jacket)
	return o


## The Wandering Knight wears different armour each time he comes back.
func knight_look() -> String:
	return ["black_knight", "knight", "knight_b"][memory.tally("knight_beaten") % 3]
