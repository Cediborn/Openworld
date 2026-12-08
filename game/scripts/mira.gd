class_name Mira
extends Node
## Mira Vale, lantern-maker of Lantern Bay (data/mira.json): warm, teasing,
## independent, fond of the sea and afraid of dark caves. Her day: the
## lantern stall on the shore by Old Pell's pier, the end of the pier at
## sunset, home to her cottage at night (home early in a storm or when
## something terrible is in the sky).
##
## Getting to know her: a storm washed her lantern lens out to Heron Rock
## (row out in a boat: it's too heavy to swim back with). Then talk, and
## bring gifts she likes (fish, festival food, a red glass lantern): each
## counts once a day, so it can't be ground out. Fond enough, she'll go to
## the Lantern Festival with you: she walks with you, cheers you on at the
## games, watches the fireworks, and under them you can ask her to be more
## than friends. A yes ends in a kiss (and "Kiss" is something you can ask
## for afterwards). Together: new greetings, sunset meetings on the pier
## that leave you Well Rested, visits to your room at the keep, and she'll
## wave you off before the siege. You can end it; she's hurt for a few days,
## then herself again. Everything is kept in GameState.flags "mira".

static var instance: Mira

var cfg: Dictionary = {}
var world: Node
var state: GameState
var player: Player
var hud: Hud
var story: Story
var v: Villager
var lens: Interactable
var stall: Node3D
var place := ""              # "stall", "pier", "home", "keep", "date", "siege"
var _check := 0.0
var _cheer_t := 0.0
var _said_cheer := false
var _last_siege := -1
var _wave_t := 0.0
## A working woman of the shore, not a maid or a lady: honey-blonde hair worn
## long with a side braid tied in lantern red, a rust-ochre linen blouse under a
## dark laced leather bodice, charcoal trousers and tall boots.
const OUTFIT := {"model": "female", "kit": "peasant", "hair_style": "long", "jacket": [0.5, 0.2, 0.06], "pants": [0.12, 0.11, 0.11],
	"boots": [0.3, 0.19, 0.11], "hair": [0.92, 0.78, 0.47], "braid_tie": [0.75, 0.12, 0.08], "skin": 1, "face": 3,
	"accessories": ["braid"]}


func setup(w: Node) -> void:
	instance = self
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/mira.json"))
	world = w
	state = w.state
	player = w.player
	hud = w.hud
	story = w.story
	_build_stall()
	var st: Array = cfg.stall
	# Her own id: "mira" is Mira Vane, the Brickton quest-giver (data/npcs.json); sharing it
	# sent that quest's markers and talk steps to the wrong woman.
	v = story.spawn_villager({"id": "mira_vale", "name": "Mira Vale", "role": "lantern_maker", "mode": "work", "home": [st[0], st[1]], "wander": 0.0,
		"keep": true, "idle_anim": "Interact", "outfit": OUTFIT, "face": float(cfg.stall_yaw), "walk_speed": 1.2,
		"lines": {"default": ["Mind the glass!"]}}, 7071)
	_build_lens()


# ---------- Saved state ----------

func m() -> Dictionary:
	if not state.flags.has("mira") or not state.flags["mira"] is Dictionary:
		state.flags["mira"] = {"stage": "", "affection": 0}
	return state.flags["mira"]


func stage() -> String:
	return str(m().get("stage", ""))


func affection() -> int:
	return int(m().get("affection", 0))


func add_affection(n: int, why := "") -> void:
	var a := clampi(affection() + n, 0, 100)
	m()["affection"] = a
	if n > 0 and why != "":
		hud.toast("Mira: %s (+%d)" % [why, n], "rep")
	state.changed.emit()


func _day() -> int:
	return world.sky.day if world.sky else 0


func _milestone(id: String) -> void:
	var ms: Array = m().get("milestones", [])
	if not ms.has(id):
		ms.append(id)
		m()["milestones"] = ms


# ---------- The stall, the cottage, the lens ----------

func _build_stall() -> void:
	var data: WorldData = world.data
	var st := Vector3(cfg.stall[0], 0, cfg.stall[1])
	st.y = data.height(st.x, st.z)
	stall = Node3D.new()
	world.add_child(stall)
	stall.global_position = st
	stall.rotation.y = deg_to_rad(float(cfg.stall_yaw))
	Structures.market_stall(stall, Vector3(0, 0, -1.2), 0.0, Color(0.62, 0.12, 0.08), [Color(1.0, 0.7, 0.3), Color(0.9, 0.3, 0.2), Color(0.95, 0.85, 0.5)])
	# Lanterns of every colour hanging from the awning (they glow at night).
	var cols := [Color(1.0, 0.45, 0.2), Color(1.0, 0.8, 0.3), Color(0.5, 0.8, 1.0), Color(0.9, 0.35, 0.55), Color(0.6, 1.0, 0.6)]
	for k in 5:
		var p := Vector3(-1.2 + k * 0.6, 1.9, -0.4)
		Structures.cyl(stall, 0.005, 0.005, 0.3, p + Vector3(0, 0.2, 0), Structures.plain(Color(0.1, 0.1, 0.1)))
		var l := Structures.sphere(stall, 0.14, p, Structures.glow_mat(cols[k], 1.6), Vector3(1, 1.3, 1))
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_cottage()


