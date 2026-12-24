class_name AdminPanel
extends CanvasLayer
## The admin (developer) panel: a test tool, not part of the game.
## Open it with F1 (or the backquote key) on PC, or the small DEV button on a
## phone. While it is open the game is paused. Tabs:
##   Travel  - jump to every town and site, or to the map's waypoint
##   Story   - go to the start of a chapter, with everything before it done (StoryJump)
##   Spawn   - any creature or boss, a few metres in front of you
##   Events  - start any world event right where you stand
##   World   - time of day and weather
##   Player  - god mode, heal, levels, coins, items
## A line at the top shows frame rate, memory and position for performance notes.
##
## It only exists when data/game_config.json has "admin_panel": true, or in a
## debug build. Set that flag to false for a public release.

## Hours the time buttons jump to.
const TIMES := {"Dawn": 6.0, "Morning": 9.0, "Noon": 12.0, "Dusk": 18.5, "Night": 23.0}
## Places that are not in landmarks.json: name -> [x, z].
const EXTRA_PLACES := {
	"Brickton meadow (start)": [0.0, 40.0],
	"Lantern Bay": [-50.0, 145.0],
	"Whitecrest Downs (race)": [-223.9, -698.0],
}

var world: Node
var root: Control
var dev_button: Button
var stats: Label
var status: Label
var god_mode := false
var _was_paused := false
var _places: Array = []        # [name, Vector2]
var _species: OptionButton
var _count: SpinBox
var _event: OptionButton


## True when the panel should be built for this run.
static func enabled(config: Dictionary) -> bool:
	return bool(config.get("admin_panel", false)) or OS.is_debug_build()


## Builds the panel for a booted world (world.gd calls this at the end of boot).
func setup(w: Node) -> void:
	world = w
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Only the small phone button is made now; the panel itself is built the
	# first time it opens, so it costs no memory in a normal play session
	# (the phone build sits right at its memory limit).
	_build_button()


func is_open() -> bool:
	return root != null and root.visible


func open() -> void:
	if root == null:
		_load_places()
		_build()
		root.visible = false
	if root.visible:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.visible = true
	_update_stats()


func close() -> void:
	if root == null:
		return
	root.visible = false
	if world and get_tree().paused and not _was_paused:
		get_tree().paused = false
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_F1, KEY_QUOTELEFT]:
			toggle()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and is_open():
			close()
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var p: Player = world.player if world else null
	if god_mode and p and not p.dead:
		p.health = p.max_health
	if dev_button:
		# Hide the phone button while the game is paused by a menu, so it never covers one.
		dev_button.visible = not get_tree().paused
	if is_open():
		_update_stats()


# --- Actions (public so tests can call them) ---

## Moves the player to x, z on the ground (off any horse, fully healed, out of whatever he was in
## the middle of).
func teleport(x: float, z: float) -> void:
	var p: Player = world.player
	world.leave_off()
	var y: float = world.data.height(x, z) + 0.3
	p.respawn(Vector3(x, y, z))
	_say("Teleported to %.0f, %.0f" % [x, z])


## The main story at the start of this chapter (a quest's id).
func story_to(quest: String) -> bool:
	var ok := StoryJump.to(world, quest)
	_say("The story is at %s" % world.quests.defs[quest].title if ok else "No such chapter: %s" % quest)
	return ok


## Spawns n of a creature (or boss) 8 m in front of the player.
func spawn(id: String, n := 1) -> int:
	var f: WorldFeatures = world.features
	if f == null:
		_say("No world features in this run")
		return 0
	var made := 0
	for i in n:
		var at := _ahead(8.0 + i * 2.5, (i - (n - 1) * 0.5) * 3.0)
		if f.boss_cfg.has(id):
			if f.spawn_boss(id, at, "admin"):
				made += 1
		elif f.species.has(id):
			if f.spawn_creature(id, at, "admin"):
				made += 1
	_say("Spawned %d x %s" % [made, id])
	return made


## Starts a world event here. Returns whether it began.
func start_event(id: String) -> bool:
	var d := WorldDirector.instance
	if d == null:
		_say("No world events in this run")
		return false
	var ok := d.start(id, world.player.global_position)
	_say("Started %s" % id if ok else "%s could not start: %s" % [id, d.last_fail])
	return ok


func set_hour(h: float) -> void:
	if world.sky:
		world.sky.time_of_day = fposmod(h, 24.0)
		_say("Time set to %s" % world.sky.clock_text())


