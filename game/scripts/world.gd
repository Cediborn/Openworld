extends Node3D
## NAMAROTH's world: loads the baked island and builds the ground, plants,
## village, sky, effects, creatures, sound, villagers, quest, player, HUD,
## menus and on-screen controls; saves progress.

var data := WorldData.new()
var config: Dictionary = {}
var mobile := OS.has_feature("mobile")
## Lighter graphics for laptops and other weak PCs: the phone-sized effects,
## shadows, grass and plant counts with the PC's controls. Chosen at start-up
## from the "laptop_mode" setting (auto finds built-in graphics chips).
var lite := false
var player: Player
var sky: SkyCycle
var grass: GrassField
var terrain: Terrain
var weather: Weather
var _water_t := 0.0
## Lakes, streams and falls (data/water.json).
var water: Water
var village: Village
var effects: ZoneEffects
var hud_fps: Label
var hud_clock: Label
var hud_zone: Label
var zone_timer := 0.0
var last_zone := -1
var shot_path := ""
var shot_frames := 0
var shot_hour := -1.0
## Debug action for screenshots: "attack", "talk" or "hurt".
var shot_act := ""
var hud: Hud
var story: Story
var town: Town
var state: GameState
var quests: Quests
var features: WorldFeatures
var journal: Journal
var services: Services
var economy: Economy
var corpses: Corpses
var travellers: Travellers
var birds: Birds
var pickups: Pickups
var audio: GameAudio
var menu: GameMenu
var quality: Quality
var stable: Stable
var expansion: Expansion
var settings: Dictionary = {}
var touch := false
## The on-screen controls (phones only).
var touch_controls: TouchControls
var in_title := false
var autosave := 30.0
## Seconds between automatic saves.
const AUTOSAVE_EVERY := 30.0
## The adventure being played: its save slot id, its name and time played (s).
var current_slot := ""
var slot_name := ""
var playtime := 0.0
var last_saved_msec := 0


## Loading steps, in order. Each part is recorded before it loads (BootGuard). Only
## the ones listed here, and single places (Expansion.can_leave_out), may ever be left
## out, and only when loading them has stopped the game twice running; the title
## screen says so and offers to load them again.
const SCENERY := ["ground photo textures", "water", "trees", "rocks", "plants", "mushrooms and crystals", "grass", "wildlife", "horses", "sound", "weather", "travellers", "weather effects"]
var guard := BootGuard.new()
## The same steps with the share of the loading time each takes (tenths of a second on a PC, measured), for the loading screen's bar.
const STEPS := {"world data": 1, "quality settings": 1, "sky and lighting": 1, "ground photo textures": 1, "ground": 2, "water": 1, "trees": 1, "rocks": 8,
	"plants": 4, "mushrooms and crystals": 1, "village": 2, "town streets": 1, "your house and the church": 46, "player": 3, "grass": 2, "wildlife": 1, "horses": 1,
	"sound": 1, "weather": 1, "villagers": 9, "quests": 1, "world features": 2, "interiors, firearm and lights": 20, "travellers": 1, "weather effects": 4, "first frame": 8}
var opening: Opening
## The developer panel (F1 / DEV button) when game_config.json has "admin_panel": true.
var admin: AdminPanel
## Loads and frees the heavy parts of places as the player moves (Phase 1).
var streamer: RegionStreamer
var hills: HillsBetween
## Navigation mesh tiles round the player (creatures, foes and people walk round things).
var nav: WorldNav
## Loading progress (0..1) at the current boot step.
var _progress := 0.0
## Camera headings the shader warm-up looks along (2 frames each).
const WARMUP_TURNS := 8
var booted := false


func _ready() -> void:
	_parse_args()
	LightPictures.on = mobile
	if "--test-zone" in OS.get_cmdline_user_args():
		# The Terrain3D green-valley test zone (also from exported builds).
		get_tree().change_scene_to_file.call_deferred("res://world/test_zone/green_valley.tscn")
		return
	UiTheme.click_sounds(self)
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	guard.begin(str(ProjectSettings.get_setting("application/config/version", "")), SCENERY + Expansion.can_leave_out())
	guard.left_out.append_array(_leave_out)
	lite = mobile or _wants_lite(SaveGame.load_settings())
	opening = Opening.new()
	add_child(opening)
	if guard.stopped_in != "":
		opening.note.text = "Last time the game stopped while loading %s. Trying again." % guard.stopped_in
	_boot()


## Whether to run the lighter graphics on this PC.
func _wants_lite(s: Dictionary) -> bool:
	if "--lite" in OS.get_cmdline_user_args():
		return true
	if "--full" in OS.get_cmdline_user_args():
		return false
	match str(s.get("laptop_mode", "auto")):
		"on":
			return true
		"off":
			return false
	if DisplayServer.get_name() == "headless":
		return false
	# Built-in (integrated) graphics, as in most laptops, or the OpenGL fallback.
	var kind := RenderingServer.get_video_adapter_type()
	if kind == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return false
	if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return true
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return true
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	for weak in ["intel", "uhd", "iris", "radeon(tm) graphics", "radeon graphics", "vega", "mali", "adreno"]:
		if gpu.contains(weak):
			return true
	return false