# ---------- Her cottage ----------
# Modelled in Blender (tools/blender/mira_cottage.py); sizes here follow it.
# Local frame: +z is the front (the door), x across, y up from the floor stone.
const COTTAGE := "res://assets/village/mira_cottage.glb"
const C_W := 6.4
const C_D := 5.0
const C_T := 0.24
const C_FLOOR := 0.15
const C_TOP := 2.85
const C_DOOR_X := -1.3
const C_DOOR_W := 1.1
## Her cottage (Node3D at its centre, door facing local +z) and its door.
var cottage: Node3D
var _door_hinge: Node3D
var _door_open := false
var _door_prompt: Interactable
## Outside the door, just inside it, and her chair by the fire (world points).
var door_out := Vector3.ZERO
var door_in := Vector3.ZERO
var fireside := Vector3.ZERO
var _inside := false


## Shared photo materials for the model's slots (one material per slot for every instance).
static func cottage_material(slot: String) -> Material:
	match slot:
		"Plaster":
			return Structures.tex_mat_any(["white_plaster_rough_01", "plastered_stone_wall"], Color(1.3, 1.25, 1.12) if not ResourceLoader.exists(Structures.TEX + "white_plaster_rough_01/albedo.jpg") else Color(1.05, 1.0, 0.92), 0.5)
		"Timber":
			return Structures.tex_mat_any(["dark_wooden_planks", "weathered_brown_planks"], Color(0.5, 0.38, 0.28), 0.9)
		"Stone":
			return Structures.tex_mat_any(["castle_wall_slates", "castle_brick_07"], Color(0.82, 0.8, 0.76), 0.6)
		"Roof":
			return Structures.tex_mat("clay_roof_tiles_02", Color(0.95, 0.72, 0.6), 0.55)
		"Floor":
			return Structures.tex_mat_any(["wood_planks", "weathered_brown_planks"], Color(0.7, 0.55, 0.4), 0.8)
		"Glass":
			return Structures.glow_mat(Color(1.0, 0.78, 0.45), 0.6)
		"Iron":
			return Structures.plain(Color(0.1, 0.1, 0.11), 0.5, 0.6)
		"Flowers":
			return Structures.plain(Color(0.85, 0.3, 0.35), 0.8)
		"Leaves":
			return Structures.plain(Color(0.25, 0.45, 0.2), 0.9)
	return Structures.plain(Color(0.6, 0.6, 0.6))


