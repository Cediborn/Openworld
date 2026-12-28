extends SceneTree
## Bakes the explorer's combat and gesture animations onto the humanoid rig.
##
## Some animations shipped with the project were exported from a different rig
## (bone names "DEF-hips", "DEF-upper_arm.R", ...). The explorer's skeleton uses
## humanoid names ("Hips", "RightUpperArm", ...), so those clips moved nothing:
## the explorer held the sword still while attacks landed, and villagers stood in
## a T-pose while talking. This tool authors replacements directly on this rig.
##
## Poses are written in character space (the explorer faces +Z, +X is his left,
## -X his right): torso joints get rotations, arms are aimed with directions,
## the blade direction is solved through the wrist, and legs use two-bone IK so
## the feet stay planted while the hips move. Keys are joined with cubic
## quaternion interpolation and sampled at 30 fps.
##
## Run: godot --headless --path game -s res://tools/bake_anims.gd

const MODEL := "res://assets/character/Superhero_Male_FullBody.gltf"
const OUT := "res://assets/character/anims/"
const FPS := 30.0
const PATH_PREFIX := "%GeneralSkeleton:"
## Sword attached to the hand bone: blade runs along hand-local -X (see ExplorerBody._add_sword).
const BLADE_LOCAL := Vector3(-1, 0, 0)

var sk: Skeleton3D
var idle: Animation
var nbones := 0
var parent := PackedInt32Array()
var rest: Array[Transform3D] = []
var order: Array[int] = []      # parents before children
var foot_rest := {}             # side -> idle foot global position


func _init() -> void:
	var model: Node3D = load(MODEL).instantiate()
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	nbones = sk.get_bone_count()
	for i in nbones:
		parent.append(sk.get_bone_parent(i))
		rest.append(sk.get_bone_rest(i))
	_build_order()
	idle = load(OUT + "Idle.res")
	var base := _idle_pose(0.0)
	var g := _globals(base)
	for s in ["Left", "Right"]:
		foot_rest[s] = g[_b(s + "Foot")].origin
		if "-v" in OS.get_cmdline_user_args():
			print(s, " foot stands at ", foot_rest[s])
	var made := []
	var only := OS.get_cmdline_user_args()   # bake just these names, if given
	for spec in _specs():
		if not only.is_empty() and not spec.name in only:
			continue
		var a := _bake(spec)
		ResourceSaver.save(a, OUT + spec.name + ".res")
		made.append("%s (%.2fs)" % [spec.name, a.length])
	for n: String in RELAXED:
		if only.is_empty() or n in only:
			ResourceSaver.save(_relaxed(RELAXED[n][0], RELAXED[n][1], RELAXED[n][2]), OUT + n + ".res")
			made.append(n)
	print("baked: ", ", ".join(made))
	model.free()
	quit()


# ---------- Animation specs ----------
# Each key: t (seconds), ease ("smooth", "in" = accelerate, "out" = decelerate,
# "linear") and pose fields:
#   hips [x,y,z] offset (m), hips_rot / spine / chest / upper / neck / head [pitch,yaw,roll] deg
#   r_upper / r_fore / l_upper / l_fore: direction the bone points (character space)
#   blade: direction the sword blade points, l_hand: left hand direction
#   foot_l / foot_r: offset of each foot from its idle spot (m), stays flat

func _guard() -> Dictionary:
	return {
		"hips": [0, -0.05, 0], "hips_rot": [0, -14, 0], "spine": [6, 4, 0], "chest": [4, 4, 0], "upper": [0, 2, 0],
		"head": [-4, 8, 0],
		"r_upper": [-0.32, -0.75, 0.42], "r_fore": [0.05, 0.1, 1.0], "blade": [0.25, 0.75, 0.62],
		"l_upper": [0.35, -0.85, 0.2], "l_fore": [0.1, -0.25, 1.0],
		"foot_l": [0.02, 0, 0.12], "foot_r": [-0.02, 0, -0.12],
	}


func _specs() -> Array:
	var guard := _guard()
	var specs := []
	# Ready stance with the sword out (loops; a slow breath).
	specs.append({"name": "Sword_Idle", "loop": true, "keys": [
		_k(0.0, "smooth", guard),
		_k(1.1, "smooth", guard, {"hips": [0, -0.06, 0], "chest": [6, 4, 0], "blade": [0.28, 0.78, 0.56]}),
		_k(2.2, "smooth", guard),
	]})
	# Combo 1: forehand diagonal cut from high right to low left.
	specs.append({"name": "Sword_Slash1", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.15, "out", guard, {"hips_rot": [0, -40, 0], "spine": [-4, -14, 0], "chest": [-4, -16, 0], "upper": [0, -10, 0], "head": [0, 26, 0],
			"r_upper": [-0.75, 0.45, -0.25], "r_fore": [-0.35, 0.9, 0.15], "blade": [-0.15, 0.55, -0.82],
			"l_upper": [0.15, -0.6, 0.75], "l_fore": [-0.3, 0.1, 0.95], "hips": [0, -0.07, -0.03]}),
		_k(0.24, "in", guard, {"hips_rot": [0, -4, 0], "spine": [10, 6, 0], "chest": [8, 8, 0], "upper": [4, 6, 0], "head": [0, -6, 0],
			"r_upper": [-0.2, 0.05, 1.0], "r_fore": [0.25, -0.05, 1.0], "blade": [0.55, -0.1, 0.85],
			"l_upper": [0.45, -0.75, -0.1], "l_fore": [0.4, -0.3, -0.3], "hips": [0, -0.09, 0.06], "foot_l": [0.02, 0, 0.2]}),
		_k(0.34, "out", guard, {"hips_rot": [0, 26, 0], "spine": [14, 12, 0], "chest": [10, 14, 0], "upper": [6, 10, 0], "head": [0, -18, 0],
			"r_upper": [0.55, -0.45, 0.7], "r_fore": [0.9, -0.4, 0.15], "blade": [0.75, -0.5, -0.45],
			"l_upper": [0.5, -0.8, -0.3], "l_fore": [0.3, -0.5, -0.6], "hips": [0, -0.1, 0.08], "foot_l": [0.02, 0, 0.2]}),
		_k(0.62, "smooth", guard),
	]})
	# Combo 2: backhand rising cut from low left to high right.
	specs.append({"name": "Sword_Slash2", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.14, "out", guard, {"hips_rot": [0, 30, 0], "spine": [8, 14, 0], "chest": [6, 16, 0], "upper": [4, 10, 0], "head": [0, -22, 0],
			"r_upper": [0.65, -0.35, 0.65], "r_fore": [0.95, 0.1, -0.2], "blade": [0.55, -0.35, -0.75],
			"l_upper": [0.6, -0.7, -0.35], "l_fore": [0.2, -0.6, -0.6], "hips": [0, -0.08, 0.02]}),
		_k(0.23, "in", guard, {"hips_rot": [0, 0, 0], "spine": [4, 0, 0], "chest": [2, 0, 0], "upper": [0, -4, 0], "head": [0, 0, 0],
			"r_upper": [-0.15, -0.2, 1.0], "r_fore": [-0.35, 0.15, 1.0], "blade": [-0.6, 0.25, 0.75],
			"l_upper": [0.55, -0.8, 0.1], "l_fore": [0.5, -0.2, 0.5], "hips": [0, -0.08, 0.05], "foot_r": [-0.02, 0, 0.0]}),
		_k(0.33, "out", guard, {"hips_rot": [0, -32, 0], "spine": [-2, -14, 0], "chest": [-4, -16, 0], "upper": [-4, -10, 0], "head": [0, 20, 0],
			"r_upper": [-0.85, 0.3, 0.3], "r_fore": [-0.55, 0.8, -0.1], "blade": [-0.45, 0.6, -0.65],
			"l_upper": [0.3, -0.7, 0.6], "l_fore": [-0.2, -0.1, 1.0], "hips": [0, -0.06, 0.02]}),
		_k(0.62, "smooth", guard),
	]})
	# Combo 3: two-handed overhead chop with a step in.
	specs.append({"name": "Sword_Slash3", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.3, "out", guard, {"hips_rot": [-6, -8, 0], "spine": [-10, -4, 0], "chest": [-12, -4, 0], "upper": [-8, 0, 0], "head": [-10, 4, 0],
			"r_upper": [-0.3, 0.92, 0.1], "r_fore": [0.1, 0.85, -0.5], "blade": [0.05, 0.2, -0.98],
			"l_upper": [0.25, 0.92, 0.1], "l_fore": [-0.25, 0.85, -0.5], "hips": [0, -0.02, -0.06], "foot_l": [0.02, 0, 0.12]}),
		_k(0.44, "in", guard, {"hips_rot": [8, -2, 0], "spine": [9, 0, 0], "chest": [7, 0, 0], "upper": [3, 0, 0], "head": [-6, 0, 0],
			"r_upper": [-0.1, -0.05, 1.0], "r_fore": [0.0, -0.35, 1.0], "blade": [0.0, -0.3, 1.0],
			"l_upper": [0.15, -0.1, 1.0], "l_fore": [-0.15, -0.35, 1.0], "hips": [0, -0.16, 0.14], "foot_l": [0.02, 0, 0.42]}),
		_k(0.56, "out", guard, {"hips_rot": [12, 0, 0], "spine": [12, 0, 0], "chest": [9, 0, 0], "upper": [4, 0, 0], "head": [-8, 0, 0],
			"r_upper": [-0.1, -0.55, 0.85], "r_fore": [0.0, -0.8, 0.6], "blade": [0.05, -0.85, 0.5],
			"l_upper": [0.15, -0.55, 0.85], "l_fore": [-0.1, -0.8, 0.6], "hips": [0, -0.2, 0.18], "foot_l": [0.02, 0, 0.42]}),
		_k(0.95, "smooth", guard),
	]})
	# Block: blade raised across the body.
	var block := _merge(guard, {"hips": [0, -0.09, -0.02], "hips_rot": [0, -6, 0], "spine": [8, 0, 0], "chest": [6, 0, 0], "head": [6, 0, 0],
		"r_upper": [-0.45, -0.35, 0.82], "r_fore": [0.1, 0.75, 0.65], "blade": [0.98, 0.15, 0.05],
		"l_upper": [0.45, -0.3, 0.84], "l_fore": [-0.1, 0.75, 0.65]})
	specs.append({"name": "Sword_Block", "loop": true, "keys": [_k(0.0, "smooth", block), _k(1.0, "smooth", block, {"hips": [0, -0.1, -0.02]}), _k(2.0, "smooth", block)]})
	# Hit reaction: knocked back at the chest, then recovers.
	var stand := _stand()
	specs.append({"name": "Hit_Chest", "keys": [
		_k(0.0, "smooth", stand),
		_k(0.1, "out", stand, {"hips": [0, -0.06, -0.08], "hips_rot": [-6, 0, 4], "spine": [-14, 0, 0], "chest": [-12, 0, 0], "neck": [-10, 0, 0], "head": [-14, 6, 0],
			"r_upper": [-0.6, -0.4, 0.6], "r_fore": [-0.3, 0.5, 0.8], "l_upper": [0.6, -0.4, 0.6], "l_fore": [0.3, 0.5, 0.8], "blade": [0.2, 0.8, 0.5]}),
		_k(0.42, "smooth", stand),
	]})
	# Death: knees give way and he falls on his back.
	specs.append({"name": "Death01", "keys": [
		_k(0.0, "smooth", stand),
		_k(0.35, "out", stand, {"hips": [0, -0.3, -0.05], "hips_rot": [-10, 8, 0], "spine": [-10, 0, 0], "head": [-15, 10, 0],
			"r_upper": [-0.5, -0.6, 0.6], "r_fore": [-0.2, 0.3, 0.9], "l_upper": [0.5, -0.6, 0.6], "l_fore": [0.2, 0.3, 0.9], "blade": [0, -1, 0.2]}),
		_k(0.85, "in", stand, {"hips": [0, -0.72, -0.35], "hips_rot": [-55, 10, 0], "spine": [-10, 0, 0], "chest": [-8, 0, 0], "head": [-10, 10, 0],
			"r_upper": [-0.8, -0.2, -0.5], "r_fore": [-0.9, 0.1, -0.4], "l_upper": [0.8, -0.2, -0.5], "l_fore": [0.9, 0.1, -0.4], "blade": [0, -0.3, -1],
			"foot_l": [0.05, 0, 0.1], "foot_r": [-0.05, 0, 0.25]}),
		_k(1.2, "out", stand, {"hips": [0, -0.82, -0.55], "hips_rot": [-84, 12, 0], "spine": [-4, 0, 0], "chest": [-2, 0, 0], "head": [-6, 25, 0],
			"easy": [0.9, 0.9], "thumbs": [[0.2, 0.9, 0.3], [-0.2, 0.9, 0.3]], "r_upper": [-0.95, 0.1, -0.2], "r_fore": [-0.8, 0.1, 0.5], "l_upper": [0.95, 0.05, -0.3], "l_fore": [0.7, 0.0, 0.6], "blade": [-0.6, 0.0, 0.8],
			"foot_l": [0.12, 0, 0.35], "foot_r": [-0.1, 0, 0.55]}),
		_k(2.4, "smooth", stand, {"hips": [0, -0.82, -0.55], "hips_rot": [-86, 12, 0], "spine": [-4, 0, 0], "chest": [-2, 0, 0], "head": [-6, 28, 0],
			"easy": [0.9, 0.9], "thumbs": [[0.2, 0.9, 0.3], [-0.2, 0.9, 0.3]], "r_upper": [-0.95, 0.1, -0.2], "r_fore": [-0.8, 0.1, 0.5], "l_upper": [0.95, 0.05, -0.3], "l_fore": [0.7, 0.0, 0.6], "blade": [-0.6, 0.0, 0.8],
			"foot_l": [0.12, 0, 0.35], "foot_r": [-0.1, 0, 0.55]}),
	]})
	# Talking: relaxed stance with open-hand gestures (loops).
	var talk := _easy_stand()
	var up_a := [0.10, 0.92, 0.35]      # (a hand held out: the thumb up, the palm to the other side)
	specs.append({"name": "Idle_Talking", "loop": true, "keys": [
		_k(0.0, "smooth", talk),
		# One hand comes up and opens towards you; a nod.
		_k(0.55, "smooth", talk, {"easy": [1.0, 0.7], "r_upper": [-0.22, -0.90, 0.32], "r_fore": [-0.02, 0.06, 1.0], "thumbs": [[-0.35, 0, 0.94], up_a], "head": [-5, -4, 2], "chest": [1, -3, 0]}),
		_k(0.95, "smooth", talk, {"easy": [1.0, 0.3], "r_upper": [-0.26, -0.88, 0.36], "r_fore": [-0.32, -0.06, 0.94], "thumbs": [[-0.35, 0, 0.94], [-0.80, 0.55, 0.2]], "head": [2, -6, 3], "chest": [1, -4, 0]}),
		_k(1.5, "smooth", talk, {"easy": [1.0, 0.5], "r_upper": [-0.24, -0.90, 0.33], "r_fore": [-0.20, 0.02, 0.97], "thumbs": [[-0.35, 0, 0.94], up_a], "head": [-6, -2, 0], "chest": [0, -2, 0]}),
		_k(2.3, "smooth", talk, {"head": [-8, 5, -2], "chest": [-1, 2, 0]}),
		# Then both, a little apart, as if it were this big.
		_k(3.1, "smooth", talk, {"easy": [0.6, 0.6], "r_upper": [-0.24, -0.92, 0.28], "r_fore": [0.05, 0.02, 1.0], "l_upper": [0.24, -0.92, 0.28], "l_fore": [-0.05, 0.04, 1.0], "thumbs": [[-0.10, 0.92, 0.35], up_a], "head": [-3, 2, 0], "hips": [0.03, -0.012, -0.095], "hips_rot": [2, 2, 2.0]}),
		_k(3.5, "smooth", talk, {"easy": [0.4, 0.4], "r_upper": [-0.30, -0.88, 0.32], "r_fore": [-0.22, -0.06, 0.97], "l_upper": [0.30, -0.88, 0.32], "l_fore": [0.22, -0.04, 0.97], "thumbs": [[0.55, 0.80, 0.2], [-0.55, 0.80, 0.2]], "head": [3, 1, 0], "hips": [0.03, -0.012, -0.095], "hips_rot": [2, 2, 2.0]}),
		_k(4.3, "smooth", talk, {"head": [-7, -3, 1], "hips": [0.03, -0.012, -0.095], "hips_rot": [1, 0, 2.0]}),
		# Listening.
		_k(5.4, "smooth", talk, {"head": [-9, 4, -5], "chest": [-1, 1, 0]}),
		_k(6.2, "smooth", talk, {"head": [-4, 4, -5], "chest": [-1, 1, 0]}),
		_k(7.4, "smooth", talk),
	]})
	# Picking something up from the ground.
	specs.append({"name": "PickUp_Table", "keys": [
		_k(0.0, "smooth", stand),
		_k(0.4, "smooth", stand, {"hips": [0, -0.38, -0.12], "hips_rot": [28, 0, 0], "spine": [22, 0, 0], "chest": [16, 0, 0], "head": [-10, 0, 0],
			"r_upper": [-0.15, -0.6, 0.78], "r_fore": [0.0, -0.95, 0.3], "l_upper": [0.3, -0.7, 0.6], "l_fore": [0.2, -0.6, 0.8], "foot_r": [-0.02, 0, 0.25]}),
		_k(0.55, "smooth", stand, {"hips": [0, -0.38, -0.12], "hips_rot": [28, 0, 0], "spine": [22, 0, 0], "chest": [16, 0, 0], "head": [-10, 0, 0],
			"r_upper": [-0.15, -0.65, 0.74], "r_fore": [0.1, -0.7, 0.7], "l_upper": [0.3, -0.7, 0.6], "l_fore": [0.2, -0.6, 0.8], "foot_r": [-0.02, 0, 0.25]}),
		_k(0.95, "smooth", stand),
	]})
	# Riding a horse: seated in the saddle, knees bent around the horse's sides,
	# feet in the stirrups, both hands forward holding the reins (loops; a
	# gentle sway that the game adds the horse's own bounce to).
	var ride := _merge(stand, {"hips": [0, -0.30, -0.04], "hips_rot": [6, 0, 0], "spine": [4, 0, 0], "chest": [2, 0, 0], "head": [-6, 0, 0],
		"r_upper": [-0.12, -0.88, 0.45], "r_fore": [0.2, -0.55, 0.81], "l_upper": [0.12, -0.88, 0.45], "l_fore": [-0.2, -0.55, 0.81],
		"blade": [0.05, -0.2, 0.98], "foot_l": [0.3, -0.09, 0.06], "foot_r": [-0.3, -0.09, 0.06]})
	specs.append({"name": "Ride", "loop": true, "keys": [
		_k(0.0, "smooth", ride),
		_k(1.2, "smooth", ride, {"spine": [6, 0, 0], "head": [-4, 3, 0]}),
		_k(2.4, "smooth", ride),
	]})
	# Two fingers to the lips for a sharp whistle (calls your horse).
	var whistle := _merge(stand, {"r_upper": [-0.32, -0.5, 0.8], "r_fore": [0.5, 0.84, 0.2], "head": [-8, 0, 0], "chest": [-3, 0, 0], "blade": [0.6, 0.3, 0.7]})
	specs.append({"name": "Whistle", "keys": [
		_k(0.0, "smooth", stand),
		_k(0.3, "out", whistle),
		_k(1.0, "smooth", whistle, {"head": [-10, 4, 0]}),
		_k(1.35, "in", stand),
	]})
	# Flintlock pistol. The barrel is attached along the hand like the sword
	# blade, so "blade" aims the barrel. Aim: right arm straight out, left hand
	# steadying the wrist.
	var aim := _merge(stand, {"spine": [-2, 0, 0], "head": [3, 0, 0],
		"r_upper": [0.14, 0.02, 0.99], "r_fore": [0.1, 0.03, 0.99], "blade": [0.0, 0.0, 1.0],
		"l_upper": [-0.28, -0.4, 0.87], "l_fore": [-0.78, 0.12, 0.62], "foot_l": [0.02, 0, 0.12], "foot_r": [-0.02, 0, -0.1]})
	specs.append({"name": "Pistol_Aim", "loop": true, "keys": [_k(0.0, "smooth", aim), _k(1.5, "smooth", aim, {"r_fore": [0.1, 0.05, 0.99], "spine": [-3, 0, 0]}), _k(3.0, "smooth", aim)]})
	specs.append({"name": "Pistol_Shoot", "keys": [
		_k(0.0, "linear", aim),
		_k(0.05, "out", aim, {"r_upper": [0.14, 0.2, 0.97], "r_fore": [0.1, 0.5, 0.86], "blade": [0.0, 0.55, 0.84], "chest": [-7, 0, 0], "head": [-1, 0, 0], "hips": [0, 0, -0.04]}),
		_k(0.45, "smooth", aim),
	]})
	# Reload: barrel up, powder and ball, ram it home with the left hand, aim again.
	var load_pose := _merge(stand, {"head": [14, 0, 0], "chest": [4, 0, 0],
		"r_upper": [-0.22, -0.88, 0.42], "r_fore": [0.55, 0.25, 0.8], "blade": [0.15, 0.97, 0.18],
		"l_upper": [0.3, -0.45, 0.84], "l_fore": [-0.35, 0.55, 0.76]})
	specs.append({"name": "Pistol_Reload", "keys": [
		_k(0.0, "smooth", aim),
		_k(0.35, "smooth", load_pose),
		_k(0.75, "smooth", load_pose, {"l_fore": [-0.2, 0.92, 0.33]}),
		_k(1.05, "smooth", load_pose, {"l_fore": [-0.4, 0.3, 0.86]}),
		_k(1.35, "smooth", load_pose, {"l_fore": [-0.2, 0.92, 0.33]}),
		_k(1.65, "smooth", load_pose, {"l_fore": [-0.4, 0.3, 0.86]}),
		_k(2.0, "smooth", aim),
	]})
	# Walking and standing with the pistol drawn but lowered.
	var carry := _merge(stand, {"r_upper": [-0.16, -0.92, 0.36], "r_fore": [0.0, -0.45, 0.89], "blade": [0.05, -0.3, 0.95]})
	specs.append({"name": "Pistol_Idle", "loop": true, "keys": [_k(0.0, "smooth", carry), _k(1.6, "smooth", carry, {"chest": [2, 0, 0]}), _k(3.2, "smooth", carry)]})
	# Worshippers: hands together at the chest, head bowed (standing or at a pew).
	var pray := _merge(stand, {"head": [16, 0, 0], "neck": [6, 0, 0], "easy": [0.5, 0.5], "thumbs": [[0.0, 0.92, -0.35], [0.0, 0.92, -0.35]],
		"r_upper": [-0.25, -0.82, 0.5], "r_fore": [0.72, 0.42, 0.55], "l_upper": [0.25, -0.82, 0.5], "l_fore": [-0.72, 0.42, 0.55]})
	specs.append({"name": "Pray", "loop": true, "keys": [_k(0.0, "smooth", pray), _k(2.0, "smooth", pray, {"head": [19, 0, 0], "chest": [2, 0, 0]}), _k(4.0, "smooth", pray)]})
	# Kneeling at the altar rail, hands together.
	var kneel := _merge(pray, {"hips": [0, -0.48, -0.08], "hips_rot": [-4, 0, 0], "spine": [6, 0, 0], "foot_l": [0.0, 0, -0.42], "foot_r": [0.0, 0, -0.42]})
	specs.append({"name": "Kneel_Pray", "loop": true, "keys": [_k(0.0, "smooth", kneel), _k(2.5, "smooth", kneel, {"head": [20, 0, 0]}), _k(5.0, "smooth", kneel)]})
	specs.append_array(_fight_specs())
	specs.append_array(_rest_specs())
	specs.append_array(_living_world_specs(guard))
	specs.append_array(_climb_specs())
	specs.append_array(_mount_specs())
	specs.append_array(_technique_specs(guard))
	specs.append_array(_oath_specs(guard))
	specs.append_array(_east_specs())
	return specs