func _mark(step: String) -> void:
	guard.enter(step)
	if opening and STEPS.has(step):
		var done := 0.0
		for k in STEPS:
			if k == step:
				break
			done += STEPS[k]
		_progress = done / STEPS.values().reduce(func(a, b): return a + b)
		opening.set_progress(_progress, "Loading " + step)


func _clear_stream_cache() -> void:
	var d := DirAccess.open(Fortress.STREAM_CACHE)
	if d:
		for f in d.get_files():
			d.remove(f)


## Inside a long step: names the part being built and lets the screen draw a frame.
## False if this part is left out of this launch (see BootGuard).
func sub_step(what: String) -> bool:
	guard.enter(what)
	if opening:
		opening.set_progress(_progress, "Loading " + what)
	await get_tree().process_frame
	return not what in guard.left_out


## Turns the camera once round behind the loading screen, so the graphics card
## prepares the shaders of everything near the start before play begins (they
## would otherwise stutter the first minutes of play).
func _warm_up_shaders() -> void:
	if player == null or DisplayServer.get_name() == "headless":
		return
	var pivot: Node3D = player.get("cam_pivot")
	if pivot == null:
		return
	var yaw := pivot.rotation.y
	for i in WARMUP_TURNS:
		pivot.rotation.y = yaw + TAU * float(i) / WARMUP_TURNS
		await get_tree().process_frame
		await get_tree().process_frame
	pivot.rotation.y = yaw


func _step(name: String) -> bool:
	_mark(name)
	await get_tree().process_frame
	await get_tree().process_frame
	return not name in guard.left_out