func _build_cottage() -> void:
	var data: WorldData = world.data
	var c := Vector3(cfg.cottage[0], 0, cfg.cottage[1])
	var yaw := deg_to_rad(float(cfg.stall_yaw))
	var basis := Basis(Vector3.UP, yaw)
	# Stand it on the highest ground under it, with as many steps at the door as that takes.
	var top := -INF
	for sx in [-0.5, 0.0, 0.5]:
		for sz in [-0.5, 0.0, 0.5]:
			var q := c + basis * Vector3(sx * C_W, 0, sz * C_D)
			top = maxf(top, data.terrain_height(q.x, q.z))
	c.y = top - C_FLOOR + 0.12
	cottage = Node3D.new()
	world.add_child(cottage)
	cottage.global_transform = Transform3D(basis, c)
	var model: Node3D = (load(COTTAGE) as PackedScene).instantiate()
	cottage.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var slot := m.surface_get_material(i).resource_name if m.surface_get_material(i) else ""
			(mi as MeshInstance3D).set_surface_override_material(i, cottage_material(slot))
	var front := C_D * 0.5
	var door_ground := data.terrain_height((c + basis * Vector3(C_DOOR_X, 0, front + 0.9)).x, (c + basis * Vector3(C_DOOR_X, 0, front + 0.9)).z)
	# Evenly spaced steps from the ground up to the floor, none higher than 0.12 m (you can walk up them).
	var rise := c.y + C_FLOOR - door_ground
	var steps := clampi(ceili(rise / 0.12) - 1, 0, 10)
	var stone := cottage_material("Stone")
	for k in steps:
		var h := C_FLOOR - rise * (k + 1) / (steps + 1)
		Structures.box(cottage, Vector3(1.5, h + 1.0, 0.36), Vector3(C_DOOR_X, (h - 1.0) * 0.5, front + 0.3 + k * 0.36), stone, Vector3.ZERO, true)
	# Solid walls (a gap for the door), the chimney, the floor and the plinth.
	var wall_h := C_TOP - C_FLOOR
	var wy := C_FLOOR + wall_h * 0.5
	var dl := C_DOOR_X - C_DOOR_W * 0.5
	var dr := C_DOOR_X + C_DOOR_W * 0.5
	Structures.collider(cottage, Vector3(dl + C_W * 0.5, wall_h, C_T), Vector3((dl - C_W * 0.5) * 0.5, wy, front - C_T * 0.5))
	Structures.collider(cottage, Vector3(C_W * 0.5 - dr, wall_h, C_T), Vector3((dr + C_W * 0.5) * 0.5, wy, front - C_T * 0.5))
	Structures.collider(cottage, Vector3(dr - dl, C_TOP - 2.25, C_T), Vector3(C_DOOR_X, (2.25 + C_TOP) * 0.5, front - C_T * 0.5))
	Structures.collider(cottage, Vector3(C_W, wall_h, C_T), Vector3(0, wy, -front + C_T * 0.5))
	for sx in [-1.0, 1.0]:
		Structures.collider(cottage, Vector3(C_T, wall_h, C_D), Vector3(sx * (C_W * 0.5 - C_T * 0.5), wy, 0))
	Structures.collider(cottage, Vector3(0.9, 7.0, 1.1), Vector3(C_W * 0.5 + 0.35, 2.6, -0.9))
	Structures.collider(cottage, Vector3(0.45, 1.3, 1.5), Vector3(C_W * 0.5 - C_T - 0.22, C_FLOOR + 0.65, -0.9))   # hearth
	Structures.collider(cottage, Vector3(C_W + 0.24, 1.0, C_D + 0.24), Vector3(0, C_FLOOR - 0.5, 0))
	data.add_floor(Vector2(c.x, c.z), yaw, Vector2(C_W, C_D), c.y + C_FLOOR)
	# The door: a plank leaf on a hinge at the left of the doorway, swinging in.
	_door_hinge = Node3D.new()
	cottage.add_child(_door_hinge)
	_door_hinge.position = Vector3(dl + 0.04, C_FLOOR, front - C_T * 0.5)
	var leaf := Structures.box(_door_hinge, Vector3(C_DOOR_W - 0.1, 2.05, 0.07), Vector3((C_DOOR_W - 0.1) * 0.5, 1.03, 0), Structures.wood(Color(0.42, 0.28, 0.18)))
	Structures.box(leaf, Vector3(0.9, 0.08, 0.02), Vector3(0, 0.6, 0.045), cottage_material("Iron"))
	Structures.box(leaf, Vector3(0.9, 0.08, 0.02), Vector3(0, -0.6, 0.045), cottage_material("Iron"))
	Structures.collider(_door_hinge, Vector3(C_DOOR_W - 0.1, 2.05, 0.07), Vector3((C_DOOR_W - 0.1) * 0.5, 1.03, 0))
	_door_prompt = Interactable.new("Open the door", 2.0, func(_n: Interactable) -> void: set_door(not _door_open))
	cottage.add_child(_door_prompt)
	_door_prompt.position = Vector3(C_DOOR_X, C_FLOOR + 1.0, front + 0.35)
	var inner := Interactable.new("Close the door", 1.6, func(_n: Interactable) -> void: set_door(not _door_open))
	cottage.add_child(inner)
	inner.position = Vector3(C_DOOR_X, C_FLOOR + 1.0, front - 0.7)
	_door_prompt.set_meta("twin", inner)
	set_door(false, true)
	# Inside: her bed, a table, the hearth and her chair by it, her workbench of lanterns.
	var room := Node3D.new()
	cottage.add_child(room)
	room.position.y = C_FLOOR
	var wood := Structures.wood(Color(0.55, 0.4, 0.28))
	Furniture.bed(room, Vector3(-2.25, 0, -1.15), 0.0, Color(0.62, 0.14, 0.1), wood, 1.0, "private")
	Furniture.chest(room, Vector3(-2.25, 0, 0.3), 0.0, wood)
	Furniture.table(room, Vector3(-0.2, 0, -1.35), 0.0, wood, 2)
	Furniture.rug(room, Vector3(0.6, 0, 0.3), Vector2(2.2, 1.6), Color(0.6, 0.22, 0.12))
	Furniture.chair(room, Vector3(1.75, 0, 0.35), -PI * 0.5 + 0.5, wood)
	Furniture.workbench(room, Vector3(1.4, 0, 1.75), PI, wood)
	var lcols := [Color(1.0, 0.45, 0.2), Color(1.0, 0.8, 0.3), Color(0.5, 0.8, 1.0), Color(0.9, 0.35, 0.55)]
	for k in 4:
		var g := Structures.sphere(room, 0.1, Vector3(0.75 + k * 0.42, 1.02, 1.7), Structures.glow_mat(lcols[k], 1.2), Vector3(1, 1.3, 1))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Furniture.shelf(room, Vector3(-2.8, 0, 1.4), PI * 0.5, wood, RandomNumberGenerator.new(), "jars")
	Furniture.fire(room, Vector3(C_W * 0.5 - C_T - 0.25, 0.2, -0.9), 0.75)
	Structures.flame_light(room, Vector3(0.6, 2.3, 0.2), Color(1.0, 0.72, 0.42), 0.7, 5.5)
	door_out = cottage.to_global(Vector3(C_DOOR_X, 0, front + 1.0 + steps * 0.36))
	door_in = cottage.to_global(Vector3(C_DOOR_X, C_FLOOR, front - 1.0))
	fireside = cottage.to_global(Vector3(1.75, C_FLOOR, 0.35))


## Opens (true) or shuts her front door (it swings into the room).
func set_door(open: bool, instant := false) -> void:
	_door_open = open
	var angle := deg_to_rad(-100.0) if open else 0.0
	if instant:
		_door_hinge.rotation.y = angle
	else:
		var tw := create_tween()
		tw.tween_property(_door_hinge, "rotation:y", angle, 0.6).set_trans(Tween.TRANS_SINE)
		if world.audio and player and player.global_position.distance_to(cottage.global_position) < 18.0:
			world.audio.sfx("door", -8.0)
	_door_prompt.label = "Close the door" if open else "Open the door"
	(_door_prompt.get_meta("twin") as Interactable).label = "Close the door" if open else "Open the door"