# ---------- Techniques (data/skills.json), the bow drawn by degrees, the shard ----------

func _technique_specs(guard: Dictionary) -> Array:
	var specs := []
	var st := _stand()
	# Shield bash: coil behind the shield, then drive it forward with the whole body.
	specs.append({"name": "Shield_Bash", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.2, "out", guard, {"hips": [0, -0.16, -0.08], "hips_rot": [4, 30, 0], "spine": [12, 8, 0], "chest": [6, 6, 0], "head": [-6, -34, 0],
			"l_upper": [0.35, -0.8, 0.1], "l_fore": [-0.55, 0.5, 0.65], "r_upper": [-0.5, -0.7, 0.1], "r_fore": [-0.2, 0.2, 0.95]}),
		_k(0.34, "in", guard, {"hips": [0, -0.2, 0.26], "hips_rot": [12, -26, 0], "spine": [12, -8, 0], "chest": [8, -8, 0], "head": [-14, 32, 0],
			"l_upper": [-0.05, 0.02, 1.0], "l_fore": [-0.92, 0.22, 0.32], "r_upper": [-0.6, -0.7, -0.45], "r_fore": [-0.35, -0.2, 0.9], "blade": [-0.3, 0.5, 0.8],
			"foot_l": [0.04, 0, 0.56], "foot_r": [-0.02, 0, -0.1]}),
		_k(0.48, "smooth", guard, {"hips": [0, -0.18, 0.24], "hips_rot": [10, -20, 0], "spine": [10, -6, 0], "head": [-10, 24, 0],
			"l_upper": [0.0, -0.02, 1.0], "l_fore": [-0.9, 0.25, 0.35], "r_upper": [-0.6, -0.7, -0.35], "r_fore": [-0.3, -0.1, 0.95], "foot_l": [0.04, 0, 0.56]}),
		_k(0.86, "smooth", guard)]})
	# Earthsplitter: the whole weight comes down on one knee, blade in the ground.
	var struck := {"hips": [0, -0.46, 0.2], "hips_rot": [22, 0, 0], "spine": [22, 0, 0], "chest": [14, 0, 0], "head": [-26, 0, 0],
		"r_upper": [-0.08, -0.5, 0.86], "r_fore": [0.06, -0.85, 0.5], "blade": [0.04, -0.8, 0.6],
		"l_upper": [0.12, -0.5, 0.86], "l_fore": [-0.08, -0.85, 0.5], "foot_l": [0.06, 0, 0.62], "foot_r": [-0.05, 0, -0.42]}
	specs.append({"name": "Earthsplitter", "keys": [
		_k(0.0, "smooth", guard, {"hips": [0, -0.24, 0]}),
		_k(0.3, "out", guard, {"hips": [0, 0.04, -0.06], "hips_rot": [-14, 0, 0], "spine": [-18, 0, 0], "chest": [-16, 0, 0], "head": [-6, 0, 0],
			"r_upper": [-0.18, 0.98, -0.12], "r_fore": [0.05, 0.6, -0.8], "blade": [0.0, -0.2, -0.98],
			"l_upper": [0.18, 0.98, -0.12], "l_fore": [-0.05, 0.6, -0.8], "foot_l": [0.04, 0.2, -0.1], "foot_r": [-0.04, 0.28, -0.3]}),
		_k(0.56, "smooth", guard, {"hips": [0, 0.02, -0.04], "hips_rot": [-10, 0, 0], "spine": [-14, 0, 0], "chest": [-14, 0, 0],
			"r_upper": [-0.18, 0.98, -0.05], "r_fore": [0.05, 0.65, -0.75], "blade": [0.0, -0.1, -0.99],
			"l_upper": [0.18, 0.98, -0.05], "l_fore": [-0.05, 0.65, -0.75], "foot_l": [0.04, 0.22, 0.1], "foot_r": [-0.04, 0.3, -0.25]}),
		_k(0.7, "in", guard, struck),
		_k(1.05, "smooth", guard, struck),
		_k(1.5, "smooth", guard)]})
	# Flash cut: hand to the hip, low; gone; standing with the arm swept through.
	var low := {"hips": [0, -0.34, -0.02], "hips_rot": [14, 34, 0], "spine": [16, 12, 0], "chest": [8, 10, 0], "head": [-22, -46, 0],
		"r_upper": [0.42, -0.6, 0.55], "r_fore": [0.95, -0.12, 0.05], "blade": [0.35, -0.1, -0.93], "l_upper": [0.4, -0.85, -0.1], "l_fore": [-0.1, -0.35, 0.95],
		"foot_l": [0.05, 0, 0.1], "foot_r": [-0.08, 0, 0.55]}
	var past := {"hips": [0, -0.32, 0.18], "hips_rot": [14, -40, 0], "spine": [10, -14, 0], "chest": [4, -14, 0], "head": [-12, 44, 0],
		"r_upper": [-0.92, -0.05, 0.25], "r_fore": [-0.9, 0.12, -0.2], "blade": [-0.8, 0.1, -0.55], "l_upper": [0.6, -0.6, -0.5], "l_fore": [0.5, -0.5, -0.6],
		"foot_l": [0.05, 0, -0.35], "foot_r": [-0.08, 0, 0.85]}
	specs.append({"name": "Flash_Cut", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.26, "out", guard, low),
		_k(0.36, "smooth", guard, low),
		_k(0.46, "out", guard, past),
		_k(0.82, "smooth", guard, past),
		_k(1.15, "smooth", guard)]})
	# Rising fist: right down, then up through the jaw with both feet leaving the ground.
	var g := _fight_guard()
	specs.append({"name": "Rising_Fist", "keys": [
		_k(0.0, "smooth", g),
		_k(0.26, "out", g, {"hips": [0, -0.42, -0.02], "hips_rot": [18, -38, 0], "spine": [18, -12, 0], "chest": [10, -8, 0], "head": [-12, 40, 0],
			"r_upper": [-0.3, -0.9, -0.15], "r_fore": [0.1, -0.75, 0.6], "l_upper": [0.2, -0.4, 0.88], "l_fore": [-0.3, 0.75, 0.55]}),
		_k(0.4, "in", g, {"hips": [0, 0.16, 0.14], "hips_rot": [-14, 34, 0], "spine": [-14, 14, 0], "chest": [-12, 10, 0], "head": [-10, -30, 0],
			"r_upper": [0.06, 0.75, 0.62], "r_fore": [0.0, 1.0, 0.05], "l_upper": [0.5, -0.75, -0.2], "l_fore": [0.1, 0.1, 0.95],
			"foot_l": [0.04, 0.3, 0.12], "foot_r": [-0.05, 0.42, -0.02]}),
		_k(0.58, "smooth", g, {"hips": [0, 0.12, 0.14], "hips_rot": [-12, 40, 0], "spine": [-12, 14, 0], "head": [-12, -34, 0],
			"r_upper": [0.08, 0.85, 0.5], "r_fore": [0.0, 1.0, -0.08], "l_upper": [0.5, -0.75, -0.2], "l_fore": [0.1, 0.1, 0.95],
			"foot_l": [0.04, 0.22, 0.12], "foot_r": [-0.05, 0.34, 0.0]}),
		_k(0.74, "in", g, {"hips": [0, -0.2, 0.08], "hips_rot": [6, 10, 0]}),
		_k(1.0, "smooth", g)]})
	# Groundbreaker: one knee and one fist into the ground.
	var hit := {"hips": [0, -0.5, 0.12], "hips_rot": [30, 18, 0], "spine": [26, 8, 0], "chest": [16, 6, 0], "head": [-34, -20, 0],
		"r_upper": [0.02, -0.75, 0.66], "r_fore": [0.05, -1.0, 0.12], "l_upper": [0.75, -0.2, -0.6], "l_fore": [0.4, 0.1, -0.9],
		"foot_l": [0.06, 0, 0.55], "foot_r": [-0.06, 0, -0.45]}
	specs.append({"name": "Ground_Punch", "keys": [
		_k(0.0, "smooth", g),
		_k(0.34, "out", g, {"hips": [0, 0.02, -0.06], "hips_rot": [-12, -36, 0], "spine": [-10, -12, 0], "chest": [-8, -10, 0], "head": [6, 40, 0],
			"r_upper": [-0.35, 0.92, -0.2], "r_fore": [0.1, 0.8, -0.6], "l_upper": [0.3, -0.1, 0.95], "l_fore": [-0.1, 0.3, 0.95]}),
		_k(0.5, "in", g, hit),
		_k(0.86, "smooth", g, hit),
		_k(1.3, "smooth", g)]})
	# The bow by degrees: arrow on the string at 0, full draw at 1 (the game holds it at any point).
	var full := _merge(st, {"hips_rot": [0, -48, 0], "spine": [0, -6, 0], "chest": [-2, -4, 0], "head": [2, 52, 0],
		"l_upper": [0.04, 0.12, 1.0], "l_fore": [0.02, 0.1, 1.0], "r_upper": [-0.75, 0.18, -0.62], "r_fore": [0.78, 0.12, 0.6], "blade": [0.0, -0.3, 0.95],
		"foot_l": [0.1, 0, 0.18], "foot_r": [-0.12, 0, -0.1]})
	var nock := _merge(full, {"l_upper": [0.1, -0.12, 0.98], "l_fore": [0.02, 0.02, 1.0], "r_upper": [-0.38, -0.3, 0.86], "r_fore": [0.5, 0.15, 0.85], "chest": [2, 2, 0]})
	specs.append({"name": "Bow_Draw", "loop": true, "keys": [_k(0.0, "smooth", nock), _k(0.5, "smooth", _merge(nock, {"r_upper": [-0.8, 0.0, 0.2], "r_fore": [0.72, 0.18, 0.66], "l_upper": [0.06, 0.05, 1.0], "l_fore": [0.02, 0.08, 1.0]})), _k(1.0, "smooth", full)]})
	# An empty suit of armour keeping watch: both hands on the pommel, point on the ground, helm bowed.
	var vigil := _merge(st, {"head": [24, 0, 0], "neck": [8, 0, 0], "spine": [3, 0, 0], "r_upper": [-0.2, -0.86, 0.46], "r_fore": [0.62, 0.1, 0.78], "blade": [0.02, -1.0, 0.05],
		"l_upper": [0.2, -0.86, 0.46], "l_fore": [-0.62, 0.12, 0.78], "foot_l": [0.06, 0, 0.0], "foot_r": [-0.06, 0, 0.2]})
	specs.append({"name": "Vigil", "loop": true, "keys": [_k(0.0, "smooth", vigil), _k(3.0, "smooth", vigil, {"head": [25, 0, 0]}), _k(6.0, "smooth", vigil)]})
	# Knocked open: guard gone, on one knee, holding itself up on the sword.
	var open_ := _merge(st, {"hips": [0, -0.44, 0.0], "hips_rot": [14, 6, 0], "spine": [18, 0, 0], "chest": [12, 0, 0], "head": [22, 8, 0],
		"r_upper": [-0.35, -0.6, 0.7], "r_fore": [0.1, -0.1, 1.0], "blade": [0.05, -0.98, 0.2], "l_upper": [0.55, -0.8, 0.1], "l_fore": [0.25, -0.9, 0.3], "foot_l": [0.08, 0, 0.42], "foot_r": [-0.06, 0, -0.5]})
	specs.append({"name": "Reeling", "loop": true, "keys": [_k(0.0, "smooth", open_), _k(0.7, "smooth", open_, {"spine": [21, 0, 0], "hips": [0, -0.46, 0.0]}), _k(1.4, "smooth", open_)]})
	# Two hands on something that does not want to come out: set, heave, and it gives.
	var grip := _merge(st, {"hips": [0, -0.2, 0.1], "hips_rot": [16, 0, 0], "spine": [16, 0, 0], "chest": [8, 0, 0], "head": [-10, 0, 0],
		"r_upper": [-0.14, 0.12, 0.97], "r_fore": [0.2, 0.3, 0.95], "l_upper": [0.14, 0.12, 0.97], "l_fore": [-0.2, 0.3, 0.95], "foot_l": [0.05, 0, 0.35], "foot_r": [-0.05, 0, -0.1]})
	var heave := _merge(grip, {"hips": [0, -0.25, -0.22], "hips_rot": [-12, 0, 0], "spine": [-6, 0, 0], "chest": [-6, 0, 0], "head": [4, 0, 0],
		"r_upper": [-0.2, 0.28, 0.95], "l_upper": [0.2, 0.28, 0.95]})
	specs.append({"name": "Pull_Free", "keys": [
		_k(0.0, "smooth", st),
		_k(0.6, "smooth", grip),
		_k(1.1, "smooth", heave), _k(1.6, "smooth", _merge(heave, {"hips": [0, -0.27, -0.26], "hips_rot": [-14, 3, 0]})),
		_k(2.0, "smooth", grip, {"hips": [0, -0.2, 0.02]}),
		_k(2.5, "smooth", _merge(heave, {"hips": [0, -0.27, -0.3], "hips_rot": [-16, -3, 0]})),
		_k(2.75, "out", _merge(st, {"hips": [0, -0.12, -0.4], "hips_rot": [-14, 12, 0], "spine": [-14, 0, 0], "chest": [-10, 0, 0], "head": [-10, 0, 0],
			"r_upper": [-0.35, 0.75, 0.5], "r_fore": [0.1, 0.9, 0.3], "l_upper": [0.35, 0.75, 0.5], "l_fore": [-0.1, 0.9, 0.3], "foot_l": [0.05, 0, -0.1], "foot_r": [-0.05, 0, -0.65]})),
		_k(3.5, "smooth", _merge(st, {"head": [22, 0, 0], "r_upper": [-0.12, -0.75, 0.62], "r_fore": [0.25, 0.3, 0.9], "l_upper": [0.12, -0.75, 0.62], "l_fore": [-0.25, 0.3, 0.9]})),
		_k(4.4, "smooth", st)]})
	return specs