func _boot() -> void:
	# Streamed places cache their meshes per run: start each run with none.
	_clear_stream_cache()
	# The big models start coming off storage on worker threads right away.
	Preloader.start()
	StoneModel.may_stream = false
	if await _step("world data"):
		if not data.load_data():
			opening.note.text = "World data missing."
			return
	if await _step("quality settings"):
		var q := Quality.new()
		add_child(q)
		q.setup(mobile, config)
		if lite and not mobile:
			q.setup_lite()
		quality = q
	if await _step("sky and lighting"):
		sky = SkyCycle.new()
		add_child(sky)
		sky.setup(lite, config)
		if shot_hour >= 0.0:
			sky.time_of_day = shot_hour
			sky.day_minutes = 100000.0
	var photo_ground: bool = await _step("ground photo textures")
	if await _step("ground"):
		terrain = Terrain.new()
		add_child(terrain)
		terrain.setup(data, lite, photo_ground)
	if await _step("water"):
		water = Water.new()
		add_child(water)
		water.build(data.water, data.terrain_height, lite)
	var veg := Vegetation.new()
	add_child(veg)
	veg.mobile = lite
	veg.data = data
	veg.begin()
	if await _step("trees"):
		veg.add_kinds(["oak", "pine", "red_pine", "bamboo", "bare_tree", "acacia", "thorn", "palm", "baobab", "kapok", "broad"])
	if await _step("rocks"):
		veg.add_kinds(["model_rock"])
	if await _step("plants"):
		veg.add_kinds(["model_plant"])
	if await _step("mushrooms and crystals"):
		veg.add_kinds(["mushroom", "crystal"])
	veg.done()
	if await _step("village"):
		village = Village.new()
		add_child(village)
		village.setup(data)
	if await _step("town streets"):
		town = Town.new()
		add_child(town)
		town.setup(data, village)
	if village and await _step("your house and the church"):
		expansion = Expansion.new()
		add_child(expansion)
		await expansion.build_landmarks(self)
	_mark("player")
	await get_tree().process_frame
	_spawn_player()
	touch = DisplayServer.is_touchscreen_available() or mobile
	hud = Hud.new()
	add_child(hud)
	player.data = data
	player.health_changed.connect(hud.set_health)
	player.hurt.connect(hud.flash_hurt)
	player.died.connect(_on_player_died)
	hud.set_health(player.health, player.max_health)
	state = GameState.new()
	add_child(state)
	state.player = player
	state.notify.connect(func(t: String, kind: String) -> void: hud.toast(t, kind))
	player.said.connect(func(t: String) -> void: hud.toast(t))
	state.changed.connect(_update_stats)
	player.use_potion = state.use_potion
	player.healing_left = state.healing_left
	state.load_state({})
	if await _step("grass"):
		grass = GrassField.new()
		add_child(grass)
		grass.setup(data, player, lite)
		terrain.material.set_shader_parameter("floor_mask", grass.floors)
		terrain.material.set_shader_parameter("grass_reach", grass.reach)
	var creatures: Array = []
	if await _step("wildlife"):
		var wildlife := Wildlife.new()
		add_child(wildlife)
		wildlife.setup(data, player, lite)
		await wildlife.settle()
		creatures = wildlife.animals
	if await _step("horses"):
		stable = Stable.new()
		add_child(stable)
		stable.setup(data, player)
		await stable.settle()
	if await _step("sound"):
		audio = GameAudio.new()
		add_child(audio)
		audio.setup(data, player, creatures)
	if sky and await _step("weather"):
		weather = Weather.new()
		add_child(weather)
		weather.setup(sky, data, lite, config)
		weather.audio = audio
		weather.village = village
	if await _step("villagers"):
		story = Story.new()
		add_child(story)
		story.state = state
		story.on_heart_blade = func(quiet: bool) -> void:
			state.add_item("heart_blade", 1, quiet)
		await story.setup(data, player, hud, touch, town, mobile, true)
		if lite and not mobile:
			story.draw_cap = 30
		story.progress_changed.connect(save_game)
	if audio:
		# Each weapon style and move has its own whoosh: heavy cuts are deep, quick blades light.
		player.swung_move.connect(func(_id: String, kind: String) -> void:
			if kind == "oath":
				return   # (it has its own sound)
			var snd := "sword_heavy" if kind == "heavy" else ("sword_quick" if player.weapon_style == "quick" else "sword_swing_%d" % (player.swing % 3))
			var pitch := 0.88 if player.weapon_style == "long" else 1.0
			get_tree().create_timer(0.12).timeout.connect(func() -> void: audio.sfx(snd, -6.0, randf_range(0.95, 1.05) * pitch)))
		player.parried.connect(func(_by: Node3D) -> void:
			audio.sfx("block", 0.0, 1.45)
			audio.sfx("sword_hit", -4.0, 1.3))
		player.struck.connect(func(_t: Node3D, _p: Vector3) -> void:
			if player.move.get("limb", "") != "":
				audio.sfx("punch_heavy" if player.move.get("kind", "") == "heavy" else ("kick_hit" if "Foot" in str(player.move.limb) else "punch_hit"), -2.0, randf_range(0.92, 1.08))
				return
			audio.sfx("finisher" if player.move_id == "finisher" else "sword_hit", -2.0, randf_range(0.9, 1.1) * (0.85 if player.move.get("kind", "") == "heavy" else 1.0)))
		player.struck_shield.connect(func(_t: Node3D, _p: Vector3) -> void: audio.sfx("block", -3.0, randf_range(1.05, 1.2)))
		player.sfx_hook = func(n: String, db: float) -> void: audio.sfx(n, db)
		player.blocked_hit.connect(func() -> void: audio.sfx("block", -4.0))
		player.dodged.connect(func() -> void: audio.sfx("roll", -6.0))
		player.splashed.connect(func() -> void: audio.sfx("splash", -6.0, randf_range(0.9, 1.1)))
		hud.banner_shown.connect(func(t: String) -> void:
			if t.begins_with("Discovered"):
				audio.sfx("discover", -6.0)
			elif t.contains("Quest") or t.contains("defeated") or t.contains("awakened") or t.contains("Treasure"):
				audio.sfx("quest", -6.0))
		state.notify.connect(func(_t: String, kind: String) -> void:
			if kind == "coins":
				audio.sfx("coins", -8.0)
			elif kind == "level":
				audio.sfx("quest", -4.0)
			elif _t.begins_with("Drank"):
				audio.sfx("potion", -6.0))
	if story and await _step("quests"):
		quests = Quests.new()
		add_child(quests)
		quests.setup(data, player, hud, story, state)
		quests.sky = sky
		quests.quest_changed.connect(func() -> void:
			_update_stats()
			_queue_save())
	if quests and await _step("world features"):
		features = WorldFeatures.new()
		add_child(features)
		quests.features = features
		quests.spawn_creature = features.spawn_creature
		features.setup(data, player, hud, story, state, quests, village, sky, audio, mobile)
		economy = Economy.new()
		add_child(economy)
		corpses = Corpses.new()
		add_child(corpses)
		corpses.setup(config, lite, player, data.height, data.normal)
		corpses.story = story
		corpses.state = state
		corpses.hud = hud
		services = Services.new()
		add_child(services)
		services.state = state
		services.quests = quests
		services.features = features
		services.story = story
		story.services = services.for_villager
		journal = Journal.new()
		add_child(journal)
		journal.quests = quests
		journal.state = state
		journal.features = features
		journal.data = data
		journal.player = player
		if expansion:
			journal.on_travel = expansion.fast_travel
			journal.travel_block = expansion.travel_block
	if expansion and features and await _step("interiors, firearm and lights"):
		await expansion.wire(self)
	if economy and await _step("travellers"):
		travellers = Travellers.new()
		add_child(travellers)
		travellers.setup(self)
		birds = Birds.new()
		add_child(birds)
		birds.setup(config, data, player, sky, lite)
		pickups = Pickups.new()
		add_child(pickups)
		pickups.setup(data, player, state, hud, sky, lite)
	if await _step("weather effects"):
		effects = ZoneEffects.new()
		add_child(effects)
		effects.setup(player, lite)
	if sky:
		sky.night_changed.connect(_on_night)
	for n in [village, town, expansion, features]:
		if n:
			Quality.merge_static(n)
			Quality.limit_draw_distance(n, lite)
	Quality.fade_lights(self, lite)
	hills = HillsBetween.new()
	add_child(hills)
	hills.data = data
	var houses: Array = village.buildings.map(func(b: Dictionary) -> Node3D: return b.root) if village else []
	if expansion:
		houses.append_array([expansion.palace, expansion.chateau, expansion.church] + find_children("*", "Cottage", true, false))
	for house: Node3D in houses + [town]:
		if house:
			hills.add_place(house)
	_build_ui()
	_mark("first frame")
	await _warm_up_shaders()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	guard.finish()
	StoneModel.may_stream = true
	# Places load their heavy parts only while the player is near (from here on).
	streamer = RegionStreamer.new()
	add_child(streamer)
	streamer.player = player
	nav = WorldNav.new()
	add_child(nav)
	nav.setup(data, player)
	if AdminPanel.enabled(config):
		admin = AdminPanel.new()
		add_child(admin)
		admin.setup(self)
	booted = true
	if fly.size() == 5:
		var cam := Camera3D.new()
		cam.far = 5000.0
		add_child(cam)
		cam.position = Vector3(float(fly[0]), float(fly[1]), float(fly[2]))
		cam.rotation_degrees = Vector3(float(fly[4]), float(fly[3]), 0)
		cam.current = true
	settings = SaveGame.load_settings()
	_apply_settings(settings)
	menu = GameMenu.new()
	add_child(menu)
	menu.new_game.connect(_new_game)
	menu.continue_game.connect(_continue_game)
	menu.resumed.connect(_resume)
	menu.save_and_quit.connect(_save_and_quit)
	menu.quit_game.connect(func() -> void:
		save_game()
		guard.closed()
		get_tree().quit())
	menu.load_slot.connect(_load_slot)
	menu.save_now.connect(func() -> void:
		in_title = false
		save_game())
	menu.slot_renamed.connect(func(id: String, n: String) -> void:
		if id == current_slot:
			slot_name = n)
	menu.open_journal.connect(func(section: String) -> void:
		if journal:
			menu.hide_menu()
			journal.open_journal(section)
			# Closing a journal opened from the pause menu goes back to it.
			journal.closed.connect(_pause, CONNECT_ONE_SHOT))
	menu.settings_changed.connect(func(s: Dictionary) -> void:
		_apply_settings(s)
		SaveGame.save_settings(s))
	menu.report = func() -> String: return PhoneReport.text(self)
	menu.bring_back.connect(func() -> void:
		guard.bring_back()
		guard.closed()
		get_tree().quit())
	if shot_act == "title":
		hud.visible = false
		menu.show_title(true, settings)
	if shot_path == "" and tour.is_empty():
		in_title = true
		hud.visible = false
		get_tree().paused = true
		var played := SaveGame.has_save()
		menu.show_title(played, settings)
		if not guard.left_out.is_empty():
			menu.show_missing(guard.left_out)
		if DeviceCheck.wanted():
			var dc := DeviceCheck.new()
			add_child(dc)
			dc.setup(self)
		opening.play(menu.title_logo, not played)
	else:
		opening.end()