## Through her own front door: opened, walked through, shut behind her.
func _through_door(to_inside: bool, then: Vector3) -> void:
	set_door(true)
	v.path = [door_in, then] if to_inside else [door_in] + _around_stall(door_out, Vector3(then.x, 0, then.z))
	v.walking = true
	_inside = to_inside
	get_tree().create_timer(5.0).timeout.connect(func() -> void:
		if is_instance_valid(v) and v.global_position.distance_to(door_in) > 1.6 and v.global_position.distance_to(door_out) > 1.2:
			set_door(false))


func _build_lens() -> void:
	var fishing: Fishing = world.expansion.fishing if world.expansion else null
	var lvl := fishing.bay_level if fishing else -3.6
	var vis := Node3D.new()
	Structures.cyl(vis, 0.18, 0.22, 0.32, Vector3(0, 0.16, 0), Structures.plain(Color(0.7, 0.55, 0.25), 0.3, 0.8))
	Structures.sphere(vis, 0.15, Vector3(0, 0.4, 0), Structures.glow_mat(Color(1.0, 0.85, 0.5), 1.5))
	lens = Interactable.new("Pick up the lantern head", 2.0, func(_n: Interactable) -> void: _take_lens())
	world.add_child(lens)
	lens.add_child(vis)
	lens.visual = vis
	lens.global_position = Vector3(cfg.lens_at[0], lvl + 0.75, cfg.lens_at[1])
	_sync_lens()


func _sync_lens() -> void:
	var want := stage() == "met" and state.count("lantern_head") == 0
	lens.enabled = want
	lens.visible = want
	lens.set_beacon(want)


func _take_lens() -> void:
	var fishing: Fishing = world.expansion.fishing if world.expansion else null
	var by_boat := fishing != null and fishing.boat != null and fishing.boat.global_position.distance_to(lens.global_position) < 10.0
	if not by_boat:
		story.open({"speaker": "", "lines": ["A heavy brass lantern head, its big lens wedged in the rocks. It's far too heavy to swim back with. You'll need a boat: Old Pell hires them out on the pier."]})
		return
	state.add_item("lantern_head", 1)
	_sync_lens()
	hud.toast("Take it back to Mira at her stall.", "quest")


# ---------- Her day ----------

func _process(delta: float) -> void:
	if v == null or not is_instance_valid(v):
		return
	_check -= delta
	_wave_t -= delta
	_festival_cheer(delta)
	if _check > 0.0:
		return
	_check = 0.5
	if m().get("stage", "") == "broken" and _day() - int(m().get("broken_day", 0)) >= int(cfg.breakup_days):
		m()["stage"] = "friend"   # she's herself again
		_milestone("forgave")
	v.set_marker("!" if stage() == "" else ("?" if stage() == "met" and state.count("lantern_head") > 0 else ""))
	_siege_watch()
	var want := _wanted_place()
	if want != place:
		_go(want)
	_home_update()


## Her walk home: at the door she lets herself in; at her chair she sits down by the fire.
## While she's too far from you to be simulated (the town sleeps far people),
## she's simply where her day has her: no frozen walk to find her stuck in.
func _home_update() -> void:
	if v.process_mode == Node.PROCESS_MODE_DISABLED and not v.talking:
		v.path = []
		v.walking = false
		if place == "home" and not _inside:
			v.global_position = fireside
			_inside = true
			v.mode = "sit"
			if has_meta("going_home"):
				remove_meta("going_home")
			if _door_open:
				set_door(false, true)
		elif place in ["stall", "pier"] and (_inside or v.global_position.distance_to(v.home) > 2.0):
			_inside = false
			v.global_position = Vector3(v.home.x, world.data.height(v.home.x, v.home.z), v.home.z)
		return
	if place != "home":
		if has_meta("going_home"):
			remove_meta("going_home")
		return
	if has_meta("going_home") and v.global_position.distance_to(door_out) < 1.2:
		remove_meta("going_home")
		_through_door(true, fireside)
	elif has_meta("going_home") and not v.walking:
		_walk(door_out)   # held up on the way: on again
	elif _inside and not v.walking and v.mode != "sit" and v.global_position.distance_to(fireside) < 1.5:
		v.mode = "sit"   # takes the chair by the hearth (Villager._find_seat)


func _wanted_place() -> String:
	var h: float = Villager.hour
	if _wave_t > 0.0:
		return "siege"
	if Festival.active and int(m().get("invited_day", -1)) == _day():
		return "date"
	var wk: String = world.weather.kind if world.weather else "clear"
	if wk == "storm" or (WorldDirector.instance and WorldDirector.instance.active and str(WorldDirector.instance.active.def.id) in ["blood_moon", "sky_shadow"]):
		return "home"
	var hr: Dictionary = cfg.hours
	if h >= float(hr.stall[0]) and h < float(hr.stall[1]):
		return "stall"
	if h >= float(hr.pier[0]) and h < float(hr.pier[1]):
		# Some evenings she comes up to your room at the keep instead.
		if stage() == "dating" and state.has_flag("keep_room") and m().get("visits", false) and _day() % 2 == 0:
			return "keep"
		return "pier"
	return "home"