# ---------- The First Oath: its powers, and the people of Act 1 ----------

func _oath_specs(guard: Dictionary) -> Array:
	var specs := []
	var st := _stand()
	# Oathguard: the marked arm comes up before the face, blade to the sky, as one swears; then it is held out.
	var salute := {"hips": [0, -0.03, 0], "hips_rot": [0, 0, 0], "spine": [-3, 0, 0], "chest": [-4, 0, 0], "upper": [0, 0, 0], "head": [-4, 0, 0],
		"r_upper": [-0.1, -0.55, 0.82], "r_fore": [0.16, 0.97, 0.12], "blade": [0.0, 1.0, 0.02], "l_upper": [0.34, -0.8, 0.32], "l_fore": [-0.72, 0.52, 0.46]}
	var held := {"hips": [0, -0.12, 0.08], "hips_rot": [4, 0, 0], "spine": [2, 0, 0], "chest": [0, 0, 0], "upper": [0, 0, 0], "head": [-6, 0, 0],
		"r_upper": [-0.12, 0.02, 1.0], "r_fore": [0.1, 0.9, 0.42], "blade": [0.0, 0.99, 0.1], "l_upper": [0.42, -0.62, -0.4], "l_fore": [0.5, -0.3, 0.6],
		"foot_l": [0.05, 0, 0.34], "foot_r": [-0.05, 0, -0.2]}
	specs.append({"name": "Oath_Guard", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.17, "out", guard, salute),
		_k(0.3, "in", guard, held),
		_k(0.78, "smooth", guard, _merge(held, {"hips": [0, -0.14, 0.08]})),
		_k(1.15, "smooth", guard)]})
	# Binding Law: down on one knee, the point set in the ground with both hands.
	var planted := {"hips": [0, -0.48, 0.08], "hips_rot": [10, 0, 0], "spine": [10, 0, 0], "chest": [8, 0, 0], "upper": [0, 0, 0], "head": [-8, 0, 0],
		"r_upper": [-0.12, -0.45, 0.88], "r_fore": [0.32, 0.1, 0.94], "blade": [0.0, -1.0, 0.04], "l_upper": [0.12, -0.45, 0.88], "l_fore": [-0.32, 0.12, 0.94],
		"foot_l": [0.06, 0, 0.5], "foot_r": [-0.05, 0, -0.42]}
	specs.append({"name": "Oath_Bind", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.28, "out", guard, {"hips": [0, 0.02, 0], "hips_rot": [-6, 0, 0], "spine": [-10, 0, 0], "chest": [-8, 0, 0], "head": [-4, 0, 0],
			"r_upper": [-0.2, 0.62, 0.76], "r_fore": [0.34, 0.75, 0.56], "blade": [0.0, -0.98, 0.18], "l_upper": [0.2, 0.62, 0.76], "l_fore": [-0.34, 0.75, 0.56]}),
		_k(0.46, "in", guard, planted),
		_k(1.02, "smooth", guard, _merge(planted, {"head": [4, 0, 0]})),
		_k(1.45, "smooth", guard)]})
	# Edict of the First King: the blade as high as the arm will take it, the other hand open.
	var high := {"hips": [0, 0.0, 0.02], "hips_rot": [-3, 0, 0], "spine": [-6, 0, 0], "chest": [-6, 0, 0], "upper": [-2, 0, 0], "head": [-14, 0, 0],
		"r_upper": [-0.22, 0.95, 0.2], "r_fore": [0.06, 1.0, 0.02], "blade": [0.0, 1.0, 0.0], "l_upper": [0.75, -0.45, 0.3], "l_fore": [0.72, -0.2, 0.66],
		"foot_l": [0.06, 0, 0.08], "foot_r": [-0.08, 0, 0.12]}
	specs.append({"name": "Oath_Edict", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.22, "out", guard, {"hips": [0, -0.2, 0], "spine": [12, 0, 0], "chest": [8, 0, 0], "head": [0, 0, 0], "r_upper": [-0.3, -0.7, 0.5], "r_fore": [0.1, -0.5, 0.86], "blade": [0.1, -0.6, 0.8]}),
		_k(0.5, "out", guard, high),
		_k(1.15, "smooth", guard, _merge(high, {"head": [-10, 0, 0]})),
		_k(1.7, "smooth", guard)]})
	# Nature's Mercy (Elara): on one knee, both palms to the ground and out, as if smoothing a sheet.
	var down := {"hips": [0, -0.46, 0.02], "hips_rot": [20, 0, 0], "spine": [18, 0, 0], "chest": [10, 0, 0], "head": [-14, 0, 0], "foot_l": [0.06, 0, 0.44], "foot_r": [-0.05, 0, -0.44]}
	specs.append({"name": "Mend", "keys": [
		_k(0.0, "smooth", st),
		_k(0.3, "smooth", _merge(st, {"hips": [0, -0.1, 0], "spine": [6, 0, 0], "r_upper": [-0.2, -0.7, 0.68], "r_fore": [0.62, 0.2, 0.76], "l_upper": [0.2, -0.7, 0.68], "l_fore": [-0.62, 0.2, 0.76]})),
		_k(0.62, "in", _merge(st, _merge(down, {"r_upper": [-0.05, -0.62, 0.78], "r_fore": [0.1, -0.72, 0.68], "l_upper": [0.05, -0.62, 0.78], "l_fore": [-0.1, -0.72, 0.68], "blade": [0.3, -0.1, 0.95]}))),
		_k(1.15, "out", _merge(st, _merge(down, {"r_upper": [-0.6, -0.6, 0.53], "r_fore": [-0.5, -0.66, 0.56], "l_upper": [0.6, -0.6, 0.53], "l_fore": [0.5, -0.66, 0.56], "blade": [-0.5, -0.1, 0.86]}))),
		_k(1.7, "smooth", st)]})
	# A hand flung out to someone who is going down.
	specs.append({"name": "Reach_Out", "keys": [
		_k(0.0, "smooth", st),
		_k(0.24, "out", _merge(st, {"hips": [0, -0.1, 0.12], "hips_rot": [6, 14, 0], "spine": [8, 4, 0], "chest": [4, 4, 0], "head": [-8, -14, 0],
			"r_upper": [-0.1, 0.05, 1.0], "r_fore": [0.02, 0.18, 0.98], "blade": [0.1, 0.95, 0.2], "l_upper": [0.3, -0.75, 0.55], "l_fore": [-0.7, 0.3, 0.64], "foot_l": [0.04, 0, 0.36], "foot_r": [-0.04, 0, -0.1]})),
		_k(0.8, "smooth", _merge(st, {"hips": [0, -0.12, 0.13], "hips_rot": [6, 14, 0], "spine": [8, 4, 0], "chest": [4, 4, 0], "head": [-8, -14, 0],
			"r_upper": [-0.1, 0.1, 1.0], "r_fore": [0.02, 0.24, 0.97], "blade": [0.1, 0.95, 0.2], "l_upper": [0.3, -0.75, 0.55], "l_fore": [-0.7, 0.3, 0.64], "foot_l": [0.04, 0, 0.36], "foot_r": [-0.04, 0, -0.1]})),
		_k(1.2, "smooth", st)]})
	# Beaten, and glad of it: both knees on the ground, hands open.
	var given := _merge(st, {"easy": [0.4, 0.4], "thumbs": [[0.95, 0.2, 0.0], [-0.95, 0.2, 0.0]], "hips": [0, -0.5, -0.06], "hips_rot": [0, 0, 0], "spine": [10, 0, 0], "chest": [8, 0, 0], "head": [22, 0, 0], "neck": [6, 0, 0],
		"r_upper": [-0.42, -0.8, 0.4], "r_fore": [-0.2, 0.02, 0.98], "l_upper": [0.42, -0.8, 0.4], "l_fore": [0.2, 0.02, 0.98], "blade": [0.98, 0.0, 0.2], "foot_l": [0.0, 0, -0.42], "foot_r": [0.0, 0, -0.42]})
	specs.append({"name": "Yield", "loop": true, "keys": [_k(0.0, "smooth", given), _k(1.1, "smooth", given, {"spine": [14, 0, 0], "chest": [11, 0, 0]}), _k(2.2, "smooth", given)]})
	# The same, looking up at whoever is talking to him.
	var asked := _merge(given, {"head": [-12, 0, 0], "neck": [-4, 0, 0], "spine": [5, 0, 0], "chest": [3, 0, 0]})
	specs.append({"name": "Yield_Up", "loop": true, "keys": [_k(0.0, "smooth", asked), _k(1.1, "smooth", asked, {"spine": [8, 0, 0], "head": [-10, 5, 0]}), _k(2.2, "smooth", asked)]})
	# Sitting on his own steps with his elbows on his knees and the crown in his hands (Odran, afterwards).
	var sat := _merge(st, {"hips": [0, -0.70, -0.10], "hips_rot": [-8, 0, 0], "spine": [26, 0, 0], "chest": [14, 0, 0], "neck": [8, 0, 0], "head": [10, 0, 0],
		"r_upper": [-0.22, -0.78, 0.58], "r_fore": [0.30, -0.36, 0.88], "l_upper": [0.22, -0.78, 0.58], "l_fore": [-0.30, -0.36, 0.88], "blade": [0.98, 0.0, 0.2], "foot_l": [0.13, 0, 0.44], "foot_r": [-0.13, 0, 0.38]})
	specs.append({"name": "Sit_Steps", "loop": true, "keys": [_k(0.0, "smooth", sat), _k(2.0, "smooth", sat, {"spine": [28, 0, 0], "head": [14, 0, 0]}), _k(4.0, "smooth", sat)]})
	specs.append({"name": "Sit_Steps_Up", "loop": true, "keys": [_k(0.0, "smooth", sat, {"head": [-16, 0, 0], "spine": [20, 0, 0]}), _k(2.0, "smooth", sat, {"head": [-13, 5, 0], "spine": [21, 0, 0]}), _k(4.0, "smooth", sat, {"head": [-16, 0, 0], "spine": [20, 0, 0]})]})
	# Royal Decree (Odran): one arm thrown forward, over everybody's heads.
	var order := _merge(st, {"easy": [1.0, 0.25], "thumbs": [[-0.35, 0, 0.94], [0.7, 0.7, 0.0]], "hips": [0, -0.03, 0.03], "hips_rot": [0, 10, 0], "spine": [-2, 4, 0], "chest": [-3, 4, 0], "head": [-3, -12, 0],
		"r_upper": [-0.1, 0.2, 0.97], "r_fore": [0.04, 0.16, 0.98], "blade": [0.2, 0.1, 0.97], "l_upper": [0.3, -0.92, -0.15], "l_fore": [0.1, -0.72, 0.68], "foot_l": [0.03, 0, 0.18], "foot_r": [-0.03, 0, -0.04]})
	specs.append({"name": "Command", "keys": [
		_k(0.0, "smooth", st),
		_k(0.34, "out", _merge(st, {"hips_rot": [0, -14, 0], "spine": [-2, -6, 0], "head": [0, 14, 0], "r_upper": [-0.5, 0.2, 0.5], "r_fore": [0.2, 0.9, -0.3], "blade": [0.0, 0.8, -0.5]})),
		_k(0.52, "in", order),
		_k(1.25, "smooth", order, {"spine": [-1, 4, 0]}),
		_k(1.75, "smooth", st)]})
	# Binding Order (Odran): the fist with the stone goes up, closes, and is pulled down.
	var up := _merge(st, {"hips": [0, 0.0, 0.0], "hips_rot": [0, 8, 0], "spine": [-3, 2, 0], "chest": [-3, 2, 0], "head": [-2, -8, 0],
		"r_upper": [-0.32, 0.12, 0.94], "r_fore": [0.06, 1.0, 0.06], "blade": [0.1, 0.3, 0.94], "l_upper": [0.26, -0.94, 0.05], "l_fore": [0.1, -0.86, 0.5]})
	specs.append({"name": "Fist_Raise", "keys": [
		_k(0.0, "smooth", st),
		_k(0.4, "out", up),
		_k(1.0, "smooth", up, {"r_upper": [-0.3, 0.18, 0.94]}),
		_k(1.18, "in", _merge(st, {"hips": [0, -0.16, 0.06], "hips_rot": [8, 0, 0], "spine": [10, 0, 0], "chest": [8, 0, 0], "head": [-10, 0, 0],
			"r_upper": [-0.3, -0.6, 0.72], "r_fore": [0.1, -0.1, 0.99], "blade": [0.2, -0.3, 0.93], "l_upper": [0.4, -0.86, -0.2], "l_fore": [0.2, -0.8, 0.4], "foot_l": [0.03, 0, 0.22]})),
		_k(1.6, "smooth", _merge(st, {"hips": [0, -0.12, 0.04], "spine": [8, 0, 0], "head": [-8, 0, 0], "r_upper": [-0.3, -0.62, 0.7], "r_fore": [0.1, -0.12, 0.99], "blade": [0.2, -0.3, 0.93], "foot_l": [0.03, 0, 0.22]})),
		_k(2.1, "smooth", st)]})
	# Reading a long list out loud, both hands on the roll.
	var roll := _merge(st, {"easy": [1.7, 1.7], "thumbs": [[0.1, 0.9, 0.3], [-0.1, 0.9, 0.3]], "head": [16, 0, 0], "neck": [6, 0, 0], "spine": [2, 0, 0], "r_upper": [-0.2, -0.78, 0.58], "r_fore": [0.34, 0.42, 0.84], "l_upper": [0.2, -0.78, 0.58], "l_fore": [-0.34, 0.42, 0.84], "blade": [0.95, 0.2, 0.2]})
	specs.append({"name": "Read_Roll", "loop": true, "keys": [_k(0.0, "smooth", roll), _k(1.0, "smooth", roll, {"head": [6, 0, 0]}), _k(1.7, "smooth", roll, {"head": [4, 6, 0]}), _k(2.6, "smooth", roll, {"head": [17, 0, 0]}), _k(4.0, "smooth", roll)]})
	# The Oathless hears his own name: the helm comes up for a moment, and then he goes down on one knee
	# over his sword, and that is all. Vigil_Rest is how he stays.
	var watch := _merge(st, {"head": [24, 0, 0], "neck": [8, 0, 0], "spine": [3, 0, 0], "r_upper": [-0.2, -0.86, 0.46], "r_fore": [0.62, 0.1, 0.78], "blade": [0.02, -1.0, 0.05],
		"l_upper": [0.2, -0.86, 0.46], "l_fore": [-0.62, 0.12, 0.78], "foot_l": [0.06, 0, 0.0], "foot_r": [-0.06, 0, 0.2]})
	var rest := _merge(st, {"hips": [0, -0.45, -0.04], "hips_rot": [6, 0, 0], "spine": [9, 0, 0], "chest": [6, 0, 0], "neck": [14, 0, 0], "head": [32, 0, 0],
		"r_upper": [-0.24, -0.36, 0.90], "r_fore": [0.60, 0.26, 0.76], "blade": [0.02, -1.0, 0.05], "l_upper": [0.24, -0.36, 0.90], "l_fore": [-0.60, 0.28, 0.76], "foot_l": [0.08, 0, 0.40], "foot_r": [-0.06, 0, -0.48]})
	specs.append({"name": "Vigil_End", "keys": [
		_k(0.0, "smooth", watch),
		_k(0.45, "smooth", watch, {"head": [-8, 0, 0], "neck": [-2, 0, 0], "spine": [-1, 0, 0]}),
		_k(1.15, "smooth", watch, {"head": [-6, 0, 0], "neck": [-2, 0, 0], "spine": [-1, 0, 0]}),
		_k(2.1, "smooth", rest)]})
	specs.append({"name": "Vigil_Rest", "loop": true, "keys": [_k(0.0, "smooth", rest), _k(3.0, "smooth", rest), _k(6.0, "smooth", rest)]})
	# Hands behind the back: a man who has stood through a great many reports.
	var behind := _merge(st, {"easy": [1.2, 1.2], "thumbs": [[-0.2, 0.7, -0.4], [0.2, 0.7, -0.4]], "chest": [-4, 0, 0], "head": [2, 0, 0], "r_upper": [-0.34, -0.88, -0.32], "r_fore": [0.72, -0.66, -0.2], "l_upper": [0.34, -0.88, -0.32], "l_fore": [-0.72, -0.62, -0.3], "blade": [0.6, -0.7, 0.0], "foot_l": [0.07, 0, -0.05], "foot_r": [-0.07, 0, 0.16]})
	specs.append({"name": "Hands_Behind", "loop": true, "keys": [_k(0.0, "smooth", behind), _k(2.0, "smooth", behind, {"chest": [-2, 0, 0], "head": [3, 4, 0]}), _k(4.0, "smooth", behind)]})
	# Standing about with nothing to do, as people do: feet nearly level, the weight on one leg, hands open. (The
	# library's Idle is a man about to be hit: feet staggered, fists closed.) The weight goes over once in each.
	var easy := _easy_stand()
	var over := _merge(easy, {"hips": [0.035, -0.012, -0.095], "hips_rot": [1, -3, 2.6], "spine": [0, 1, -2.2], "chest": [-1, 3, -1.2], "head": [-8, -5, 1.5], "r_upper": [-0.17, -0.985, 0.02], "l_upper": [0.19, -0.98, -0.02]})
	specs.append({"name": "Stand_Easy", "loop": true, "keys": [_k(0.0, "smooth", easy), _k(2.1, "smooth", easy, {"chest": [-2.6, -2, 1.2], "head": [-6, 6, -1.5]}), _k(4.2, "smooth", easy, {"head": [-9, 1, -1]}),
		_k(5.4, "smooth", over), _k(7.6, "smooth", over, {"chest": [-2.6, 3, -1.2], "head": [-6, -9, 1.5]}), _k(9.8, "smooth", over), _k(11.0, "smooth", easy)]})
	# One hand on the hip.
	var hip := _merge(easy, {"easy": [1.7, 1.0], "hips": [0.045, -0.014, -0.10], "hips_rot": [1, -5, 3.4], "spine": [0, 3, -3.0], "chest": [-1, 3, -1.6], "head": [-9, -4, 2],
		"l_upper": [0.62, -0.72, -0.30], "l_fore": [-0.80, -0.42, 0.42], "foot_r": [-0.035, 0, 0.19], "toes": [10, -22]})
	specs.append({"name": "Stand_Hip", "loop": true, "keys": [_k(0.0, "smooth", hip), _k(2.4, "smooth", hip, {"chest": [-2.8, 3, -1.6], "head": [-7, 5, 1]}), _k(4.8, "smooth", hip, {"head": [-9, -8, 2]}), _k(7.2, "smooth", hip)]})
	# Hands laid together in front.
	var clasp := _merge(easy, {"easy": [1.0, 1.3], "hips": [-0.02, -0.010, -0.10], "hips_rot": [1, 1, -1.4], "spine": [1, 0, 1.0], "chest": [0, 0, 0.4], "head": [-7, 2, 0], "r_upper": [-0.17, -0.95, 0.24], "r_fore": [0.66, -0.60, 0.45], "l_upper": [0.17, -0.95, 0.24], "l_fore": [-0.62, -0.64, 0.45],
		"blade": [0.62, 0.55, 0.40], "thumbs": [[-0.2, 0.7, 0.6], [0.2, 0.7, 0.6]], "foot_l": [0.0, 0, -0.09], "foot_r": [0.0, 0, 0.30], "toes": [9, -9]})
	specs.append({"name": "Stand_Clasp", "loop": true, "keys": [_k(0.0, "smooth", clasp), _k(2.3, "smooth", clasp, {"chest": [-1.6, 0, 0.4], "head": [-5, 5, 0]}), _k(4.6, "smooth", clasp, {"head": [-8, -4, 0]}), _k(6.6, "smooth", clasp)]})
	# The same in a kimono: the feet close together, and hardly a shift of the weight.
	var narrow := _merge(clasp, {"hips": [0.0, -0.008, -0.02], "hips_rot": [1, 0, 0], "spine": [1, 0, 0], "chest": [0, 0, 0], "head": [-6, 0, 0], "foot_l": [-0.128, 0, -0.07], "foot_r": [0.066, 0, 0.32], "toes": [3, -3]})
	specs.append({"name": "Stand_Kimono", "loop": true, "keys": [_k(0.0, "smooth", narrow), _k(2.4, "smooth", narrow, {"chest": [-1.6, 0, 0], "head": [-5, 6, 0]}), _k(5.0, "smooth", narrow, {"head": [-8, -5, 0]}), _k(7.2, "smooth", narrow)]})
	# Arms folded, weight on one leg.
	var folded := _merge(st, {"easy": [0.8, 0.8], "thumbs": [[0.0, 0.92, -0.35], [0.0, 0.92, -0.35]], "hips": [0.03, -0.01, 0], "hips_rot": [0, 6, 2], "spine": [2, 0, -2], "chest": [2, 0, 0], "head": [2, -6, 0], "r_upper": [-0.26, -0.84, 0.47], "r_fore": [0.92, 0.12, 0.36], "l_upper": [0.26, -0.84, 0.44], "l_fore": [-0.9, 0.28, 0.32],
		"blade": [0.4, 0.5, 0.6], "foot_l": [0.05, 0, 0.06], "foot_r": [-0.05, 0, 0.1]})
	specs.append({"name": "Arms_Folded", "loop": true, "keys": [_k(0.0, "smooth", folded), _k(1.8, "smooth", folded, {"chest": [4, 0, 0], "head": [4, 6, 0]}), _k(4.0, "smooth", folded)]})
	# Leaning a little on a staff (the staff runs along the blade).
	var lean := _merge(st, {"easy": [1.0, 3.0], "hips": [0.02, -0.01, 0.0], "spine": [4, 0, -1], "head": [2, -4, 0], "r_upper": [-0.62, -0.62, 0.48], "r_fore": [-0.42, 0.46, 0.78], "blade": [0.0, 1.0, 0.03], "foot_l": [0.03, 0, 0.0], "foot_r": [-0.04, 0, 0.14]})
	specs.append({"name": "Staff_Idle", "loop": true, "keys": [_k(0.0, "smooth", lean), _k(2.0, "smooth", lean, {"spine": [5, 0, -1], "head": [4, 6, 0]}), _k(4.0, "smooth", lean)]})
	# A falcon on the left fist.
	var fist := _merge(st, {"easy": [3.0, 1.0], "thumbs": [[0, 0, 1], [0.0, 0.92, -0.35]], "head": [2, 12, 0], "l_upper": [0.34, -0.88, 0.3], "l_fore": [0.22, 0.28, 0.93], "r_upper": [-0.2, -0.9, 0.3], "r_fore": [0.45, 0.1, 0.88], "foot_l": [0.03, 0, 0.0], "foot_r": [-0.04, 0, 0.14]})
	specs.append({"name": "Falcon_Fist", "loop": true, "keys": [_k(0.0, "smooth", fist), _k(1.6, "smooth", fist, {"head": [6, 18, 0], "l_fore": [0.22, 0.31, 0.92]}), _k(4.0, "smooth", fist)]})
	return specs


