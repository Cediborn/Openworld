class_name Fishing
extends Node3D
## Fishing, boats and the islands of Lantern Bay (data/fishing.json).
##
## Fishing: with a rod in your pack, stand at the water's edge or on a pier
## facing open water (or sit still in a boat) and "Cast your line". The float
## lands where you face; wait for a bite (sooner with bait and a better rod),
## strike while the float is under, then reel: hold to reel in (the line's
## tension rises), let go to give line (it falls). Keep the tension in the
## green band and the catch comes in; too much and the line snaps, too little
## for too long and the fish throws the hook. What bites depends on where
## (shore, deep water from a boat, the rare spot off Heron Rock, rivers) and
## when (day, evening, night). Fish sell to the castle kitchen (best), the
## quartermaster, the boatman and merchants.
##
## Boats: the boatman on the pier landing rents one. Board it, row with the
## stick (sprint to pull harder), fish from it, get out at a shore or the
## pier. It stays on the bay where you leave it; rocks, islands and the pier
## stop it, and it never leaves deep enough water.
##
## The bay's islands: Heron Rock (and the rare fishing spot by it),
## Smugglers' Islet (an abandoned shack, a hidden cache and its beetles), and
## the Lantern Grotto (a hidden cave with an old shrine).

signal caught(id: String, where: String)

var cfg: Dictionary = {}
var player: Player
var state: GameState
var hud: Hud
var story: Story
var data: WorldData
var sfx: Callable = Callable()
var spawn_creature: Callable = Callable()
var bay_level := -3.6
var bay_centre := Vector3(-50, 0, 145)
var bay_radius := 30.0
## The lake's basins: [[centre (Vector2), radius], ...] (Water.lobes_of).
var bay_lobes: Array = [[Vector2(-50, 145), 37.5]]
## The boat you're using (rented or one of the lake's moored skiffs), and the rented one.
var rental: Boat
var rare_spot := Vector3(-35.5, 0, 133.0)
var landing := Vector3(-56.5, 0, 135.0)
var boat: Boat
var cast_it: Interactable
var rng := RandomNumberGenerator.new()
## For tests: forces reeling input (true = held, false = released, null = player input).
var reel_override = null
## Phase of a cast: "" (not fishing), "cast", "wait", "bite", "reel", "done".
var phase := ""
var where := "shore"
var fish: Dictionary = {}
var tension := 0.4
var progress := 0.0
var _t := 0.0
var _slack := 0.0
var _float: MeshInstance3D
var _float_at := Vector3.ZERO
var _line: MeshInstance3D
var _ui: CanvasLayer
var _bar_t: ProgressBar
var _bar_p: ProgressBar
var _band: ColorRect
var _check := 0.0


func setup(w: Node) -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/fishing.json"))
	player = w.player
	state = w.state
	hud = w.hud
	story = w.story
	data = w.data
	spawn_creature = w.features.spawn_creature if w.features else Callable()
	rng.randomize()
	var lm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	for e: Dictionary in lm.landmarks:
		if e.has("bay"):
			bay_level = float(e.bay.level)
			bay_centre = Vector3(e.bay.center[0], 0, e.bay.center[1])
			bay_radius = float(e.bay.radius)
			bay_lobes = Water.lobes_of(e.bay)
	cast_it = Interactable.new("Cast your line", 1.6, func(_n: Interactable) -> void: start())
	add_child(cast_it)
	cast_it.enabled = false
	_islands()


static func _cfg_static() -> Dictionary:
	if not Engine.has_meta("fishing_cfg"):
		Engine.set_meta("fishing_cfg", JSON.parse_string(FileAccess.get_file_as_string("res://data/fishing.json")))
	return Engine.get_meta("fishing_cfg")


## Does this kind of shop buy fish?
static func buys_fish(shop_kind: String) -> bool:
	return (_cfg_static().shop_mult as Dictionary).has(shop_kind)


## Price multiplier for fish at a kind of shop.
static func shop_mult(shop_kind: String) -> float:
	return float((_cfg_static().shop_mult as Dictionary).get(shop_kind, 0.8))


## The rod you fish with ("" = none): the better one if you have it.
func rod() -> String:
	if state == null:
		return ""
	for id in ["fine_rod", "fishing_rod"]:
		if state.count(id) > 0:
			return id
	return ""


