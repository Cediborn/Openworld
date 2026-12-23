extends SceneTree
## Pictures of the Brickton slice. Needs a display:
## godot --path game -s res://tools/slice_shot.gd -- outdir name[,name...]
const SHOTS := {
	# name: [eye x, height above ground, z, look x, look height, z, hour, setup]
	"farm": [-372, 7.5, 150, -372, 1.0, 100, 9.5, ""],
	"yard": [-372, 2.2, 92, -345, 1.8, 102, 10.0, ""],
	"wheat": [-416, 2.4, 120, -385, 1.0, 118, 17.8, "ripe"],
	"pen": [-383, 2.2, 97, -402, 0.8, 90, 8.5, ""],
	"breach": [-395, 2.0, 112, -400, 0.6, 102, 7.5, "raid"],
	"wood": [-366, 2.0, 178, -376, 2.0, 215, 10.0, ""],
	"den": [-371, 2.0, 208, -384, 1.0, 216, 11.0, "raid"],
	"barrow": [-334, 3.2, 234, -322, 2.6, 254, 9.5, ""],
	"cottage": [-352, 2.0, 146, -337, 1.8, 160, 11.0, ""],
	"hall": [-322, 1.7, 256, -322, 1.4, 264, 12.0, "open"],
	"stones": [-322, 2.2, 273.2, -322, 1.2, 280, 12.0, "open"],
	"warden": [-322, 2.4, 285.5, -322, 1.6, 296, 12.0, "warden"],
	"glow": [-150, 3.0, 330, -116, 5.0, 311, 20.5, ""],
	"glow_day": [-150, 3.0, 330, -116, 5.0, 311, 11.0, ""],
}
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	w._new_game("shots")
	await create_timer(0.5).timeout
	if w.opening and is_instance_valid(w.opening):
		w.opening.queue_free()
	w.hud.visible = false
	for n in w.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	if w.weather:
		w.weather.set_weather("clear")
	w.player.process_mode = Node.PROCESS_MODE_DISABLED
	w.player.body.visible = false
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 62
	cam.far = 1200
	for name in a[1].split(","):
		var s: Array = SHOTS[name]
		w.sky.time_of_day = s[6]
		Villager.hour = s[6]
		var f = w.expansion.farm
		var b = w.expansion.barrow
		var at := Vector3(s[0], w.data.height(s[0], s[2]) + s[1], s[2])
		w.player.global_position = at - Vector3(0, s[1], 0)
		match s[7]:
			"raid":
				f.raid()
			"ripe":
				RegionStore.put("western_crowns", "farm.grow.wheat", 0.97)
				f._sync_crops()
			"open", "warden":
				RegionStore.put("western_crowns", "barrow.open", true)
				RegionStore.put("western_crowns", "barrow.gate", true)
		await create_timer(1.6).timeout
		if w.streamer:
			await w.streamer.load_around(at)
		if s[7] in ["open", "warden"]:
			b.refresh()
			if s[7] == "warden":
				var boss = w.features.spawn_boss("barrow_warden", Vector3(-322, 0, 290))
				boss.rotation.y = 0.0
		f.refresh()
		cam.global_position = at
		cam.look_at(Vector3(s[3], w.data.height(s[3], s[5]) + s[4], s[5]))
		cam.current = true
		for i in 40:
			w.sky.time_of_day = s[6]
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(a[0] + "/" + name + ".png")
		print("shot ", name)
	quit()