# ---------- Sitting and lying (furniture; see Player.sit_on / lie_on) ----------
# The hip joint stands 0.97 m up in the Idle pose, the thigh is 0.43 m and the
# shin 0.46 m. Seated, the hip joint sits SIT_HIP_Y above the floor so the
# backs of the thighs rest on a seat of that height minus ~0.08 m; the feet
# move forward to stay under the knees. Player measures the baked hip height,
# so a seat of any height lines up.

# The Idle stance is staggered (left foot 0.08 m ahead, right 0.34 m back), so
# foot offsets differ per side to bring the feet level: feet_z is where both
# end up, ahead of the body's origin.
func _seated(hip_drop: float, feet_z: float) -> Dictionary:
	return _merge(_stand(), {"easy": [0.6, 0.6], "thumbs": [[-0.95, 0.1, 0.1], [0.95, 0.1, 0.1]], "hips": [0, -hip_drop, -0.05], "hips_rot": [-4, 0, 0], "spine": [4, 0, 0], "chest": [2, 0, 0], "head": [4, 0, 0],
		"r_upper": [-0.12, -0.8, 0.58], "r_fore": [0.1, -0.3, 0.95], "l_upper": [0.12, -0.8, 0.58], "l_fore": [-0.1, -0.3, 0.95],
		"foot_l": [-0.06, 0, feet_z - 0.08], "foot_r": [0.0, 0, feet_z + 0.34]})


func _rest_specs() -> Array:
	var specs := []
	# On a chair, bench or pew (seat ~0.48 m): thighs level, hands on the knees.
	var chair := _seated(0.41, 0.45)
	specs.append({"name": "Sit_Rest", "loop": true, "keys": [
		_k(0.0, "smooth", chair), _k(2.2, "smooth", chair, {"chest": [0, 0, 0], "head": [6, 4, 0]}), _k(4.4, "smooth", chair)]})
	# The same, and the left hand held out flat, palm up, with something on it.
	var give := _merge(chair, {"easy": [0.30, 0.6], "thumbs": [[1.0, 0.12, 0.0], [0.95, 0.1, 0.1]], "spine": [7, 0, 0], "head": [12, 6, 0], "l_upper": [0.04, -0.70, 0.71], "l_fore": [-0.24, 0.14, 0.96]})
	specs.append({"name": "Sit_Give", "loop": true, "keys": [_k(0.0, "smooth", give), _k(1.8, "smooth", give, {"chest": [1, 0, 0], "l_fore": [-0.24, 0.16, 0.96]}), _k(3.6, "smooth", give)]})
	# On the edge of a bed (mattress ~0.62 m): higher, feet closer in.
	var edge := _seated(0.235, 0.33)
	specs.append({"name": "Sit_Bed", "loop": true, "keys": [_k(0.0, "smooth", edge), _k(2.0, "smooth", edge, {"chest": [0, 0, 0]}), _k(4.0, "smooth", edge)]})
	# On a throne made for a bigger man: the hands on the ends of its arms, the feet off the floor.
	var king := _merge(_seated(0.33, 0.40), {"hips_rot": [-2, 0, 0], "spine": [0, 0, 0], "chest": [-3, 0, 0], "head": [-4, 0, 0],
		"r_upper": [-0.46, -0.84, 0.28], "r_fore": [-0.14, -0.42, 0.90], "l_upper": [0.46, -0.84, 0.28], "l_fore": [0.14, -0.42, 0.90]})
	specs.append({"name": "Sit_Throne", "loop": true, "keys": [_k(0.0, "smooth", king), _k(2.4, "smooth", king, {"chest": [-5, 0, 0], "head": [-2, 7, 0]}), _k(4.8, "smooth", king)]})
	# On a beast's neck, where its driver sits: the legs crossed under him, a hand on his knee and one on the post.
	var driver := _merge(_stand(), {"easy": [0.6, 1.6], "thumbs": [[-0.95, 0.1, 0.1], [0.95, 0.1, 0.1]], "hips": [0, -0.845, -0.05], "hips_rot": [-6, 0, 0], "spine": [10, 0, 0], "chest": [5, 0, 0], "head": [-4, 0, 0],
		"l_upper": [0.34, -0.78, 0.52], "l_fore": [0.16, -0.62, 0.77], "r_upper": [-0.06, -0.56, 0.83], "r_fore": [0.30, -0.10, 0.95],
		"foot_l": [-0.20, 0.0, 0.18], "foot_r": [0.22, 0.03, 0.72], "knee_l": [1, 0.25, 0.25], "knee_r": [-1, 0.25, 0.25],
		"toes_l": [-0.90, -0.15, 0.35], "toes_r": [0.90, -0.15, 0.35], "sole_l": [0.15, 0.55, 0.80], "sole_r": [-0.15, 0.55, 0.80]})
	specs.append({"name": "Sit_Neck", "loop": true, "keys": [_k(0.0, "smooth", driver), _k(1.6, "smooth", driver, {"spine": [12, 0, 1.5], "head": [-5, -6, 0]}), _k(3.2, "smooth", driver), _k(4.8, "smooth", driver, {"spine": [11, 0, -1.5], "head": [-4, 5, 0]}), _k(6.4, "smooth", driver)]})
	# Lying on the back (Player turns the body flat): legs straight, hands
	# folded on the stomach, head rolled a little to one side; slow breathing.
	var lie := _merge(_stand(), {"easy": [0.6, 0.6], "thumbs": [[0.0, 0.92, -0.35], [0.0, 0.92, -0.35]], "head": [-6, 14, 0], "neck": [-4, 0, 0],
		"r_upper": [-0.3, -0.9, 0.3], "r_fore": [0.8, 0.15, 0.58], "l_upper": [0.3, -0.9, 0.3], "l_fore": [-0.8, 0.2, 0.56],
		"foot_l": [-0.05, 0, 0.0], "foot_r": [0.0, 0, 0.38]})
	specs.append({"name": "Lie_Rest", "loop": true, "keys": [
		_k(0.0, "smooth", lie), _k(2.6, "smooth", lie, {"chest": [-3, 0, 0], "spine": [-1, 0, 0]}), _k(5.2, "smooth", lie)]})
	specs.append_array(_activity_specs(chair))
	return specs


# ---------- Bow, fishing rod, oars, arm-wrestling, a drink ----------
# The rod (and a bow's grip) hang off the sword hand, so "blade" aims the rod.

