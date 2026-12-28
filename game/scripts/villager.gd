class_name Villager
extends Node3D
## A person of the island: a dressed ExplorerBody with a daily habit, a role
## and dialogue. Defined in data/npcs.json; the Story node runs conversations.
##
## Habits (cfg.mode):
##   wander  - strolls a few metres around home (the original villagers)
##   stroll  - walks between random places in town along the streets
##   patrol  - walks a fixed loop of waypoints (guards)
##   work    - stays at a workplace facing a direction, busy (idle_anim)
##   chat    - stands with a partner, talking and gesturing
##   sit     - sits on a bench or at a table
## Guards also fight monsters that come into town, and anyone can be told to
## run for shelter (hide) during an attack.
##
## Daily routine (townsfolk who stroll or wander): some visit the church in the
## morning, many spend the evening outside the tavern, and everyone walks home
## and goes indoors at night, coming back out after dawn.

## Hour of the day (0-24), set by the world each frame.
static var hour := 12.0
## Rain, a storm or a blizzard heavy enough to send strollers indoors (set by the world).
static var bad_weather := false
## data/economy.json: occupations and people's natures (read once).
static var _econ: Dictionary = {}
## Where routines lead: "tavern" and "church" spots, set when the town is built.
static var places := {}
## House doors (where townsfolk go indoors at night), set when the town is built.
static var doors: Array = []
## For each door (same index): a spot inside the house, on its floor, or
## Vector3.INF where there is no room to go into (then they vanish at the door as before).
static var insides: Array = []
## Opens (true) or closes (false) door i: set by the town (Interiors.set_door).
static var door_use: Callable = Callable()
## For each door (same index): the way to it from its town's main street,
## ending at the door, for townsfolk with no street graph (Hanakawa, Kwaeso,
## Lantern Bay); empty for Brickton's doors (Town.route finds those).
static var approaches: Array = []
## For each door (same index): its own opener (a method taking open: bool,
## e.g. Cottage.set_door), or an empty Callable to use door_use / no door.
static var door_hooks: Array = []
## A home door further than this from someone's home isn't theirs (a keep
## wanderer mustn't walk to Brickton at night).
const HOME_REACH := 80.0

var cfg: Dictionary = {}
var id := ""
var display_name := ""
var role := ""
var body: ExplorerBody
var height_at: Callable = func(_x: float, _z: float) -> float: return 0.0
## The same, but no higher than somebody can be who stands so high: (x, z, highest) -> y (WorldData.height_under).
var height_under: Callable
var player: Node3D
var town: Town
var home := Vector3.ZERO
var target := Vector3.ZERO
var path: Array = []
var timer := 0.0
var walking := false
var talking := false
var speak_to := Vector3.INF      ## what they turn to while they talk (INF: you)
var mode := "wander"
var rng := RandomNumberGenerator.new()
var marker: Label3D
var marker_kind := ""
## Set by quests and events: walk to this spot and stay out of sight.
var hiding := false
var hide_spot := Vector3.INF
## Guards: the creature being fought.
var foe: Node3D
var attack_cd := 0.0
var patrol_i := 0
## Somebody else has them for now (Companion, ActOne): called with delta instead of their own
## day, chatter and fears. They still turn to you while you talk.
var driver := Callable()
## A driven person who stays in one place: they rest like everybody else when you are far away.
var local := false
## What they say when you speak to them, ahead of everything but a quest: -> conversation or {}.
var talk_hook := Callable()
## No "Talk to" over them unless you stop and turn to them (somebody who is always at your elbow).
var quiet := false
## Busy with something that must not be interrupted: no "Talk to" at all (a scene is being played).
var deaf := false
## Fewer animation updates when far from the camera (set by Story).
var lod := 0
var _lod_skip := 0
## Where the daily routine has them: "", "home", "tavern" or "church".
var routine := ""
var _base_mode := ""
var _routine_check := 0.0
var _shift := 0.0          ## this person's habits run up to ~40 min early or late
var _likes := {}           ## "tavern" / "church": goes there at all
var _habit_rng := RandomNumberGenerator.new()
var _col: CollisionShape3D
## The chair, bench or pew this person sits on (mode "sit"), once it exists.
var seat: Interactable
var _seated := false
var _seat_look := 0.0
## Home for the night, inside the house (visible to anyone who walks in).
var indoors := false


## Builds the villager. Colours in cfg.outfit are [r, g, b] arrays.
func setup(villager_cfg: Dictionary, seed_value: int) -> void:
	cfg = villager_cfg
	id = cfg.id
	display_name = cfg.name
	role = cfg.get("role", "")
	mode = cfg.get("mode", "wander")
	_base_mode = mode
	rng.seed = seed_value
	# Own generator for habits, so everyone's other randomness stays as it was.
	_habit_rng.seed = seed_value * 7919 + 1
	_shift = _habit_rng.randf_range(-0.7, 0.7)
	_set_nature()
	_likes = {"tavern": _habit_rng.randf() < 0.65, "church": _habit_rng.randf() < 0.4}
	var outfit := {}
	for k in cfg.outfit:
		var v = cfg.outfit[k]
		outfit[k] = Color(v[0], v[1], v[2]) if v is Array and v.size() == 3 and (v[0] is float or v[0] is int) else v
	# Each person gets their own face, skin tone and hair from a seed of their id.
	outfit["seed"] = hash(cfg.get("id", name))
	body = ExplorerBody.new()
	body.outfit = outfit
	body.scale = Vector3.ONE * float(cfg.get("scale", 1.0))
	body.start_asleep = true   # Story wakes it when the player is near enough to see it
	add_child(body)
	home = Vector3(cfg.home[0], 0, cfg.home[1])
	target = home
	timer = rng.randf_range(1.0, 4.0)
	if cfg.get("anvil", false):
		_add_anvil()
	# A solid body so the player bumps into villagers instead of walking through.
	var blocker := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3 * body.scale.x
	cap.height = 1.7 * body.scale.x
	col.shape = cap
	col.position.y = cap.height * 0.5
	blocker.add_child(col)
	add_child(blocker)
	_col = col
	marker = make_marker()
	marker.position.y = MARKER_Y * body.scale.x
	add_child(marker)
	if mode == "sit":
		body.position.y = -0.05
	add_to_group("villagers")


