extends SceneTree
## Performance probe (run: godot [--headless] --path game -s res://tests/integration/perf_probe.gd [-- --mobile]).
## Stands the hero at four places (the start, Brickton's market, the Pit, the
## Lantern Bay shore) and reports the average script (process) and physics time
## per frame, frames per second, draw calls, objects and memory. Prints numbers
## only; compare two runs (before and after a change) on the same machine.

const SPOTS := ["spawn", "brickton", "pit", "lantern_bay"]
var world: Node
var _t := 0
var _last_proc := 0.0
var _last_phys := 0.0


## Two stopwatches around every _process / _physics_process call in the tree.
class Mark extends Node:
	var probe
	var start := true
	func _process(_d: float) -> void:
		if start:
			probe._t = Time.get_ticks_usec()
		else:
			probe._last_proc = (Time.get_ticks_usec() - probe._t) / 1000.0
	func _physics_process(_d: float) -> void:
		if start:
			probe._t = Time.get_ticks_usec()
		else:
			probe._last_phys += (Time.get_ticks_usec() - probe._t) / 1000.0


func _mark(first: bool) -> void:
	var m := Mark.new()
	m.probe = self
	m.start = first
	m.process_priority = -100000 if first else 100000
	m.process_physics_priority = -100000 if first else 100000
	root.add_child(m)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func spot(name: String) -> Vector3:
	match name:
		"brickton":
			return Villager.places.get("tavern", Vector3.ZERO) + Vector3(0, 0, 6)
		"pit":
			var g: Villager = world.story.by_id.get("pit_gao")
			return g.global_position + g.global_basis.z * 2.0
		"lantern_bay":
			var m: Villager = world.story.by_id.get("mira_vale")
			return m.global_position + Vector3(2, 0, 2) if m else Vector3.ZERO
	var sp: Array = world.config.get("spawn", [0, 0, 40])
	return Vector3(sp[0], 0, sp[2])


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted:
		await process_frame
	print("PERF boot_ms %d" % (Time.get_ticks_msec() - t0))
	_mark(true)
	_mark(false)
	world._new_game("Perf probe")
	await frames(30)
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a in SPOTS)
	for s in (only if not only.is_empty() else SPOTS):
		var at := spot(s)
		world.player.respawn(Vector3(at.x, world.data.height(at.x, at.z) + 0.3, at.z) if s != "pit" else at + Vector3(0, 0.2, 0))
		await frames(60 if DisplayServer.get_name() == "headless" else 8)
		Engine.max_fps = 0   # measure the real cost, not the frame cap
		var procs: Array[float] = []
		var phys := 0.0
		var draws := 0.0
		var n := 240 if DisplayServer.get_name() == "headless" else 20
		var w0 := Time.get_ticks_usec()
		for i in n:
			await process_frame
			procs.append(_last_proc)
			phys += _last_phys
			_last_phys = 0.0
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var wall := (Time.get_ticks_usec() - w0) / 1000.0 / n
		procs.sort()
		print("PERF %-12s prims %8.0f  objs %5.0f  frame %6.2f ms  _process median %5.2f p95 %5.2f ms  _physics %5.2f ms/frame  draws %5.0f  nodes %d  mem %.0f MB" % [s, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), wall,
			procs[n / 2], procs[int(n * 0.95)], phys / n, draws / n, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	quit()
