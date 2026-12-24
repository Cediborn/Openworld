extends SceneTree
## Writes down where the land itself, and the edges of the terraces built on it, stop a horse (lava,
## cliffs, the rim of the world), so that a phone doesn't work it out at every start:
## data/horse_ground.bin (HorseNav.GROUND). Builds the whole world to do so. Run it again whenever the
## land or a floor changes. godot --headless --path game -s res://tools/bake_horse_ground.gd
func _init() -> void:
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.booted:
		await process_frame
	var f := FileAccess.open(HorseNav.GROUND, FileAccess.WRITE)
	f.store_buffer(HorseNav.new(w.data).ground().compress(FileAccess.COMPRESSION_ZSTD))
	print("wrote %s, %d bytes" % [HorseNav.GROUND, f.get_length()])
	quit()