func _add_anvil() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.22, 0.22, 0.24)
	iron.metallic = 0.85
	iron.roughness = 0.45
	var anvil := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.7, 0.18, 0.28)
	anvil.mesh = b
	anvil.material_override = iron
	anvil.position = Vector3(0, 0.66, 0.6)
	add_child(anvil)
	var stand := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.22, 0.57, 0.2)
	stand.mesh = sb
	stand.material_override = ExplorerBody._fabric(Color(0.3, 0.2, 0.12))
	stand.position = Vector3(0, 0.285, 0.6)
	add_child(stand)


## Height of the marker above a villager's feet (metres).
const MARKER_Y := 2.55
## World size of the marker's glyph box up close (metres per pixel at font_size).
const MARKER_PIXEL := 0.0042
## Beyond this distance (metres) a marker stops shrinking on screen.
const MARKER_FAR := 12.0
## Beyond this one it isn't shown: across town, not across the world (a horizon full
## of marks hides the one you are looking for).
const MARKER_SEEN := 150.0
const MARKER_YELLOW := Color(1.0, 0.82, 0.08)
const MARKER_BLUE := Color(0.55, 0.85, 1.0)
## The render layer of the marks (15): cameras leave it out while somebody is talking.
const MARKER_LAYER := 15
static var _marker_font: FontVariation


## A big bold billboard "!" (hidden until set): drawn on top of walls and
## trees so mission givers can be spotted from across town.
static func make_marker(kind := "") -> Label3D:
	if _marker_font == null:
		_marker_font = FontVariation.new()
		_marker_font.base_font = ThemeDB.fallback_font
		_marker_font.variation_embolden = 1.4
	var m := Label3D.new()
	m.font = _marker_font
	m.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	m.font_size = 200
	m.pixel_size = MARKER_PIXEL
	m.outline_size = 34
	m.outline_modulate = Color(0.18, 0.1, 0.0, 0.95)
	m.no_depth_test = true
	m.render_priority = 10
	m.outline_render_priority = 9
	m.double_sided = true
	m.visibility_range_end = MARKER_SEEN
	m.layers = 1 << (MARKER_LAYER - 1)
	m.visible = false
	paint_marker(m, kind)
	return m


## Shows kind ("!" yellow, "?" blue) on a marker, or hides it for "".
static func paint_marker(m: Label3D, kind: String) -> void:
	m.visible = kind != ""
	m.text = kind
	m.modulate = MARKER_YELLOW if kind == "!" else (MARKER_BLUE if kind == "?" else Color(0.85, 0.85, 0.85))


## Keeps a marker readable at any distance d (metres from the camera): real
## size up close, then a constant size on screen so far ones don't vanish.
static func fit_marker(m: Label3D, d: float) -> void:
	var far := d > MARKER_FAR
	var seen := clampf((d - 3.2) / 1.6, 0.0, 1.0)      # (right in front of the view it would fill it)
	m.modulate.a = seen
	m.outline_modulate.a = 0.95 * seen
	m.fixed_size = far
	m.pixel_size = MARKER_PIXEL / MARKER_FAR if far else MARKER_PIXEL


## "!" (quest to offer), "?" (quest to hand in / talk to), "$" (shop) or "" (nothing).
func set_marker(kind: String) -> void:
	if kind == marker_kind:
		return
	marker_kind = kind
	paint_marker(marker, kind)


## Dialogue lines for a context key (original quest stage names, "default",
## "night", or quest-specific keys set in npcs.json; "crowned": once it is settled who has the west).
func lines_for(stage: String) -> Array:
	var all: Dictionary = cfg.get("lines", {})
	if Festival.active and all.has("festival") and stage in ["default", "done"]:
		return all["festival"]
	if all.has("crowned") and stage in ["default", "done"] and IronCrown.settled():
		return all["crowned"]
	if all.has(stage):
		return all[stage]
	if all.has("default"):
		var pool: Array = all["default"]
		# Ambient chatter: one or two lines, different each time.
		if pool.size() > 2:
			var i := rng.randi() % pool.size()
			return [pool[i]]
		return pool
	return all.get("intro", [])


## Freezes the villager facing the player while talking.
func set_talking(on: bool) -> void:
	talking = on
	if body:
		body.heeding = on and speak_to == Vector3.INF
		if not on:
			body.hush()


## Sends the villager to shelter (an attack on the town) or back to normal life.
func set_hiding(on: bool, spot := Vector3.INF) -> void:
	hiding = on
	hide_spot = spot
	path = []
	walking = false
	visible = true
	if _col:
		_col.set_deferred("disabled", false)


func _process(delta: float) -> void:
	if body == null:
		return
	if marker.visible:
		marker.position.y = MARKER_Y * body.scale.x + 0.12 * sin(Time.get_ticks_msec() * 0.004 + home.x)
	if lod > 0 and not driver.is_valid():
		# Far away: update a third as often, with three frames' worth of time.
		_lod_skip = (_lod_skip + 1) % 3
		if _lod_skip != 0:
			return
		delta *= 3.0
	if _seated:
		if is_instance_valid(seat) and mode == "sit":
			_sit_update()
			return
		_seated = false   # the room was cleared: back to the plain pose
		seat = null
		body.position = Vector3(0, -0.05, 0)
		body.rotation = Vector3.ZERO
	if talking and player:
		var to := (player.global_position if speak_to == Vector3.INF else speak_to) - global_position
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 6.0, 0, 1))
		body.play(cfg.get("talk_anim", "Idle_Talking"), 0.3)
		return
	if driver.is_valid():
		_say_t -= delta
		if _say and _say_t <= 0.0:
			_say.visible = false
		driver.call(delta)
		return
	_routine_check -= delta
	if _routine_check <= 0.0:
		_routine_check = 1.0
		_follow_routine()
		_life_check()
		_find_seat()
		_unstick()
		_water_check()
		body.foot_plant = visible and not _seated and mode != "sit"
		if body.plant_exclude.is_empty() and _col:
			body.plant_exclude = [(_col.get_parent() as StaticBody3D).get_rid()]
	if hiding:
		_hide_update(delta)
		return
	if (role == "guard" or defending) and _guard_fight(delta):
		_stick_to_ground()
		return
	timer -= delta
	if walking:
		_walk(delta)
	else:
		_idle(delta)
	_stick_to_ground()