# ---------- Where can you fish ----------

## Where the float would land, and what kind of water it is ("" = none).
func cast_target() -> Array:
	var fwd := player.body.global_transform.basis.z * Vector3(1, 0, 1)
	if boat and player.controller == boat:
		fwd = -boat.global_transform.basis.z * Vector3(1, 0, 1)
		fwd = Vector3(-fwd.z, 0, fwd.x)   # over the side
	fwd = fwd.normalized()
	for dist: float in [7.0, 5.5, 4.0]:
		var p := player.global_position + fwd * dist
		var g := data.height(p.x, p.z)
		var kind := Water.kind_at(Vector3(p.x, g, p.z))
		var d := Water.depth_at(Vector3(p.x, g, p.z))
		if kind != "" and d > 0.45:
			var surface := g + d
			var w := "river" if kind == "river" else "shore"
			if Vector2(p.x - rare_spot.x, p.z - rare_spot.z).length() < 5.0:
				w = "spot"
			elif boat and player.controller == boat and d >= float(cfg.deep_depth):
				w = "deep"
			return [Vector3(p.x, surface, p.z), w]
	return [Vector3.ZERO, ""]


func can_fish() -> bool:
	if rod() == "" or phase != "" or player.dead or player.seat or not player.brawl.is_empty():
		return false
	if player.controller and player.controller != boat:
		return false
	if player.controller == null and (not player.is_on_floor() or player.water_depth > 0.5 or player.horse):
		return false
	return cast_target()[1] != ""


func _process(delta: float) -> void:
	if player == null:
		return
	_check -= delta
	if _check <= 0.0 and phase == "":
		_check = 0.3
		var ok := can_fish()
		# Don't take the prompt from someone you could talk to.
		if ok:
			for v in story.villagers:
				if v.visible and v.global_position.distance_to(player.global_position) < 2.2:
					ok = false
					break
		cast_it.enabled = ok
		if ok:
			cast_it.global_position = player.global_position + player.body.global_transform.basis.z * 0.9
	if phase != "":
		_update(delta)


# ---------- A cast ----------

## Casts the line (the hero takes over: see control()).
func start() -> void:
	if not can_fish():
		return
	var tgt := cast_target()
	_float_at = tgt[0]
	where = tgt[1]
	if boat and player.controller == boat:
		boat.anchored = true
	else:
		player.controller = self
		var to := _float_at - player.global_position
		player.body.rotation.y = atan2(to.x, to.z)
	cast_it.enabled = false
	player.body.hold("rod")
	player.body.play_once("Fish_Cast", 0.1)
	_sound("cast", -6.0)
	phase = "cast"
	_t = 0.0
	progress = 0.0
	tension = 0.4
	if player.touch_labels.is_empty() or player.controller == self:
		player.touch_labels = {"attack": "STRIKE", "dodge": "STOP"}
	if bait():
		state.remove_item("bait_worms", 1)


func bait() -> bool:
	return state != null and state.count("bait_worms") > 0


## Player.controller hook while fishing from the shore: stand still; moving,
## jumping or the dodge button ends it. Camera as usual.
func control(p: Player, stick: Vector2, delta: float) -> void:
	p.velocity = Vector3.ZERO
	p.follow_camera(p.global_position + Vector3(0, 1.6, 0), delta)
	if phase in ["wait", "cast", "done"] and (stick.length() > 0.5 or p.dodge_pressed):
		stop("You reel in your line.")
	p.dodge_pressed = false
	# The player clears its buttons after this hook: keep a strike for _update.
	if p.attack_pressed and phase == "bite":
		_struck = true


