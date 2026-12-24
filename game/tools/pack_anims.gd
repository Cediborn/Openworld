extends SceneTree
## Packs people's movements (assets/character/anims) with Godot's own compression: sixteen
## megabytes of a phone become two and a half, and the download shrinks as well. A movement is
## packed only if nobody could tell: no bone ever more than half a degree or half a millimetre from
## where it was. Run it after bake_anims.gd; what is packed already is left alone.
## godot --headless --path game -s res://tools/pack_anims.gd
const DIR := "res://assets/character/anims/"
const TURN := 0.5        # degrees
const SHIFT := 0.0005    # metres


func _init() -> void:
	var packed := 0
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".res"):
			continue
		var a: Animation = load(DIR + f)
		if a.track_is_compressed(0):
			packed += 1
			continue
		var small: Animation = a.duplicate()
		small.compress()
		var off := _worst(a, small)
		if off.x > TURN or off.y > SHIFT:
			print("left as it is: %s (%.2f degrees, %.5f m off)" % [f, off.x, off.y])
			continue
		ResourceSaver.save(small, DIR + f, ResourceSaver.FLAG_COMPRESS)
		packed += 1
	print("%d movements are packed" % packed)
	quit()


## The furthest any bone is from where it was: (degrees, metres).
func _worst(a: Animation, b: Animation) -> Vector2:
	var out := Vector2.ZERO
	for k in a.get_track_count():
		var kind := a.track_get_type(k)
		var j := b.find_track(a.track_get_path(k), kind)
		if j < 0:
			return Vector2.INF
		for s in 400:
			var at := a.length * s / 399.0
			match kind:
				Animation.TYPE_ROTATION_3D:
					out.x = maxf(out.x, rad_to_deg(a.rotation_track_interpolate(k, at).angle_to(b.rotation_track_interpolate(j, at))))
				Animation.TYPE_POSITION_3D:
					out.y = maxf(out.y, a.position_track_interpolate(k, at).distance_to(b.position_track_interpolate(j, at)))
				Animation.TYPE_SCALE_3D:
					out.y = maxf(out.y, a.scale_track_interpolate(k, at).distance_to(b.scale_track_interpolate(j, at)))
	return out