var _yaw_cache := INF
var _yaw_at := Vector3.INF

## Which way to stand while idle at this spot: the authored "face", turned to
## the most open direction if that would look into a wall or a corner; with no
## "face", towards the nearest person within talking distance (chatters), or
## on as before. Re-checked when the person has moved.
func idle_yaw() -> float:
	if _yaw_at != Vector3.INF and _yaw_at.distance_to(global_position) < 0.5:
		if not cfg.has("face") and mode == "chat":
			return _chat_yaw(_yaw_cache)
		return _yaw_cache
	_yaw_at = global_position
	var want: float = deg_to_rad(float(cfg.get("face"))) if cfg.has("face") else rotation.y
	_yaw_cache = open_yaw(want)
	return _yaw_cache


func _chat_yaw(fallback: float) -> float:
	var best := 3.0
	var yaw := fallback
	for v in get_tree().get_nodes_in_group("villagers"):
		if v != self and v.visible:
			var to: Vector3 = v.global_position - global_position
			to.y = 0.0
			if to.length() < best and to.length() > 0.3:
				best = to.length()
				yaw = atan2(to.x, to.z)
	return yaw


## `want`, or the clearest direction near it when a wall is under 1 m away
## at chest height in that direction.
func open_yaw(want: float) -> float:
	if not is_inside_tree():
		return want
	var space := get_world_3d().direct_space_state
	var eye := global_position + Vector3(0, 1.35 * body.scale.x, 0)
	var free := func(yaw: float) -> float:
		var dir := Vector3(sin(yaw), 0, cos(yaw))
		var q := PhysicsRayQueryParameters3D.create(eye + dir * 0.32, eye + dir * 1.6)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.collider as Node).get_parent() is Villager:
			return 1.6   # open, or just another person (chatting partners face each other)
		return eye.distance_to(hit.position)
	if free.call(want) >= 1.0:
		return want
	var best := want
	var best_score := -INF
	for k in 16:
		var yaw := want + k * TAU / 16.0
		var room: float = free.call(yaw)
		var score := room - absf(angle_difference(yaw, want)) * 0.15
		if score > best_score:
			best_score = score
			best = yaw
	return best


## Seated on real furniture: the body is placed by Furniture.seat_transform,
## so the pelvis is on the seat and against the backrest.
func _sit_update() -> void:
	body.global_transform = Furniture.seat_transform(seat, "Sit_Rest", global_position)
	body.scale = Vector3.ONE * float(cfg.get("scale", 1.0))
	body.play("Sit_Rest", 0.4)


var _placed := false
var _unstick_t := 0.0

## True when the spot is clear of walls, furniture and other solid things.
func spot_clear(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26 * body.scale.x
	cap.height = 1.5 * body.scale.x
	q.shape = cap
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.12 + cap.height * 0.5, 0))
	if _col:
		q.exclude = [(_col.get_parent() as StaticBody3D).get_rid()]
	for h in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var n := h.collider as Node
		if n and not n.get_parent() is Villager and not n is CharacterBody3D:
			return false
	return true


## Never left standing inside a wall, a table or a bed: step to the nearest
## clear spot (within 3 m) once placed. Sitters and hidden people are exempt.
func _unstick() -> void:
	# Checked on placement, then every few seconds while nearby (rooms are
	# furnished when you walk in, so a table can appear where someone stands).
	_unstick_t -= 1.0
	if _placed and (_unstick_t > 0.0 or walking or talking):
		return
	if not is_inside_tree() or not visible or mode == "sit":
		return
	_placed = true
	_unstick_t = 4.0
	if spot_clear(global_position):
		return
	for ring in range(1, 8):
		var r := ring * 0.4
		for k in 12:
			var a := k * TAU / 12.0 + ring * 0.3
			var p := global_position + Vector3(cos(a) * r, 0, sin(a) * r)
			p.y = height_at.call(p.x, p.z)
			if absf(p.y - global_position.y) < 0.6 and spot_clear(p):
				global_position = p
				if mode in ["work", "chat", "cheer", "train"] or walking == false:
					home = Vector3(p.x, home.y, p.z)
				return


## Sitters take the nearest real seat by their spot when the room is furnished.
func _find_seat() -> void:
	if mode != "sit" or _seated or not is_inside_tree():
		return
	var s := Furniture.seat_near(get_tree(), global_position, 1.4)
	if s:
		seat = s
		_seated = true
		s.set_meta("taken", id)
		global_position = Vector3(s.global_position.x, s.global_position.y, s.global_position.z)


func _stick_to_ground() -> void:
	var gy: float = height_under.call(global_position.x, global_position.z, global_position.y + 1.4) if height_under.is_valid() else height_at.call(global_position.x, global_position.z)
	if in_water:
		var s := Player.surface_y(global_position)
		if s != -INF and s - gy > 1.25:
			global_position.y = s - 1.3   # swimming: head and shoulders above the water
			return
	var y := gy + float(cfg.get("perch", 0.0))
	# Stairs, ramps, bridges and decks are physical, not in the height map:
	# stand on the highest one within a step of where the feet are.
	if visible and not _seated:
		var top := _surface(Vector3(global_position.x, global_position.y + STEP_UP, global_position.z), minf(gy, global_position.y) - 0.4)
		if top > y:
			y = top
	global_position.y = y


## How high a step (or a stair) people walk up without thinking (m).
const STEP_UP := 0.45

## In deep water (fell in, was pushed, or the lake rose round them)?
var in_water := false
## Someone to face while idle (a brawl or an argument), or null.
var look_at_target: Node3D:
	set(v):
		look_at_target = v
		if body:
			body.watching = v
var _to_shore := false

