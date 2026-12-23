class_name PhoneReport
extends RefCounted
## A short text about this device and how the game is doing on it, for the player to
## copy and paste to whoever is helping (Settings, Help; or the title screen after a
## launch that went wrong). Nothing is sent anywhere, and there is nothing personal in it.


static func text(world: Node) -> String:
	var out := PackedStringArray()
	out.append("NAMAROTH report, %s" % Time.get_datetime_string_from_system(false, true))
	out.append("Version: %s" % str(ProjectSettings.get_setting("application/config/version", "?")))
	out.append("Device: %s, %s %s, %d cores" % [OS.get_model_name(), OS.get_distribution_name(), OS.get_version(), OS.get_processor_count()])
	out.append("Graphics: %s, %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_api_version()])
	var m := OS.get_memory_info()
	out.append("Memory: device %d MB, free %d MB" % [int(m.get("physical", -1)) / 1048576, int(m.get("available", m.get("free", -1))) / 1048576])
	out.append("Game: %s" % memory_line())
	var s := DisplayServer.screen_get_size()
	out.append("Screen: %dx%d, %d fps" % [s.x, s.y, int(Engine.get_frames_per_second())])
	var g: BootGuard = world.guard
	if g.stopped_in != "":
		out.append("LAST LAUNCH STOPPED while loading: %s (%d times running)" % [g.stopped_in, maxi(1, g.fails(g.stopped_in))])
	if not g.last_play.is_empty():
		out.append("LAST SESSION ENDED BY ITSELF %s, near %s, %d MB in use" % ["while in another app" if g.last_play.get("away", false) else "while playing", g.last_play.get("where", "?"), int(g.last_play.get("mb", 0))])
	out.append("Left out: %s" % (", ".join(PackedStringArray(g.left_out)) if not g.left_out.is_empty() else "nothing"))
	var total := 0.0
	var slow := g.times.duplicate()
	for t in slow:
		total += float(t[1])
	slow.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var parts := PackedStringArray()
	for t in slow.slice(0, 6):
		parts.append("%s %.1f s" % [t[0], t[1]])
	out.append("Loading: %.0f s (%s)" % [total, ", ".join(parts)])
	if world.player and is_instance_valid(world.player):
		var p: Vector3 = world.player.global_position
		out.append("Where: %d, %d (%s)" % [int(p.x), int(p.z), world.data.region_name(p.x, p.z) if world.data.has_method("region_name") else ""])
	return "\n".join(out)


static func megabytes() -> int:
	return int((OS.get_static_memory_usage() + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0)


static func memory_line() -> String:
	return "%d MB, and %d MB of graphics" % [int(OS.get_static_memory_usage() / 1048576.0), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)]
