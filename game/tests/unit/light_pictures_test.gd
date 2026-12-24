extends SceneTree
## Pictures at half their size on phones (run: godot --headless --path game -s res://tests/unit/light_pictures_test.gd):
## the half picture is exactly the second size in the file, a computer gets the whole one, nothing is
## made twice, and what can't be halved comes whole.

const SHOTS := ["res://assets/vendor/polyhaven/textures/wood_planks/normal.jpg", "res://assets/vegetation/trees_far.png",
	"res://assets/sites/crowns/den_albedo.png", "res://assets/vendor/polyhaven/models/rock_07/textures/rock_07_diff_1k.jpg"]

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	await process_frame
	for p: String in SHOTS:
		var whole := load(p) as Texture2D
		LightPictures.on = false
		check(LightPictures.half(p) == whole, "a computer has the whole of %s" % p.get_file())
		LightPictures.on = true
		var t := LightPictures.half(p)
		check(t != whole and t.get_size() == whole.get_size() / 2.0, "a phone has half of it (%s of %s)" % [t.get_size(), whole.get_size()])
		var a := whole.get_image()
		var b := t.get_image()
		check(b.get_format() == a.get_format() and b.has_mipmaps() and a.get_data().slice(a.get_mipmap_offset(1)) == b.get_data(), "the very same picture, a size smaller")
		check(LightPictures.half(p) == t, "made once")
	# What has no smaller sizes, or isn't compressed, comes whole.
	var plain := "res://assets/ui/brand/wordmark.png"
	check(LightPictures.half(plain) == load(plain), "a picture that can't be halved comes whole")
	# On a model's own materials.
	var mesh := load("res://assets/vegetation/scatter/rock_small_lite.tres") as Mesh
	var m := mesh.surface_get_material(0) as BaseMaterial3D
	var was := m.albedo_texture.get_width()
	LightPictures.lighten(mesh)
	check(was == 1024 and m.albedo_texture.get_width() == 512 and m.normal_texture.get_width() == 512, "a rock's pictures are halved (%d, then %d)" % [was, m.albedo_texture.get_width()])
	print("RESULT %d fails" % fails)
	quit(1 if fails else 0)
