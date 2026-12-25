extends "res://tests/integration/act_two_test.gd"
## Act 2 in pictures, as it is played: act_two_test.gd plays it, and whenever one of the lines below is said, or one of the
## things below has happened, it is looked at. Nothing is drawn in between, so that software Vulkan can keep up.
## godot --path game -s res://tools/act_two_shot.gd -- --mobile out=/tmp/two from=ronin to=ronin [pics=12,13]

## What is said (or what the test says has happened) -> the picture's name.
const LOOK := {
	"letters": {"never heard of any of them": "01_guard", "with a broom (": "02_isolde_sweeps", "You smell of thyme": "03_isolde", "She doesn't know me": "04_elara"},
	"ronin": {"You ask loudly": "10_kaizen", "and draws": "11_duel", "he sent the wind": "12_wind", "his shadow gets up": "13_shadow", "Good evening, Kaizen": "14_kage", "I shan't be long": "15_kage_near", "Across the street a lamp": "16_ume",
		"Say her name": "17_say_it", "both of them keep up": "18_three", "the seal": "19_shiori"},
	"road": {"It's my knees": "20_aldric", "the seal opens the road": "21_pass_guard", "crystal grows out of them": "22_monkeys", "It's beautiful": "23_tsukimi", "I know you know": "24_natsu", "nest 1": "25_nest", "nest 3": "26_nest", "That's all four": "27_letters"},
	"lions": {"two lions of old stone": "30_lions", "They're statues": "31_statues", "First comes down": "32_bow", "Last doesn't wait": "33_last", "First gets up": "34_side", "gone out of him": "35_free", "Stone ought to be cold": "36_forehead", "First has something": "37_lesson", "stop being where": "38_after"},
	"night": {"four pieces of a name, and": "40_shiori", "You had a storehouse": "41_hisato", "with a hundred lamps": "42_lamps", "The lanterns. Up by the keep": "43_lamps_out", "So many people": "44_kage", "the name over the fight": "45_dark", "E burns": "46_two_lit",
		"U burns": "47_four_lit", "without the moon": "48_no_moon", "a good many of him": "49_thousand", "TERUKAGE!": "50_the_name", "one shadow, like": "51_whole", "I've got a shadow": "52_shadow", "first light": "53_morning"},
	"line": {"the brush is ready": "60_book", "He hadn't got one": "61_kage", "I'd choose wrong": "62_kaizen", "You write TSUKIMI": "63_written", "They took off their coats": "64_guard", "done to your hair": "65_isolde", "There. There": "66_isolde", "nine bowls": "67_genta"}}
## Whom or what the player's own eyes are turned to first.
const AIM := {"01_guard": "hk_guard", "02_isolde_sweeps": "isolde", "11_duel": "duel", "12_wind": "duel", "22_monkeys": "apes", "25_nest": "nest0", "26_nest": "nest2", "30_lions": "lions", "32_bow": "lions", "33_last": "lions", "34_side": "lions", "35_free": "lions",
	"37_lesson": "lions", "38_after": "lions", "42_lamps": "hisato", "45_dark": "night", "46_two_lit": "night", "47_four_lit": "night", "49_thousand": "copies", "51_whole": "night", "53_morning": "kage", "60_book": "kage"}

var _out := "/tmp/two"
var _only: PackedStringArray = []
var _due: Array[String] = []
var _done := {}


func begin(slot: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.trim_prefix("out=")
		if a.begins_with("pics="):
			_only = a.trim_prefix("pics=").split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	root.disable_3d = true
	await super(slot)
	if world.opening and is_instance_valid(world.opening):
		world.opening.queue_free()


func _hear(what: String) -> void:
	for part: String in LOOK:
		for words: String in LOOK[part]:
			var name: String = LOOK[part][words]
			if words in what and not _done.has(name) and (_only.is_empty() or name.get_slice("_", 0) in _only):
				_done[name] = true
				_due.append(name)


func check(ok: bool, msg: String) -> void:
	super(ok, msg)
	_hear(msg)


func _target(what: String) -> Vector3:
	var at := Vector3.INF
	match what:
		"":
			pass
		"duel":
			at = two.duel.global_position if is_instance_valid(two.duel) else at
		"apes":
			for a: Variant in two._apes:
				if is_instance_valid(a):
					at = a.global_position
		"lions":
			at = LionGate.instance.first.global_position if LionGate.instance.first else at
		"night":
			at = two.night.kage.global_position if is_instance_valid(two.night.kage) else at
		"copies":
			for c: Kage in two.night._up():
				at = c.global_position
		_:
			if what.begins_with("nest"):
				at = two.roosts.nests[int(what)].at
			elif two.who(what):
				at = two.who(what).global_position
			elif story.by_id.has(what):
				at = story.by_id[what].global_position
	return at


func _look() -> void:
	while not _due.is_empty():
		var name: String = _due.pop_front()
		var at := _target(str(AIM.get(name, "")))
		if at != Vector3.INF:
			turn_to(at)
			p.yaw += 0.22
		root.disable_3d = false
		for i in 7:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])
		print("shot ", name)
		root.disable_3d = true


func wait(secs: float) -> void:
	await _look()
	await super(secs)


func until(cond: Callable, secs: float) -> bool:
	await _look()
	return await super(cond, secs)


func go(at: Vector3, hour := -1.0) -> void:
	await _look()
	await super(at, hour)


## (the same as in act_base.gd, and it looks before it taps)
func play_until(cond: Callable, secs: float, picks: Array = []) -> bool:
	await _look()
	var left := picks.duplicate()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000):
		if cond.call():
			return true
		await process_frame
		if not story.in_dialogue():
			continue
		var text: String = world.hud.dlg_text.text
		if heard.is_empty() or heard[-1] != text:
			heard.append(text)
			_hear(text)
			var before := Time.get_ticks_msec()
			await _look()
			t0 += Time.get_ticks_msec() - before
		_tap += 1
		if _tap % 5 != 0:
			continue
		if not world.hud.has_choices():
			story._advance()
			continue
		var n := 0
		if not left.is_empty():
			for i in world.hud.choice_buttons.size():
				var b: Button = world.hud.choice_buttons[i]
				if b.visible and str(left[0]) in b.text:
					n = i
					left.pop_front()
					break
		story._choose(n)
	return cond.call()