## Deep water is no place to stand: swim to the nearest shore and carry on from there.
func _water_check() -> void:
	var s := Player.surface_y(global_position)
	var gy: float = height_at.call(global_position.x, global_position.z)
	if s == -INF or s - gy < 0.9:
		if in_water:
			in_water = false
			_to_shore = false
			body.position.y = 0.0
		return
	in_water = true
	if _to_shore and walking and not path.is_empty():
		return
	var best := Vector3.INF
	for ring in range(1, 30):
		for k in 16:
			var a := k * TAU / 16.0
			var p := global_position + Vector3(cos(a), 0, sin(a)) * ring * 2.0
			var g: float = height_at.call(p.x, p.z)
			if g > s - 0.4:
				best = Vector3(p.x, g, p.z)
				break
		if best != Vector3.INF:
			break
	if best == Vector3.INF:
		return
	path = [best]
	walking = true
	_to_shore = true
	hiding = false
	if Water.depth_at(Vector3(home.x, height_at.call(home.x, home.z), home.z)) > 0.9:
		home = best   # their spot is under water now: the shore is home


## Would this spot put them in water over their knees? (Not on a bridge or a jetty over it.)
func _deep_at(p: Vector3) -> bool:
	var s := Player.surface_y(p)
	if s == -INF or s - float(height_at.call(p.x, p.z)) <= 0.9:
		return false
	return _surface(Vector3(p.x, s + 1.5, p.z), s - 0.3) == -INF


## A clear straight walk from here to `p` (nothing solid at knee height between).
func _in_sight(p: Vector3) -> bool:
	var from := global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, Vector3(p.x, p.y + 0.5, p.z))
	q.exclude = _self_rid()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider is CharacterBody3D or (hit.collider as Node).get_parent() is Villager


func _self_rid() -> Array[RID]:
	var ex: Array[RID] = []
	if _col:
		ex.append((_col.get_parent() as StaticBody3D).get_rid())
	return ex


## Height of the highest walkable surface (floor, step, bridge deck) going down from `from` to `lowest`, or -INF.
func _surface(from: Vector3, lowest: float) -> float:
	if not is_inside_tree():
		return -INF
	var q := PhysicsRayQueryParameters3D.create(from, Vector3(from.x, lowest, from.z))
	q.exclude = _self_rid()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.55 or hit.collider is CharacterBody3D or (hit.collider as Node).get_parent() is Villager:
		return -INF
	return (hit.position as Vector3).y


func _idle(_delta: float) -> void:
	if look_at_target and is_instance_valid(look_at_target) and mode in ["stroll", "wander", "visit"]:
		var to := look_at_target.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.15)   # a word with a neighbour
		body.play("Idle_Talking", 0.4)
		return
	match mode:
		"work", "chat", "sit":
			if look_at_target and is_instance_valid(look_at_target):
				var to := look_at_target.global_position - global_position
				rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.15)   # squaring up to someone (World Director brawls)
			else:
				rotation.y = lerp_angle(rotation.y, idle_yaw(), 0.1)
			var anim: String = cfg.get("idle_anim", {"work": "Interact", "chat": "Idle_Talking", "sit": "Sitting_Idle"}[mode])
			body.play(anim, 0.4)
			# Workers step away from the bench now and then and come back.
			if mode == "work" and timer <= 0.0 and float(cfg.get("wander", 0.0)) > 0.2:
				_pick_wander()
		"train", "cheer":
			# Recruits drilling and Pit fighters shadowboxing: one move after another.
			# The fight club's crowd: watches the ring, cheers now and then while a match is on.
			var look := idle_yaw()
			if mode == "cheer" and FightClub.instance:
				var to := FightClub.instance.ring_world() - global_position
				look = atan2(to.x, to.z)
			rotation.y = lerp_angle(rotation.y, look, 0.1)
			body.play(cfg.get("idle_anim", "Idle"), 0.3)
			if timer <= 0.0:
				var moves: Array = cfg.get("moves", ["Cheer"])
				if mode == "train" or FightClub.match_on:
					body.play_once(moves[rng.randi() % moves.size()], 0.1, rng.randf_range(0.9, 1.15))
				timer = rng.randf_range(0.6, 1.6) if mode == "train" else rng.randf_range(1.5, 4.0)
		"visit":
			# Outside the tavern: chatting; at the church: a quiet prayer.
			body.play("Idle" if indoors else ("Pray" if routine == "church" else "Idle_Talking"), 0.4)
		"stroll":
			body.play(cfg.get("idle_anim", "Idle"), 0.3)
			if timer <= 0.0 and town:
				var dest: Vector3 = town.nodes[rng.randi() % town.nodes.size()]
				path = town.route(global_position, dest)
				walking = not path.is_empty()
				timer = rng.randf_range(4.0, 12.0)
		"patrol":
			body.play(cfg.get("idle_anim", "Idle"), 0.3)
			if timer <= 0.0:
				var pts: Array = cfg.get("route", [])
				if pts.size() > 0:
					patrol_i = (patrol_i + 1) % pts.size()
					var dest := Vector3(pts[patrol_i][0], 0, pts[patrol_i][1])
					path = town.route(global_position, dest) if town and cfg.get("streets", true) else [dest]
					path.append(dest)
					walking = true
		_:
			body.play(cfg.get("idle_anim", "Idle"), 0.3)
			if timer <= 0.0 and float(cfg.get("wander", 0.0)) > 0.2:
				_pick_wander()


func _pick_wander() -> void:
	target = home
	for attempt in 4:
		var a := rng.randf() * TAU
		var t := home + Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * float(cfg.get("wander", 0.0))
		t.y = height_at.call(t.x, t.z)
		if not _deep_at(t) and (not is_inside_tree() or (spot_clear(t) and _in_sight(t))):
			target = t   # not into the lake, a stall or behind a wall
			break
	path = [target, home] if mode == "work" else [target]
	walking = true