func _go(want: String) -> void:
	var was := place
	place = want
	var data: WorldData = world.data
	if v.hiding:
		v.set_hiding(false)   # an older save had her vanish at the door: she's inside now
		v.global_position = fireside
		_inside = true
	var leaving := _inside and want != "home"
	if v.mode == "sit":
		v.mode = "work"
	v.cfg.idle_anim = "Idle"
	match want:
		"stall":
			var st := Vector3(cfg.stall[0], 0, cfg.stall[1])
			v.home = st
			v.cfg.idle_anim = "Interact"
			v.cfg.face = float(cfg.stall_yaw)
			_walk(st)
			if leaving:
				_through_door(false, st)
		"pier":
			var pp := Vector3(cfg.pier[0], 0, cfg.pier[1])
			v.home = pp
			v.cfg.face = 120.0   # out over the water, towards the sunset
			_walk(pp)
			if leaving:
				_through_door(false, pp)
		"home":
			# Home through her own front door, to her chair by the fire (you can call on her).
			v.home = fireside
			if not _inside:
				v.path = _around_stall(v.global_position, door_out)
				v.walking = true
				_inside = false
				set_meta("going_home", true)
		"keep":
			_inside = false
			var room: Node3D = world.expansion.fortress.hero_room if world.expansion and world.expansion.fortress else null
			if room and player.global_position.distance_to(room.global_position) > 30.0:
				v.global_position = room.global_position + Vector3(0.6, 0.1, 0.6)
				v.home = v.global_position
				v.cfg.idle_anim = "Sitting_Idle"
			else:
				place = was
		"date":
			v.cfg.walk_speed = 2.2
			if was != "date":
				hud.toast("Mira will be waiting for you at the Lantern Festival.", "quest")
		"siege":
			_inside = false
			var gate := Vector3(-84.0, 0, 145.0)
			v.global_position = Vector3(gate.x, data.height(gate.x, gate.z), gate.z)
			v.home = v.global_position
			v.cfg.idle_anim = "Wave"
	m()["place"] = place


func _walk(to: Vector3) -> void:
	v.path = _around_stall(v.global_position, Vector3(to.x, 0, to.z))
	v.walking = true


## The way from `from` to `to`, round the end of her stall's counter rather
## than through it (she works behind it; it's solid).
func _around_stall(from: Vector3, to: Vector3) -> Array:
	var st := Vector3(cfg.stall[0], 0, cfg.stall[1])
	var pts: Array = []
	var side := func(near: Vector3) -> Vector3:
		var a := stall.to_global(Vector3(1.9, 0, 0))
		var b := stall.to_global(Vector3(-1.9, 0, 0))
		return a if a.distance_to(near) < b.distance_to(near) else b
	if Vector2(from.x - st.x, from.z - st.z).length() < 1.5:
		pts.append(side.call(to))
	if Vector2(to.x - st.x, to.z - st.z).length() < 1.5:
		pts.append(side.call(from if pts.is_empty() else pts[-1]))
	pts.append(to)
	return pts


## On the date she walks with you (and waits by the keep's festival court until you come).
func _date_update() -> void:
	var p := player.global_position
	var court := Vector3(-120.0, 0, 145.0)
	if not m().get("date_met", false):
		if v.global_position.distance_to(court) > 4.0 and not v.walking:
			_walk(court)
		if p.distance_to(v.global_position) < 12.0:
			m()["date_met"] = true
			story.open({"speaker": "Mira Vale", "lines": ["You came! I was starting to think I'd have to win the arm-wrestling myself. Come on, I want a skewer before they're gone."]}, v)
		return
	if v.global_position.distance_to(p) > 2.6:
		v.path = [p]
		v.walking = true
		v.cfg.walk_speed = 1.6 if v.global_position.distance_to(p) < 4.0 else 3.6
		v.cfg.walk_anim = "Walk" if v.global_position.distance_to(p) < 4.0 else "Jog_Fwd"


func _festival_cheer(delta: float) -> void:
	if place != "date":
		return
	_date_update()
	# She cheers you on at the games.
	var at_game: bool = player.controller is Node and Festival.instance != null and (player.controller as Node).get_parent() == Festival.instance
	if at_game:
		_cheer_t -= delta
		if _cheer_t <= 0.0:
			_cheer_t = 2.2
			v.body.play_once("Cheer", 0.1)
			if not _said_cheer:
				_said_cheer = true
				hud.toast("Mira: Go on! You've got this! ...Probably!", "")
	else:
		_said_cheer = false


func _siege_watch() -> void:
	var siege: Siege = world.expansion.siege if world.expansion else null
	if siege == null:
		return
	var s := siege.step()
	if s != _last_siege and s == Siege.S_NIGHT and stage() == "dating" and not m().get("siege_wave", false):
		m()["siege_wave"] = true
		_wave_t = 90.0
		hud.toast("Mira is at the keep's gate, waving: \"Come back in one piece. I mean it.\"", "quest")
	_last_siege = s


# ---------- Talking ----------

