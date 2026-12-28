class_name Camp
extends Node3D
## The camp by the dry river, between the ring road and Kesargarh (act 3 on): a fire, an awning, and whoever isn't out
## with you. Two can go along at a time; here you say which (CampPanel). It is there once the story has been to it (flag
## "camp"). The model: tools/blender/camp.py.

static var instance: Camp

const AT := Vector2(735.0, 78.0)
const TURN := 2.6                     ## the awning's back to the ring road, the fire towards the fort
const LOG := 0.41                     ## how high a log is
## Where each of them is: x, y of the model, which way (0: at the fire), what they do.
const SPOTS := {"elara": [-1.95, 0.55, 0.0, "Sit_Rest"], "osei": [1.95, 0.45, 0.0, "Sit_Rest"], "asare": [0.1, 2.05, 0.0, "Sit_Rest"], "kaizen": [-2.6, -2.3, 172.0, "Arms_Folded"],
	"scholar": [2.7, -2.0, 25.0, "Staff_Idle"], "hero": [0.25, -1.9, 0.0, "Idle"]}

var world: Node
var state: GameState
var story: Story
var player: Player
var hud: Hud
var panel: CampPanel
var _seat: Interactable
var _light: OmniLight3D
var _check := 0.0


static func known(s: GameState) -> bool:
	return instance != null and s != null and s.has_flag("camp")


## {"at", "yaw", "anim"} of one of them, or {}.
static func place_of(id: String) -> Dictionary:
	return instance.spot(id) if instance and SPOTS.has(id) else {}


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func setup(w: Node) -> void:
	world = w
	state = w.state
	story = w.story
	player = w.player
	hud = w.hud
	global_position = Vector3(AT.x, w.data.height(AT.x, AT.y), AT.y)
	rotation.y = TURN
	_build(state.has_flag("camp"))


## Its things are there only once you have been brought here.
func _build(there: bool) -> void:
	if there == (_seat != null):
		return
	if not there:
		for c in get_children():
			c.queue_free()
		_seat = null
		_light = null
		return
	var m: Node3D = (load("res://assets/sites/camp.glb") as PackedScene).instantiate()
	Sandstone.dress(m)
	add_child(m)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 150.0
	var parts := []
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/camp.json")).colliders:
		parts.append([Vector3(c.s[0], c.s[1], c.s[2]), Transform3D(Basis.from_euler(Vector3(c.r[0], c.r[1], 0.0)), Vector3(c.c[0], c.c[1], c.c[2]))])
	add_child(SolidParts.boxes(parts))
	Structures.flame(self, Vector3(0, 0.10, 0), 0.80)
	Structures.flame(self, Vector3(0.14, 0.08, 0.10), 0.52)
	Structures.flame(self, Vector3(-0.13, 0.08, -0.10), 0.48)
	_light = Structures.flame_light(self, Vector3(0, 0.9, 0), Color(1.0, 0.6, 0.25), 1.8, 10.0)
	_seat = Interactable.new("Sit down by the fire", 2.6, func(_i: Interactable) -> void: sit())
	add_child(_seat)
	_seat.position = Vector3(0, 0.6, 1.0)


func spot(id: String) -> Dictionary:
	if ActFour.instance and ActFour.instance.at_home() and ActFour.HOME.has(id):      # (act 4: they wait in the twins' yard)
		return ActFour.instance.home_spot(id)
	var e: Array = SPOTS[id]
	var at := to_global(Vector3(e[0], 0.0, -float(e[1])))
	at.y = world.data.height(at.x, at.z)
	var yaw := atan2(global_position.x - at.x, global_position.z - at.z) + deg_to_rad(float(e[2]))
	if str(e[3]) == "Sit_Rest":
		at += Vector3(sin(yaw), 0, cos(yaw)) * 0.09
		at.y += LOG + Furniture.THIGH_R - float(Furniture.SIT_POSE.Sit_Rest.hip_y)
	return {"at": at, "yaw": yaw, "anim": str(e[3])}


func _process(delta: float) -> void:
	if state == null or not world.booted:
		return
	if _light:
		_light.light_energy = 1.8 * (0.88 + 0.12 * sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0047))
	_check -= delta
	if _check <= 0.0:
		_check = 0.6
		_build(state.has_flag("camp"))
		if _seat:
			_seat.enabled = not ActStage.playing()


# ---------- By the fire ----------

func sit() -> void:
	story.open({"speaker": "", "lines": [["The fire has burnt down to something you can cook on.", "Somebody has put the pot back on.", "Sparks go up, and turn into stars, or nearly."][randi() % 3]],
		"choices": ["Who comes along?", "Rest until morning.", "Rest until noon.", "Rest until evening.", "Get up again."],
		"on_choice": func(i: int) -> Dictionary:
			if i == 0:
				get_tree().create_timer(0.12).timeout.connect(choose)
			elif i < 4:
				rest([6.8, 11.6, 18.6][i - 1], ["Morning", "Noon", "Evening"][i - 1])
			return {}})


func rest(hour: float, word: String) -> void:
	var here := RegionStore.epoch
	player.in_conversation = true
	await hud.fade(true, 0.8)
	if here == RegionStore.epoch:
		world.sky.skip_to(hour)
		Villager.hour = world.sky.time_of_day
		player.health = player.max_health
		player.health_changed.emit(player.health, player.max_health)
		player.sick_t = 0.0
	player.in_conversation = false
	hud.fade(false, 0.8)
	if here == RegionStore.epoch:
		hud.show_banner(word, "")


## Whoever could come: they have joined you at some time.
func folk() -> Array:
	return ["elara", "kaizen", "osei", "asare"].filter(func(id: String) -> bool:
		if ActFour.stays_home(state, id):
			return false
		var c := Companion.of(id)
		return c != null and (c.on or c.at_camp or id == "elara" and state.has_flag("companion_ready") or str(state.flags.get(c.flag_name(), "")) != ""))


## Opens the panel. first: somebody who has just asked to come; usual: who is marked if nobody is with you.
func choose(first := "", usual: Array = []) -> void:
	if panel or player.dead:
		return
	if ActThree.instance and ActThree.instance.all_go():
		take(folk())
		world.hud.toast("Everybody goes to Jharna together.", "quest")
		return
	if ActFour.instance and ActFour.instance.all_go():
		take(folk())
		world.hud.toast("This one is for all of you.", "quest")
		return
	panel = CampPanel.new()
	add_child(panel)
	var now: Array = Companion.party().map(func(c: Companion) -> String: return c.who_id())
	if now.is_empty():
		now = usual
	if first != "" and not first in now:
		now = ([first] + now).slice(0, Companion.MOST)
	player.in_conversation = true
	panel.open(self, folk(), now, func(ids: Array) -> void:
		panel = null
		player.in_conversation = false
		take(ids))


## These go along; everybody else sits down by the fire.
func take(ids: Array) -> void:
	for id: String in folk():
		var c := Companion.of(id)
		if c.on and not id in ids:
			c.settle()
	for id: String in ids:
		var c := Companion.of(id)
		if c and not c.on:
			if not is_instance_valid(c.v) and c is Ronin:
				c._make()
				c.v.global_position = spot(id).at
			c.join()
	state.changed.emit()