func _update(delta: float) -> void:
	_t += delta
	var rod_cfg: Dictionary = cfg.rods.get(rod(), cfg.rods.fishing_rod)
	match phase:
		"cast":
			if _t > 0.55:
				_show_float(true)
				phase = "wait"
				var b: Array = cfg.bite.get(where, [4, 10])
				_t = -rng.randf_range(float(b[0]), float(b[1])) * float(rod_cfg.bite) * (float(cfg.bait_cut) if bait() else 1.0)
				player.body.play("Fish_Wait", 0.3)
		"wait":
			player.body.play("Fish_Wait", 0.3)
			_bob(0.03)
			if _t >= 0.0:
				phase = "bite"
				_t = 0.0
				_sound("bite", -4.0)
				hud.toast("A bite! Strike!", "quest")
		"bite":
			_bob(0.12, 14.0)
			_float.position.y -= 0.08
			if _strike_pressed():
				_hook()
			elif _t > float(cfg.strike_window):
				hud.toast("Too slow: it took the bait and ran.", "")
				phase = "wait"
				_t = -rng.randf_range(3.0, 7.0)
		"reel":
			_reel(delta, rod_cfg)
		"done":
			if _t > 1.6:
				stop("")
	_draw_line()


var _struck := false

func _strike_pressed() -> bool:
	var pressed: bool = player.attack_pressed or _struck or reel_override == true
	player.attack_pressed = false
	_struck = false
	return pressed


func _hook() -> void:
	fish = pick_fish(where, _when(), float(cfg.rods.get(rod(), cfg.rods.fishing_rod).rare))
	phase = "reel"
	_t = 0.0
	tension = 0.45
	progress = 0.0
	_slack = 0.0
	player.body.play("Fish_Reel", 0.15)
	player.touch_labels = {"attack": "REEL", "dodge": "STOP"}
	_show_ui(true)
	hud.toast("Hooked! Hold to reel, let go to give line.", "quest")


## Tension rises while you reel and falls while you don't; the fish tugs.
func _reel(delta: float, rod_cfg: Dictionary) -> void:
	var held := _reel_held()
	var fight := float(fish.get("fight", 0.4))
	var pull := sin(_t * (2.0 + fight * 3.0)) * 0.5 + 0.5
	tension += (0.55 if held else -0.5) * delta
	tension += fight * pull * 0.35 * delta + (rng.randf() - 0.5) * fight * 0.6 * delta
	var band := float(rod_cfg.band) * (1.0 - fight * 0.35)
	var lo := 0.5 - band * 0.5
	var hi := 0.5 + band * 0.5
	if tension >= lo and tension <= hi:
		progress += delta * (0.32 - fight * 0.12)
		if held and int(_t * 6.0) % 2 == 0:
			player.body.play("Fish_Reel", 0.1)
	else:
		progress = maxf(0.0, progress - delta * 0.06)
	_slack = _slack + delta if tension < lo * 0.5 else 0.0
	if held and fmod(_t, 0.7) < delta:
		_sound("reel", -14.0)
	_float.position.y = _float_at.y - 0.05 + sin(_t * 9.0) * 0.06
	_float.global_position = _float.global_position.lerp(player.global_position + (_float_at - player.global_position) * (1.0 - progress * 0.8) + Vector3(0, -player.global_position.y + _float_at.y, 0), 0.1)
	_update_ui(lo, hi)
	if tension > 1.0:
		stop("The line snapped! The %s got away." % ("fish" if fish.is_empty() else "fish"))
	elif _slack > 2.0:
		stop("Too much slack: it threw the hook.")
	elif progress >= 1.0:
		_land()


func _reel_held() -> bool:
	if reel_override != null:
		return reel_override
	return player.attack_held or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_F) \
		or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)


func _land() -> void:
	var id: String = fish.id
	state.add_item(id, 1)
	var it := state.item(id)
	var first := not state.has_flag("caught:" + id)
	state.set_flag("caught:" + id)
	hud.show_banner("Caught: " + it.name, "%s · worth about %d coins%s" % [str(fish.rarity).capitalize(), int(it.value), "  ·  first of its kind!" if first else ""])
	_sound("splash", -6.0)
	caught.emit(id, where)
	phase = "done"
	_t = 0.0
	player.body.play_once("PickUp_Table", 0.1, 1.2)
	_show_ui(false)
	_show_float(false)


## You are gone from the water's edge (Player.let_go).
func give_up() -> void:
	stop()


## Ends the cast (message shown if not empty) and puts the rod away.
func stop(msg := "") -> void:
	if msg != "":
		hud.toast(msg, "")
	phase = ""
	_show_ui(false)
	_show_float(false)
	player.body.hold("")
	if player.controller == self:
		player.controller = null
		player.touch_labels = {}
		player.body.play("Idle", 0.2)
	elif boat and player.controller == boat:
		boat.anchored = false
		player.touch_labels = boat.labels()
	_check = 0.2