func _activity_specs(chair: Dictionary) -> Array:
	var specs := []
	var st := _stand()
	# Bow drawn: left arm straight out, string hand at the jaw, side-on stance.
	var bow := _merge(st, {"hips_rot": [0, -48, 0], "spine": [0, -6, 0], "chest": [-2, -4, 0], "head": [2, 52, 0],
		"l_upper": [0.04, 0.12, 1.0], "l_fore": [0.02, 0.1, 1.0],
		"r_upper": [-0.75, 0.18, -0.62], "r_fore": [0.78, 0.12, 0.6], "blade": [0.0, -0.3, 0.95],
		"foot_l": [0.1, 0, 0.18], "foot_r": [-0.12, 0, -0.1]})
	specs.append({"name": "Bow_Aim", "loop": true, "keys": [_k(0.0, "smooth", bow), _k(1.4, "smooth", bow, {"chest": [-3, -4, 0]}), _k(2.8, "smooth", bow)]})
	specs.append({"name": "Bow_Shoot", "keys": [
		_k(0.0, "linear", bow),
		_k(0.06, "out", bow, {"r_upper": [-0.85, 0.22, -0.45], "r_fore": [-0.25, 0.1, -0.96], "l_fore": [0.02, 0.16, 1.0]}),
		_k(0.55, "smooth", bow)]})
	# Fishing: rod held up and out over the water, left hand on the butt.
	var wait := _merge(st, {"hips": [0, -0.03, 0], "spine": [4, 0, 0], "head": [10, 0, 0],
		"r_upper": [-0.15, -0.75, 0.62], "r_fore": [0.05, 0.22, 0.97], "blade": [0.04, 0.55, 0.83],
		"l_upper": [0.12, -0.82, 0.55], "l_fore": [-0.5, 0.08, 0.86]})
	specs.append({"name": "Fish_Wait", "loop": true, "keys": [_k(0.0, "smooth", wait), _k(2.0, "smooth", wait, {"blade": [0.04, 0.5, 0.86], "chest": [2, 0, 0]}), _k(4.0, "smooth", wait)]})
	specs.append({"name": "Fish_Cast", "keys": [
		_k(0.0, "smooth", wait),
		_k(0.35, "out", wait, {"r_upper": [-0.28, 0.25, 0.4], "r_fore": [0.0, 0.92, 0.3], "blade": [0.05, 0.92, -0.38], "chest": [-6, 0, 0], "hips": [0, -0.03, -0.06]}),
		_k(0.55, "in", wait, {"r_upper": [-0.12, -0.2, 0.97], "r_fore": [0.04, 0.08, 1.0], "blade": [0.04, 0.15, 0.99], "chest": [8, 0, 0], "hips": [0, -0.05, 0.05], "foot_l": [0.02, 0, 0.12]}),
		_k(0.95, "smooth", wait)]})
	var fight := _merge(wait, {"blade": [0.04, 0.78, 0.62], "r_fore": [0.05, 0.45, 0.89], "hips": [0, -0.06, -0.06], "spine": [-4, 0, 0]})
	specs.append({"name": "Fish_Reel", "loop": true, "keys": [
		_k(0.0, "smooth", fight, {"l_fore": [-0.6, 0.3, 0.74]}),
		_k(0.2, "smooth", fight, {"l_fore": [-0.62, -0.05, 0.78], "blade": [0.06, 0.74, 0.66]}),
		_k(0.4, "smooth", fight, {"l_fore": [-0.6, 0.3, 0.74]})]})
	# Rowing, seated in the boat: reach forward, pull back.
	var reach := _merge(chair, {"spine": [18, 0, 0], "chest": [8, 0, 0], "r_upper": [-0.15, -0.3, 0.94], "r_fore": [0.0, -0.12, 1.0],
		"l_upper": [0.15, -0.3, 0.94], "l_fore": [0.0, -0.12, 1.0]})
	var pull := _merge(chair, {"spine": [-12, 0, 0], "chest": [-6, 0, 0], "r_upper": [-0.3, -0.88, -0.35], "r_fore": [0.0, 0.08, 1.0],
		"l_upper": [0.3, -0.88, -0.35], "l_fore": [0.0, 0.08, 1.0]})
	specs.append({"name": "Row", "loop": true, "keys": [_k(0.0, "smooth", reach), _k(0.7, "smooth", pull), _k(1.4, "smooth", reach)]})
	# Arm-wrestling across a table: right forearm up, elbow down, straining.
	var grip := _merge(chair, {"spine": [16, 0, 0], "chest": [6, -6, 0], "head": [4, 0, 0],
		"r_upper": [-0.05, -0.55, 0.83], "r_fore": [0.1, 0.95, 0.28], "l_upper": [0.25, -0.7, 0.66], "l_fore": [-0.6, -0.2, 0.77]})
	specs.append({"name": "Arm_Wrestle", "loop": true, "keys": [_k(0.0, "smooth", grip), _k(0.35, "smooth", grip, {"chest": [8, -10, 0], "r_fore": [0.25, 0.9, 0.3]}), _k(0.7, "smooth", grip)]})
	# A long pull from a mug.
	var sip := _merge(st, {"head": [-18, 0, 0], "neck": [-6, 0, 0], "r_upper": [-0.25, -0.45, 0.85], "r_fore": [0.4, 0.88, 0.25]})
	specs.append({"name": "Drink", "keys": [_k(0.0, "smooth", st), _k(0.5, "smooth", sip), _k(1.3, "smooth", sip, {"head": [-24, 0, 0]}), _k(1.8, "smooth", st)]})
	return specs


func _stand() -> Dictionary:
	return {"hips": [0, 0, 0], "hips_rot": [0, 0, 0], "spine": [0, 0, 0], "chest": [0, 0, 0], "upper": [0, 0, 0], "neck": [0, 0, 0], "head": [0, 0, 0],
		"r_upper": [-0.18, -0.98, 0.02], "r_fore": [-0.08, -0.96, 0.22], "l_upper": [0.18, -0.98, 0.02], "l_fore": [0.08, -0.96, 0.22],
		"blade": [0.05, -0.2, 0.98], "foot_l": [0, 0, 0], "foot_r": [0, 0, 0]}


## Standing about with nothing to do: the weight on one leg, the arms hanging, the hands open.
func _easy_stand() -> Dictionary:
	return _merge(_stand(), {"easy": [1.0, 1.0], "toes": [13, -14], "hips": [-0.035, -0.012, -0.10], "hips_rot": [1, 3, -2.6], "spine": [0, -1, 2.2], "chest": [-1, -2, 1.2], "neck": [-5, 0, 0], "head": [-9, 3, -1.5],
		"r_upper": [-0.19, -0.98, -0.03], "r_fore": [-0.02, -0.985, 0.16], "l_upper": [0.17, -0.985, 0.01], "l_fore": [0.03, -0.975, 0.21], "blade": [0.28, -0.12, 0.95],
		"foot_l": [0.015, 0, -0.10], "foot_r": [-0.01, 0, 0.13]})


func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var m := a.duplicate(true)
	m.merge(b, true)
	return m


func _k(t: float, ease: String, base: Dictionary, over := {}) -> Dictionary:
	return {"t": t, "ease": ease, "pose": _merge(base, over)}


# ---------- Solving a pose ----------

func _b(n: String) -> int:
	return sk.find_bone(n)


func _build_order() -> void:
	var done := {}
	while order.size() < nbones:
		for i in nbones:
			if done.has(i):
				continue
			if parent[i] == -1 or done.has(parent[i]):
				order.append(i)
				done[i] = true


## Local pose (rotations and positions) of Idle at time t, rest elsewhere.
func _idle_pose(t: float) -> Array:
	var pose := []
	for i in nbones:
		pose.append(Transform3D(rest[i]))
	for tr in idle.get_track_count():
		var bn := str(idle.track_get_path(tr)).get_slice(":", 1)
		var i := sk.find_bone(bn)
		if i == -1:
			continue
		var x: Transform3D = pose[i]
		match idle.track_get_type(tr):
			Animation.TYPE_ROTATION_3D:
				x.basis = Basis(idle.rotation_track_interpolate(tr, t)).scaled(x.basis.get_scale())
			Animation.TYPE_POSITION_3D:
				x.origin = idle.position_track_interpolate(tr, t)
		pose[i] = x
	return pose


func _globals(local: Array) -> Array:
	var g := []
	g.resize(nbones)
	for i in order:
		g[i] = local[i] if parent[i] == -1 else (g[parent[i]] as Transform3D) * (local[i] as Transform3D)
	return g


## Rotates bone i (and everything under it) by q in character space.
func _rotate_global(local: Array, i: int, q: Quaternion) -> void:
	var g := _globals(local)
	var gb: Basis = (g[i] as Transform3D).basis.orthonormalized()
	var nb := Basis(q) * gb
	var pb: Basis = Basis.IDENTITY if parent[i] == -1 else (g[parent[i]] as Transform3D).basis.orthonormalized()
	var x: Transform3D = local[i]
	x.basis = (pb.inverse() * nb).orthonormalized()
	local[i] = x


func _arc(from: Vector3, to: Vector3) -> Quaternion:
	from = from.normalized()
	to = to.normalized()
	if from.dot(to) > 0.99999:
		return Quaternion.IDENTITY
	if from.dot(to) < -0.9999:
		var axis := from.cross(Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT).normalized()
		return Quaternion(axis, PI)
	return Quaternion(from, to)


func _aim(local: Array, i: int, dir: Vector3, axis := Vector3.UP) -> void:
	var g := _globals(local)
	var cur: Vector3 = (g[i] as Transform3D).basis.orthonormalized() * axis
	_rotate_global(local, i, _arc(cur, dir))


func _euler(a: Array) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_to_rad(a[0]), deg_to_rad(a[1]), deg_to_rad(a[2])))


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Two-bone leg IK: thigh and shin reach the foot target, knee bends forward.
func _leg(local: Array, side: String, target: Vector3, knee_to := Vector3(0, 0, 1), toes := Vector3(0, 0, 1), sole := Vector3.UP) -> void:
	var thigh := _b(side + "UpperLeg")
	var shin := _b(side + "LowerLeg")
	var foot := _b(side + "Foot")
	var g := _globals(local)
	var hip: Vector3 = (g[thigh] as Transform3D).origin
	var knee0: Vector3 = (g[shin] as Transform3D).origin
	var ankle0: Vector3 = (g[foot] as Transform3D).origin
	var l1 := hip.distance_to(knee0)
	var l2 := knee0.distance_to(ankle0)
	var to := target - hip
	var d := clampf(to.length(), 0.05, (l1 + l2) * 0.999)
	var dir := to.normalized()
	# Knee position from the law of cosines, bending towards +Z (forward).
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var pole := (knee_to - dir * dir.dot(knee_to)).normalized()
	var knee := hip + dir * a + pole * h
	_aim(local, thigh, knee - hip)
	_aim(local, shin, (hip + dir * d) - knee)
	# Keep the foot flat and pointing forward.
	g = _globals(local)
	var fb: Basis = (g[foot] as Transform3D).basis.orthonormalized()
	var q := _arc(fb.y, toes.normalized())   # foot bone +Y runs to the toes
	_rotate_global(local, foot, q)
	g = _globals(local)
	fb = (g[foot] as Transform3D).basis.orthonormalized()
	_rotate_global(local, foot, _arc(fb.z, sole.normalized()))


## The library's own clips with the fists taken out of them: [clip, left hand, right hand], as for _open_hands. A hand
## that carries something closes by itself (ExplorerBody.Grip).
const RELAXED := {"Walk_Easy": ["Walk", 1.0, 1.0], "Jog_Easy": ["Jog_Fwd", 1.9, 1.9], "Sprint_Easy": ["Sprint", 2.1, 2.1], "Dance_Easy": ["Dance", 1.1, 1.1]}


func _relaxed(clip: String, left: float, right: float) -> Animation:
	var src: Animation = load(OUT + clip + ".res")      # (packed: its keys can be read, not changed)
	var a := Animation.new()
	a.length = src.length
	a.loop_mode = src.loop_mode
	var frames := int(ceil(a.length * FPS))
	for tr in src.get_track_count():
		var kind := src.track_get_type(tr)
		var to := a.add_track(kind)
		a.track_set_path(to, src.track_get_path(tr))
		var bn := str(src.track_get_path(tr)).get_slice(":", 1)
		var how := -1.0
		for f: String in EASY:
			if bn.trim_prefix("Left").trim_prefix("Right").begins_with(f):
				how = clampf(EASY[f] * (left if bn.begins_with("Left") else right), 0.0, 1.0)
		for k in frames + 1:
			var t := minf(k / FPS, a.length)
			match kind:
				Animation.TYPE_ROTATION_3D:
					var q := src.rotation_track_interpolate(tr, t)
					a.rotation_track_insert_key(to, t, rest[_b(bn)].basis.get_rotation_quaternion().slerp(q, how) if how >= 0.0 else q)
				Animation.TYPE_POSITION_3D:
					a.position_track_insert_key(to, t, src.position_track_interpolate(tr, t))
				Animation.TYPE_SCALE_3D:
					a.scale_track_insert_key(to, t, src.scale_track_interpolate(tr, t))
	return a


## How far each finger is closed when a hand hangs easy, against the fist of the Idle clip.
const EASY := {"Thumb": 0.42, "Index": 0.20, "Middle": 0.30, "Ring": 0.38, "Little": 0.46}


## From here up a hand is a fist round something, and stays as the pose has it.
const HOLDS := 3.0


## Opens the fists of the Idle clip. how: 1 = as closed as EASY says, 0 = flat, 3 = a fist again.
func _open_hands(local: Array, side: String, how: float) -> void:
	for f: String in EASY:
		for k: String in ["Metacarpal", "Proximal", "Intermediate", "Distal"]:
			var i := _b(side + f + k)
			if i == -1:
				continue
			var x: Transform3D = local[i]
			var flat: Quaternion = rest[i].basis.get_rotation_quaternion()
			x.basis = Basis(flat.slerp(x.basis.get_rotation_quaternion(), clampf(EASY[f] * how, 0.0, 1.0)))
			local[i] = x


## A hand that holds nothing: in line with its forearm (a little of the way back to it, at least), turned about it until
## the thumb points where it should.
func _hang(local: Array, side: String, fore: Vector3, thumb: Vector3) -> void:
	var h := _b(side + "Hand")
	var g := _globals(local)
	_rotate_global(local, h, _arc((g[h] as Transform3D).basis.orthonormalized().y, fore))
	g = _globals(local)
	var x: Transform3D = g[h]
	var axis := x.basis.orthonormalized().y
	var now: Vector3 = (g[_b(side + "ThumbProximal")] as Transform3D).origin - x.origin
	now = (now - axis * now.dot(axis)).normalized()
	var want := (thumb - axis * thumb.dot(axis)).normalized()
	_rotate_global(local, h, Quaternion(axis, now.signed_angle_to(want, axis)))


func _solve(pose: Dictionary) -> Array:
	var local := _idle_pose(0.0)
	if pose.has("easy"):
		for e: Array in [["Left", 0], ["Right", 1]]:
			if float(pose.easy[e[1]]) < HOLDS:
				_open_hands(local, e[0], pose.easy[e[1]])
	var hips := _b("Hips")
	var hx: Transform3D = local[hips]
	hx.origin += _v(pose.hips)
	local[hips] = hx
	_rotate_global(local, hips, _euler(pose.hips_rot))
	_rotate_global(local, _b("Spine"), _euler(pose.spine))
	_rotate_global(local, _b("Chest"), _euler(pose.chest))
	_rotate_global(local, _b("UpperChest"), _euler(pose.get("upper", [0, 0, 0])))
	_rotate_global(local, _b("Neck"), _euler(pose.get("neck", [0, 0, 0])))
	_rotate_global(local, _b("Head"), _euler(pose.head))
	_aim(local, _b("RightUpperArm"), _v(pose.r_upper))
	_aim(local, _b("RightLowerArm"), _v(pose.r_fore))
	# Hand follows the forearm, then turns so the blade points where asked.
	var g := _globals(local)
	_rotate_global(local, _b("RightHand"), _arc((g[_b("RightHand")] as Transform3D).basis.orthonormalized().y, _v(pose.r_fore)))
	_aim(local, _b("RightHand"), _v(pose.blade), BLADE_LOCAL)
	_aim(local, _b("LeftUpperArm"), _v(pose.l_upper))
	_aim(local, _b("LeftLowerArm"), _v(pose.l_fore))
	g = _globals(local)
	_rotate_global(local, _b("LeftHand"), _arc((g[_b("LeftHand")] as Transform3D).basis.orthonormalized().y, _v(pose.l_fore)))
	_leg(local, "Left", foot_rest["Left"] + _v(pose.foot_l), _v(pose.get("knee_l", [0, 0, 1])), _v(pose.get("toes_l", [0, 0, 1])), _v(pose.get("sole_l", [0, 1, 0])))
	_leg(local, "Right", foot_rest["Right"] + _v(pose.foot_r), _v(pose.get("knee_r", [0, 0, 1])), _v(pose.get("toes_r", [0, 0, 1])), _v(pose.get("sole_r", [0, 1, 0])))
	for e: Array in [["Left", 0], ["Right", 1]]:
		if pose.has("easy") and float(pose.easy[e[1]]) < HOLDS:
			_hang(local, e[0], _v(pose.l_fore if e[1] == 0 else pose.r_fore), _v(pose.get("thumbs", [[-0.35, 0, 0.94], [0.35, 0, 0.94]])[e[1]]))
		if pose.has("toes"):
			_rotate_global(local, _b(e[0] + "Foot"), Quaternion(Vector3.UP, deg_to_rad(pose.toes[e[1]])))
	return local


# ---------- Baking ----------

func _ease(t: float, kind: String) -> float:
	match kind:
		"in":
			return t * t * t
		"out":
			return 1.0 - pow(1.0 - t, 3.0)
		"linear":
			return t
		_:
			return t * t * (3.0 - 2.0 * t)


func _bake(spec: Dictionary) -> Animation:
	var keys: Array = spec["keys"]
	var poses := []
	for k in keys:
		poses.append(_solve(k.pose))
	var a := Animation.new()
	a.length = float(keys[-1].t)
	a.loop_mode = Animation.LOOP_LINEAR if spec.get("loop", false) else Animation.LOOP_NONE
	var hips := _b("Hips")
	var pos_track := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pos_track, PATH_PREFIX + "Hips")
	var rot_tracks := {}
	for i in order:
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, PATH_PREFIX + sk.get_bone_name(i))
		rot_tracks[i] = tr
	var frames := int(ceil(a.length * FPS))
	for f in frames + 1:
		var t := minf(f / FPS, a.length)
		var s := 0
		while s < keys.size() - 2 and t > float(keys[s + 1].t):
			s += 1
		var t0: float = keys[s].t
		var t1: float = keys[s + 1].t
		var u := _ease(clampf((t - t0) / maxf(t1 - t0, 0.0001), 0.0, 1.0), keys[s + 1].ease)
		var pa: Array = poses[s]
		var pb: Array = poses[s + 1]
		var pp: Array = poses[maxi(s - 1, 0)]
		var pn: Array = poses[mini(s + 2, poses.size() - 1)]
		if spec.get("loop", false):
			pp = poses[s - 1] if s > 0 else poses[poses.size() - 2]
			pn = poses[s + 2] if s + 2 < poses.size() else poses[1]
		for i in order:
			var qa := (pa[i] as Transform3D).basis.get_rotation_quaternion()
			var qb := (pb[i] as Transform3D).basis.get_rotation_quaternion()
			var qp := (pp[i] as Transform3D).basis.get_rotation_quaternion()
			var qn := (pn[i] as Transform3D).basis.get_rotation_quaternion()
			# Keep neighbours in the same hemisphere so the cubic doesn't spin the long way round.
			if qa.dot(qb) < 0.0:
				qb = -qb
			if qa.dot(qp) < 0.0:
				qp = -qp
			if qb.dot(qn) < 0.0:
				qn = -qn
			var q := qa.spherical_cubic_interpolate(qb, qp, qn, u).normalized()
			a.rotation_track_insert_key(rot_tracks[i], t, q)
		var o: Vector3 = (pa[hips] as Transform3D).origin.cubic_interpolate(
			(pb[hips] as Transform3D).origin, (pp[hips] as Transform3D).origin, (pn[hips] as Transform3D).origin, u)
		a.position_track_insert_key(pos_track, t, o)
	return a


