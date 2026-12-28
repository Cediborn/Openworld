class_name LightPictures
extends RefCounted
## Pictures at half their size on phones, which is a quarter of their memory. Every compressed
## picture file holds the picture in all its sizes (its mipmaps); on a phone some are read from the
## second size on, and the full one never gets as far as the graphics memory. For what is never
## seen that close on a small screen: the bumps of a wall, pebbles, things 30 cm long.
## A new kind of picture that doesn't fit (not compressed, no smaller sizes) is simply loaded whole.

## Phones only (World sets it before anything is built).
static var on := false

static var _made := {}      # path -> WeakRef of the half picture
## Bytes in a block of 4 x 4 pixels, for the ways a picture can be compressed.
const BLOCK := {
	Image.FORMAT_DXT1: 8, Image.FORMAT_DXT3: 16, Image.FORMAT_DXT5: 16, Image.FORMAT_RGTC_R: 8, Image.FORMAT_RGTC_RG: 16,
	Image.FORMAT_BPTC_RGBA: 16, Image.FORMAT_ETC2_R11: 8, Image.FORMAT_ETC2_RG11: 16, Image.FORMAT_ETC2_RGB8: 8,
	Image.FORMAT_ETC2_RGBA8: 16, Image.FORMAT_ETC2_RGB8A1: 8, Image.FORMAT_ETC2_RA_AS_RG: 16, Image.FORMAT_DXT5_RA_AS_RG: 16,
	Image.FORMAT_ASTC_4x4: 16,
}
const HEADER := 36          # what a picture file says of itself before its sizes begin ("GST2")


## The picture at this path: at half its size on a phone, else as it is.
static func half(path: String) -> Texture2D:
	if not on:
		return load(path)
	var before: WeakRef = _made.get(path)
	if before and before.get_ref():
		return before.get_ref()
	var img := second_size(path)
	if img == null:
		return load(path)
	var t := ImageTexture.create_from_image(img)
	t.resource_name = path      # (tools/weigh.gd names it by this)
	_made[path] = weakref(t)
	return t


## Puts the half pictures on a model's own materials (on a phone; it is the same model for everybody).
static func lighten(mesh: Mesh) -> void:
	if not on or mesh == null:
		return
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		for k: int in BaseMaterial3D.TEXTURE_MAX:
			var t := m.get_texture(k)
			if t is CompressedTexture2D and t.get_width() >= 512:
				m.set_texture(k, half(t.resource_path))


## A compressed picture from its second size on, read straight from its file. Null if it has none.
static func second_size(path: String) -> Image:
	var f := FileAccess.open(_file_of(path), FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "GST2":
		return null
	f.seek(HEADER)
	if f.get_32() != 0:          # 0: raw compressed data; anything else is a PNG or WebP inside
		return null
	var w := f.get_16()
	var h := f.get_16()
	var sizes := f.get_32()
	var format := f.get_32()
	if sizes < 1 or not BLOCK.has(format) or w < 8 or h < 8:
		return null
	var first := ((w + 3) >> 2) * ((h + 3) >> 2) * int(BLOCK[format])
	f.seek(f.get_position() + first)
	var rest := f.get_buffer(f.get_length() - f.get_position())
	var img := Image.create_from_data(w >> 1, h >> 1, sizes > 1, format, rest)
	return img if img and not img.is_empty() else null


## Where the engine keeps its own copy of a picture for this machine.
static func _file_of(path: String) -> String:
	var c := ConfigFile.new()
	if c.load(path + ".import") != OK:
		return ""
	if c.has_section_key("remap", "path"):
		return c.get_value("remap", "path")
	for k in c.get_section_keys("remap"):
		if k.begins_with("path.") and OS.has_feature(k.trim_prefix("path.")):
			return c.get_value("remap", k)
	return ""