func talk(_v: Villager) -> Dictionary:
	state.flags["met:mira"] = true
	match stage():
		"":
			return {"lines": ["Mind the glass! Oh, sorry, you're not the gull. There's a gull. We have a feud.",
				"I'm Mira. I make the lanterns for the bay: the pier, the boats, half the keep. Or I would, if last night's wind hadn't stolen my big lantern head right off the stall.",
				"It's out on Heron Rock, I can see it glinting. Too heavy to swim with, and Pell won't row me out there for less than a week's pay. I don't suppose...?"],
				"choices": ["I'll fetch it for you", "Not right now"], "on_choice": func(i: int) -> Dictionary:
					if i == 0:
						m()["stage"] = "met"
						_milestone("met")
						_sync_lens()
						state.add_note("rumour", "Mira's lantern head", "Mira Vale's big lantern head blew out to Heron Rock. A boat from Old Pell on the pier will get you there.")
						return {"lines": ["Really? You're a treasure. Take a boat from Pell, it's on the rock's east side. And don't drop it in the lake, it's my best one."]}
					return {"lines": ["Fair enough. I'll be here. Glaring at the gull."]}}
		"met":
			if state.count("lantern_head") > 0:
				return {"lines": ["Is that...? It is! You actually brought it back!"], "choices": ["Here you go"], "on_choice": func(_i: int) -> Dictionary:
					state.remove_item("lantern_head")
					m()["stage"] = "friend"
					add_affection(int(cfg.affection.lens), "she's delighted")
					_milestone("lens")
					state.add_item("mira_lantern", 1)
					if world.expansion and world.expansion.rep:
						world.expansion.rep.add("bay", 3, "helped Mira")
					if WorldDirector.instance:
						WorldDirector.instance.memory.add("helped", 1)
					return {"lines": ["Not a scratch on it. Here, take this one, I made it the night I couldn't sleep. It's the best lantern in Lantern Bay, and that's not modesty, it's just true.",
						"Come by any time. I mean that. Bring fish. I mean that too."]}}
			return {"lines": ["Still out on Heron Rock, glinting at me. Pell's on the pier if you need a boat."]}
		"broken":
			return {"lines": ["Hi. I'm... I'm all right. I just need a few days. The lanterns don't make themselves."]}
	return _menu()


func _menu() -> Dictionary:
	var lines := [_greeting()]
	var opts: Array = []
	var acts: Array[Callable] = []
	opts.append("Chat")
	acts.append(_chat)
	opts.append("Give her a gift")
	acts.append(_gift_menu)
	var day := _day()
	var fest: Festival = Festival.instance
	if stage() != "dating" and affection() >= int(cfg.invite_needs) and fest and fest.days_until(day) == 0 and int(m().get("invited_day", -1)) != day and not Festival.active:
		opts.append("Come to the Lantern Festival with me tonight?")
		acts.append(func() -> Dictionary:
			m()["invited_day"] = day
			m()["date_met"] = false
			m()["asked_day"] = -1
			_milestone("invited")
			return {"lines": ["*goes a bit pink* ...With you? Yes. Yes, all right. Meet me by the festival court when the lanterns go up. Don't be late, or I'll go with the gull."]})
	if Festival.active and place == "date" and Villager.hour >= 20.5 and int(m().get("asked_day", -1)) != day and stage() != "dating":
		opts.append("Under the fireworks... (tell her how you feel)")
		acts.append(_ask_out)
	if stage() == "dating":
		opts.append("Kiss")
		acts.append(func() -> Dictionary:
			kiss.call_deferred()
			return {})
		if place == "pier" and int(m().get("sunset_day", -1)) != day:
			opts.append("Watch the sunset with her")
			acts.append(_sunset)
		if state.has_flag("keep_room") and not m().get("visits", false):
			opts.append("Come and visit me at the keep sometime")
			acts.append(func() -> Dictionary:
				m()["visits"] = true
				return {"lines": ["In your fancy room? Ooh. I'll bring a lantern. Your keep could use some colour."]})
		opts.append("I think we should end this")
		acts.append(_breakup)
	opts.append("Goodbye")
	acts.append(func() -> Dictionary: return {})
	return {"lines": lines, "choices": opts, "on_choice": func(i: int) -> Dictionary: return acts[i].call()}


func _greeting() -> String:
	var a := affection()
	var visits := int(m().get("visits_count", 0))
	m()["visits_count"] = visits + 1
	if WorldDirector.instance:
		WorldDirector.instance.memory.add("mira_visits", 1)
	if stage() == "dating":
		return ["There you are. I kept the good stool for you.", "*kisses your cheek without looking up from the lantern* Hello, you.", "I was just thinking about you. Don't let it go to your head."][visits % 3]
	if m().has("milestones") and (m().milestones as Array).has("forgave"):
		return "Hey. Still friends? Good. Want to buy a lantern? Friends' price."
	if a >= 50 or visits > 8:
		return ["Oh good, it's you. I was getting bored of the gull.", "Back again? People will talk. Let them.", "My favourite customer who never buys anything!"][visits % 3]
	return ["Hello again! Mind the glass.", "Lanterns? Fish? Gossip? I've got two of the three.", "Back from your adventures? You smell of lake."][visits % 3]


func _chat() -> Dictionary:
	var day := _day()
	var lines := ["My dad made lanterns for the boats. Every boat that came home, he said, came home by one of his. I like that. It's a good thing to make.",
		"I love the sea. Well, the lake. It's the nearest thing we have. One day I'll get a boat and see how far it goes.",
		"Caves, though. No. Dark, close, dripping... I went into the Lantern Grotto once, as a girl. Lasted a minute. Don't tell anyone.",
		"Old Pell's been rowing this bay since before the keep had a roof. He knows every fish by name. He's lying about that, but still.",
		"Someone keeps the lanterns lit in the grotto. Nobody knows who. I've never been brave enough to wait and see."]
	if int(m().get("talk_day", -1)) != day:
		m()["talk_day"] = day
		add_affection(int(cfg.affection.talk), "")
	return {"lines": [lines[(day + affection()) % lines.size()]]}


