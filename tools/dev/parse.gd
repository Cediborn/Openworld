extends SceneTree
## Loads every script of the game, the test worlds, the tools and the tests, and names the ones that do not parse.
func _init() -> void:
	var todo := ["res://scripts", "res://world", "res://tools", "res://tests"]
	var n := 0
	while not todo.is_empty():
		var d: String = todo.pop_back()
		for sub in DirAccess.get_directories_at(d):
			todo.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var s: GDScript = load(d + "/" + f)
				if s == null or not s.can_instantiate() and s.get_instance_base_type() == &"":
					print("BAD ", d, "/", f)
	print("parsed %d scripts" % n)
	quit()
