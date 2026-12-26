class_name DeviceCheck
extends Node
## The game walks round the world by itself and says what it finds. For trying the real
## app on a phone or an emulator (.github/workflows/phone-test.yml): started by the
## argument --device-check. Every line it prints starts with DEVICECHECK, so that the
## test can read it from the phone's log and take a picture at each stop.

## Each stop: name, where you stand (x, z), what you look at (x, height, z), hour.
const STOPS := [
	["start", Vector2.INF, Vector3.ZERO, 8.0],
	["farm", Vector2(-372, 150), Vector3(-372, 1.0, 100), 9.5],
	["farmyard", Vector2(-366, 92), Vector3(-345, 1.8, 102), 10.0],
	["den", Vector2(-371, 208), Vector3(-384, 1.0, 216), 11.0],
	["elara", Vector2(-352, 146), Vector3(-337, 1.8, 160), 11.0],
	["barrow", Vector2(-330, 231), Vector3(-322, 2.6, 254), 9.5],
	["church", Vector2(-268, 192), Vector3(-290, 7.0, 148), 11.0],
	["valcourt", Vector2(-632, -20), Vector3(-632, 8.0, -90), 11.0],
	["court", Vector2(-654, -112), Vector3(-644, 10.5, -112), 17.0],
	["swanmere", Vector2(-90, -20), Vector3(-90, 9.0, -80), 11.0],
	["keep", Vector2(-130, 70), Vector3(-130, 9.0, 130), 11.0],
	["wood", Vector2(-352, 166), Vector3(-362, 2.0, 215), 10.0],
	["ring", Vector2(-742, -304), Vector3(-790, 2.5, -320), 9.0],
	["hanakawa", Vector2(-424.3, 424.3), Vector3(-408.7, 3.0, 408.7), 11.0],
	["tsukimi", Vector2(-792.3, 799.4), Vector3(-780.0, 90.0, 822.4), 11.0],
	["camp", Vector2(737.0, 74.0), Vector3(735.0, 5.0, 78.0), 18.5],
	["scales", Vector2(603.0, 306.0), Vector3(592.0, 12.0, 336.0), 12.0],
]

var world: Node
var fails := 0


static func wanted() -> bool:
	return "--device-check" in OS.get_cmdline_user_args()


func setup(w: Node) -> void:
	world = w
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


## Nobody is playing: whatever pauses the game (a key of the system's, a finger on the glass), it goes on.
func _process(_delta: float) -> void:
	if get_tree().paused and not world.in_title:
		say("(the game had been paused: it goes on)")
		world._resume()


static func say(text: String) -> void:
	print("DEVICECHECK ", text)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	say(("ok " if ok else "FAIL ") + what)


func _run() -> void:
	say("booted; stopped before in '%s'; left out %s" % [world.guard.stopped_in, world.guard.left_out])
	await get_tree().create_timer(3.0).timeout
	say("at title %s" % PhoneReport.memory_line())
	await get_tree().create_timer(8.0).timeout
	world._new_game("device check")
	if world.quality:
		world.quality.set_preset("battery")
	if world.weather:
		world.weather.set_weather("clear", 1000.0)
	var e: Expansion = world.expansion
	check(e != null and e.farm != null and e.barrow != null, "Hollow Farm and the Old Barrow are in the world")
	check(e != null and e.church != null and e.chateau != null and e.palace != null and e.fortress != null and e.hanakawa != null and e.kwaeso != null and e.sites.size() == 2, "every town and castle is in the world")
	check(e != null and e.tsukimi != null and ActTwo.instance != null and LionGate.instance != null, "Tsukimi, its lions and the second act are in the world")
	check(e != null and e.ring != null and e.muster != null and e.scars.size() == 2, "the Hart's Ring, the Last Muster and the sick ground are in the world")
	if e and e.farm:
		check(e.farm.people.has("maren") and e.farm.people.has("elara"), "Maren and Elara are in the world")
	for s in STOPS:
		if s[1] != Vector2.INF:
			var at: Vector2 = s[1]
			world.player.respawn(Vector3(at.x, world.data.height(at.x, at.y) + 0.3, at.y))
			var to: Vector3 = s[2]
			world.player.yaw = atan2(at.x - to.x, at.y - to.z)
		world.sky.time_of_day = s[3]
		if s[0] == "court":
			_before_the_crown()
		var t := Time.get_ticks_msec()
		var frames := 0
		while Time.get_ticks_msec() - t < 14000 or frames < 6 or not _here(s[0]) and Time.get_ticks_msec() - t < 150000:
			world.sky.time_of_day = s[3]
			await get_tree().process_frame
			frames += 1
			# What a new place has to say for itself (once he holds court, what is said there stays up).
			if (s[0] != "court" or not _here("court")) and world.story.in_dialogue() and not world.hud.has_choices():
				world.story._advance()
		match s[0]:
			"farm":
				check(e.farm and e.farm.is_streamed_in() and e.farm.fields.size() > 0, "the farm's fields, fences and barn are laid out")
			"church":
				check(e.church and e.church.model._near != null, "the church's stonework has come in")
			"valcourt":
				check(e.palace and e.palace.model._near != null, "Valcourt's stonework has come in")
			"court":
				check(_here("court"), "Lord Odran and his guard stand on his steps (%d of them)" % ActOne.instance.crown.men.size())
			"swanmere":
				check(e.chateau and e.chateau.model._near != null, "Swanmere's stonework has come in")
			"wood":
				check(not Trees._wood.is_empty(), "the woods stand")
			"ring":
				check(_here("ring"), "the nine stones and the Stone Hart are there")
		say("at %s: %s, %.1f frames a second" % [s[0], PhoneReport.memory_line(), frames * 1000.0 / maxf(1.0, Time.get_ticks_msec() - t)])
		await get_tree().create_timer(9.0).timeout
		if s[0] == "court":
			ActOne.instance.cut()
	for l in PhoneReport.text(world).split("\n"):
		say("report " + l)
	say("DONE fails=%d" % fails)


## Has what this stop is about come in yet? (On an emulator everything takes its time.)
func _here(stop: String) -> bool:
	var e: Expansion = world.expansion
	match stop:
		"church":
			return e.church != null and e.church.model._near != null
		"valcourt":
			return e.palace != null and e.palace.model._near != null
		"swanmere":
			return e.chateau != null and e.chateau.model._near != null
		"court":
			return ActOne.instance.crown.men.size() >= 7 and ActOne.instance.cast.has("odran")
		"ring":
			return e.ring != null and e.ring.is_streamed_in() and is_instance_valid(e.ring.hart)
	return true


## The story as it is when you walk in at Valcourt's front gate, with everybody still behind him.
func _before_the_crown() -> void:
	var q: Quests = world.quests
	for id: String in ["last_quiet_day", "empty_pen", "under_the_hill", "empty_watch", "stone_hart", "the_mark", "the_falconer", "word_from_the_crown", "house_of_valcourt"]:
		q.q[id] = {"state": "completed", "step": 99, "prog": {}, "rewarded": true}
	q.q["the_iron_crown"] = {"state": "active", "step": 0, "prog": {}, "rewarded": false, "rev": 1}
	q.tracked = "the_iron_crown"
	q._enter_step("the_iron_crown")
	if Companion.instance:
		Companion.instance.join(true)