func _walk(delta: float) -> void:
	if path.is_empty():
		walking = false
		if routine == "home" and not indoors and _home_door() != Vector3.INF and (global_position * Vector3(1, 0, 1)).distance_to(_home_door()) > 2.5:
			return   # held up short of the door (water, a wall): _follow_routine sets off again
		if routine == "home" and not indoors:
			var di := _home_door_index()
			var inside: Vector3 = insides[di] if di >= 0 and di < insides.size() else Vector3.INF
			if inside == Vector3.INF:
				set_hiding(true)   # no room behind this door: indoors, out of sight
				return
			# Through the door (opened, then shut behind them) to their spot inside.
			indoors = true
			_use_door(di)
			var j := hash(id)
			path = [inside + Vector3(((j % 7) - 3) * 0.3, 0, (((j / 7) % 5) - 2) * 0.3)]
			walking = true
			return
		if indoors and routine != "home":
			indoors = false   # out of the door again: on with the day
		timer = rng.randf_range(3.0, 9.0) if mode != "patrol" else rng.randf_range(2.0, 5.0)
		return
	var goal: Vector3 = path[0]
	var to := goal - global_position
	to.y = 0
	if to.length() < 0.5:
		path.pop_front()
		return
	var speed: float = cfg.get("walk_speed", 1.0)
	var dir := _steer(to.normalized(), delta)
	if not in_water and _deep_at(global_position + dir * 0.8):
		path.pop_front()   # deep water ahead: never wander in
		return
	global_position += dir * minf(speed * delta, to.length())
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 5.0, 0, 1))
	var anim: String = cfg.get("walk_anim", "Walk")
	if anim == "Walk_Formal":
		anim = "Walk"
	if in_water and global_position.y > float(height_at.call(global_position.x, global_position.z)) + 0.3:
		body.play("Swim_Fwd", 0.3)
		body.position.y = 0.35
		return
	body.position.y = 0.0
	body.play(anim, 0.3, speed / _anim_speed(anim))


var _blocked_t := 0.0
## The waypoint a way round was last planned for (planned once per waypoint).
var _detoured := Vector3.INF

## Walking past furniture, walls and people instead of through them (only
## while close enough to be seen): slide along whatever is ahead at knee and
## chest height, step aside for someone coming the other way, and give up on
## a waypoint that stays blocked for a few seconds.
func _steer(dir: Vector3, delta: float) -> Vector3:
	if not is_inside_tree():
		return dir
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if _col:
		ex.append((_col.get_parent() as StaticBody3D).get_rid())
	for h in [0.45, 1.2]:
		var from := global_position + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 0.75)
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider is CharacterBody3D:
			continue
		if (hit.normal as Vector3).y > 0.6:
			continue   # rising ground, a step or a ramp: walk on
		var n: Vector3 = hit.normal * Vector3(1, 0, 1)
		if n.length() < 0.1:
			continue
		n = n.normalized()
		var person: bool = (hit.collider as Node).get_parent() is Villager
		var slide := dir - n * dir.dot(n)
		if slide.length() < 0.25 or person:
			slide = Vector3(-dir.z, 0, dir.x) if not person else (Vector3(-dir.z, 0, dir.x) + dir * 0.4)   # keep to the right
		_blocked_t += delta
		if _blocked_t > 0.6 and not person and not path.is_empty() and _detoured != path[0]:
			# A wall across the way: plan the way round it once (PeopleNav), then walk that.
			_blocked_t = 0.0
			var goal: Vector3 = path[0]
			_detoured = goal
			var way := PeopleNav.detour(space, global_position, goal, height_at, ex)
			if not way.is_empty():
				path = way + path
				_detoured = way[0]
			return slide.normalized()
		if _blocked_t > 3.0 and not path.is_empty():
			_blocked_t = 0.0
			path.pop_front()
		return slide.normalized()
	_blocked_t = maxf(0.0, _blocked_t - delta)
	return dir


## Walks (briskly) to the shelter spot, then disappears indoors.
func _hide_update(delta: float) -> void:
	if hide_spot == Vector3.INF:
		_go_indoors()
		return
	var to := hide_spot - global_position
	to.y = 0
	if to.length() < 0.6:
		_go_indoors()
		return
	var dir := _steer(to.normalized(), delta)
	global_position += dir * minf(2.6 * delta, to.length())
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 6.0, 0, 1))
	body.play("Jog_Fwd", 0.2, 2.6 / 3.6)
	_stick_to_ground()


## Guards close in on monsters inside the town and strike at them. Returns
## true while busy fighting.
## Guards can be hurt by raiders (Creature attacks them as a threat):
## below a third of their health they fall back to `fallback` to catch
## their breath, then return; at zero they are wounded and out of the fight
## (sitting against a wall) until the next morning. Never killed.
var max_hp := 120.0
var hp := 120.0
var wounded := false
var fallback := Vector3.INF
var _retreat := 0.0
## Creatures stop attacking a wounded guard (they check `dead`).
var dead: bool:
	get:
		return wounded


## Mortal people (travellers on the road, cfg "mortal": hit points): cut down, they die and lie where they fell (Corpses).
signal died(v: Villager)
var mortal_hp := -1.0


func take_damage(amount: float, from_pos: Vector3, _burn := false, _element := "") -> void:
	if cfg.has("mortal") and not wounded:
		if mortal_hp < 0.0:
			mortal_hp = float(cfg.mortal)
		mortal_hp -= amount
		if not body.busy():
			body.play_once("Hit_Chest", 0.05)
		if mortal_hp <= 0.0:
			wounded = true    # creatures and bandits leave the dead alone (they check `dead`)
			walking = false
			path = []
			set_process(false)
			died.emit(self)
			if Corpses.instance:
				Corpses.instance.add_human(self, body, cfg.get("loot", {}), from_pos)
		return
	if wounded or role != "guard":
		return
	hp -= amount * float(cfg.get("armor", 0.7))
	if not body.busy():
		body.play_once("Hit_Chest", 0.05)
	var away := global_position - from_pos
	away.y = 0
	if away.length() > 0.01:
		global_position += away.normalized() * 0.4
	if hp <= 0.0:
		hp = 0.0
		wounded = true
		foe = null
		body.cancel_action()
		body.play("Sitting_Idle", 0.4)
	elif hp < max_hp * 0.33 and _retreat <= 0.0:
		_retreat = 6.0   # overwhelmed: fall back and regroup


## Morning (or the fight is over): patched up and back on duty.
func recover() -> void:
	wounded = false
	hp = max_hp
	_retreat = 0.0