func _gift_menu() -> Dictionary:
	var ids: Array = []
	for id in state.items:
		var it := state.item(id)
		if state.count(id) <= 0 or it.get("kind", "") in ["weapon", "armor", "outfit", "quest"]:
			continue
		ids.append(id)
	ids.sort_custom(func(a, b) -> bool: return _gift_value(a) > _gift_value(b))
	ids = ids.slice(0, 4)
	if ids.is_empty():
		return {"lines": ["You've nothing to give. That's all right, you can give me your company. It's free, and I'm told it's worth about that."]}
	var names: Array = []
	for id in ids:
		names.append(state.item_name(id))
	names.append("Never mind")
	return {"lines": ["Ooh, a present? For me?"], "choices": names, "on_choice": func(i: int) -> Dictionary:
		if i >= ids.size():
			return {}
		return give(ids[i])}


func _gift_value(id: String) -> int:
	var a: Dictionary = cfg.affection
	if id == "lantern_of_the_bay":
		return int(a.lantern_of_the_bay)
	if id in cfg.festival_food:
		return int(a.festival_food)
	var it := state.item(id)
	if it.get("kind", "") == "fish":
		return int(a.rare_fish) if str(state.item(id).get("rarity", "")) in ["rare", "legendary"] or id in ["fish_vermilion_koi", "fish_moon_trout", "fish_old_whiskers"] else int(a.fish)
	return int(a.other)


## Gives her something (once a day it counts for her affection).
func give(id: String) -> Dictionary:
	if state.count(id) <= 0:
		return {"lines": ["You don't have that any more."]}
	state.remove_item(id)
	var day := _day()
	var val := _gift_value(id)
	var counts := int(m().get("gift_day", -1)) != day
	if counts:
		m()["gift_day"] = day
		add_affection(val, "she loves it" if val >= 8 else ("she likes it" if val >= 5 else "a kind thought"))
		if WorldDirector.instance:
			WorldDirector.instance.memory.add("gifts", 1)
	var hist: Array = m().get("gifts", [])
	hist.append(id)
	if hist.size() > 10:
		hist.pop_front()
	m()["gifts"] = hist
	if id == "lantern_of_the_bay":
		_milestone("red_lantern")
		return {"lines": ["*goes very still* That's... that's red glass. From the grotto shrine. Nobody's ever... *holds it up to the light* I don't know what to say. Thank you. Really."]}
	if val >= 8:
		return {"lines": ["For me? Oh, you remembered! I could kiss you. ...I won't. Probably."] if stage() != "dating" else ["You spoil me. Keep doing it."]}
	if val >= 5:
		return {"lines": ["A fish! The way to my heart is through my frying pan. Thank you!"]}
	return {"lines": ["Oh! That's... thoughtful. I'll find a use for it. Somewhere." if counts else "Another one? You're sweet. Save some for yourself."]}


func _ask_out() -> Dictionary:
	m()["asked_day"] = _day()
	return {"lines": ["*the fireworks open over the bay, red and gold; she's watching them, then she's watching you* ...You've gone quiet. What is it?"],
		"choices": ["\"Mira, I think I'm falling for you.\"", "\"So... are we doing this, then?\"", "\"Nothing. Just... look at that one.\""], "on_choice": func(i: int) -> Dictionary:
			var a := affection()
			match i:
				0:
					if a >= int(cfg.yes_needs):
						_become_couple()
						return {"lines": ["*very quietly* ...Took you long enough.", "*she steps closer*"], "on_end": func() -> void: kiss.call_deferred()}
					add_affection(5, "")
					return {"lines": ["*smiles, and looks back at the sky* I like you. A lot. Ask me again next festival, all right? I want to be sure. So do you, I think."]}
				1:
					if a >= int(cfg.yes_needs) + 10:
						_become_couple()
						return {"lines": ["*laughs* Smooth. Terrible, but smooth. Yes, we're doing this."], "on_end": func() -> void: kiss.call_deferred()}
					return {"lines": ["*snorts* Is that how you ask? Try again when you mean it. ...I'm not saying no. I'm saying 'not like that'."]}
			add_affection(int(cfg.affection.festival_date), "a lovely evening")
			return {"lines": ["*she leans her head on your shoulder, just for a moment* That one's my favourite. The gold ones always are."]}}


func _become_couple() -> void:
	m()["stage"] = "dating"
	m()["dated_day"] = _day()
	_milestone("together")
	add_affection(int(cfg.affection.festival_date), "")
	if world.expansion and world.expansion.rep:
		world.expansion.rep.add("bay", float(cfg.bay_rep_dating), "you and Mira")
	hud.show_banner("Mira Vale", "Together")


func _sunset() -> Dictionary:
	m()["sunset_day"] = _day()
	add_affection(int(cfg.affection.sunset), "")
	player.well_rested = float(cfg.well_rested_minutes) * 60.0
	hud.toast("Well Rested: health and swimming stamina recover faster for a while.", "level")
	_milestone("sunset")
	return {"lines": ["*you sit on the end of the pier, legs over the water, and watch the sun go down behind the keep; she talks about lanterns, and then about nothing, and then neither of you says anything for a long time*"]}


