extends SceneTree
## godot --path game -s res://tools/creation_shot.gd -- out.png origin class sex
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var c := CreationScreen.new()
	root.add_child(c)
	await process_frame
	await process_frame
	for i in 3:
		c.pick(["origin/", "class/", "sex/"][i] + a[i + 1])
	for i in 50:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[0])
	quit()