func _guard_fight(delta: float) -> bool:
	attack_cd -= delta
	if wounded:
		body.play("Sitting_Idle", 0.4)
		return true
	if _retreat > 0.0:
		_retreat -= delta
		var spot := fallback if fallback != Vector3.INF else home
		var back := spot - global_position
		back.y = 0
		if back.length() > 1.0:
			global_position += back.normalized() * minf(3.4 * delta, back.length())
			rotation.y = lerp_angle(rotation.y, atan2(back.x, back.z), clampf(delta * 8.0, 0, 1))
			body.play("Jog_Fwd", 0.2, 3.4 / 3.6)
		else:
			body.play("Sword_Idle", 0.2)
			hp = minf(max_hp, hp + max_hp * 0.08 * delta)   # catching their breath
		if _retreat <= 0.0:
			hp = maxf(hp, max_hp * 0.6)
		return true
	if foe == null or not is_instance_valid(foe) or not foe.alive() or not foe.visible:
		foe = null
		var best := 18.0
		for c in get_tree().get_nodes_in_group("creatures"):
			if c.alive() and c.visible and c.is_hostile_to_player() and (c.quest_tag.begins_with("raid") or c.quest_tag.contains("siege_keep")):
				var d: float = c.global_position.distance_to(global_position)
				if d < best:
					best = d
					foe = c
		# Bandits attacking anyone within sight of the post.
		var seen := 30.0
		for c in get_tree().get_nodes_in_group("foes"):
			if foe == null and c is Node3D and c.has_method("take_hit") and c.alive() and c.visible and c.is_hostile_to_player():
				var d: float = c.global_position.distance_to(global_position)
				if d < seen:
					seen = d
					foe = c
		if foe == null:
			return false
	var to := foe.global_position - global_position
	to.y = 0
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 8.0, 0, 1))
	var reach: float = 1.6 + foe.hit_radius()
	if to.length() > reach:
		global_position += to.normalized() * minf(3.2 * delta, to.length() - reach * 0.8)
		body.play("Jog_Fwd", 0.2, 3.2 / 3.6)
	elif attack_cd <= 0.0 and not body.busy():
		attack_cd = rng.randf_range(1.3, 2.0)
		body.play_once("Sword_Slash" + str(1 + rng.randi() % 2), 0.08, 1.0)
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			if is_instance_valid(foe) and foe.alive() and foe.global_position.distance_to(global_position) < reach + 0.6:
				foe.take_hit(float(cfg.get("guard_damage", 18.0 if role == "guard" else 9.0)), global_position))
	elif not body.busy():
		body.play("Sword_Idle", 0.2)
	return true


static func _anim_speed(anim_name: String) -> float:
	match anim_name:
		"Jog_Fwd":
			return 3.6
		"Sprint":
			return 6.2
		_:
			return 1.45


## Called when the town wakes this person up again after they were too far
## away to simulate: puts them where their day has them by now (home in
## their room at night, out again by day) instead of replaying the walk.
func catch_up() -> void:
	if driver.is_valid():
		return
	if talking or hiding or cfg.get("keep", false) or wanted_routine() == routine:
		return
	var want := wanted_routine()
	var di := _home_door_index()
	var inside: Vector3 = insides[di] if di >= 0 and di < insides.size() else Vector3.INF
	if want == "home" and inside != Vector3.INF:
		routine = "home"
		mode = "visit"
		indoors = true
		var j := hash(id)
		global_position = inside + Vector3(((j % 7) - 3) * 0.3, 0, (((j / 7) % 5) - 2) * 0.3)
		path = []
		walking = false
		_placed = false
	elif routine == "home" and indoors:
		routine = want
		indoors = false
		mode = _base_mode if want == "" else "visit"
		global_position = home if want == "" else places.get(want, home)
		path = []
		walking = false
		_placed = false


## Opens door i, steps through, and shuts it again a moment later.
func _use_door(i: int) -> void:
	var hook: Callable = door_hooks[i] if i >= 0 and i < door_hooks.size() else Callable()
	if hook.is_valid():
		hook.call(true)
	elif door_use.is_valid():
		door_use.call(i, true)
	else:
		return
	get_tree().create_timer(2.6).timeout.connect(func() -> void:
		if hook.is_valid():
			hook.call(false)
		elif door_use.is_valid():
			door_use.call(i, false))


func _go_indoors() -> void:
	visible = false
	if _col:
		_col.set_deferred("disabled", true)   # no invisible body blocking the doorway


# ---------- Daily routine ----------

## What the clock asks of this person now ("" = their usual habit).
func wanted_routine() -> String:
	if not (role == "villager" or cfg.get("keeps_hours", false)) or cfg.get("keep", false) or not (_base_mode in ["stroll", "wander"] or cfg.has("house")) \
			or (marker and marker.visible) or _home_door_index() < 0:
		return ""
	var h := fposmod(hour + _shift, 24.0)
	if h >= 21.5 or h < 6.0 or (bad_weather and _base_mode in ["stroll", "wander"]):
		return "home"
	var o: Dictionary = _econ.get("occupations", {}).get(occupation, {})
	if o.get("market_after", false) and places.has("market") and _near_home(places.market) and h >= float(o.hours[1]) and h < float(o.hours[1]) + 1.5:
		return "market"   # taking the day's work to sell
	if h >= 17.5 and _likes.tavern and places.has("tavern") and _near_home(places.tavern):
		return "tavern"
	if h >= 7.5 and h < 9.5 and _likes.church and places.has("church") and _near_home(places.church):
		return "church"
	return ""


## Brickton's tavern and church are for people who live within a walk of them.
func _near_home(p: Vector3) -> bool:
	return p.distance_to(home * Vector3(1, 0, 1)) < HOME_REACH * 2.0


func _follow_routine() -> void:
	if talking or (hiding and routine != "home"):
		return    # a quest or an attack has them; leave it be
	var want := wanted_routine()
	if want == routine:
		if want == "home" and not hiding and not walking and not indoors:
			_walk_to(_home_door())   # someone brought them back out at night
		return
	var was := routine
	routine = want
	if was == "home" and hiding:
		# Morning: step out of the front door.
		var door := _home_door()
		set_hiding(false)
		global_position = Vector3(door.x, height_at.call(door.x, door.z), door.z)
		_placed = false
	if was == "home" and indoors:
		# Morning: walk out through the front door, then on to the day.
		_use_door(_home_door_index())
		path = [_home_door()]
		walking = true
		var dest: Vector3 = home if want == "" else places.get(want, home)
		if want == "":
			mode = _base_mode
		if town:
			path.append_array(town.route(_home_door(), dest))
		else:
			var back: Array = _approach().duplicate()
			back.reverse()
			path.append_array(back.slice(1))   # back out to the street the way they came
		path.append(dest)
		return
	match want:
		"home":
			_walk_to(_home_door())
		"tavern", "church", "market":
			var spot: Vector3 = places[want] + Vector3(_habit_rng.randf_range(-3.0, 3.0), 0, _habit_rng.randf_range(-1.5, 1.5))
			_walk_to(spot)
		_:
			mode = _base_mode
			_walk_to(home)