func _when() -> String:
	var h: float = Villager.hour
	if h >= 6.0 and h < 17.0:
		return "day"
	if h >= 17.0 and h < 21.0:
		return "evening"
	return "night"


## Picks a species that can bite here and now (rarer ones more often with a better rod).
func pick_fish(at: String, when: String, rare_bonus := 1.0) -> Dictionary:
	var pool := []
	var total := 0.0
	for f: Dictionary in cfg.species:
		if at in f.where and when in f.when:
			var w := float(f.weight) * (rare_bonus if f.rarity in ["rare", "legendary"] else 1.0)
			pool.append([f, w])
			total += w
	if pool.is_empty():
		return cfg.species[0]
	var r := rng.randf() * total
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return pool[-1][0]


# ---------- Float, line and the reel gauge ----------

func _show_float(on: bool) -> void:
	if _float == null:
		_float = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.06
		s.height = 0.14
		_float.mesh = s
		_float.material_override = Structures.plain(Color(0.9, 0.15, 0.1), 0.5)
		add_child(_float)
		_line = MeshInstance3D.new()
		_line.mesh = ImmediateMesh.new()
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(0.9, 0.9, 0.85, 0.8)
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_line.material_override = lm
		add_child(_line)
	_float.visible = on
	_line.visible = on
	if on:
		_float.global_position = _float_at
		_sound("splash", -16.0)


func _bob(amp: float, speed := 2.5) -> void:
	if _float:
		_float.global_position = _float_at + Vector3(0, sin(_t * speed) * amp, 0)


## The line from the rod tip to the float, sagging a little.
func _draw_line() -> void:
	if _line == null or not _line.visible or player.body.held == null:
		return
	var tip: Node3D = player.body.held.get_node_or_null("Tip")
	if tip == null:
		return
	var a := tip.global_position
	var b := _float.global_position
	var im: ImmediateMesh = _line.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := 0.6 if phase != "reel" else 0.05
	for k in 13:
		var t := k / 12.0
		im.surface_add_vertex(a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0))
	im.surface_end()


func _show_ui(on: bool) -> void:
	if _ui == null:
		_ui = CanvasLayer.new()
		_ui.layer = 6
		add_child(_ui)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		box.position = Vector2(-150, -170)
		_ui.add_child(box)
		var title := Label.new()
		title.text = "Line"
		title.add_theme_font_size_override("font_size", 22)
		title.add_theme_color_override("font_outline_color", Color.BLACK)
		title.add_theme_constant_override("outline_size", 5)
		box.add_child(title)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(46, 260)
		box.add_child(holder)
		_bar_t = ProgressBar.new()
		_bar_t.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
		_bar_t.show_percentage = false
		_bar_t.size = Vector2(46, 260)
		_bar_t.max_value = 1.0
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.55)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.9, 0.85, 0.75, 0.9)
		_bar_t.add_theme_stylebox_override("background", bg)
		_bar_t.add_theme_stylebox_override("fill", fill)
		holder.add_child(_bar_t)
		_band = ColorRect.new()
		_band.color = Color(0.2, 0.8, 0.3, 0.45)
		_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(_band)
		_bar_p = ProgressBar.new()
		_bar_p.show_percentage = false
		_bar_p.custom_minimum_size = Vector2(46, 12)
		_bar_p.max_value = 1.0
		var pf := StyleBoxFlat.new()
		pf.bg_color = Color(0.3, 0.7, 0.95)
		_bar_p.add_theme_stylebox_override("fill", pf)
		_bar_p.add_theme_stylebox_override("background", bg)
		box.add_child(_bar_p)
	_ui.visible = on


func _update_ui(lo: float, hi: float) -> void:
	if _bar_t == null:
		return
	_bar_t.value = clampf(tension, 0.0, 1.0)
	_band.position = Vector2(0, 260.0 * (1.0 - hi))
	_band.size = Vector2(46, 260.0 * (hi - lo))
	_bar_p.value = progress
	var fill := _bar_t.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = Color(0.95, 0.3, 0.2) if tension > hi else Color(0.9, 0.85, 0.75, 0.9)