func set_weather(kind: String) -> void:
	if world.weather:
		world.weather.set_weather(kind, 6.0)
		_say("Weather: %s" % kind)


func add_levels(n: int) -> void:
	var s: GameState = world.state
	for i in n:
		s.add_xp(s.xp_for_next() - s.xp)
	_say("Level %d" % s.level)


func give_coins(n: int) -> void:
	world.state.add_coins(n, true)
	_say("+%d coins" % n)


func give_item(id: String, n := 1) -> void:
	world.state.add_item(id, n, true)
	_say("+%d %s" % [n, world.state.item_name(id)])


## One of every item in items.json (quest items included).
func give_everything() -> int:
	var s: GameState = world.state
	var ids: Array = s.items_cfg.keys()
	for id in ids:
		s.add_item(id, 1, true)
	s.add_item("potion", 9, true)
	_say("Gave %d kinds of item" % ids.size())
	return ids.size()


# --- Building the panel ---

func _load_places() -> void:
	_places.clear()
	for n in EXTRA_PLACES:
		var v: Array = EXTRA_PLACES[n]
		_places.append([n, Vector2(v[0], v[1])])
	var lm = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	if lm is Dictionary:
		for e: Dictionary in lm.get("landmarks", []):
			# Stand just outside the footprint, not on a roof or inside a wall.
			var off := Vector2(0, float(e.get("d", 10.0)) * 0.5 + 12.0).rotated(-float(e.get("rot", 0.0)))
			_places.append([str(e.get("name", e.id)), Vector2(e.x, e.z) + off])


func _build_button() -> void:
	var touch := DisplayServer.is_touchscreen_available() or bool(world.get("mobile"))
	dev_button = Button.new()
	dev_button.text = "DEV"
	dev_button.focus_mode = Control.FOCUS_NONE
	dev_button.position = Vector2(18, 176)      # (under the health and the coins)
	dev_button.custom_minimum_size = Vector2(70, 44)
	dev_button.add_theme_font_size_override("font_size", 16)
	dev_button.modulate.a = 0.75
	dev_button.pressed.connect(open)
	dev_button.visible = touch
	if not touch:
		dev_button.queue_free()
		dev_button = null
	else:
		add_child(dev_button)