func _walk_to(spot: Vector3) -> void:
	if routine != "":
		mode = "visit"
	path = town.route(global_position, spot) if town else []
	if not town and spot == _home_door():
		path = _approach().slice(0, -1)   # by the street and lanes, not through the houses
	path.append(spot)
	walking = true


## The way to this person's front door from their town's main street (world points), or [].
func _approach() -> Array:
	var i := _home_door_index()
	return approaches[i] if i >= 0 and i < approaches.size() else []


func _home_door() -> Vector3:
	var i := _home_door_index()
	return doors[i] if i >= 0 else Vector3.INF


func _home_door_index() -> int:
	if cfg.has("house"):
		return int(cfg.house) if int(cfg.house) < doors.size() else -1
	var best := -1
	for i in doors.size():
		if best < 0 or (doors[i] as Vector3).distance_to(home) < (doors[best] as Vector3).distance_to(home):
			best = i
	if best >= 0 and (doors[best] as Vector3).distance_to(home * Vector3(1, 0, 1)) > HOME_REACH:
		return -1
	return best


# ---------- Nature, work and the people around them ----------

## Two of: friendly, reserved, aggressive, curious, greedy, generous, cowardly,
## brave, suspicious, ambitious, lazy, hardworking (data/economy.json "people",
## else picked from the id so it never changes between plays).
var traits: Array = []
## What they do for a living (data/economy.json "occupations"): farmer, fisher, smith, merchant...
var occupation := "villager"
## Fighting off a raider or a bandit (guards always; brave townsfolk too).
var defending := false
var _last_hour := -1.0
var _say: Label3D
var _say_t := 0.0
var _greet_cd := 0.0
var _chat_cd := 0.0
var _chat_with: Villager
var _fled := false
var _calm_t := 0.0


func _set_nature() -> void:
	if _econ.is_empty():
		_econ = JSON.parse_string(FileAccess.get_file_as_string("res://data/economy.json"))
	var p: Dictionary = _econ.people.get(id, {})
	occupation = p.get("occupation", _econ.role_occupations.get(role, cfg.get("occupation", "villager")))
	traits = p.get("traits", cfg.get("traits", []))
	if traits.is_empty():
		var all: Array = _econ.traits
		var h := absi(hash(id + "nature"))
		var a: String = all[h % all.size()]
		var b: String = all[(h / all.size()) % all.size()]
		var opp: Dictionary = _econ.opposites
		if b == a or opp.get(a, "") == b or opp.get(b, "") == a:
			b = all[(all.find(a) + 3) % all.size()]
		traits = [a, b]
	if "lazy" in traits:
		_shift += 0.6     # up later, home later
	elif "hardworking" in traits:
		_shift -= 0.6


func has_trait(t: String) -> bool:
	return t in traits


## Something said aloud (shown over their head while you're near enough to hear).
func say(text: String, secs := 3.5) -> void:
	if player and player.global_position.distance_to(global_position) > 22.0:
		return
	if _say == null:
		_say = Label3D.new()
		_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_say.font_size = 40
		_say.pixel_size = 0.004
		_say.outline_size = 10
		_say.outline_modulate = Color(0, 0, 0, 0.8)
		_say.width = 900.0
		_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_say.position.y = 2.15 * body.scale.x
		add_child(_say)
	_say.text = text
	_say.visible = true
	_say_t = secs
	body.speak(text)


## Once a second: their trade, the danger round them, a word for you, a word with a neighbour.
func _life_check() -> void:
	var dh := 0.0
	if _last_hour >= 0.0:
		dh = fposmod(hour - _last_hour, 24.0)
		if dh > 2.0:
			dh = 0.0     # a rest or a load: no back pay
	_last_hour = hour
	_say_t -= 1.0
	if _say and _say_t <= 0.0:
		_say.visible = false
	_greet_cd -= 1.0
	_chat_cd -= 1.0
	if talking or indoors:
		return
	_danger_check()
	if hiding:
		return
	# At work: their trade adds to their town's goods (Economy).
	var o: Dictionary = _econ.occupations.get(occupation, {})
	var h := fposmod(hour + _shift, 24.0)
	if dh > 0.0 and o.has("produces") and Economy.instance and routine == "" and h >= float(o.hours[0]) and h < float(o.hours[1]) \
			and (global_position * Vector3(1, 0, 1)).distance_to(home * Vector3(1, 0, 1)) < 15.0:
		Economy.instance.work(occupation, Economy.instance.settlement_near(global_position), dh * (1.25 if "hardworking" in traits else (0.7 if "lazy" in traits else 1.0)))
	if player == null or lod > 0:
		return
	var dp := player.global_position.distance_to(global_position)
	_give_way(dp)
	# You, passing by.
	if dp < 4.0 and _greet_cd <= 0.0 and not walking_with_purpose():
		_greet_cd = 90.0
		if "friendly" in traits or "curious" in traits:
			rotation.y = atan2(player.global_position.x - global_position.x, player.global_position.z - global_position.z)
			say(_greeting())
		elif "suspicious" in traits and dp < 2.5:
			var away := (global_position - player.global_position) * Vector3(1, 0, 1)
			if not walking and away.length() > 0.01 and mode in ["stroll", "wander"]:
				path = [global_position + away.normalized() * 2.5]
				walking = true
			say(["Do I know you?", "Keep your distance, stranger.", "Hm."][hash(id) % 3])
	# A neighbour, passing by.
	if mode in ["stroll", "wander", "visit"] and _chat_cd <= 0.0 and routine != "home" and not ("reserved" in traits and randf() < 0.6):
		for v: Villager in get_tree().get_nodes_in_group("villagers"):
			if v != self and v.visible and not v.talking and not v.hiding and v._chat_cd <= 0.0 and v.mode in ["stroll", "wander", "visit"] \
					and v.global_position.distance_to(global_position) < 3.0:
				_chat(v)
				break


