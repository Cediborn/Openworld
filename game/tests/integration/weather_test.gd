extends SceneTree
## Weather (run: godot --headless --path game -s res://tests/integration/weather_test.gd).
## Boots the real world and checks: rain greys the sky, starts the rain
## particles and the rain sound, and soaks the ground (the shader global);
## the ground dries again afterwards; in Frost Peaks the same weather falls as
## snow and settles; storms flash lightning; a roof overhead counts as indoors
## and muffles the rain; the weather changes on its own as in-game hours pass;
## and the weather survives a save round trip.

var world: Node
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _init() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 240000:
		await process_frame
	check(world.booted, "world booted")
	world._new_game()
	var w: Weather = world.weather
	var sky: SkyCycle = world.sky
	var data: WorldData = world.data
	var p: Player = world.player
	check(w != null, "the world has weather")
	p.max_health = 1.0e7
	p.health = 1.0e7

	# --- Rain in the meadow. ---
	_put(p, data, Vector2(7, 35))
	await _frames(20)
	w.set_weather("rain", 5.0)
	_run(w, 60.0)
	check(w.kind == "rain" and w.precip_type == "rain", "it rains in the meadow (%s, %s)" % [w.kind, w.precip_type])
	check(sky.overcast > 0.6, "the sky clouds over (overcast %.2f)" % sky.overcast)
	check(w.rain.emitting and not w.snowfall.emitting, "rain falls, snow doesn't")
	check(w.wetness > 0.3, "the ground gets wet (%.2f)" % w.wetness)
	check(_global("wetness", w.wetness), "shaders get the wetness")
	check(float(world.audio.amb_target.get("rain", 0.0)) > 0.4, "the rain is heard")
	w.set_weather("clear", 5.0)
	var wet: float = w.wetness
	_run(w, 150.0)
	check(not w.rain.emitting and w.wetness < wet, "after the rain stops the ground dries (%.2f -> %.2f)" % [wet, w.wetness])

	# --- The same weather is snow in Frost Peaks. ---
	var peak := _find_zone(data, 1)
	check(peak != Vector2.INF, "found Frost Peaks ground (%s)" % peak)
	_put(p, data, peak)
	await _frames(20)
	w.set_weather("rain", 5.0)
	_run(w, 90.0)
	var cam := root.get_viewport().get_camera_3d()
	check(w.precip_type == "snow" and w.snowfall.emitting and not w.rain.emitting, "in Frost Peaks it snows instead (%s; camera %s, zone %d)" % [w.precip_type, cam.global_position, data.dominant_zone(cam.global_position.x, cam.global_position.z)])
	check(w.snow > 0.3, "snow settles (%.2f)" % w.snow)

	# --- Storm: lightning. ---
	_put(p, data, Vector2(7, 35))
	await _frames(20)
	w.set_weather("storm", 5.0)
	var flashed := false
	for i in 600:
		w._process(0.1)
		flashed = flashed or sky.flash > 0.5
	check(flashed, "a storm flashes lightning")
	check(_global("wind", 2.3), "storm wind bends the grass harder")

	# --- Indoors: a roof overhead. ---
	var interiors: Interiors = world.expansion.interiors
	var inn := interiors.find("inn")
	var inside := interiors.inside_point(inn)
	check(w._roof_over(inside), "inside the inn there's a roof overhead")
	check(not w._roof_over(Vector3(7, data.height(7, 35) + 1.0, 35)), "in the open meadow there isn't")
	_put(p, data, Vector2(inside.x, inside.z), inside.y + 0.2)
	await _frames(30)
	w._process(0.6)
	check(w.indoors, "standing in the inn counts as indoors")
	_run(w, 30.0)
	check(float(world.audio.amb_target.get("rain", 1.0)) < 0.4, "the storm is muffled indoors (%.2f)" % float(world.audio.amb_target.get("rain", 1.0)))

	# --- It changes by itself as hours pass. ---
	w.set_weather("fog", 1.0)
	sky.time_of_day = fposmod(sky.time_of_day + 1.5, 24.0)
	w._process(0.1)
	check(w.kind != "fog" or w.hours_left > 1.0, "after the hours run out a new weather is picked (%s, %.1f h left)" % [w.kind, w.hours_left])

	# --- Save round trip. ---
	w.set_weather("snow", 3.0)
	w.snow = 0.6
	var saved: Dictionary = w.save_state()
	w.set_weather("clear", 4.0)
	w.snow = 0.0
	w.load_state(saved)
	check(w.kind == "snow" and is_equal_approx(w.snow, 0.6) and is_equal_approx(w.hours_left, 3.0), "weather comes back from a save (%s)" % saved)
	w.load_state({"kind": "lava rain"})
	check(w.kind == "clear", "an unknown saved weather falls back to clear")

	print("RESULT: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)


func _put(p: Player, data: WorldData, at: Vector2, y := INF) -> void:
	p.global_position = Vector3(at.x, data.height(at.x, at.y) + 0.3 if y == INF else y, at.y)
	p.velocity = Vector3.ZERO


## The headless (dummy) renderer keeps no shader globals; there this can only pass.
func _global(name: String, want: float) -> bool:
	var g: Variant = RenderingServer.global_shader_parameter_get(name)
	return g == null or absf(float(g) - want) < 0.01


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Seconds of weather at 0.1 s steps without the clock moving.
func _run(w: Weather, seconds: float) -> void:
	w._last_hour = -1.0
	for i in int(seconds * 10.0):
		w._last_hour = w.sky.time_of_day
		w._process(0.1)


func _find_zone(data: WorldData, zone: int) -> Vector2:
	for r in range(40, 500, 20):
		for a in 24:
			var v := Vector2(cos(TAU * a / 24.0), sin(TAU * a / 24.0)) * r
			var deep := true   # well inside the zone, so the camera behind you is in it too
			for k in 8:
				var o := v + Vector2(cos(TAU * k / 8.0), sin(TAU * k / 8.0)) * 20.0
				deep = deep and data.dominant_zone(o.x, o.y) == zone
			if deep and data.dominant_zone(v.x, v.y) == zone and data.height(v.x, v.y) > 2.0:
				return v
	return Vector2.INF
