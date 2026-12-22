extends SceneTree
## Loading never freezes the screen for long
## (run: godot --headless --path game -s res://tests/integration/boot_freeze_test.gd).
## Boots the real world and records the longest gap between two drawn frames,
## and which loading step it happened in. Big models load on worker threads
## (Preloader) and the landmarks are built one per frame, so no single gap may
## pass MAX_GAP_MS on the CI machine (it was 4 to 8 seconds before;
## under 1 second on a desktop after).

const MAX_GAP_MS := 3000

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _init() -> void:
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	var last := Time.get_ticks_msec()
	var worst := 0
	var worst_step := ""
	var t0 := last
	while not w.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
		var now := Time.get_ticks_msec()
		if now - last > worst:
			worst = now - last
			worst_step = FileAccess.get_file_as_string(w.BOOT_FILE)
		last = now
	check(w.booted, "the world booted (%d ms)" % (Time.get_ticks_msec() - t0))
	print("longest frame gap: %d ms, during '%s'" % [worst, worst_step])
	check(worst <= MAX_GAP_MS, "no loading freeze longer than %d ms (longest %d ms in '%s')" % [MAX_GAP_MS, worst, worst_step])
	print("boot freeze: %d failures" % fails)
	quit(1 if fails else 0)