# ---------- Menus, saving and respawning ----------

func _apply_settings(raw: Dictionary) -> void:
	settings = raw
	var s := Quality.resolve_preset(raw, mobile, lite)
	GameAudio.apply_volumes(s.music, s.effects, s.master, s.ambience)
	UiTheme.reduced_motion = s.reduced_motion
	get_tree().root.content_scale_factor = clampf(float(s.text_size), 0.85, 1.3)
	if quality:
		quality.set_preset(s.quality)
	if player:
		player.look_mult = s.sensitivity
		player.camera.far = {"near": 1200.0, "normal": 2500.0}.get(s.view_distance, 5000.0)
	if hud_fps:
		hud_fps.visible = s.show_fps
	if hud:
		hud.set_full(s.hud_full)
	if sky:
		sky.env.adjustment_brightness = clampf(float(s.brightness), 0.7, 1.3)
		sky.set_shadow_quality(s.shadows)
		sky.set_effects(s.fx_level)
	if grass:
		grass.set_density(s.foliage)
	if expansion and expansion.director:
		expansion.director.set_settings(str(s.get("event_frequency", "normal")), bool(s.get("events_rare", true)), bool(s.get("events_combat", true)), bool(s.get("events_ambient", true)))
	if not mobile and not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if s.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode and not (mode == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(mode)
		if not s.fullscreen:
			var wh: PackedStringArray = str(s.window_size).split("x")
			var want := Vector2i(int(wh[0]), int(wh[1])) if wh.size() == 2 else Vector2i(1600, 900)
			if DisplayServer.window_get_size() != want and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_size(want)
				DisplayServer.window_set_position(DisplayServer.screen_get_position() + (DisplayServer.screen_get_size() - want) / 2)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if s.vsync else DisplayServer.VSYNC_DISABLED)
		var vp := get_viewport()
		# MSAA is too heavy for laptop graphics; they get FXAA instead.
		vp.msaa_3d = Viewport.MSAA_2X if s.aa == "msaa" and not lite else Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if s.aa == "off" else Viewport.SCREEN_SPACE_AA_FXAA


