extends SceneTree
## Loading never loses a place quietly (run: godot --headless --path game -s res://tests/unit/boot_guard_test.gd).
## 23 Dec 2026: one launch that died while loading left Hollow Farm, the wolves' den,
## Maren and Elara out of the player's game, launch after launch, without a word.

const FILE := "user://test_boot_state.json"
const MAY := ["the old barrow", "Valcourt Palace", "grass"]

var checks := 0
var fails := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + what)


## One launch of the game: loads these parts, then gets through, dies in the last one,
## or is closed from another app during it.
func launch(parts: Array, ends := "through", version := "1") -> BootGuard:
	var g := BootGuard.new()
	g.file = FILE
	g.begin(version, MAY, true)
	for p in parts:
		g.enter(p)
	match ends:
		"through":
			g.finish()
		"away":
			g.away(true)
	return g


func fresh() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


func _init() -> void:
	fresh()
	var g := launch(["grass", "the old barrow"])
	check(g.left_out.is_empty() and g.stopped_in == "", "a first launch loads everything")
	g = launch([])
	check(g.left_out.is_empty() and g.stopped_in == "", "and so does the next")

	# It dies once: everything is tried again.
	fresh()
	launch(["grass", "the old barrow"], "dies")
	g = launch(["grass", "the old barrow"], "dies")
	check(g.stopped_in == "the old barrow" and g.left_out.is_empty(), "after one death everything is loaded again")
	# Twice running in the same part: that part alone.
	g = launch(["grass"])
	check(g.left_out == ["the old barrow"], "after two deaths running in one part, that part alone is left out (%s)" % [g.left_out])
	g = launch(["grass"])
	check(g.left_out == ["the old barrow"] and g.stopped_in == "", "it stays out, so the game can be played")
	g.bring_back()
	g = launch(["grass", "the old barrow"])
	check(g.left_out.is_empty(), "until the player asks for it back")

	# Two deaths with a good launch between them are not two running.
	fresh()
	launch(["the old barrow"], "dies")
	launch(["the old barrow"])
	launch(["the old barrow"], "dies")
	check(launch([]).left_out.is_empty(), "a launch that gets through wipes the slate")

	# Something the game can't do without is never left out.
	fresh()
	for i in 4:
		launch(["villagers"], "dies")
	g = launch([])
	check(g.left_out.is_empty() and g.stopped_in == "villagers", "the people are never left out, however often it dies there")

	# Closed from another app, or by the phone while you were in one.
	fresh()
	for i in 5:
		launch(["the old barrow"], "away")
	g = launch([])
	check(g.left_out.is_empty() and g.stopped_in == "", "closing the game from another app counts for nothing")

	# A new build starts clean.
	fresh()
	launch(["the old barrow"], "dies")
	launch(["the old barrow"], "dies")
	check(launch([], "through", "2").left_out.is_empty(), "a new build tries everything")

	# What the old safe mode left out comes back.
	fresh()
	for f in [["user://boot_step.txt", "interiors, firearm and lights"], ["user://skip_steps.json", "[\"interiors, firearm and lights\"]"], ["user://skip_version.txt", "0.2.0"]]:
		var w := FileAccess.open(f[0], FileAccess.WRITE)
		w.store_string(f[1])
		w.close()
	g = launch([])
	check(g.left_out.is_empty() and not FileAccess.file_exists("user://boot_step.txt") and not FileAccess.file_exists("user://skip_steps.json"), "the old safe mode's files are thrown away")

	# A broken file is no reason to fail.
	var b := FileAccess.open(FILE, FileAccess.WRITE)
	b.store_string("{half a fi")
	b.close()
	check(launch([]).left_out.is_empty(), "a broken file is ignored")

	# How a session ended.
	fresh()
	g = launch([])
	g.playing("-372, 108", 812)
	g = launch([])
	check(g.last_play.get("where", "") == "-372, 108" and int(g.last_play.get("mb", 0)) == 812, "a session that ended by itself is remembered, with where and how big")
	g.playing("0, 0", 700)
	g.closed()
	check(launch([]).last_play.is_empty(), "one that was closed properly is not")

	# What may be left out: every landmark but your own house, the farm and the barrow.
	var may := Expansion.can_leave_out()
	check("Valcourt Palace" in may and "the old barrow" in may and not "Your House" in may, "your own house is never left out (%d places may be)" % may.size())
	fresh()
	print("RESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