# ---------- Unarmed fighting (the Vermilion Keep's fight club) ----------
# Orthodox stance: left foot and left hand lead, right hand guards the chin.
# Foot offsets are from the Idle stance, where the right foot stands ~0.35 m
# back: a kick reaching 0.7 m in front of the body needs ~1.1 forward.
# Torso yaw: negative turns him to his right (left shoulder forward),
# positive to his left (right shoulder forward). Hips pitch < 0 leans back.

func _fight_guard() -> Dictionary:
	return _merge(_stand(), {
		"hips": [0, -0.08, 0], "hips_rot": [0, -16, 0], "spine": [6, 6, 0], "chest": [4, 4, 0], "head": [8, 8, 0],
		"l_upper": [0.22, -0.68, 0.7], "l_fore": [-0.12, 0.8, 0.58],
		"r_upper": [-0.2, -0.75, 0.62], "r_fore": [0.18, 0.88, 0.42],
		"blade": [0.0, 0.6, 0.8], "foot_l": [0.04, 0, 0.2], "foot_r": [-0.05, 0, -0.18]})


func _fight_specs() -> Array:
	var g := _fight_guard()
	var specs := []
	# Ready stance: a light bounce on the balls of the feet (loops).
	specs.append({"name": "Fight_Idle", "loop": true, "keys": [
		_k(0.0, "smooth", g), _k(0.35, "smooth", g, {"hips": [0, -0.12, 0], "chest": [6, 4, 0]}), _k(0.7, "smooth", g)]})
	# Jab: the lead (left) hand snaps straight out and back.
	specs.append({"name": "Punch_Jab", "keys": [
		_k(0.0, "smooth", g),
		_k(0.09, "out", g, {"hips_rot": [0, -30, 0], "head": [8, 22, 0], "spine": [8, -4, 0], "hips": [0, -0.09, 0.06],
			"l_upper": [0.04, 0.08, 1.0], "l_fore": [0.0, 0.06, 1.0], "foot_l": [0.04, 0, 0.3]}),
		_k(0.16, "smooth", g, {"hips_rot": [0, -28, 0], "head": [8, 20, 0], "l_upper": [0.06, 0.06, 1.0], "l_fore": [0.0, 0.05, 1.0], "foot_l": [0.04, 0, 0.3]}),
		_k(0.34, "smooth", g)]})
	# Cross: the rear (right) hand straight down the middle, hips turning through.
	specs.append({"name": "Punch_Cross", "keys": [
		_k(0.0, "smooth", g),
		_k(0.08, "smooth", g, {"hips_rot": [0, -24, 0], "hips": [0, -0.1, -0.02]}),
		_k(0.19, "out", g, {"hips_rot": [0, 28, 0], "spine": [10, 10, 0], "chest": [6, 8, 0], "head": [8, -22, 0], "hips": [0, -0.1, 0.1],
			"r_upper": [0.16, 0.08, 1.0], "r_fore": [0.12, 0.05, 1.0], "l_upper": [0.3, -0.7, 0.6], "l_fore": [-0.3, 0.85, 0.4],
			"foot_r": [-0.05, 0.04, -0.14]}),
		_k(0.27, "smooth", g, {"hips_rot": [0, 22, 0], "head": [8, -18, 0], "r_upper": [0.15, 0.06, 1.0], "r_fore": [0.1, 0.04, 1.0]}),
		_k(0.48, "smooth", g)]})
	# Lead hook: elbow up, the fist sweeps across at jaw height.
	specs.append({"name": "Punch_Hook", "keys": [
		_k(0.0, "smooth", g),
		_k(0.12, "smooth", g, {"hips_rot": [0, 4, 0], "head": [8, 0, 0], "l_upper": [0.9, -0.05, 0.4], "l_fore": [0.1, 0.1, 1.0], "hips": [0, -0.12, 0]}),
		_k(0.22, "out", g, {"hips_rot": [0, -46, 0], "spine": [8, -12, 0], "chest": [4, -10, 0], "head": [8, 34, 0], "hips": [0, -0.12, 0.05],
			"l_upper": [0.75, 0.08, 0.66], "l_fore": [-0.95, 0.05, 0.3]}),
		_k(0.3, "smooth", g, {"hips_rot": [0, -42, 0], "head": [8, 30, 0], "l_upper": [0.7, 0.05, 0.7], "l_fore": [-0.9, 0.05, 0.4]}),
		_k(0.55, "smooth", g)]})
	# Uppercut (heavy): dip, then drive up through the rear hand.
	specs.append({"name": "Punch_Uppercut", "keys": [
		_k(0.0, "smooth", g),
		_k(0.18, "smooth", g, {"hips": [0, -0.22, 0], "hips_rot": [8, -26, 0], "spine": [12, -6, 0], "head": [10, 18, 0],
			"r_upper": [-0.25, -0.9, 0.3], "r_fore": [0.2, -0.2, 0.95]}),
		_k(0.3, "out", g, {"hips": [0, -0.02, 0.06], "hips_rot": [-6, 30, 0], "spine": [-8, 12, 0], "chest": [-6, 8, 0], "head": [2, -22, 0],
			"r_upper": [0.1, -0.25, 0.97], "r_fore": [0.0, 0.97, 0.25], "foot_r": [-0.05, 0.05, -0.12]}),
		_k(0.4, "smooth", g, {"hips": [0, -0.02, 0.05], "hips_rot": [-4, 26, 0], "head": [4, -18, 0], "r_upper": [0.1, -0.2, 0.97], "r_fore": [0.0, 0.95, 0.3]}),
		_k(0.72, "smooth", g)]})
	# Front kick (teep): knee up, push the rear foot straight out, pull it back.
	specs.append({"name": "Kick_Front", "keys": [
		_k(0.0, "smooth", g),
		_k(0.14, "out", g, {"hips_rot": [-6, -6, 0], "hips": [0, -0.03, -0.04], "foot_r": [0.07, 0.52, 0.62]}),
		_k(0.26, "out", g, {"hips_rot": [-16, -4, 0], "spine": [-4, 0, 0], "head": [16, 4, 0], "hips": [0, -0.02, -0.06], "foot_r": [0.08, 0.72, 1.14],
			"r_upper": [-0.35, -0.85, 0.3], "r_fore": [0.1, 0.7, 0.7]}),
		_k(0.36, "smooth", g, {"hips_rot": [-14, -4, 0], "head": [14, 4, 0], "hips": [0, -0.02, -0.06], "foot_r": [0.08, 0.7, 1.08]}),
		_k(0.5, "smooth", g, {"hips_rot": [-6, -6, 0], "foot_r": [0.07, 0.42, 0.55]}),
		_k(0.7, "smooth", g)]})
	# Roundhouse: pivot on the lead foot, the rear shin whips across at rib height.
	specs.append({"name": "Kick_Round", "keys": [
		_k(0.0, "smooth", g),
		_k(0.16, "out", g, {"hips_rot": [-6, 24, 0], "spine": [-2, -10, 0], "head": [8, -18, 0], "hips": [0, -0.04, 0], "foot_r": [0.0, 0.55, 0.5]}),
		_k(0.3, "out", g, {"hips_rot": [-18, 62, 0], "spine": [-8, -24, 0], "chest": [-4, -14, 0], "head": [12, -34, 0], "hips": [0.04, -0.02, -0.04],
			"foot_r": [0.16, 0.86, 1.04], "r_upper": [-0.45, -0.55, -0.7], "r_fore": [-0.2, -0.8, -0.55], "l_upper": [0.3, -0.6, 0.75], "l_fore": [-0.2, 0.85, 0.5]}),
		_k(0.42, "smooth", g, {"hips_rot": [-14, 54, 0], "spine": [-6, -20, 0], "head": [10, -30, 0], "hips": [0.03, -0.03, -0.03], "foot_r": [0.46, 0.72, 0.78],
			"r_upper": [-0.4, -0.6, -0.6], "r_fore": [-0.2, -0.8, -0.5]}),
		_k(0.6, "smooth", g, {"hips_rot": [-4, 14, 0], "foot_r": [0.0, 0.3, 0.3]}),
		_k(0.82, "smooth", g)]})
	# High guard (loops): forearms up in front of the face, chin down.
	var cover := _merge(g, {"hips": [0, -0.12, -0.02], "spine": [12, 2, 0], "head": [16, 4, 0],
		"l_upper": [0.12, -0.55, 0.82], "l_fore": [-0.15, 0.95, 0.25], "r_upper": [-0.12, -0.55, 0.82], "r_fore": [0.15, 0.95, 0.25]})
	specs.append({"name": "Fight_Block", "loop": true, "keys": [_k(0.0, "smooth", cover), _k(0.6, "smooth", cover, {"hips": [0, -0.14, -0.02]}), _k(1.2, "smooth", cover)]})
	# Slip: dip and lean off the line, then come back to guard.
	specs.append({"name": "Fight_Slip", "keys": [
		_k(0.0, "smooth", g),
		_k(0.14, "out", g, {"hips": [-0.16, -0.2, -0.1], "spine": [10, -6, -18], "chest": [6, 0, -10], "head": [10, 8, -8], "foot_r": [-0.12, 0, -0.26]}),
		_k(0.3, "smooth", g, {"hips": [-0.14, -0.18, -0.12], "spine": [8, -4, -14], "chest": [4, 0, -8], "head": [10, 8, -6], "foot_r": [-0.12, 0, -0.26]}),
		_k(0.5, "smooth", g)]})
	# Rocked by a shot to the head.
	specs.append({"name": "Hit_Head", "keys": [
		_k(0.0, "smooth", g),
		_k(0.08, "out", g, {"hips": [0, -0.08, -0.1], "hips_rot": [-6, 0, 0], "spine": [-10, -8, 0], "neck": [-12, 0, 0], "head": [-22, -18, 8],
			"l_upper": [0.4, -0.6, 0.4], "l_fore": [0.2, 0.3, 0.9], "foot_l": [0.04, 0, 0.1]}),
		_k(0.45, "smooth", g)]})
	# Knocked down: legs go, flat on the back (holds the last frame).
	var down := {"hips": [0, -0.82, -0.55], "hips_rot": [-86, 8, 0], "spine": [-4, 0, 0], "chest": [-2, 0, 0], "head": [-6, 22, 0],
		"r_upper": [-0.95, 0.1, -0.2], "r_fore": [-0.8, 0.1, 0.5], "l_upper": [0.95, 0.05, -0.3], "l_fore": [0.7, 0.0, 0.6], "blade": [-0.6, 0.0, 0.8],
		"foot_l": [0.12, 0, 0.35], "foot_r": [-0.1, 0, 0.55]}
	specs.append({"name": "Knockdown", "keys": [
		_k(0.0, "smooth", g),
		_k(0.25, "out", g, {"hips": [0, -0.3, -0.12], "hips_rot": [-18, 6, 0], "head": [-24, 10, 0], "r_upper": [-0.7, -0.3, 0.6], "l_upper": [0.7, -0.3, 0.6]}),
		_k(0.75, "in", _stand(), down),
		_k(1.6, "smooth", _stand(), down)]})
	# Back up off the canvas: roll to a knee, then stand into the guard.
	var knee := _merge(_stand(), {"hips": [0, -0.5, -0.1], "hips_rot": [14, 0, 0], "spine": [18, 0, 0], "head": [-6, 0, 0],
		"r_upper": [-0.3, -0.8, 0.5], "r_fore": [0.0, -0.9, 0.4], "l_upper": [0.3, -0.7, 0.6], "l_fore": [0.0, -0.5, 0.85],
		"foot_l": [0.04, 0, 0.35], "foot_r": [-0.05, 0, -0.42]})
	specs.append({"name": "Get_Up", "keys": [
		_k(0.0, "smooth", _stand(), down),
		_k(0.7, "smooth", knee),
		_k(1.3, "smooth", g)]})
	# The crowd: both fists up and a shout (once).
	var up := _merge(_stand(), {"head": [-12, 0, 0], "chest": [-6, 0, 0],
		"r_upper": [-0.3, 0.9, 0.2], "r_fore": [-0.1, 0.98, 0.1], "l_upper": [0.3, 0.9, 0.2], "l_fore": [0.1, 0.98, 0.1]})
	specs.append({"name": "Cheer", "keys": [
		_k(0.0, "smooth", _stand()),
		_k(0.25, "out", up),
		_k(0.45, "smooth", up, {"r_fore": [-0.3, 0.7, 0.6], "l_fore": [0.3, 0.7, 0.6]}),
		_k(0.65, "out", up),
		_k(1.2, "smooth", _stand())]})
	# Entrance: arms wide to the crowd, then fists together and a bow.
	var wide := _merge(_stand(), {"chest": [-8, 0, 0], "head": [-10, 0, 0],
		"r_upper": [-0.95, 0.3, 0.1], "r_fore": [-0.8, 0.6, 0.0], "l_upper": [0.95, 0.3, 0.1], "l_fore": [0.8, 0.6, 0.0]})
	var bow := _merge(_stand(), {"hips_rot": [10, 0, 0], "spine": [14, 0, 0], "chest": [8, 0, 0], "head": [14, 0, 0],
		"r_upper": [-0.2, -0.5, 0.85], "r_fore": [0.75, 0.35, 0.55], "l_upper": [0.2, -0.5, 0.85], "l_fore": [-0.75, 0.35, 0.55]})
	specs.append({"name": "Taunt", "keys": [
		_k(0.0, "smooth", _stand()), _k(0.5, "out", wide), _k(1.2, "smooth", wide, {"head": [-14, 0, 0]}),
		_k(1.6, "smooth", bow), _k(2.2, "smooth", bow), _k(2.7, "smooth", g)]})
	return specs


# ---------- The living world: sword combos, sliding, swimming, gestures ----------
# Sword moves for the combo trees (data/game_config.json "moves"): a flat
# cut, a thrust and a running lunge, a two-handed heavy sweep and breaking
# smash, the spin (the player turns the body round through the live part), a
# back-step slash and a finisher driven down into a staggered foe. Then the
# surfing crouch for sliding, the front crawl, a spilled drink, a wave and
# a kiss (two people leaning in, arms round each other).