## Starts a new adventure in a new save slot (other slots are never touched).
## hero: what the creation screen made (Hero.clean fills in the rest).
func _new_game(slot_name := "", hero := {}) -> void:
	if current_slot != "" and not in_title:
		save_game()   # keep the adventure we are leaving
	leave_off()
	if slot_name.strip_edges() == "":
		slot_name = SaveGame.next_name()
	current_slot = SaveGame.new_slot(slot_name)
	self.slot_name = slot_name
	playtime = 0.0
	RegionStore.clear()
	if state:
		var made := Hero.clean(hero)
		state.load_state({})
		if made != state.hero:
			state.items = {"potion": 3}
			state.hero = made
			Hero.outfit_start(made, state)
			state.apply_stats()
			state.changed.emit()
	if economy:
		economy.load_state({})
	if story:
		story.load_state({})
	if quests:
		quests.load_state({})
	if features:
		features.end_event()
		features.refresh()
	# You begin at your own front gate, looking down the lane to Hollow Farm.
	var begin := home() + (Vector3(-6.5, 0, -1.6) if expansion and expansion.house_index >= 0 else Vector3.ZERO)
	player.respawn(Vector3(begin.x, data.height(begin.x, begin.z) + 0.3, begin.z))
	player.yaw = PI * 0.5 if expansion and expansion.house_index >= 0 else 0.0
	if stable:
		stable.reset()
	if sky:
		sky.time_of_day = config.get("start_hour", 7.6)
		sky.day = 0
	if expansion and expansion.player:
		expansion.on_new_game()
	_resume()
	if quests and expansion and expansion.farm:
		for id in ["maren", "garrick", "colm", "tansy", "elara"]:
			state.flags["met:" + id] = true   # you grew up here: they are in your journal from the start
		hud.show_notice("Morning, on the edge of Brickton.\nMaren is expecting you at Hollow Farm. Follow the gold arrow down the lane.")
	else:
		hud.show_notice("Find the village to the west.\nSomeone there needs your help.")
	save_game()


## What you are in the middle of ends here and goes no further, least of all in another adventure:
## the scene is cut, whoever is talking stops, and a boat, a rod or a contest lets go of you.
func leave_off() -> void:
	for act: ActStage in [ActOne.instance, ActTwo.instance, ActThree.instance, ActFour.instance]:
		if act:
			act.cut()
	if story:
		story.drop()
	player.let_go()
	player.in_conversation = false
	if hud:
		hud.hush()


## Continues the most recently saved adventure.
func _continue_game() -> void:
	_load_slot(SaveGame.latest_slot())


## Loads an adventure exactly where it was saved, replacing whatever is in play
## (which was saved first when the pause menu opened).
func _load_slot(id: String) -> void:
	if id == "":
		return
	var s := SaveGame.load_save(id)
	if current_slot != "" and current_slot != id and not in_title:
		save_game()
	leave_off()
	current_slot = id
	RegionStore.load_slot(id)
	slot_name = str(s.get("meta", {}).get("name", "Adventure"))
	playtime = float(s.get("playtime", s.get("meta", {}).get("playtime", 0.0)))
	if features:
		features.end_event()
	if s.has("player"):
		var p: Array = s.player
		player.respawn(Vector3(p[0], maxf(p[1], data.height(p[0], p[2]) + 0.1), p[2]))
		player.yaw = s.get("yaw", 0.0)
		player.health = s.get("health", player.max_health)
		player.health_changed.emit(player.health, player.max_health)
	if state:
		state.load_state(s.get("progress", {"items": {"potion": 3}}))
	if economy and state:
		economy.load_state(state.flags.get("economy", {}))
	if story:
		story.load_state(s.get("story", {}))
	if quests:
		quests.load_state(s.get("quests", {}))
	if features:
		features.refresh()
	if stable:
		stable.load_state(s.get("horses", {}))
	if sky and s.has("hour"):
		sky.time_of_day = s.hour
	if sky:
		sky.day = int(s.get("day", 0))
	if weather:
		weather.load_state(s.get("weather", {}))
	if expansion and expansion.player:
		expansion.on_loaded()
	_resume()
	save_game()   # marks it as the adventure last played (Continue)


func _resume() -> void:
	in_title = false
	if is_instance_valid(opening):
		opening.end()
	menu.hide_menu()
	hud.visible = true
	get_tree().paused = false


