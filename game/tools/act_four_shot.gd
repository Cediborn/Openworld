extends "res://tests/integration/act_four_test.gd"
## Act 4 in pictures, as it is played: act_four_test.gd plays it, and whenever one of the lines below is said, or one of
## the things below has happened, it is looked at. Nothing is drawn in between, so that software rendering can keep up.
## godot --path game -s res://tools/act_four_shot.gd -- --mobile out=/tmp/four from=home to=home [pics=01,02]

## What is said (or what the test says has happened) -> the picture's name.
const LOOK := {
	"home": {"drums before the hall": "01_road", "Drums. You can hear": "02_drums", "Everybody's home!* *": "03_kofi", "OSEI! Asare!": "03_kofi", "They dance past you": "04_dance", "Count the ones": "05_elara", "Too thin. Sit": "06_table", "Is somebody going to greet": "07_nana", "It was never the gun": "08_osei", "What sort of a boy": "09_nana", "He hasn't touched his": "10_soup", "And her hair is grey": "11_afia", "It's from Tuesday.": "12_afia", "Akwaaba": "13_chief"},
	"left": {"I'm going to count you": "20_adwoa", "Nobody ever asks about stools": "21_efua", "My father's pipe": "22_akua", "Akosua's comb": "23_abena", "My father Ntim": "24_yaw", "That's a snare": "25_kofi", "A net hangs": "26_net", "A small grave": "27_grave", "eleven stools stand": "28_house", "Eleven stools stand in a ring": "29_ring", "You lay one down": "30_up", "They only get up again": "31_boadu", "the best thing you have": "32_supper", "I have to watch his ears": "33_serwaa", "He opens his fingers": "34_stone", "He can't hear us": "35_aside"},
	"story": {"A thread runs from a reed": "40_thread", "I've touched it": "41_twins", "Oh! *Guests!*": "42_weaver", "he hangs webs": "43_web", "One of us is me": "44_two", "he goes up": "45_tree", "you have hold of it": "46_rope", "CAUGHT!": "47_caught", "in the west there's a crown": "48_ask", "A young man in the red": "49_kit", "Here. No, left": "50_gun", "He puts it into": "51_given"},
	"visitor": {"There's somebody on my stool": "60_outside", "Ah, there they are": "61_guest", "This is *extraordinary*": "62_man", "Oh, you *kept* it": "63_scar", "Look at his EYES": "64_osei", "Does she know": "65_man", "He is waiting, with": "66_ask", "...*Oh.*": "67_caught", "Two of those aren't": "68_dreams", "nobody can beat them": "69_fight", "Do give my regards": "70_leaves", "There's a stool, and a bowl": "71_gone", "He sat on my stool": "72_nana", "did he eat": "73_aldric"},
	"stools": {"We've talked. All night": "80_yaa", "I've brought them out": "81_ring", "And they come": "82_come", "d_kwadwo looks at it": "83_pipe", "and the stool lies": "84_laid", "d_ntim looks at it": "85_song", "You can let go": "86_nana", "the whole forest is full": "87_feet", "the uninvited come": "88_lost", "One stool is standing": "89_last", "You've burnt the soup": "90_soup", "I was *listening*": "91_listening", "He sits down on the ground": "92_sits"},
	"when": {"ten of them stand": "100_edge", "It lies in your palm": "101_ask", "Ask *us?*": "102_us", "They look the other way": "103_look", "I'll keep the house": "104_boadu", "Some laid them down": "105_morning", "A shell, as long": "106_shell", "That will be the fifth": "107_aldric"}}
## Where something has to have happened first: seconds.
const WAITS := {"02_drums": 0.5, "11_afia": 0.6, "42_weaver": 0.8, "47_caught": 1.0, "88_lost": 1.6, "82_come": 1.0, "68_dreams": 0.8, "69_fight": 1.0}
## Whom or what the player's own eyes are turned to first.
const AIM := {"01_road": "drums", "12_afia": "afia", "13_chief": "kw_chief", "26_net": "net", "27_grave": "grave", "28_house": "house", "43_web": "weaver", "45_tree": "weaver", "46_rope": "weaver", "69_fight": "dream", "83_pipe": "boadu", "84_laid": "boadu", "85_song": "boadu", "88_lost": "lost", "100_edge": "boadu", "72_nana": "nana_asare", "73_aldric": "scholar"}

var _out := "/tmp/four"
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
	match what:
		"":
			return Vector3.INF
		"drums":
			return on("kw", 0.0, 24.6)
		"net":
			return ground(541.5, 599.5)
		"grave":
			return ground(556.0, 455.0)
		"house":
			return on("old", 0.0, 6.0)
		"weaver":
			return four.hunt.weaver.global_position if is_instance_valid(four.hunt.weaver) else Vector3.INF
		"dream":
			return four.supper.dreams[0].global_position if not four.supper.dreams.is_empty() else Vector3.INF
		"lost":
			return four.fight.lost[0].global_position if not four.fight.lost.is_empty() else Vector3.INF
	if four.who(what):
		return four.who(what).global_position
	return Vector3.INF


func _look() -> void:
	while not _due.is_empty():
		var name: String = _due.pop_front()
		if name in WAITS:
			await create_timer(WAITS[name]).timeout
		var at := _target(str(AIM.get(name, "")))
		if at != Vector3.INF:
			turn_to(at)
			p.yaw += 0.7 if str(AIM.get(name, "")) in ["dream", "lost", "boadu"] else 0.22
		world.hud.notices.clear()
		world.hud.notice_time = 0.0      # (what a new game begins with)
		root.disable_3d = false
		for i in 7:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])
		print("shot ", name)
		root.disable_3d = true


## What is shown without a word: each of the three in the yard, as it stands up.
func _wordless() -> void:
	if four.supper == null or four.supper.on or not four.cam.showing():
		return
	for i in four.supper.dreams.size():
		var n := "67%s_dream" % ["a", "b", "c"][i]
		if not _done.has(n) and (_only.is_empty() or n.get_slice("_", 0) in _only) and four.cam.global_position.distance_to(four.supper.dreams[i].global_position) < 4.4:
			_done[n] = true
			_due.append(n)
			await create_timer(0.45).timeout
			await _look()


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
			await _wordless()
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