func _living_world_specs(guard: Dictionary) -> Array:
	var specs := []
	var st := _stand()
	# Flat cut, right to left at the waist (a variation on the light swings).
	specs.append({"name": "Sword_Slash4", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.14, "out", guard, {"hips_rot": [0, -45, 0], "spine": [0, -16, 0], "chest": [0, -14, 0], "head": [0, 30, 0],
			"r_upper": [-0.95, -0.1, -0.2], "r_fore": [-0.75, 0.05, 0.65], "blade": [-0.9, 0.15, -0.3],
			"l_upper": [0.3, -0.7, 0.6], "l_fore": [-0.2, 0.0, 0.95], "hips": [0, -0.08, -0.02]}),
		_k(0.25, "in", guard, {"hips_rot": [0, 0, 0], "spine": [6, 0, 0], "chest": [4, 0, 0], "head": [0, 0, 0],
			"r_upper": [-0.2, -0.15, 1.0], "r_fore": [0.15, -0.05, 1.0], "blade": [0.35, 0.0, 0.94],
			"l_upper": [0.45, -0.8, 0.2], "l_fore": [0.4, -0.3, 0.2], "hips": [0, -0.1, 0.06], "foot_l": [0.02, 0, 0.2]}),
		_k(0.36, "out", guard, {"hips_rot": [0, 38, 0], "spine": [6, 14, 0], "chest": [4, 14, 0], "head": [0, -20, 0],
			"r_upper": [0.7, -0.15, 0.7], "r_fore": [0.95, -0.05, 0.2], "blade": [0.85, 0.05, -0.5],
			"l_upper": [0.5, -0.8, -0.3], "l_fore": [0.3, -0.5, -0.6], "hips": [0, -0.1, 0.08], "foot_l": [0.02, 0, 0.2]}),
		_k(0.62, "smooth", guard),
	]})
	# Thrust: elbow back, then the point straight out (quick blades' light move).
	var thrust := {"r_upper": [-0.05, 0.02, 1.0], "r_fore": [0.0, 0.03, 1.0], "blade": [0.02, 0.0, 1.0],
		"l_upper": [0.45, -0.75, -0.3], "l_fore": [0.3, -0.5, -0.6], "spine": [10, 0, 0], "chest": [6, 0, 0], "hips_rot": [0, 8, 0]}
	specs.append({"name": "Sword_Thrust", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.12, "out", guard, {"r_upper": [-0.45, -0.55, -0.45], "r_fore": [0.05, 0.1, 1.0], "blade": [0.0, 0.05, 1.0],
			"hips": [0, -0.08, -0.06], "hips_rot": [0, -24, 0]}),
		_k(0.22, "out", guard, _merge(thrust, {"hips": [0, -0.12, 0.18], "foot_l": [0.02, 0, 0.45]})),
		_k(0.3, "smooth", guard, _merge(thrust, {"hips": [0, -0.12, 0.18], "foot_l": [0.02, 0, 0.45]})),
		_k(0.55, "smooth", guard),
	]})
	# Running lunge: a long stride and the whole body behind the point.
	specs.append({"name": "Sword_Lunge", "keys": [
		_k(0.0, "smooth", guard, {"hips": [0, -0.1, 0.1], "spine": [12, 0, 0]}),
		_k(0.14, "out", guard, {"r_upper": [-0.45, -0.55, -0.45], "r_fore": [0.05, 0.1, 1.0], "blade": [0.0, 0.05, 1.0],
			"hips": [0, -0.15, 0.05], "hips_rot": [0, -26, 0], "spine": [10, 0, 0]}),
		_k(0.28, "out", guard, _merge(thrust, {"hips": [0, -0.3, 0.38], "spine": [18, 0, 0], "foot_l": [0.02, 0, 0.75], "foot_r": [-0.02, 0, -0.2]})),
		_k(0.45, "smooth", guard, _merge(thrust, {"hips": [0, -0.3, 0.38], "spine": [16, 0, 0], "foot_l": [0.02, 0, 0.75], "foot_r": [-0.02, 0, -0.2]})),
		_k(0.8, "smooth", guard),
	]})
	# Heavy: a two-handed wind-up over the right shoulder, then a wide sweep down and across.
	var two := {"l_upper": [-0.2, 0.6, 0.6], "l_fore": [-0.6, 0.6, 0.3]}
	specs.append({"name": "Sword_Heavy", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.38, "out", guard, _merge(two, {"hips_rot": [0, -55, 0], "spine": [-6, -18, 0], "chest": [-6, -18, 0], "head": [0, 40, 0],
			"r_upper": [-0.6, 0.75, -0.25], "r_fore": [-0.2, 0.9, -0.4], "blade": [-0.3, 0.3, -0.9], "hips": [0, -0.08, -0.04]})),
		_k(0.52, "in", guard, {"hips_rot": [6, 0, 0], "spine": [8, 0, 0], "chest": [6, 0, 0], "head": [0, 0, 0],
			"r_upper": [-0.05, -0.15, 1.0], "r_fore": [0.15, -0.25, 1.0], "blade": [0.4, -0.3, 0.85],
			"l_upper": [0.15, -0.2, 1.0], "l_fore": [-0.1, -0.25, 1.0], "hips": [0, -0.14, 0.1], "foot_l": [0.02, 0, 0.3]}),
		_k(0.66, "out", guard, {"hips_rot": [8, 40, 0], "spine": [10, 14, 0], "chest": [6, 14, 0], "head": [0, -28, 0],
			"r_upper": [0.75, -0.35, 0.55], "r_fore": [0.9, -0.4, 0.1], "blade": [0.8, -0.5, -0.3],
			"l_upper": [0.6, -0.4, 0.7], "l_fore": [0.8, -0.5, 0.3], "hips": [0, -0.16, 0.12], "foot_l": [0.02, 0, 0.3]}),
		_k(0.95, "smooth", guard),
	]})
	# Breaking smash: up on the toes, both hands high, then down into the ground.
	var smash := {"hips": [0, -0.3, 0.2], "hips_rot": [18, 0, 0], "spine": [16, 0, 0], "chest": [10, 0, 0], "head": [-14, 0, 0],
		"r_upper": [-0.1, -0.6, 0.8], "r_fore": [0.0, -0.9, 0.45], "blade": [0.0, -0.95, 0.3],
		"l_upper": [0.1, -0.6, 0.8], "l_fore": [0.0, -0.9, 0.45], "foot_l": [0.02, 0, 0.45]}
	specs.append({"name": "Sword_Break", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.36, "out", guard, {"hips": [0, 0.03, -0.06], "hips_rot": [-10, 0, 0], "spine": [-14, 0, 0], "chest": [-14, 0, 0], "head": [-12, 0, 0],
			"r_upper": [-0.2, 0.98, -0.05], "r_fore": [0.0, 0.7, -0.7], "blade": [0.0, 0.05, -1.0],
			"l_upper": [0.2, 0.98, -0.05], "l_fore": [0.0, 0.7, -0.7]}),
		_k(0.5, "in", guard, smash),
		_k(0.7, "smooth", guard, smash),
		_k(1.05, "smooth", guard),
	]})
	# Spin: blade held out to the right while the player turns the body round.
	var out := {"hips": [0, -0.16, 0], "spine": [8, 0, 0], "chest": [4, 0, 0], "head": [0, -10, 0],
		"r_upper": [-0.95, -0.05, 0.3], "r_fore": [-0.95, 0.0, 0.3], "blade": [-0.95, 0.05, 0.3],
		"l_upper": [0.9, -0.1, -0.3], "l_fore": [0.9, 0.0, -0.3]}
	specs.append({"name": "Sword_Spin", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.15, "out", guard, _merge(out, {"hips_rot": [0, -30, 0], "head": [0, 20, 0]})),
		_k(0.3, "smooth", guard, out),
		_k(0.62, "smooth", guard, out),
		_k(0.9, "smooth", guard),
	]})
	# Back-step slash: hop back out of reach, then a flat cut.
	specs.append({"name": "Sword_Backstep", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.14, "out", guard, {"hips": [0, -0.12, -0.22], "spine": [-6, 0, 0], "foot_l": [0.02, 0, -0.25], "foot_r": [-0.02, 0, -0.4],
			"r_upper": [-0.95, -0.1, -0.2], "r_fore": [-0.75, 0.05, 0.65], "blade": [-0.9, 0.15, -0.3], "hips_rot": [0, -35, 0]}),
		_k(0.28, "in", guard, {"hips": [0, -0.12, -0.2], "foot_l": [0.02, 0, -0.2], "foot_r": [-0.02, 0, -0.4], "hips_rot": [0, 10, 0],
			"r_upper": [-0.1, -0.15, 1.0], "r_fore": [0.3, -0.05, 0.95], "blade": [0.6, 0.0, 0.8]}),
		_k(0.4, "out", guard, {"hips": [0, -0.12, -0.18], "foot_l": [0.02, 0, -0.2], "foot_r": [-0.02, 0, -0.4], "hips_rot": [0, 36, 0],
			"r_upper": [0.7, -0.15, 0.7], "r_fore": [0.95, -0.05, 0.2], "blade": [0.85, 0.05, -0.5], "head": [0, -18, 0]}),
		_k(0.7, "smooth", guard),
	]})
	# Finisher: both hands high, then the point driven down into a foe on its knees.
	var drive := {"hips": [0, -0.42, 0.18], "hips_rot": [26, 0, 0], "spine": [18, 0, 0], "chest": [8, 0, 0], "head": [-16, 0, 0],
		"r_upper": [-0.1, -0.45, 0.88], "r_fore": [0.0, -0.75, 0.65], "blade": [0.0, -0.8, 0.6],
		"l_upper": [0.1, -0.45, 0.88], "l_fore": [0.0, -0.75, 0.65], "foot_l": [0.02, 0, 0.4]}
	specs.append({"name": "Sword_Finisher", "keys": [
		_k(0.0, "smooth", guard),
		_k(0.35, "out", guard, {"hips": [0, 0.02, -0.04], "hips_rot": [-8, 0, 0], "spine": [-10, 0, 0], "head": [-16, 0, 0],
			"r_upper": [-0.15, 0.97, 0.15], "r_fore": [0.0, 0.85, 0.5], "blade": [0.0, 0.3, 0.95],
			"l_upper": [0.15, 0.97, 0.15], "l_fore": [0.0, 0.85, 0.5]}),
		_k(0.5, "in", guard, drive),
		_k(0.78, "smooth", guard, drive),
		_k(1.1, "smooth", guard),
	]})
	# Sliding: a surfer's crouch, side-on, arms out for balance (loops; a little bob).
	var surf := _merge(st, {"hips": [0, -0.36, 0], "hips_rot": [0, -62, 0], "spine": [14, 8, 0], "chest": [6, 6, 0], "head": [6, 50, 0],
		"l_upper": [0.85, 0.15, 0.5], "l_fore": [0.9, 0.2, 0.4], "r_upper": [-0.85, 0.05, -0.5], "r_fore": [-0.9, 0.25, -0.35],
		"foot_l": [0.0, 0, 0.3], "foot_r": [0.0, 0, -0.1]})
	specs.append({"name": "Slide", "loop": true, "keys": [
		_k(0.0, "smooth", surf),
		_k(0.5, "smooth", surf, {"hips": [0, -0.42, 0], "l_upper": [0.85, 0.3, 0.45], "r_upper": [-0.85, 0.2, -0.5]}),
		_k(1.0, "smooth", surf),
	]})
	# Front crawl, face down: one arm reaches ahead while the other pulls through
	# and recovers over the water; legs trail behind in a flutter kick (loops).
	var flat := _merge(st, {"hips_rot": [84, 0, 0], "spine": [4, 0, 0], "head": [-18, 0, 0]})
	var kick_a := {"foot_l": [0.0, 0.93, -0.92], "foot_r": [0.0, 0.8, -0.5]}
	var kick_b := {"foot_l": [0.0, 0.8, -0.92], "foot_r": [0.0, 0.93, -0.5]}
	var r_reach := {"r_upper": [-0.12, 0.05, 1.0], "r_fore": [-0.08, 0.05, 1.0]}
	var r_pull := {"r_upper": [-0.15, -0.95, 0.15], "r_fore": [-0.1, -0.55, -0.8]}
	var r_back := {"r_upper": [-0.3, -0.2, -0.93], "r_fore": [-0.2, 0.25, -0.94]}
	var r_over := {"r_upper": [-0.55, 0.8, 0.1], "r_fore": [-0.3, 0.35, 0.88]}
	var mirror := func(d: Dictionary) -> Dictionary:
		var m := {}
		for k in d:
			var v: Array = d[k]
			m[k.replace("r_", "l_")] = [-v[0], v[1], v[2]]
		return m
	var ph := [_merge(r_reach, mirror.call(r_back)), _merge(r_pull, mirror.call(r_over)), _merge(r_back, mirror.call(r_reach)), _merge(r_over, mirror.call(r_pull))]
	specs.append({"name": "Swim_Crawl", "loop": true, "keys": [
		_k(0.0, "smooth", flat, _merge(ph[0], _merge(kick_a, {"head": [-18, 0, 0]}))),
		_k(0.3, "smooth", flat, _merge(ph[1], _merge(kick_b, {"head": [-14, 0, 28]}))),
		_k(0.6, "smooth", flat, _merge(ph[2], _merge(kick_a, {"head": [-18, 0, 0]}))),
		_k(0.9, "smooth", flat, _merge(ph[3], _merge(kick_b, {"head": [-14, 0, -6]}))),
		_k(1.2, "smooth", flat, _merge(ph[0], _merge(kick_a, {"head": [-18, 0, 0]}))),
	]})
	# A clumsy tap: the mug jerks, ale slops down the front, he leans away from it.
	var mug := _merge(st, {"r_upper": [-0.25, -0.75, 0.6], "r_fore": [0.15, 0.3, 0.95]})
	specs.append({"name": "Spill", "keys": [
		_k(0.0, "smooth", mug),
		_k(0.12, "out", mug, {"r_upper": [-0.3, -0.3, 0.9], "r_fore": [0.3, 0.6, 0.75], "head": [-14, 10, 0], "chest": [-8, 0, 0], "hips": [0, 0, -0.05]}),
		_k(0.35, "smooth", mug, {"r_upper": [-0.5, -0.5, 0.7], "r_fore": [-0.2, -0.4, 0.9], "l_upper": [0.4, -0.5, 0.75], "l_fore": [-0.3, 0.3, 0.9],
			"head": [18, 0, 0], "spine": [10, 0, 0], "hips": [0, -0.04, -0.06]}),
		_k(0.9, "smooth", mug),
	]})
	# Waving someone off: right arm high, hand swinging (loops).
	var wave := _merge(st, {"easy": [1.0, 0.2], "thumbs": [[-0.35, 0, 0.94], [0.95, 0.1, 0.1]], "head": [-6, 0, 0], "r_upper": [-0.55, 0.8, 0.15], "r_fore": [-0.2, 0.98, 0.1]})
	specs.append({"name": "Wave", "loop": true, "keys": [
		_k(0.0, "smooth", wave), _k(0.35, "smooth", wave, {"r_fore": [0.35, 0.93, 0.1]}), _k(0.7, "smooth", wave)]})
	# A kiss: lean in, head tilted, arms round the other person (holds).
	var kiss := _merge(st, {"easy": [0.5, 0.5], "thumbs": [[0.0, 0.92, -0.35], [0.0, 0.92, -0.35]], "hips": [0, 0, 0.04], "spine": [8, 0, 0], "chest": [4, 0, 0], "neck": [6, 0, 0], "head": [10, 0, 10],
		"r_upper": [-0.3, -0.55, 0.78], "r_fore": [0.75, 0.1, 0.65], "l_upper": [0.3, -0.55, 0.78], "l_fore": [-0.75, 0.15, 0.65]})
	specs.append({"name": "Kiss", "loop": true, "keys": [
		_k(0.0, "smooth", kiss), _k(1.5, "smooth", kiss, {"head": [12, 0, 12], "chest": [5, 0, 0]}), _k(3.0, "smooth", kiss)]})
	return specs


# ---------- Climbing (Player, data/game_config.json "climb") ----------
# The wall is in front (+Z). Hands reach up the rock, the hips stay close to it,
# one knee is always up on a hold. Climb_Up loops one reach of each arm (played
# backwards for climbing down); Climb_Side shuffles to the right (mirrored
# with a negative speed for the left); Climb_PullUp hauls onto a ledge.

func _climb_specs() -> Array:
	var st := _stand()
	var wall := _merge(st, {"hips": [0, -0.08, 0.1], "spine": [8, 0, 0], "chest": [4, 0, 0], "head": [-22, 0, 0]})
	var r_high := {"r_upper": [-0.22, 0.92, 0.33], "r_fore": [-0.05, 0.98, 0.2]}
	var r_low := {"r_upper": [-0.4, 0.25, 0.88], "r_fore": [-0.1, 0.75, 0.65]}
	var l_high := {"l_upper": [0.22, 0.92, 0.33], "l_fore": [0.05, 0.98, 0.2]}
	var l_low := {"l_upper": [0.4, 0.25, 0.88], "l_fore": [0.1, 0.75, 0.65]}
	var knee_l := {"foot_l": [0.02, 0.42, 0.16], "foot_r": [-0.02, 0.04, 0.2]}
	var knee_r := {"foot_l": [0.02, 0.04, 0.12], "foot_r": [-0.02, 0.42, 0.26]}
	var hold := _merge(wall, _merge(_merge(r_high, l_low), knee_l))
	var specs := []
	specs.append({"name": "Climb_Idle", "loop": true, "keys": [
		_k(0.0, "smooth", hold),
		_k(1.2, "smooth", hold, {"hips": [0, -0.1, 0.1], "chest": [6, 0, 0]}),
		_k(2.4, "smooth", hold),
	]})
	var a := _merge(wall, _merge(_merge(r_high, l_low), _merge(knee_l, {"hips": [0, -0.12, 0.1]})))
	var b := _merge(wall, _merge(_merge(l_high, r_low), _merge(knee_r, {"hips": [0, -0.12, 0.1]})))
	specs.append({"name": "Climb_Up", "loop": true, "keys": [
		_k(0.0, "smooth", a),
		_k(0.25, "out", a, {"hips": [0, 0.0, 0.12]}),
		_k(0.5, "smooth", b),
		_k(0.75, "out", b, {"hips": [0, 0.0, 0.12]}),
		_k(1.0, "smooth", a),
	]})
	var reach_r := _merge(wall, {"r_upper": [-0.8, 0.45, 0.4], "r_fore": [-0.6, 0.7, 0.4], "l_upper": [0.2, 0.75, 0.6], "l_fore": [0.0, 0.95, 0.3],
		"foot_r": [-0.2, 0.25, 0.2], "foot_l": [0.02, 0.05, 0.12], "hips": [-0.06, -0.1, 0.1], "head": [-16, -25, 0]})
	var gather := _merge(wall, {"r_upper": [-0.35, 0.8, 0.5], "r_fore": [-0.1, 0.95, 0.3], "l_upper": [0.45, 0.6, 0.65], "l_fore": [0.25, 0.9, 0.35],
		"foot_r": [-0.02, 0.05, 0.2], "foot_l": [-0.12, 0.3, 0.14], "hips": [-0.1, -0.08, 0.1]})
	specs.append({"name": "Climb_Side", "loop": true, "keys": [
		_k(0.0, "smooth", gather), _k(0.45, "smooth", reach_r), _k(0.9, "smooth", gather)]})
	var hang := _merge(wall, {"r_upper": [-0.15, 0.98, 0.12], "r_fore": [-0.08, 0.99, 0.08], "l_upper": [0.15, 0.98, 0.12], "l_fore": [0.08, 0.99, 0.08],
		"hips": [0, -0.2, 0.06], "head": [-10, 0, 0], "foot_l": [0.02, 0.1, 0.1], "foot_r": [-0.02, 0.18, 0.15]})
	var press := _merge(wall, {"r_upper": [-0.35, -0.2, 0.9], "r_fore": [-0.1, -0.9, 0.4], "l_upper": [0.35, -0.2, 0.9], "l_fore": [0.1, -0.9, 0.4],
		"hips": [0, 0.35, 0.3], "spine": [24, 0, 0], "chest": [10, 0, 0], "head": [4, 0, 0], "foot_l": [0.02, 0.55, 0.35], "foot_r": [-0.02, 0.1, 0.1]})
	specs.append({"name": "Climb_PullUp", "keys": [
		_k(0.0, "smooth", hang),
		_k(0.3, "out", press, {"hips": [0, 0.15, 0.2]}),
		_k(0.55, "smooth", press),
		_k(0.85, "smooth", st),
	]})
	return specs