func _pause() -> void:
	if not booted or in_title or get_tree().paused:
		return
	save_game()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.visible = false
	var where: String = data.place_name(player.global_position.x, player.global_position.z) if data else ""
	menu.current_slot = current_slot
	var info := "%s   ·   %s   ·   %s" % [slot_name, where, sky.clock_text()] if sky else where
	menu.show_pause(settings, info, "Progress saved" if current_slot != "" else "Not saved")


func _save_and_quit() -> void:
	save_game()
	in_title = true
	hud.visible = false
	menu.show_title(true, settings)


## Writes progress to the current adventure's slot (position, health, quests,
## items, discoveries, time of day, horses, playtime).
func save_game() -> void:
	# Never at the title screen: the world there is not anyone's adventure yet.
	if player == null or player.dead or shot_path != "" or current_slot == "" or in_title:
		return
	var p := player.global_position
	var region: String = data.place_name(p.x, p.z) if data else ""
	last_saved_msec = Time.get_ticks_msec()
	if hud:
		hud.show_saving()
	if economy and state:
		state.flags["economy"] = economy.save_state()
	RegionStore.save(current_slot)
	SaveGame.save(current_slot, {
		"playtime": playtime,
		"player": [p.x, p.y, p.z], "yaw": player.yaw, "health": player.health,
		"story": story.save_state() if story else {},
		"progress": state.save_state() if state else {},
		"quests": quests.save_state() if quests else {},
		"hour": sky.time_of_day if sky else 8.0,
		"day": sky.day if sky else 0,
		"horses": stable.save_state() if stable else {},
		"weather": weather.save_state() if weather else {},
	}, {"name": slot_name, "region": region, "level": state.level if state else 1, "playtime": playtime})


var _save_soon := false


## Saves at the end of the frame (several quest changes can arrive together).
func _queue_save() -> void:
	if _save_soon:
		return
	_save_soon = true
	await get_tree().process_frame
	_save_soon = false
	save_game()


func _update_stats() -> void:
	if hud and state:
		hud.set_stats(state.coins, state.level, state.xp, state.xp_for_next(), state.count("potion") + state.count("elixir"))


func _on_player_died() -> void:
	hud.show_defeated(true)
	await get_tree().create_timer(player.combat.get("respawn_delay", 3.5)).timeout
	player.respawn(home() + Vector3(0, 0.3, 0))
	hud.show_defeated(false)
	hud.show_notice("You wake at home. Somebody carried you back.")


## Where you begin, and wake after a fall: your own front gate (or the meadow,
## if your house didn't load).
func home() -> Vector3:
	var gate := expansion.home_gate() if expansion else Vector3.INF
	if gate != Vector3.INF:
		return gate
	var sp: Array = config.get("spawn", [0, 0, 40])
	return Vector3(sp[0], data.height(sp[0], sp[2]), sp[2])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_P]:
		if get_tree().paused and not in_title:
			_resume()
		else:
			_pause()


## The map's waypoint (GameState.flags "waypoint" {name, pos [x, z]}) on screen; reaching it clears it.
func _update_waypoint() -> void:
	var wp = state.flags.get("waypoint", {}) if state else {}
	if not wp is Dictionary or wp.is_empty():
		hud.waypoint_pos = Vector3.INF
		return
	var who: Villager = story.by_id.get(str(wp.get("npc", ""))) if story and wp.has("npc") else null
	if who and is_instance_valid(who):   # a person, not a place: the way moves with them
		wp.pos = [who.global_position.x, who.global_position.z]
	var at := Vector2(wp.pos[0], wp.pos[1])
	hud.waypoint_pos = Vector3(at.x, data.height(at.x, at.y), at.y)
	hud.waypoint_name = str(wp.get("name", ""))
	if Vector2(player.global_position.x, player.global_position.z).distance_to(at) < (5.0 if wp.has("npc") else 12.0):
		state.flags.erase("waypoint")
		hud.toast(("Here is %s" if wp.has("npc") else "Arrived: %s") % hud.waypoint_name, "quest")
		hud.waypoint_pos = Vector3.INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()
		if what == NOTIFICATION_APPLICATION_PAUSED:
			guard.away(true)
		elif what == NOTIFICATION_WM_CLOSE_REQUEST:
			guard.closed()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		guard.away(false)
	elif what == NOTIFICATION_OS_MEMORY_WARNING:
		# The phone is about to kill us for memory: keep the progress, say why in the log.
		push_warning("Low memory warning (%.0f MB in use)" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))
		save_game()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--hour="):
			shot_hour = float(a.substr(7))
		elif a.begins_with("--spawn="):
			var p := a.substr(8).split(",")
			config_spawn_override = Vector3(float(p[0]), 0, float(p[1]))
			spawn_yaw = float(p[2]) if p.size() > 2 else 0.0
		elif a.begins_with("--ui_tour="):
			ui_tour = a.substr(10).split(",")
		elif a.begins_with("--tour="):
			tour = a.substr(7).split(";")
		elif a.begins_with("--fly="):
			fly = a.substr(6).split(",")
		elif a.begins_with("--act="):
			shot_act = a.substr(6)
		elif a == "--mobile":
			mobile = true
		elif a.begins_with("--leave-out="):
			_leave_out = a.substr(12).split(",")   # for tools: a quicker start without these parts