func _build() -> void:
	var touch := DisplayServer.is_touchscreen_available() or bool(world.get("mobile"))
	var fs := 22 if touch else 16

	root = PanelContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", UiTheme.flat(Color(0.05, 0.05, 0.07, 0.92), UiTheme.GOLD_BRIGHT, 2, 6))
	add_child(root)
	var box := VBoxContainer.new()
	root.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)
	var title := Label.new()
	title.text = "ADMIN PANEL (test builds only)"
	title.add_theme_font_size_override("font_size", fs + 4)
	title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var shut := _btn("Close", close, fs)
	shut.size_flags_horizontal = Control.SIZE_SHRINK_END
	shut.custom_minimum_size.x = 160
	top.add_child(shut)

	stats = Label.new()
	stats.add_theme_font_size_override("font_size", fs - 2)
	box.add_child(stats)
	status = Label.new()
	status.add_theme_font_size_override("font_size", fs - 2)
	status.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	box.add_child(status)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", fs)
	box.add_child(tabs)

	# Travel
	var travel := _grid(tabs, "Travel", 3 if touch else 4)
	for pl in _places:
		var at: Vector2 = pl[1]
		travel.add_child(_btn(pl[0], func(): teleport(at.x, at.y); close(), fs))
	travel.add_child(_btn("Map waypoint", _to_waypoint, fs))

	# Story
	var st := _grid(tabs, "Story", 1)
	var note := Label.new()
	note.text = "Everything before the chapter counts as done. It changes the game you are in: start a new one for it."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", fs - 2)
	st.add_child(note)
	for c: Array in StoryJump.CHAPTERS:
		var quest: String = c[0]
		st.add_child(_btn(c[1], func(): story_to(quest); close(), fs))

	# Spawn
	var sp := _grid(tabs, "Spawn", 1)
	_species = OptionButton.new()
	_species.add_theme_font_size_override("font_size", fs)
	_species.custom_minimum_size.y = 52 if touch else 34
	var f: WorldFeatures = world.features
	if f:
		for id in f.species.keys():
			_species.add_item(str(id))
		for id in f.boss_cfg.keys():
			_species.add_item("BOSS: " + str(id))
	sp.add_child(_species)
	_count = SpinBox.new()
	_count.min_value = 1
	_count.max_value = 8
	_count.value = 1
	_count.prefix = "How many:"
	sp.add_child(_count)
	sp.add_child(_btn("Spawn in front of me", _spawn_selected, fs))

	# Events
	var ev := _grid(tabs, "Events", 1)
	_event = OptionButton.new()
	_event.add_theme_font_size_override("font_size", fs)
	_event.custom_minimum_size.y = 52 if touch else 34
	var d := WorldDirector.instance
	if d:
		var ids: Array = d.events.keys()
		ids.sort()
		for id in ids:
			_event.add_item(str(id))
	ev.add_child(_event)
	ev.add_child(_btn("Start event here", func(): if _event.item_count: start_event(_event.get_item_text(_event.selected)), fs))

	# World
	var wd := _grid(tabs, "World", 3 if touch else 5)
	for t in TIMES:
		var h: float = TIMES[t]
		wd.add_child(_btn(t, func(): set_hour(h), fs))
	for k in Weather.KINDS.keys():
		var kind: String = k
		wd.add_child(_btn("Weather: " + kind, func(): set_weather(kind), fs))

	# Player
	var pl_grid := _grid(tabs, "Player", 3 if touch else 4)
	var god := CheckButton.new()
	god.text = "God mode"
	god.add_theme_font_size_override("font_size", fs)
	god.toggled.connect(func(on: bool): god_mode = on; _say("God mode " + ("on" if on else "off")))
	pl_grid.add_child(god)
	pl_grid.add_child(_btn("Heal", func(): world.player.health = world.player.max_health; _say("Healed"), fs))
	pl_grid.add_child(_btn("+1 level", func(): add_levels(1), fs))
	pl_grid.add_child(_btn("+10 levels", func(): add_levels(10), fs))
	pl_grid.add_child(_btn("+500 coins", func(): give_coins(500), fs))
	pl_grid.add_child(_btn("+10 potions", func(): give_item("potion", 10), fs))
	pl_grid.add_child(_btn("Give every item", give_everything, fs))


func _grid(tabs: TabContainer, name: String, cols: int) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var g := GridContainer.new()
	g.columns = cols
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	scroll.add_child(g)
	return g


func _btn(text: String, cb: Callable, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	b.custom_minimum_size = Vector2(0, 52 if fs > 18 else 34)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", UiTheme.flat(Color(0.16, 0.15, 0.14, 0.95), Color(0.55, 0.45, 0.25), 1, 5))
	b.add_theme_stylebox_override("hover", UiTheme.flat(Color(0.26, 0.23, 0.18, 0.95), UiTheme.GOLD_BRIGHT, 1, 5))
	b.add_theme_stylebox_override("pressed", UiTheme.flat(Color(0.36, 0.30, 0.18, 0.95), UiTheme.GOLD_BRIGHT, 2, 5))
	b.pressed.connect(cb)
	return b


func _spawn_selected() -> void:
	if _species.item_count == 0:
		return
	var id := _species.get_item_text(_species.selected).trim_prefix("BOSS: ")
	spawn(id, int(_count.value))
	close()


func _to_waypoint() -> void:
	var wp = world.state.flags.get("waypoint", {})
	if wp is Dictionary and wp.has("pos"):
		teleport(wp.pos[0], wp.pos[1])
		close()
	else:
		_say("No waypoint: set one on the map first")


func _ahead(dist: float, side: float) -> Vector3:
	var p: Player = world.player
	var fwd := -p.cam_pivot.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP)
	return p.global_position + fwd * dist + right * side


func _say(msg: String) -> void:
	if status:
		status.text = msg
	print("[admin] ", msg)


func _update_stats() -> void:
	if stats == null or world == null or world.player == null:
		return
	var pos: Vector3 = world.player.global_position
	stats.text = "FPS %d   ·   memory %.0f MB   ·   places loaded %d   ·   people with bodies %d of %d   ·   position %.0f, %.0f, %.0f   ·   %s" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		RegionStreamer.instance.loaded_count() if RegionStreamer.instance else 0,
		world.story.awake_bodies() if world.story else 0, world.story.villagers.size() if world.story else 0,
		pos.x, pos.y, pos.z,
		world.sky.clock_text() if world.sky else ""]
