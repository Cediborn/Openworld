class_name AfterImage
extends Node3D
## What stays of somebody for a moment after they have gone: their shape, in the pose they left, made of pale light that
## goes out. A copy of the skeleton with its meshes (nothing is uploaded again), all in one material.

const SHADER := preload("res://shaders/spatial_after_image.gdshader")

var _mat: ShaderMaterial
var _secs := 0.5
var _t := 0.0


static func leave(body: ExplorerBody, secs: float, c: Color) -> AfterImage:
	if body == null or body.skeleton == null:
		return null
	var n := AfterImage.new()
	n.top_level = true
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n._secs = secs
	n._mat = ShaderMaterial.new()
	n._mat.shader = SHADER
	n._mat.set_shader_parameter("color", Vector3(c.r, c.g, c.b))
	body.get_tree().current_scene.add_child(n) if body.get_tree().current_scene else body.get_tree().root.add_child(n)
	var sk := Skeleton3D.new()
	n.add_child(sk)
	for i in body.skeleton.get_bone_count():
		sk.add_bone(body.skeleton.get_bone_name(i))
	for i in body.skeleton.get_bone_count():
		sk.set_bone_parent(i, body.skeleton.get_bone_parent(i))
		sk.set_bone_rest(i, body.skeleton.get_bone_rest(i))
		sk.set_bone_pose(i, body.skeleton.get_bone_pose(i))
	sk.global_transform = body.skeleton.global_transform
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var c2 := MeshInstance3D.new()
		c2.mesh = mi.mesh
		c2.material_override = n._mat
		c2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.skin and mi.get_node_or_null(mi.skeleton) == body.skeleton:
			sk.add_child(c2)
			c2.skin = mi.skin
			c2.skeleton = NodePath("..")
			c2.transform = mi.transform
		else:
			n.add_child(c2)
			c2.global_transform = mi.global_transform
	return n


func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter("fade", clampf((_secs - _t) / minf(0.5, _secs), 0.0, 1.0))
	if _t >= _secs:
		queue_free()
