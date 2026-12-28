extends "res://tests/integration/act_three_test.gd"
## Act 3 in pictures, as it is played: act_three_test.gd plays it, and whenever one of the lines below is said, or one of
## the things below has happened, it is looked at. Nothing is drawn in between, so that software rendering can keep up.
## godot --path game -s res://tools/act_three_shot.gd -- --mobile out=/tmp/three from=silver to=silver [pics=01,02]

## What is said (or what the test says has happened) -> the picture's name.
const LOOK := {
	"silver": {"a caravan, in gold": "01_caravan", "Three camels": "02_wide", "Which one of you did this": "03_twins", "The dust is still": "04_asare", "It is now": "05_now", "Sit, sit": "06_camp", "Every trader on this road": "07_asare", "you are asked": "08_panel"},
	"court": {"he slept very well": "10_gate", "On the throne sits": "11_king", "So good to see him up": "12_court", "There you are!": "13_soneri", "Cardamom, from": "14_tea", "Two copper the cup": "15_cup", "Somebody has got hold": "16_sleeve", "somebody has got hold": "17_ila", "Zeenat has a sparrow": "18_zeenat", "a very small, very": "19_sparrow", "Gold doesn't do that": "19b_zeenat"},
	"boy": {"bare feet, in dead": "20_prints", "Where's everybody": "21_rim", "on the last step, sits": "22_down", "standing in my light": "23_boy", "nine bowls": "24_boy", "the shot hits him": "24b_hit", "and you see it": "24c_down", "What have you done": "25_shot", "there's nothing I can do": "25b_elara", "There's a hole": "26b_wound", "almost hurt!": "26c_boy", "That was rude": "26_behind", "Hold still, Gunslinger": "27_gunslinger", "OSEI!": "28_struck", "Is it deep": "29_scar", "Let me see. Sit": "29b_fire", "I'm astonished": "29c_aldric"},
	"bearer": {"where would you sit": "30_ila", "up there, while": "31_top", "It stops. No footstep": "32_kneels", "goes up your arm": "33_touch", "they come to you": "34_paid", "makes him brittle": "35_brittle", "the gold comes off him": "36_free"},
	"auction": {"you can wait for noon": "40_court", "bid_south has come": "41_guests", "Is everybody comfortable": "42_welcome", "You're not for sale": "43_aldric", "LOOK at it": "44_gold", "how he is doing": "45_fight", "he reaches": "46_reach", "he pulls a fire onto himself (1)": "46b_fire", "a piece comes off: left": "47_piece",
		"a patch at a time": "48_floor", "a cage round you": "49_cage", "a piece comes off: chest": "50_coat", "An old man in a patched": "51_old_man", "It's stamped": "52_receipt"},
	"pays": {"They stand in rows": "60_hall", "Second shelf": "60b_zeenat", "you hear him": "61_soneri", "On one side of the scales": "62_ask", "in the hall somebody sneezes": "63_wake", "a hand of gold": "64_hand", "Good morning": "65_king", "Don't get up": "66_king", "There you are. A trader": "67_letter"}}
## Where something has to have happened first: seconds.
const WAITS := {"63_wake": 1.9, "51_old_man": 0.6, "23_boy": 0.6, "24_boy": 0.6, "22_down": 0.5}
## Whom or what the player's own eyes are turned to first.
const AIM := {"01_caravan": "caravan", "10_gate": "kg_havildar", "11_king": "veer", "14_ila": "ila", "15_zeenat": "zeenat", "20_prints": "prints", "30_ila": "ila", "34_paid": "paid", "35_brittle": "paid", "36_free": "paid", "40_court": "scales", "41_guests": "soneri", "45_fight": "man", "46_fire": "man", "47_piece": "man", "48_floor": "man", "50_coat": "man", "61_soneri": "soneri"}

var _out := "/tmp/three"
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
		"caravan":
			return three.ground(724, 298)
		"prints":
			return three.ground(752, -142)
		"scales":
			return on("court", 0, 0)
		"man":
			return three.fight.man.global_position if is_instance_valid(three.fight.man) else Vector3.INF
		"paid":
			for m in three._men:
				if is_instance_valid(m):
					return m.global_position
	if three.who(what):
		return three.who(what).global_position
	return story.by_id[what].global_position if story.by_id.has(what) else Vector3.INF


func _look() -> void:
	while not _due.is_empty():
		var name: String = _due.pop_front()
		if name in WAITS:
			await create_timer(WAITS[name]).timeout
		var at := _target(str(AIM.get(name, "")))
		if at != Vector3.INF:
			turn_to(at)
			p.yaw += 0.7 if str(AIM.get(name, "")) in ["paid", "man"] else 0.22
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