# ---------- Getting on and off a horse (Player.begin_mount / begin_dismount) ----------
# The rider stands at the horse's left side facing the way the horse faces, so
# the horse's centre is at -X (his right), `side` metres away. Mount ends in
# exactly the Ride pose moved by (-side, lift, 0), where lift is the height the
# game raises the body while riding (saddle_height - rider_hips in
# data/horses.json), so the switch to Ride doesn't jump. Dismount starts there.
# The _R versions are mirrored, for getting on and off on the right side.

const MOUNT_SIDE := 0.75
const MOUNT_LIFT := 1.03

func _ride_pose() -> Dictionary:
	return _merge(_stand(), {"hips": [0, -0.30, -0.04], "hips_rot": [6, 0, 0], "spine": [4, 0, 0], "chest": [2, 0, 0], "head": [-6, 0, 0],
		"r_upper": [-0.12, -0.88, 0.45], "r_fore": [0.2, -0.55, 0.81], "l_upper": [0.12, -0.88, 0.45], "l_fore": [-0.2, -0.55, 0.81],
		"foot_l": [0.3, -0.09, 0.06], "foot_r": [-0.3, -0.09, 0.06]})


func _in_saddle() -> Dictionary:
	var r := _ride_pose()
	for k in ["hips", "foot_l", "foot_r"]:
		r[k] = [r[k][0] - MOUNT_SIDE, r[k][1] + MOUNT_LIFT, r[k][2]]
	return r


func _mount_specs() -> Array:
	var st := _stand()
	var seat := _in_saddle()
	# Left foot in the stirrup, both hands on the saddle, eyes on the seat.
	var stirrup := _merge(st, {"hips": [-0.05, -0.1, 0.0], "spine": [8, 0, 0], "head": [-12, -18, 0],
		"l_upper": [-0.55, 0.55, 0.4], "l_fore": [-0.5, 0.75, 0.35], "r_upper": [-0.6, 0.45, -0.25], "r_fore": [-0.55, 0.75, -0.15],
		"foot_l": [-0.18, 0.55, 0.05]})
	# Spring up off the right foot, arms pressing down on the saddle.
	var spring := _merge(stirrup, {"hips": [-0.3, 0.5, 0.0], "spine": [14, 0, 0], "chest": [6, 0, 0], "head": [-6, -10, 0],
		"l_upper": [-0.55, -0.3, 0.35], "l_fore": [-0.45, -0.75, 0.25], "r_upper": [-0.55, -0.35, -0.2], "r_fore": [-0.45, -0.8, -0.1],
		"foot_l": [-0.2, 0.55, 0.05], "foot_r": [-0.05, 0.3, -0.2]})
	# Right leg swung high over the horse's back, behind the saddle.
	var over := _merge(spring, {"hips": [-0.55, 0.82, 0.0], "hips_rot": [8, 0, -12], "spine": [18, 0, 0], "chest": [6, 0, 0],
		"foot_l": [-0.3, 0.6, 0.05], "foot_r": [-1.1, 1.3, -0.35]})
	var specs := []
	specs.append({"name": "Mount", "keys": [
		_k(0.0, "smooth", st),
		_k(0.35, "smooth", stirrup),
		_k(0.7, "out", spring),
		_k(1.0, "smooth", over),
		_k(1.35, "in", seat),
	]})
	# Off: lean forward, right leg back over the rump, down beside the horse,
	# left foot out of the stirrup last.
	var lean := _merge(seat, {"spine": [16, 0, 0], "chest": [6, 0, 0], "head": [-8, -10, 0],
		"l_upper": [-0.55, -0.3, 0.35], "l_fore": [-0.45, -0.75, 0.25], "r_upper": [-0.55, -0.35, -0.2], "r_fore": [-0.45, -0.8, -0.1]})
	var swing := _merge(over, {"foot_r": [-1.05, 1.35, -0.4]})
	var hang := _merge(spring, {"hips": [-0.25, 0.4, 0.0], "foot_r": [-0.05, 0.12, -0.05]})
	var down := _merge(st, {"hips": [0, -0.14, 0.0], "spine": [8, 0, 0], "head": [-8, -12, 0],
		"l_upper": [-0.5, 0.35, 0.4], "l_fore": [-0.45, 0.6, 0.35], "foot_l": [-0.08, 0.35, 0.03]})
	specs.append({"name": "Dismount", "keys": [
		_k(0.0, "smooth", seat),
		_k(0.3, "smooth", lean),
		_k(0.65, "smooth", swing),
		_k(0.95, "in", hang),
		_k(1.15, "out", down),
		_k(1.45, "smooth", st),
	]})
	var mirrored := []
	for sp in specs:
		var keys := []
		for k in sp.keys:
			keys.append({"t": k.t, "ease": k.ease, "pose": _mirror(k.pose)})
		mirrored.append({"name": sp.name + "_R", "keys": keys})
	specs.append_array(mirrored)
	return specs


## Left/right mirror of a pose (character space: +X is his left).
## Crow-men: bent forward from the hips, heads that jerk from one thing to the next, arms held like folded wings. And what the
## people of the Eastern Isles do: sweep, bow, sit on their heels, set a lantern down.
func _east_specs() -> Array:
	var specs := []
	var st := _stand()
	# Perfect Counter: turned side on, the blade back out of sight, and nothing moves until it does.
	var g := _guard()
	var still := {"hips": [0, -0.16, -0.08], "hips_rot": [4, -38, 0], "spine": [10, -10, 0], "chest": [4, -8, 0], "neck": [0, 14, 0], "head": [-8, 34, 0],
		"r_upper": [-0.05, -0.80, 0.55], "r_fore": [0.86, -0.22, 0.32], "blade": [0.22, -0.18, -0.95], "l_upper": [0.34, -0.90, 0.05], "l_fore": [-0.30, -0.48, 0.80],
		"foot_l": [0.05, 0, 0.28], "foot_r": [-0.10, 0, -0.34]}
	specs.append({"name": "Counter_Stance", "keys": [_k(0.0, "smooth", g), _k(0.10, "out", g, still), _k(0.64, "smooth", g, _merge(still, {"hips": [0, -0.18, -0.09]})), _k(0.95, "smooth", g)]})
	var crow := _merge(st, {"hips": [0, -0.20, -0.06], "hips_rot": [20, 0, 0], "spine": [16, 0, 0], "chest": [10, 0, 0], "neck": [-14, 0, 0], "head": [-30, 0, 0],
		"l_upper": [0.52, -0.72, -0.10], "l_fore": [0.10, -0.42, 0.90], "r_upper": [-0.52, -0.72, -0.10], "r_fore": [-0.10, -0.42, 0.90],
		"blade": [0.0, -0.6, 0.8], "foot_l": [0.07, 0, 0.13], "foot_r": [-0.07, 0, -0.16]})
	var peer := _merge(crow, {"head": [-26, 34, 10], "chest": [10, 6, 0]})
	var peer2 := _merge(crow, {"head": [-34, -30, -14], "chest": [10, -5, 0], "hips": [0, -0.23, -0.05]})
	specs.append({"name": "Crow_Idle", "loop": true, "keys": [_k(0.0, "smooth", crow), _k(0.55, "smooth", crow), _k(0.64, "out", peer), _k(1.35, "smooth", peer), _k(1.43, "out", peer, {"head": [-20, 38, 22]}), _k(1.95, "smooth", peer, {"head": [-20, 38, 22]}),
		_k(2.05, "out", peer2), _k(2.85, "smooth", peer2), _k(2.96, "out", crow), _k(3.6, "smooth", crow)]})
	# On its heels with its arms round it, as a crow sits on a post.
	var perch := _merge(crow, {"hips": [0, -0.56, -0.20], "hips_rot": [26, 0, 0], "spine": [18, 0, 0], "chest": [10, 0, 0], "neck": [-14, 0, 0], "head": [-38, 0, 0],
		"l_upper": [0.42, -0.55, 0.72], "l_fore": [-0.45, -0.70, 0.40], "r_upper": [-0.42, -0.55, 0.72], "r_fore": [0.45, -0.70, 0.40], "foot_l": [0.10, 0, 0.06], "foot_r": [-0.10, 0, 0.04]})
	specs.append({"name": "Crow_Perch", "loop": true, "keys": [_k(0.0, "smooth", perch), _k(0.9, "smooth", perch), _k(0.98, "out", perch, {"head": [-34, 40, 8]}), _k(2.1, "smooth", perch, {"head": [-34, 40, 8]}),
		_k(2.18, "out", perch, {"head": [-40, -36, -16]}), _k(3.3, "smooth", perch, {"head": [-40, -36, -16]}), _k(3.4, "out", perch), _k(4.2, "smooth", perch)]})
	# Up, wings wide, beak at the sky.
	var wide := _merge(crow, {"hips": [0, -0.06, 0.02], "hips_rot": [-4, 0, 0], "spine": [-10, 0, 0], "chest": [-12, 0, 0], "neck": [6, 0, 0], "head": [-22, 0, 0],
		"l_upper": [0.90, 0.42, -0.10], "l_fore": [0.80, 0.55, 0.20], "r_upper": [-0.90, 0.42, -0.10], "r_fore": [-0.80, 0.55, 0.20], "blade": [-0.7, 0.3, 0.6]})
	specs.append({"name": "Crow_Caw", "keys": [_k(0.0, "smooth", crow), _k(0.18, "smooth", crow, {"hips": [0, -0.32, -0.06], "head": [-10, 0, 0]}), _k(0.46, "out", wide), _k(0.70, "smooth", wide, {"head": [-34, 0, 0], "chest": [-16, 0, 0]}),
		_k(0.92, "smooth", wide), _k(1.12, "smooth", wide, {"head": [-34, 0, 0]}), _k(1.55, "smooth", crow)]})
	# Three claws down across you, from over the shoulder; the other hand follows.
	var up := _merge(crow, {"hips": [0, -0.22, -0.10], "hips_rot": [8, -34, 0], "spine": [2, -14, 0], "chest": [-4, -14, 0], "head": [-24, 46, 0], "r_upper": [-0.72, 0.62, -0.30], "r_fore": [-0.10, 0.92, 0.36], "blade": [0.0, 0.8, 0.6],
		"l_upper": [0.48, -0.55, 0.62], "l_fore": [-0.2, -0.05, 0.98]})
	var down := _merge(crow, {"hips": [0, -0.28, 0.20], "hips_rot": [30, 34, 0], "spine": [16, 16, 0], "chest": [10, 12, 0], "head": [-34, -44, 0], "r_upper": [0.30, -0.42, 0.86], "r_fore": [0.72, -0.62, 0.32], "blade": [0.6, -0.8, 0.1],
		"l_upper": [0.70, -0.30, -0.62], "l_fore": [0.55, 0.15, -0.80], "foot_r": [-0.05, 0, 0.42], "foot_l": [0.07, 0, -0.10]})
	var rake := [_k(0.0, "smooth", crow), _k(0.30, "out", up), _k(0.40, "smooth", up, {"hips": [0, -0.25, -0.11]}), _k(0.53, "in", down), _k(0.66, "smooth", down, {"hips": [0, -0.30, 0.22]}), _k(1.02, "smooth", crow)]
	specs.append({"name": "Crow_Rake_R", "keys": rake})
	specs.append({"name": "Crow_Rake_L", "keys": rake.map(func(k: Dictionary) -> Dictionary: return {"t": k.t, "ease": k.ease, "pose": _mirror(k.pose)})})
	# Down out of the air with both feet and both hands.
	var air := _merge(wide, {"hips": [0, 0.10, 0.0], "hips_rot": [14, 0, 0], "spine": [6, 0, 0], "chest": [2, 0, 0], "head": [-32, 0, 0], "foot_l": [0.05, 0.42, 0.10], "foot_r": [-0.05, 0.46, -0.05],
		"l_upper": [0.92, 0.36, -0.20], "r_upper": [-0.92, 0.36, -0.20]})
	var land := _merge(crow, {"hips": [0, -0.46, 0.14], "hips_rot": [38, 0, 0], "spine": [18, 0, 0], "chest": [10, 0, 0], "head": [-46, 0, 0], "l_upper": [0.20, -0.62, 0.76], "l_fore": [-0.10, -0.86, 0.50], "r_upper": [-0.20, -0.62, 0.76], "r_fore": [0.10, -0.86, 0.50],
		"blade": [0.0, -0.9, 0.4], "foot_l": [0.08, 0, 0.32], "foot_r": [-0.08, 0, 0.10]})
	specs.append({"name": "Crow_Swoop", "keys": [_k(0.0, "smooth", crow), _k(0.32, "out", crow, {"hips": [0, -0.44, -0.10], "hips_rot": [30, 0, 0], "l_upper": [0.62, -0.30, -0.72], "l_fore": [0.40, 0.10, -0.90], "r_upper": [-0.62, -0.30, -0.72], "r_fore": [-0.40, 0.10, -0.90]}),
		_k(0.56, "out", air), _k(0.80, "smooth", air, {"hips": [0, 0.12, 0.04], "hips_rot": [24, 0, 0]}), _k(0.94, "in", land), _k(1.30, "smooth", land), _k(1.75, "smooth", crow)]})
	specs.append({"name": "Crow_Hop", "keys": [_k(0.0, "smooth", crow), _k(0.12, "smooth", crow, {"hips": [0, -0.36, -0.04]}), _k(0.28, "out", air, {"hips_rot": [2, 0, 0], "hips": [0, 0.04, -0.06]}), _k(0.44, "smooth", air, {"hips_rot": [6, 0, 0], "hips": [0, 0.0, -0.06]}),
		_k(0.58, "in", crow, {"hips": [0, -0.36, -0.02]}), _k(0.82, "smooth", crow)]})
	# A broom, held in both hands; it goes to and fro and hardly gets on.
	var broom := _merge(st, {"hips": [0, -0.05, -0.02], "hips_rot": [7, 6, 0], "spine": [10, 4, 0], "chest": [6, 4, 0], "neck": [4, 0, 0], "head": [14, 4, 0], "r_upper": [-0.34, -0.80, 0.50], "r_fore": [0.46, 0.10, 0.88], "blade": [0.10, -0.86, 0.50],
		"l_upper": [0.30, -0.94, 0.14], "l_fore": [-0.42, -0.42, 0.80], "foot_l": [0.02, 0, 0.16], "foot_r": [-0.02, 0, -0.10]})
	specs.append({"name": "Sweep", "loop": true, "keys": [_k(0.0, "smooth", broom), _k(0.75, "smooth", broom, {"hips_rot": [8, -10, 0], "spine": [10, -8, 0], "chest": [6, -6, 0], "head": [14, 14, 0], "blade": [-0.42, -0.80, 0.42], "r_fore": [0.26, 0.06, 0.96], "l_fore": [-0.62, -0.42, 0.66]}),
		_k(1.05, "smooth", broom, {"hips_rot": [8, -10, 0], "spine": [10, -8, 0], "chest": [6, -6, 0], "head": [14, 14, 0], "blade": [-0.42, -0.72, 0.52], "r_fore": [0.26, 0.10, 0.96], "l_fore": [-0.62, -0.38, 0.68]}),
		_k(1.8, "smooth", broom, {"hips_rot": [7, 14, 0], "spine": [10, 9, 0], "chest": [6, 6, 0], "blade": [0.36, -0.82, 0.44]}), _k(2.2, "smooth", broom)]})
	# A bow: from the hips, the back straight, the eyes down.
	var folded := _merge(st, {"r_upper": [-0.16, -0.95, 0.26], "r_fore": [0.34, -0.72, 0.60], "l_upper": [0.16, -0.95, 0.26], "l_fore": [-0.34, -0.72, 0.60], "head": [2, 0, 0]})
	specs.append({"name": "Bow", "keys": [_k(0.0, "smooth", st), _k(0.35, "smooth", folded), _k(0.95, "smooth", folded, {"hips": [0, -0.02, -0.12], "hips_rot": [38, 0, 0], "spine": [10, 0, 0], "neck": [6, 0, 0], "head": [6, 0, 0], "r_upper": [-0.16, -0.90, 0.40], "l_upper": [0.16, -0.90, 0.40]}),
		_k(1.55, "smooth", folded, {"hips": [0, -0.02, -0.12], "hips_rot": [38, 0, 0], "spine": [10, 0, 0], "neck": [6, 0, 0], "head": [6, 0, 0], "r_upper": [-0.16, -0.90, 0.40], "l_upper": [0.16, -0.90, 0.40]}), _k(2.2, "smooth", folded), _k(2.6, "smooth", st)]})
	return specs


func _mirror(p: Dictionary) -> Dictionary:
	var m := {}
	for k: String in p:
		var v: Array = p[k]
		var key := k
		if k.begins_with("l_"):
			key = "r_" + k.substr(2)
		elif k.begins_with("r_"):
			key = "l_" + k.substr(2)
		elif k == "foot_l":
			key = "foot_r"
		elif k == "foot_r":
			key = "foot_l"
		if k in ["hips_rot", "spine", "chest", "upper", "neck", "head"]:
			m[key] = [v[0], -v[1], -v[2]]   # degrees: yaw and roll flip
		else:
			m[key] = [-v[0], v[1], v[2]]    # positions and directions: x flips
	return m