## Debug camera for screenshots: x,y,z,yaw_deg,pitch_deg.
var fly: PackedStringArray = []
## Screenshot tour: "x,y,z,yaw,pitch,hour[,weather];..." saved as <shot>_<n>.png
var tour: PackedStringArray = []
## Interface screenshot tour: "title,pause,settings,quests,people,inventory,map,dialogue,hud"
## saved as <shot>_ui_<name>.png (dev tool for checking the menus).
var ui_tour: PackedStringArray = []
var tour_cam: Camera3D
var _leave_out: PackedStringArray = []
var config_spawn_override := Vector3.INF
var spawn_yaw := 0.0


func _spawn_player() -> void:
	player = Player.new()
	player.setup(config)
	var s: Array = config.get("spawn", [0, 0, 40])
	var p := Vector3(s[0], 0, s[2])
	if config_spawn_override != Vector3.INF:
		p = config_spawn_override
	p.y = data.height(p.x, p.z) + 0.3
	player.position = p
	add_child(player)
	player.yaw = spawn_yaw


func _on_night(amount: float) -> void:
	if grass:
		grass.set_night(amount)
	if village:
		village.set_night(amount)
	if town:
		town.set_night(amount)
	if expansion:
		expansion.set_night(amount)


func _label(pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _build_ui() -> void:
	var layer: CanvasLayer = hud   # clock, FPS and place names hide with the HUD (menus)
	hud_fps = _label(Vector2(18, 12), 18)
	layer.add_child(hud_fps)
	hud_clock = _label(Vector2(18, 38), 22)
	layer.add_child(hud_clock)
	hud_zone = _label(Vector2.ZERO, 46)
	hud_zone.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_zone.position = Vector2(-300, 70)
	hud_zone.size = Vector2(600, 60)
	hud_zone.modulate.a = 0.0
	hud_zone.add_theme_font_override("font", UiTheme.title_font())
	hud_zone.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	hud_clock.add_theme_font_override("font", UiTheme.title_font())
	layer.add_child(hud_zone)
	if DisplayServer.is_touchscreen_available() or mobile:
		var tc := TouchControls.new()
		tc.player = player
		tc.on_pause = _pause
		if journal:
			tc.on_journal = journal.open_journal
		tc.between_bouts = func() -> bool: return is_instance_valid(FightClub.instance) and FightClub.instance.in_tournament()
		tc.on_layout = hud.make_room
		layer.add_child(tc)
		touch_controls = tc


func _process(delta: float) -> void:
	if player == null or sky == null or hud_fps == null:
		return
	Villager.hour = sky.time_of_day
	if economy and not in_title and not get_tree().paused:
		economy.advance(sky.time_of_day, delta)
	if not in_title and not get_tree().paused:
		playtime += delta
	autosave -= delta
	if autosave <= 0.0:
		autosave = AUTOSAVE_EVERY
		save_game()
		if not in_title:
			guard.playing("%d, %d" % [int(player.global_position.x), int(player.global_position.z)], PhoneReport.megabytes())
	var p := player.global_position
	var w := data.zone(p.x, p.z)
	sky.set_zone(w)
	if effects:
		effects.update(w, sky.night)
	hud_fps.text = "%d FPS" % Engine.get_frames_per_second()
	_water_t -= delta
	if _water_t <= 0.0:
		_water_t = 0.5
		var wc := weather.current() if weather else {}
		Water.set_conditions(sky.night, float(wc.get("precip", 0.0)) * (1.0 if weather and weather.precip_type == "rain" else 0.3), float(wc.get("wind", 0.8)))
		Villager.bad_weather = float(wc.get("precip", 0.0)) > 0.6
	# Swimming: stamina and breath bars; under the surface, the water closes over the view.
	_update_waypoint()
	# Climbing shares the stamina bar.
	var climb_full := float(player.climb_cfg.get("stamina", 100.0))
	hud.set_ring(not player.brawl.is_empty())
	hud.set_swim(player.swim_state != "dry" or player.climbing or player.stamina_climb < climb_full - 0.5,
		(player.stamina_climb / climb_full) if player.swim_state == "dry" else player.stamina_swim / float(player.swim_cfg.get("stamina", 100.0)),
		player.breath / float(player.swim_cfg.get("breath", 28.0)), player.swim_state == "dive")
	var cam_s := Player.surface_y(player.camera.global_position)
	hud.set_underwater(cam_s != -INF and player.camera.global_position.y < cam_s - 0.05)
	hud_clock.text = sky.clock_text()
	# Show the zone name when you walk into a new one.
	last_zone = data.dominant_zone(p.x, p.z)
	var here := data.place_name(p.x, p.z)
	if hud_zone.text != here:
		hud_zone.text = here
		zone_timer = 3.5
	if hud.busy() or hud.boss_box.visible:   # the place's name waits for its turn
		hud_zone.modulate.a = 0.0
	else:
		zone_timer -= delta
		hud_zone.modulate.a = clampf(minf(zone_timer, 3.5 - zone_timer) * 2.0, 0.0, 1.0)

	if tour.size() > 0:
		if booted:
			_run_tour()
		return
	if ui_tour.size() > 0:
		if booted:
			_run_ui_tour()
		return
	if shot_path != "":
		shot_frames += 1
		if shot_act.begins_with("ride") and stable:
			# Debug: climb on the nearest horse and ride ("ride_run" gallops).
			if shot_frames == 20:
				var near: Horse = null
				for h in stable.horses:
					if near == null or h.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
						near = h
				player.mount(near)
			if shot_frames > 20 and shot_act != "ride":
				player.move_input = Vector2(0, -1)
				player.sprint_held = shot_act == "ride_run"
		if shot_frames == 40:
			match shot_act:
				"attack":
					player.attack_pressed = true
				"talk":
					story.interact()
				"hurt":
					player.take_damage(35.0, player.global_position + Vector3(1, 0, 0))
				"journal", "map", "people", "inventory", "discoveries":
					journal.open_journal("quests" if shot_act == "journal" else shot_act)
					get_tree().paused = false   # keep the screenshot counter running
				"pause":
					_pause()
					get_tree().paused = false
				"settings":
					_pause()
					menu._open_settings("pause")
					get_tree().paused = false
		if shot_frames == 50:
			for l in [hud_fps, hud_clock, hud_zone]:
				l.visible = false
		if shot_frames == 60:
			get_viewport().get_texture().get_image().save_png(shot_path)
			get_tree().quit()


func _run_ui_tour() -> void:
	var idx := shot_frames / 12
	var f := shot_frames % 12
	shot_frames += 1
	get_viewport().scaling_3d_scale = 0.35   # the 3D behind is only a backdrop; keeps software rendering quick
	if idx >= ui_tour.size():
		get_tree().quit()
		return
	var what := ui_tour[idx]
	if f == 0:
		journal.visible = false
		menu.hide_menu()
		story.hud.hide_dialogue()
		get_tree().paused = false
		hud.visible = true
		match what:
			"title":
				hud.visible = false
				menu.show_title(true, settings)
			"pause":
				_pause()
			"settings", "settings_audio", "settings_graphics":
				_pause()
				menu._open_settings("pause")
				menu.settings_tabs.current_tab = {"settings": 0, "settings_audio": 2, "settings_graphics": 1}[what]
			"confirm":
				hud.visible = false
				menu.show_title(true, settings)
				menu._ask_new_game()
			"slots":
				hud.visible = false
				menu.show_title(true, settings)
				menu._open_slots("title")
			"dialogue":
				story._start_dialogue(story.by_id["elder"])
			"hud":
				hud.toast("+50 coins", "coins")
				hud.toast("Quest updated", "quest")
				hud.show_banner("The Old Mill", "Discovered")
			_:
				journal.open_journal(what)
		get_tree().paused = false   # keep the counter running
	if f == 10:
		get_viewport().get_texture().get_image().save_png(shot_path.get_basename() + "_ui_%s.png" % what)


func _run_tour() -> void:
	if tour_cam == null:
		tour_cam = Camera3D.new()
		tour_cam.far = 5000.0
		add_child(tour_cam)
		tour_cam.current = true
		for l in [hud_fps, hud_clock, hud_zone]:
			l.visible = false
	var idx := shot_frames / 70
	var f := shot_frames % 70
	shot_frames += 1
	if idx >= tour.size():
		get_tree().quit()
		return
	var v := tour[idx].split(",")
	if f == 0:
		var pos := Vector3(float(v[0]), float(v[1]), float(v[2]))
		pos.y += data.height(pos.x, pos.z)
		tour_cam.position = pos
		tour_cam.rotation_degrees = Vector3(float(v[4]), float(v[3]), 0)
		sky.time_of_day = float(v[5])
		player.position = Vector3(pos.x, data.height(pos.x, pos.z) + 0.2, pos.z) + Basis(Vector3.UP, deg_to_rad(float(v[3]))) * Vector3(0.6, 0, -4.0)
		player.position.y = data.height(player.position.x, player.position.z) + 0.2
		player.body.rotation.y = deg_to_rad(float(v[3])) + PI
		sky.zone_w = data.zone(pos.x, pos.z)
		# Optional 7th field: the weather for this shot, already in full swing.
		if weather and v.size() > 6:
			weather.load_state({"kind": v[6], "hours_left": 5.0, "wetness": 1.0 if v[6] in ["rain", "storm"] else 0.0, "snow": 1.0 if v[6] == "snow" else 0.0})
	if f == 69:
		get_viewport().get_texture().get_image().save_png(shot_path.get_basename() + "_%d.png" % idx)