func _breakup() -> Dictionary:
	return {"lines": ["*she puts the lantern down* ...What do you mean?"], "choices": ["I'm sorry. I don't think this is working.", "Nothing. Never mind."], "on_choice": func(i: int) -> Dictionary:
		if i != 0:
			return {"lines": ["*breathes out* Don't scare me like that."]}
		m()["stage"] = "broken"
		m()["broken_day"] = _day()
		m()["visits"] = false
		m()["affection"] = mini(affection(), 30)
		_milestone("parted")
		return {"lines": ["*a long pause* ...All right. Thank you for saying it to my face. That's something.", "I think you should go now. Not forever. Just... now."]}}


# ---------- The kiss ----------

func kiss() -> void:
	if player.controller != null or v == null:
		return
	var k := KissScene.new()
	k.mira = self
	add_child(k)
	k.begin()


## A short, tasteful kiss: the two of you face each other, a close shot from
## the side, both lean in, and the picture fades.
class KissScene:
	extends Node
	var mira: Mira
	var t := 0.0
	var _cam := 0.0
	var _faded := false

	func begin() -> void:
		var p := mira.player
		var mv := mira.v
		p.controller = self
		p.velocity = Vector3.ZERO
		p.body.cancel_action()
		p.body.set_sword_drawn(false)
		var to := (mv.global_position - p.global_position) * Vector3(1, 0, 1)
		var dir := to.normalized() if to.length() > 0.2 else Vector3(sin(p.body.rotation.y), 0, cos(p.body.rotation.y))
		mv.path = []
		mv.walking = false
		mv.global_position = p.global_position + dir * 0.6
		mv.global_position.y = p.global_position.y
		mv.rotation.y = atan2(-dir.x, -dir.z)
		mv.look_at_target = p   # else her idle turns her back to her usual spot
		mv.set_meta("kiss_idle", mv.cfg.get("idle_anim", "Idle"))
		mv.cfg.idle_anim = "Kiss"
		mv.body.play("Kiss", 0.4)
		p.body.rotation.y = atan2(dir.x, dir.z)
		p.body.play("Kiss", 0.4)
		_cam = p.spring.spring_length
		# Side-on, close, at head height.
		p.yaw = atan2(dir.x, dir.z) + PI * 0.5
		p.pitch = -0.08
		p.touch_labels = {"attack": "", "dodge": ""}
		if mira.WorldDirector_ok():
			WorldDirector.instance.memory.add("kisses", 1)

	func control(p: Player, _stick: Vector2, delta: float) -> void:
		t += delta
		p.velocity = Vector3.ZERO
		p.body.play("Kiss", 0.4)
		p.spring.spring_length = lerpf(p.spring.spring_length, 1.5, 1.0 - exp(-3.0 * delta))
		p.follow_camera((p.global_position + mira.v.global_position) * 0.5 + Vector3(0, 1.55, 0), delta)
		p.spring.spring_length = lerpf(p.spring.spring_length, 1.5, 1.0 - exp(-3.0 * delta))
		if t > 2.8 and not _faded:
			_faded = true
			mira.hud.fade(true, 0.7)
		if t > 3.6:
			_end(p)

	func _end(p: Player) -> void:
		p.controller = null
		p.touch_labels = {}
		p.spring.spring_length = p.camera_distance
		p.body.play("Idle", 0.3)
		var mv := mira.v
		if is_instance_valid(mv):
			mv.cfg.idle_anim = mv.get_meta("kiss_idle", "Idle")
			mv.look_at_target = null
			mv.body.play(mv.cfg.idle_anim, 0.3)
		mira._milestone("kissed")
		mira.hud.fade(false, 0.8)
		queue_free()


func WorldDirector_ok() -> bool:
	return WorldDirector.instance != null


# ---------- The journal ----------

## Her page in the journal's People section: how things stand, and how fond she is.
func journal_text() -> String:
	var a := affection()
	var hearts := int(round(a / 20.0))
	var st: String = {"": "Not met", "met": "Asked you to fetch her lantern head", "friend": "Friend", "dating": "Together", "broken": "Apart, for now"}.get(stage(), stage())
	if stage() == "friend" and a >= 50:
		st = "Close friend"
	var t := "[b]Relationship[/b]  %s\n[b]Affection[/b]  %s  %d / 100\n" % [st, "♥".repeat(hearts) + "♡".repeat(5 - hearts), a]
	t += "\nLikes: fish (rare ones most), festival food, red glass lanterns. Afraid of dark caves. Loves the water.\n"
	var ms: Array = m().get("milestones", [])
	var said := {"met": "You met at her lantern stall.", "lens": "You brought back her lantern head from Heron Rock.", "red_lantern": "You gave her the red glass lantern from the grotto.",
		"invited": "She agreed to go to the Lantern Festival with you.", "together": "Under the fireworks, she said yes.", "kissed": "You kissed her.",
		"sunset": "You watched the sunset together from the pier.", "parted": "You ended it.", "forgave": "You're friends again."}
	if not ms.is_empty():
		t += "\n[b]Together so far[/b]\n"
		for k in ms:
			t += "• %s\n" % said.get(k, k)
	if stage() in ["friend"] and a < int(cfg.invite_needs):
		t += "\n[i]Visit her, and bring her things she likes.[/i]"
	elif stage() == "friend":
		t += "\n[i]She might go to the Lantern Festival with you, if you ask on the day.[/i]"
	return t