func _sound(n: String, db: float) -> void:
	if sfx.is_valid():
		sfx.call(n, db, rng.randf_range(0.95, 1.05))


# ---------- Boats ----------

## Rents a boat from the boatman: it waits at the landing.
## Reputation (free boats for those the bay knows).
var rep: Reputation

func rent_boat() -> Dictionary:
	var fee := 0 if rep and rep.has("bay", 25) else 10
	if state.coins < fee:
		return {"lines": ["Ten coins for the day. You haven't got it, friend."]}
	state.add_coins(-fee)
	if rental == null:
		rental = Boat.new()
		rental.fishing = self
		add_child(rental)
	if player.controller == rental:
		return {"lines": ["You're already in her!"]}
	boat = rental
	rental.place(landing + Vector3(5.4, 0, 0.0), 0.0)
	state.set_flag("boat_rented")
	return {"lines": ["She's tied up at the end of the landing. Bring her back in one piece. Row with the stick, pull harder when you're in a hurry, and climb out at a shore or the pier."]}


## Called by the boat: where to step out (pier deck or dry shore), or INF.
func landing_spot(from: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var bd := INF
	for ring: float in [1.6, 2.4, 3.2]:
		for k in 16:
			var a := k * TAU / 16.0
			var p := from + Vector3(cos(a), 0, sin(a)) * ring
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, bay_level + 4.0, p.z), Vector3(p.x, bay_level - 4.0, p.z))
			if boat:
				q.exclude = [boat.body.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
				continue
			var y: float = (hit.position as Vector3).y
			if y < bay_level + 0.05:
				continue   # still under water
			var d := p.distance_to(from)
			if d < bd:
				bd = d
				best = Vector3(p.x, y + 0.1, p.z)
	return best


## Is open water here deep enough to float the boat (and not inside the pier or an island)?
func floats_at(p: Vector3) -> bool:
	var inside := false
	for c in bay_lobes:
		if Vector2(p.x, p.z).distance_to(c[0]) < c[1] * 0.96:
			inside = true
			break
	if not inside:
		return false
	return bay_level - data.height(p.x, p.z) > 0.45


# ---------- The islands ----------

func _islands() -> void:
	var sand := Structures.tex_mat("rocky_trail", Color(1.0, 0.9, 0.72), 0.4)
	var rock := Structures.tex_mat("rock_face_03", Color(0.75, 0.72, 0.68), 0.4)
	# Heron Rock: a rocky islet with a stone heron; the rare spot is off its east side.
	var heron := Vector3(-40.0, 0, 127.0)
	_mound(heron, 2.6, rock, 0.7)
	for k in 5:
		var a := k * 1.3
		Structures.sphere(self, rng.randf_range(0.5, 0.9), heron + Vector3(cos(a) * 1.8, bay_level + 0.5, sin(a) * 1.8), rock, Vector3(1.3, 0.6, 1.0))
	var stone := Structures.plain(Color(0.6, 0.6, 0.58), 0.8)
	Structures.cyl(self, 0.06, 0.08, 0.9, heron + Vector3(0, bay_level + 1.15, 0), stone)
	Structures.sphere(self, 0.25, heron + Vector3(0, bay_level + 1.75, 0.05), stone, Vector3(0.7, 1.0, 1.4))
	Structures.cyl(self, 0.03, 0.05, 0.45, heron + Vector3(0, bay_level + 2.1, 0.2), stone, Vector3(0.5, 0, 0))
	_ripples(rare_spot)
	# Smugglers' Islet: sand, a tumbledown shack, a cache under the floor.
	var smug := Vector3(-35.0, 0, 157.0)
	_mound(smug, 4.6, sand, 0.6)
	var plank := Structures.wood(Color(0.42, 0.3, 0.2))
	var y := bay_level + 0.6
	for side in [[Vector3(0, 0, -1.5), Vector3(3.0, 1.8, 0.12)], [Vector3(-1.5, 0, 0), Vector3(0.12, 1.8, 3.0)], [Vector3(1.5, 0, 0.6), Vector3(0.12, 1.5, 1.8)]]:
		Structures.box(self, side[1], smug + Vector3(0, y + side[1].y * 0.5, 0) + side[0], plank, Vector3.ZERO, true)
	Structures.box(self, Vector3(3.2, 0.1, 2.2), smug + Vector3(0, y + 1.9, -0.4), plank, Vector3(0.25, 0, 0.12))
	Structures.barrel(self, smug + Vector3(-0.9, y, -0.9))
	var cache := Interactable.new("Prise up the loose boards", 1.6, func(n: Interactable) -> void: _smugglers_cache(n))
	add_child(cache)
	cache.global_position = smug + Vector3(0.4, y, -0.5)
	cache.enabled = not state.has_flag("smugglers_cache")
	# The Lantern Grotto: a rock dome with a way in on its west side, a shrine inside.
	var grotto := Vector3(-58.0, 0, 163.0)
	_mound(grotto, 4.2, rock, 0.5)
	var gy := bay_level + 0.5
	for k in 9:
		var a := k * TAU / 10.0 + PI * 0.15   # leaves a gap facing west (the way in)
		var p := grotto + Vector3(cos(a) * 2.9, gy + 1.0, sin(a) * 2.9)
		Structures.sphere(self, 1.15, p, rock, Vector3(1.0, 1.4, 1.0))
		Structures.collider(self, Vector3(1.6, 2.6, 1.6), p)
	Structures.sphere(self, 3.4, grotto + Vector3(0, gy + 2.2, 0), rock, Vector3(1.0, 0.45, 1.0))
	var glow := Structures.glow_mat(Color(1.0, 0.7, 0.35), 2.5)
	Structures.box(self, Vector3(0.8, 0.7, 0.5), grotto + Vector3(0.6, gy + 0.35, 0), stone, Vector3.ZERO, true)
	for k in 3:
		var l := Structures.sphere(self, 0.12, grotto + Vector3(0.4 + k * 0.2, gy + 0.85, -0.1 + k * 0.1), glow, Vector3(1, 1.3, 1))
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shrine := Interactable.new("Look at the old shrine", 1.8, func(n: Interactable) -> void: _grotto_shrine(n))
	add_child(shrine)
	shrine.global_position = grotto + Vector3(-0.3, gy, 0)


## An island: a sandy or rocky mound standing out of the water (solid).
func _mound(c: Vector3, r: float, mat: Material, above: float) -> void:
	var floor_y := data.height(c.x, c.z) - 0.5
	var top := bay_level + above
	var h := top - floor_y
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r * 1.7
	m.height = h
	m.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	add_child(mi)
	mi.global_position = Vector3(c.x, floor_y + h * 0.5, c.z)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = m.create_convex_shape()
	body.add_child(cs)
	body.set_meta("walkable", true)
	add_child(body)
	body.global_position = mi.global_position


## Glowing rings on the water where the rare fish feed.
func _ripples(c: Vector3) -> void:
	var mat := Structures.glow_mat(Color(0.55, 0.85, 1.0), 1.4)
	for k in 3:
		var t := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.6 + k * 0.7
		tm.outer_radius = 0.66 + k * 0.7
		t.mesh = tm
		t.material_override = mat
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(t)
		t.global_position = Vector3(c.x, bay_level + 0.03, c.z)
		t.scale = Vector3(1, 0.1, 1)
		var tw := t.create_tween().set_loops()
		tw.tween_property(t, "scale", Vector3(1.6, 0.1, 1.6), 2.2 + k * 0.3)
		tw.tween_property(t, "scale", Vector3(1.0, 0.1, 1.0), 0.01)


func _smugglers_cache(node: Interactable) -> void:
	if state.has_flag("smugglers_cache"):
		return
	# The beetles that nest under the shack don't like being disturbed.
	if not state.has_flag("smugglers_beetles") and spawn_creature.is_valid():
		state.set_flag("smugglers_beetles")
		for k in 2:
			var c: Creature = spawn_creature.call("mushroom_beetle", node.global_position + Vector3(2.2 - k * 4.4, 0.3, 1.5), "bay:beetle",
				{"tint": [0.45, 0.5, 0.55], "name": "Bay Beetle"})
			if c:
				c.threat = player
				c.state = Creature.State.CHASE
				c.timer = 20.0
		hud.toast("Something stirs under the shack!", "warn")
		return
	state.set_flag("smugglers_cache")
	node.enabled = false
	state.add_coins(60)
	state.add_item("smugglers_compass", 1)
	caught.emit("", "smugglers_cache")
	story.open({"speaker": "", "lines": ["Under the boards: a tin box wrapped in oilcloth. Sixty coins, and a brass compass whose needle points not north but at the Vermilion Keep."]})


func _grotto_shrine(node: Interactable) -> void:
	var first := not state.has_flag("grotto_shrine")
	state.set_flag("grotto_shrine")
	var lines := ["A tiny shrine of fitted stones, three old lanterns still burning on it. Who keeps them lit, out here?",
		"Carved in the stone: the same eye in a broken circle you have seen on the Wardens' work. And below it, newer and rougher: 'For the fishermen who did not come home.'"]
	if first:
		state.add_item("lantern_of_the_bay", 1)
		lines.append("Tucked behind the lanterns is a fourth, cold and small, of a red glass you've never seen. It fits your hand as if it was waiting.")
		caught.emit("", "grotto_shrine")
	story.open({"speaker": "", "lines": lines})


## A small rowing boat: board it, row with the stick, fish from it, step out
## at a shore or the pier. Player.controller while you're in it.
class Boat:
	extends Node3D
	var fishing: Fishing
	var body: StaticBody3D
	var hull: Node3D
	var speed := 0.0
	var anchored := false
	var _mooring := Transform3D.IDENTITY
	var _t := 0.0
	var _board: Interactable
	var _stroke := 0.0
	const MAX := 3.0
	const FAST := 4.4

	func _ready() -> void:
		top_level = true
		hull = Node3D.new()
		add_child(hull)
		var wood := Structures.wood(Color(0.45, 0.3, 0.18))
		var dark := Structures.wood(Color(0.28, 0.18, 0.1))
		Structures.box(hull, Vector3(1.2, 0.12, 2.8), Vector3(0, 0.05, 0), dark)
		for s in [-1.0, 1.0]:
			Structures.box(hull, Vector3(0.08, 0.45, 2.8), Vector3(s * 0.6, 0.3, 0), wood, Vector3(0, 0, s * -0.18))
		Structures.box(hull, Vector3(1.0, 0.45, 0.08), Vector3(0, 0.3, 1.38), wood, Vector3(-0.3, 0, 0))
		Structures.box(hull, Vector3(1.0, 0.45, 0.08), Vector3(0, 0.3, -1.38), wood, Vector3(0.3, 0, 0))
		Structures.box(hull, Vector3(1.15, 0.06, 0.32), Vector3(0, 0.38, 0.1), wood)
		for s in [-1.0, 1.0]:
			Structures.box(hull, Vector3(0.05, 0.05, 1.8), Vector3(s * 0.85, 0.45, 0.2), wood, Vector3(0, s * 0.35, 0))
			Structures.box(hull, Vector3(0.16, 0.02, 0.4), Vector3(s * 1.35, 0.3, 0.85), wood, Vector3(0, s * 0.35, 0))
		body = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.2, 0.5, 2.8)
		cs.shape = bs
		cs.position.y = 0.25
		body.add_child(cs)
		add_child(body)
		_board = Interactable.new("Get in the boat", 2.4, func(_n: Interactable) -> void: board())
		add_child(_board)
		_board.position = Vector3(0, 0.3, 0)

	func place(p: Vector3, yaw: float) -> void:
		global_position = Vector3(p.x, fishing.bay_level, p.z)
		rotation.y = yaw
		speed = 0.0
		_mooring = global_transform

	## You are gone from it (Player.let_go): it lies where it is moored again, for whoever comes next.
	func give_up() -> void:
		if fishing.phase != "":
			fishing.stop()
		anchored = false
		speed = 0.0
		body.collision_layer = 1
		_board.enabled = true
		global_transform = _mooring

	func labels() -> Dictionary:
		return {"attack": "FISH", "dodge": "GET OUT", "sprint": "ROW HARD"}

	func board() -> void:
		var p := fishing.player
		if p.controller != null or p.horse or p.seat:
			return
		fishing.boat = self
		p.controller = self
		p.velocity = Vector3.ZERO
		p.body.cancel_action()
		p.body.set_sword_drawn(false)
		p.body.play("Row", 0.3)
		p.touch_labels = labels()
		body.collision_layer = 0   # you sit in it, not on it
		_board.enabled = false
		fishing.hud.toast("Row with the stick (sprint to pull harder). Fish over the side; get out at a shore or the pier.", "")

	## Player.controller hook: row, steer, follow the water.
	func control(p: Player, stick: Vector2, delta: float) -> void:
		_t += delta
		if p.dodge_pressed:
			p.dodge_pressed = false
			if fishing.phase != "":
				fishing.stop("You reel in your line.")
			else:
				leave()
				return
		if p.attack_pressed and fishing.phase == "" and fishing.can_fish():
			p.attack_pressed = false
			fishing.start()
		elif p.attack_pressed and fishing.phase == "bite":
			fishing._struck = true
		var want := 0.0
		if not anchored and fishing.phase == "":
			want = -stick.y * (FAST if p.sprint_held or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SHIFT) else MAX)
			rotation.y -= stick.x * 1.2 * delta * (0.4 + 0.6 * clampf(absf(speed) / MAX, 0.3, 1.0))
		speed = move_toward(speed, want, (2.0 if absf(want) > absf(speed) else 1.4) * delta)
		var fwd := -global_transform.basis.z * Vector3(1, 0, 1)
		var next := global_position + fwd.normalized() * speed * delta
		if absf(speed) > 0.01 and (not fishing.floats_at(next + fwd.normalized() * signf(speed) * 1.4) or _hits(next)):
			speed = 0.0   # aground, or a rock, an island or the pier
		else:
			global_position = Vector3(next.x, fishing.bay_level + sin(_t * 1.7) * 0.03, next.z)
		hull.rotation = Vector3(sin(_t * 1.3) * 0.02, 0, sin(_t * 1.1) * 0.03)
		# The rower sits on the thwart facing the stern, as rowers do.
		p.global_position = global_position + global_transform.basis * Vector3(0, 0.0, 0.1)
		var seat_xf := Transform3D(global_transform.basis * Basis(Vector3.UP, PI), global_position + global_transform.basis * Vector3(0, 0.38 + Furniture.THIGH_R - float(Furniture.SIT_POSE.Sit_Rest.hip_y), 0.05))
		if fishing.phase == "":
			p.body.global_transform = seat_xf
			p.body.play("Row" if absf(want) > 0.1 else "Sit_Rest", 0.3, clampf(absf(speed) / MAX, 0.4, 1.3))
			if absf(want) > 0.1:
				_stroke -= delta
				if _stroke <= 0.0:
					_stroke = 1.4
					fishing._sound("oar", -12.0)
		else:
			# Fishing: sit sideways over the gunwale, rod out over the water.
			p.body.global_transform = Transform3D(global_transform.basis * Basis(Vector3.UP, -PI * 0.5), seat_xf.origin)
		p.follow_camera(global_position + Vector3(0, 1.6, 0), delta)
		p.velocity = Vector3.ZERO

	func _hits(at: Vector3) -> bool:
		var q := PhysicsShapeQueryParameters3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.3, 0.5, 2.9)
		q.shape = bs
		q.transform = Transform3D(global_transform.basis, at + Vector3(0, 0.55, 0))
		q.exclude = [body.get_rid(), fishing.player.get_rid()]
		for h in get_world_3d().direct_space_state.intersect_shape(q, 4):
			if not h.collider is CharacterBody3D:
				return true
		return false

	## Steps out on to the nearest dry footing (pier or shore), if any.
	func leave() -> void:
		var p := fishing.player
		var spot := fishing.landing_spot(global_position)
		if spot == Vector3.INF:
			fishing.hud.toast("Row to a shore or the pier to get out.", "warn")
			return
		p.controller = null
		p.touch_labels = {}
		p.global_position = spot
		p.velocity = Vector3.ZERO
		p.body.position = Vector3.ZERO
		p.body.rotation = Vector3(0, rotation.y, 0)
		p.body.play("Idle", 0.2)
		body.collision_layer = 1
		_board.enabled = true
		speed = 0.0