func walking_with_purpose() -> bool:
	return walking and (routine != "" or mode == "patrol")


## Stops for a word with a neighbour: face each other, talk a while (what's dear, the weather, their work, you).
func _chat(v: Villager) -> void:
	_chat_cd = 60.0 + rng.randf() * 60.0
	v._chat_cd = _chat_cd
	for p in [self, v]:
		p.walking = false
		p.timer = 9.0
		p.look_at_target = v if p == self else self
		p.body.play("Idle_Talking", 0.3)
	var lines := _chat_lines(v)
	say(lines[0], 4.0)
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if is_instance_valid(v):
			v.say(lines[1], 4.0))
	get_tree().create_timer(9.0).timeout.connect(func() -> void:
		for p in [self, v]:
			if is_instance_valid(p):
				p.look_at_target = null)


func _chat_lines(v: Villager) -> Array:
	var e := Economy.instance
	var topics := []
	if e:
		var s := e.settlement_at(global_position)
		if s != "":
			var t := e.talk_of(s)
			var gname: String = e.cfg.goods[t.dear].name
			if float(e.danger.get(s, 0.0)) > 0.3:
				topics.append(["Did you hear? Another cart set on, out on the road.", "The guards ought to ride out. %s won't get here by itself." % gname.capitalize()])
			if float(t.dear_f) > 1.3:
				topics.append(["%s costs the earth this week." % gname.capitalize(), "Hale says the carts can't keep up. I say Hale likes his coins."])
	if bad_weather:
		topics.append(["Look at this weather. I'm going in.", "Me too. My roof leaks, mind."])
	match occupation:
		"farmer":
			topics.append(["The barley's coming on, if the crows leave it be.", "And the wolves leave your sheep be."])
		"fisher":
			topics.append(["Nets were heavy this morning.", "Heavy with weed, I'd bet."])
		"merchant":
			topics.append(["Trade's slow. Nobody's buying.", "Nobody's buying at your prices."])
		"smith", "miner":
			topics.append(["Iron's short. I can't forge air.", "Send to the keep. They dig it up by the cartload."])
		"guard":
			topics.append(["Quiet watch.", "Don't say that. It's never quiet after someone says that."])
	if v.occupation != occupation and v.occupation != "villager":
		topics.append(["How's the %s trade?" % v.occupation, "Can't complain. Well, I can. I do."])
	if "greedy" in v.traits:
		topics.append(["You owe me two coppers from last week.", "Do I? I don't remember that."])
	topics.append_array(IronCrown.gossip(global_position))
	topics.append_array(ActTwo.gossip(global_position))
	topics.append_array(ActThree.gossip(global_position))
	topics.append_array(ActFour.gossip(global_position))
	topics.append(["Morning. Or is it afternoon already?", "Feels like evening to my feet."])
	return topics[absi(hash(id + v.id + str(int(hour)))) % topics.size()]


func _greeting() -> String:
	var h := fposmod(hour, 24.0)
	var part := "Morning" if h < 12.0 else ("Afternoon" if h < 18.0 else "Evening")
	if "curious" in traits:
		return ["Where are you headed? Anywhere interesting?", "That's a fine blade. Seen much use?", "You're not from here, are you?"][hash(id + str(int(h))) % 3]
	return ["%s! Lovely to see you." % part, "%s, friend." % part, "Mind the puddles!" if bad_weather else "Fine day for it."][hash(id + str(int(h))) % 3]


## Something dangerous near: the brave (and guards) stand and fight, the cowardly run home first, everyone else when it's close.
func _danger_check() -> void:
	var near := INF
	var threat: Node3D
	for f in get_tree().get_nodes_in_group("foes") + get_tree().get_nodes_in_group("creatures"):
		if not (f is Node3D) or not is_instance_valid(f) or not f.visible:
			continue
		if f.has_method("alive") and not f.alive():
			continue
		if f.has_method("is_hostile_to_player") and not f.is_hostile_to_player():
			continue
		if f is Creature and not ((f as Creature).state == Creature.State.CHASE or (f as Creature).quest_tag.begins_with("raid")):
			continue
		var d := (f as Node3D).global_position.distance_to(global_position)
		if d < near:
			near = d
			threat = f
	if threat and near < 14.0 and ("brave" in traits or "aggressive" in traits) and role in ["villager", "smith", "hunter"] and threat.has_method("take_hit"):
		defending = true
		foe = threat
		if "brave" in traits and near > 6.0:
			say(["To me! Drive it off!", "Not in our town!"][hash(id) % 2], 2.5)
		return
	defending = false
	var fear := 22.0 if "cowardly" in traits else (0.0 if "brave" in traits else 9.0)
	if threat and near < fear and not hiding and role in ["villager", "merchant", "quest_giver", "traveller"] and not cfg.get("keep", false):
		_fled = true
		_calm_t = 12.0
		say(["Run!", "Help! Help!", "Get inside!"][hash(id) % 3], 2.0)
		var door := _home_door()
		set_hiding(true, door if door != Vector3.INF and door.distance_to(global_position) < 60.0 else global_position + (global_position - threat.global_position).normalized() * 15.0)
	elif _fled and (threat == null or near > 30.0):
		_calm_t -= 1.0
		if _calm_t <= 0.0:
			_fled = false
			set_hiding(false)
			visible = true
			if _col:
				_col.set_deferred("disabled", false)


## Standing in your way while you walk into them: a step to one side (the clear one).
func _give_way(dp: float) -> void:
	if walking or talking or _seated or mode == "sit" or dp > 1.6:
		return
	var pushing: bool = player.move_intent.length() > 0.3 or (player.velocity * Vector3(1, 0, 1)).length() > 0.5
	if not pushing:
		return
	var at: Vector3 = (global_position - player.global_position) * Vector3(1, 0, 1)
	var side := Vector3(-at.z, 0, at.x).normalized()
	for sgn in [1.0, -1.0]:
		var to: Vector3 = global_position + side * sgn * 1.4
		to.y = height_at.call(to.x, to.z)
		if spot_clear(to):
			path = [to]
			walking = true
			timer = 4.0
			return
