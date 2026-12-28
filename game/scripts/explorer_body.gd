class_name ExplorerBody
extends Node3D
## Realistic person: Quaternius CC0 base body dressed by painting clothes onto
## body regions (smoothed and slightly inflated), plus accessories attached to
## bones. Used for the explorer and, with a different `outfit`, every villager.
## Plays retargeted UAL animations.

const MODELS := {
	"male": "res://assets/character/Superhero_Male_FullBody.gltf",
	"female": "res://assets/character/Superhero_Female_FullBody.gltf",
}
const ANIM_DIR := "res://assets/character/anims/"
const ANIMS := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump_Start", "Jump", "Jump_Land", "Swim_Idle", "Swim_Fwd",
	"Sword_Slash1", "Sword_Slash2", "Sword_Slash3", "Sword_Idle", "Sword_Block", "Hit_Chest", "Death01", "Idle_Talking",
	"PickUp_Table", "Interact", "Roll", "Sitting_Idle", "Crouch_Idle", "Dance", "Ride",
	"Whistle", "Pistol_Aim", "Pistol_Shoot", "Pistol_Reload", "Pistol_Idle", "Pray", "Kneel_Pray",
	"Fight_Idle", "Punch_Jab", "Punch_Cross", "Punch_Hook", "Punch_Uppercut", "Kick_Front", "Kick_Round", "Fight_Block", "Fight_Slip",
	"Hit_Head", "Knockdown", "Get_Up", "Cheer", "Taunt", "Sit_Rest", "Sit_Bed", "Lie_Rest", "Sit_Throne", "Sit_Neck", "Sit_Give",
	"Bow_Aim", "Bow_Shoot", "Fish_Wait", "Fish_Cast", "Fish_Reel", "Row", "Arm_Wrestle", "Drink",
	"Sword_Slash4", "Sword_Thrust", "Sword_Lunge", "Sword_Heavy", "Sword_Break", "Sword_Spin", "Sword_Backstep", "Sword_Finisher",
	"Slide", "Swim_Crawl", "Spill", "Wave", "Kiss", "Climb_Idle", "Climb_Up", "Climb_Side", "Climb_PullUp",
	"Mount", "Dismount", "Mount_R", "Dismount_R",
	"Shield_Bash", "Earthsplitter", "Flash_Cut", "Rising_Fist", "Ground_Punch", "Bow_Draw", "Pull_Free", "Vigil", "Reeling",
	"Oath_Guard", "Oath_Bind", "Oath_Edict", "Mend", "Reach_Out", "Yield", "Command", "Fist_Raise", "Read_Roll", "Hands_Behind", "Arms_Folded", "Staff_Idle", "Falcon_Fist", "Vigil_End", "Vigil_Rest", "Yield_Up", "Sit_Steps", "Sit_Steps_Up", "Stand_Hip", "Stand_Clasp", "Stand_Kimono",
	"Crow_Idle", "Crow_Perch", "Crow_Caw", "Crow_Rake_R", "Crow_Rake_L", "Crow_Swoop", "Crow_Hop", "Sweep", "Bow", "Counter_Stance"]
## Animations that play once and then hand control back to locomotion.
const ONE_SHOTS := ["Climb_PullUp", "Jump_Start", "Jump", "Jump_Land", "Sword_Slash1", "Sword_Slash2", "Sword_Slash3", "Hit_Chest", "Death01", "PickUp_Table", "Roll",
	"Whistle", "Pistol_Shoot", "Pistol_Reload",
	"Punch_Jab", "Punch_Cross", "Punch_Hook", "Punch_Uppercut", "Kick_Front", "Kick_Round", "Fight_Slip", "Hit_Head", "Knockdown", "Get_Up", "Cheer", "Taunt",
	"Bow_Shoot", "Fish_Cast", "Drink",
	"Sword_Slash4", "Sword_Thrust", "Sword_Lunge", "Sword_Heavy", "Sword_Break", "Sword_Spin", "Sword_Backstep", "Sword_Finisher", "Spill",
	"Mount", "Dismount", "Mount_R", "Dismount_R",
	"Shield_Bash", "Earthsplitter", "Flash_Cut", "Rising_Fist", "Ground_Punch", "Pull_Free",
	"Oath_Guard", "Oath_Bind", "Oath_Edict", "Mend", "Reach_Out", "Command", "Fist_Raise", "Vigil_End"]
## The explorer's look; villagers pass their own outfit before being added.
## kit: "ranger" or "peasant" (Quaternius modular outfits); hair: a style from
## HAIR_FILES; skin: index into SKIN_TONES. Colours tint the clothes (see
## shaders/spatial_char_kit.gdshader).
const EXPLORER := {
	"model": "male", "kit": "ranger", "hair_style": "parted", "skin": 1, "face": 2,
	"jacket": Color(0.30, 0.32, 0.19), "pants": Color(0.17, 0.16, 0.12),
	"boots": Color(0.27, 0.17, 0.10), "hair": Color(0.07, 0.05, 0.035),
	"accessories": ["explorer", "sword"], "photo_face": "hero",
}
## The hero's second outfit: an original long white open coat over a dark
## shirt, relaxed dark trousers, a wide sash and high boots with silver trim.
const WHITE_COAT := {
	"model": "male", "kit": "coat", "hair_style": "long", "skin": 1, "face": 2,
	"jacket": Color(0.86, 0.86, 0.84), "shirt": Color(0.07, 0.07, 0.08), "pants": Color(0.09, 0.09, 0.1),
	"boots": Color(0.08, 0.07, 0.07), "sash": Color(0.16, 0.16, 0.18), "trim": Color(0.78, 0.8, 0.84),
	"hair": Color(0.2, 0.15, 0.1), "accessories": ["explorer", "sword"],
}

## Won in the Pit: a crimson wrap-jacket, black sash and trousers, gold trim.
const PIT_FIGHTER := {
	"model": "male", "kit": "coat", "hair_style": "parted", "skin": 1, "face": 2,
	"jacket": Color(0.6, 0.08, 0.06), "shirt": Color(0.07, 0.07, 0.08), "pants": Color(0.06, 0.06, 0.07),
	"boots": Color(0.07, 0.06, 0.06), "sash": Color(0.05, 0.05, 0.06), "trim": Color(0.85, 0.65, 0.25),
	"hair": Color(0.07, 0.05, 0.035), "accessories": ["explorer", "sword"],
}

## The explorer's outfits by item id (see GameState.OUTFITS; others must be owned).
const HERO_OUTFITS := {"field_clothes": EXPLORER, "white_coat": WHITE_COAT, "pit_fighter_garb": PIT_FIGHTER}

## Clothes: Quaternius Modular Character Outfits - Fantasy (CC0), skinned to
## the same skeleton as the animations. Heads, eyes, hair and brows: Quaternius
## Universal Base Characters (CC0). See assets/character/ASSETS.md.
const KIT_DIR := "res://assets/character/kit/"
const OUTFIT_FILES := {
	"male": {"peasant": "outfits/Male_Peasant.gltf", "ranger": "outfits/Male_Ranger.gltf"},
	"female": {"peasant": "outfits/Female_Peasant.gltf", "ranger": "outfits/Female_Ranger.gltf"},
}
const HAIR_FILES := {
	"parted": "hair/Hair_SimpleParted.gltf", "long": "hair/Hair_Long.gltf", "buzzed": "hair/Hair_Buzzed.gltf",
	"buzzed_f": "hair/Hair_BuzzedFemale.gltf", "buns": "hair/Hair_Buns.gltf", "beard": "hair/Hair_Beard.gltf",
	"brows": "hair/Eyebrows_Regular.gltf", "brows_f": "hair/Eyebrows_Female.gltf",
}
## Skin tones (multiplied onto the painted skin), light to dark.
const SKIN_TONES := [Color(1.0, 0.97, 0.95), Color(0.93, 0.85, 0.78), Color(0.82, 0.68, 0.56),
	Color(0.66, 0.5, 0.39), Color(0.5, 0.36, 0.27), Color(0.38, 0.27, 0.2)]
## Head coverings that would clip through long or full hair.
const HATS := ["helmet", "hat", "cap", "chef_hat", "coif", "headscarf", "hood", "turban", "safa", "veil", "headwrap", "headwrap_white"]
## Mesh parts per kit, by the part's name suffix, and which outfit colour dyes them.
const PART_COLOUR := {"Body": "jacket", "Arms": "jacket", "Legs": "pants", "Feet": "boots", "Boots": "boots", "Hood": "hood_color"}
## Shared head meshes (cut from the full base body once per model) and materials.
static var _parts_cache := {}
static var _head_cache := {}
static var _mat_cache := {}

var anim: AnimationPlayer
var skeleton: Skeleton3D
var current := ""
var outfit: Dictionary = EXPLORER
var sword_hand: Node3D
var sword_hip: Node3D
## The shotgun in the hands and slung on the back (explorer only).
var gun_hand: Node3D
var gun_hip: Node3D
## Leans the chest up or down to follow the aim (radians, + = up).
var aim_pitch := 0.0
var _aim_mod: AimLean
## Whom or what they keep their eyes on, head and all (null: you, when you are near; see FaceLife).
var watching: Node3D
## They are talking with you: they don't look away.
var heeding := false
## How far the head is turned from where the movement holds it (degrees to its own left, and up). FaceLife turns it.
var head_turn := Vector2.ZERO:
	set(v):
		head_turn = v
		if _head_mod:
			_head_mod.active = v.length_squared() > 0.01
var _head_mod: HeadTurn
var _grip_ik: ForeGripIK
## Foot planting on uneven ground (FootPlant): the owner switches it on while
## standing or walking on the ground, and says what to ignore in the raycasts.
var foot_plant := false
## An animation whose arms are held while the legs do something else (a raised guard or a
## drawn bow on the move): its name ("" for none) and the moment of it.
var upper_pose := ""
## The same while there is nothing else to do with the hands: how somebody carries a spear.
var carry_pose := ""
var upper_time := 0.0
var plant_exclude: Array[RID] = []
var _plant: FootPlant
var _grip: Grip
var blade_mat: StandardMaterial3D
var _busy_left := 0.0   # seconds of game time until a one-shot animation ends
## Everything the current outfit added (swapped out by set_outfit).
var _outfit_nodes: Array[Node] = []
var _model: Node3D
## What _build_outfit picked: {kit, face, skin, hair, beard} (tests and debugging).
var look := {}
var _tone: Color = SKIN_TONES[1]


## Set before adding to the tree: start as light data, with no skeleton, clothes
## or animation (far townsfolk, simulation LOD). wake() builds the person.
var start_asleep := false
var _wanted := "Idle"      # the looped animation asked for while asleep


func _ready() -> void:
	if start_asleep:
		set_process(false)
		return
	_assemble()


## True while there is no body to draw or animate: play() and the rest are
## remembered or ignored, so the owner's logic can run on without checking.
func is_asleep() -> bool:
	return _model == null


## Builds the person again from the outfit (about a millisecond or two each).
func wake() -> void:
	if _model:
		return
	set_process(true)
	_assemble()
	if _wanted != "Idle":
		play(_wanted, 0.0)


## Frees skeleton, clothes, animation and anything in the hands (about 0.2 MB
## and 25 nodes a person on phones); the outfit is kept, so wake() brings the
## same person back.
func sleep() -> void:
	if _model == null:
		return
	_wanted = current if current != "" and not current in ONE_SHOTS else "Idle"
	_busy_left = 0.0
	current = ""
	for c in get_children():
		c.queue_free()
	_model = null
	skeleton = null
	anim = null
	face = null
	_outfit_nodes.clear()
	sword_hand = null
	sword_hip = null
	gun_hand = null
	gun_hip = null
	held = null
	held_kind = ""
	blade_mat = null
	_aim_mod = null
	_grip_ik = null
	_plant = null
	_grip = null
	set_process(false)


func _assemble() -> void:
	var g: String = outfit.get("model", "male")
	# Any kit file gives the skeleton: every outfit shares the same rest pose.
	_model = load(KIT_DIR + OUTFIT_FILES[g]["peasant"]).instantiate()
	add_child(_model)
	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	for mi in skeleton.find_children("*", "MeshInstance3D", false, false):
		mi.free()
	_build_outfit()
	# (a child has a larger head for its body than the grown people whose bones it stands on)
	if outfit.has("big_head"):
		skeleton.set_bone_pose_scale(skeleton.find_bone("Head"), Vector3.ONE * float(outfit.big_head))
	if "sword" in outfit.get("accessories", []):
		_add_sword()
	if str(outfit.get("gun", "")) != "":
		_add_rifle()
	var model := _model
	anim = AnimationPlayer.new()
	add_child(anim)
	anim.root_node = anim.get_path_to(model)
	anim.add_animation_library("", _shared_library())
	play("Idle")
	if _mark_on:
		set_mark(true)
	if gold_hand:
		set_gold_hand(true)
	_plant = FootPlant.new()
	skeleton.add_child(_plant)
	_plant.body = self
	var upper := UpperPose.new()
	upper.body = self
	skeleton.add_child(upper)
	_grip = Grip.new()
	skeleton.add_child(_grip)
	_head_mod = HeadTurn.new()
	_head_mod.body = self
	_head_mod.active = false
	skeleton.add_child(_head_mod)


static var _library: AnimationLibrary
## Clips that come from a file of another name. (The kit's own Idle is a fighter's: knees bent, fists up. People at
## peace stand like people: tools/bake_anims.gd makes that.)
const CLIP_FILES := {"Idle": "Stand_Easy", "Walk": "Walk_Easy", "Jog_Fwd": "Jog_Easy", "Sprint": "Sprint_Easy", "Dance": "Dance_Easy"}


## One animation library for every person: a private copy each cost ~12 MB
## per character (~660 MB for the 53 townsfolk) and got phones killed for memory.
## Nothing edits these clips at runtime, so sharing them is safe.
static func _shared_library() -> AnimationLibrary:
	if _library == null:
		_library = AnimationLibrary.new()
		for n in ANIMS:
			var path: String = ANIM_DIR + String(CLIP_FILES.get(n, n)) + ".res"
			if ResourceLoader.exists(path):
				var a: Animation = load(path).duplicate()
				a.loop_mode = Animation.LOOP_NONE if n in ONE_SHOTS else Animation.LOOP_LINEAR
				_library.add_animation(n, a)
	return _library


## Holds one of the face's shapes (pictures; see FaceLife).
func set_face(shape: String, amount: float) -> void:
	if face:
		face.pose(shape, amount)


## The mouth moves for as long as it takes to say this.
func speak(text: String) -> void:
	if face:
		face.speak(text)


func hush() -> void:
	if face:
		face.hush()


## Loops or continues a locomotion animation. Ignored while a one-shot plays.
func play(name: String, blend := 0.2, speed := 1.0) -> void:
	if anim == null:
		_wanted = name
		return
	if busy():
		return
	anim.speed_scale = speed
	if name == current or not anim.has_animation(name):
		return
	current = name
	if name == "Idle":
		_stand(blend)
	else:
		anim.play(name, blend)
	if face:
		face.doing(name)


## Everybody has a way of standing of their own, and nobody is in step with the next.
func _stand(blend: float) -> void:
	var way: String = look.get("stance", "")
	if way == "" or not anim.has_animation(way):
		way = "Idle"
	anim.play(way, blend)
	anim.seek(fposmod(float(get_instance_id() % 997) * 0.37 + Time.get_ticks_msec() * 0.001, anim.current_animation_length))


## Plays an action (attack, hit, death, pick up) once; locomotion waits for it.
func play_once(name: String, blend := 0.1, speed := 1.0) -> float:
	if anim == null or not anim.has_animation(name):
		return 0.0
	anim.speed_scale = speed
	current = name
	anim.play(name, blend)
	anim.seek(0.0, true)
	if face:
		face.doing(name)
	var length := anim.get_animation(name).length / speed
	_busy_left = length
	return length


## True while a one-shot action is still playing.
func busy() -> bool:
	return _busy_left > 0.0


func _process(delta: float) -> void:
	if _busy_left > 0.0:
		_busy_left -= delta
	_process_held()


## Ends a one-shot early (used when respawning).
func cancel_action() -> void:
	_busy_left = 0.0
	current = ""


## World-space line along the drawn blade, from just above the guard to the tip.
func blade_segment(limb := "") -> Array:
	if sword_hand == null:
		return [global_position, global_position]
	if limb != "" and skeleton:
		return _limb_segment(limb)
	var x := sword_hand.global_transform
	var b: Array = WeaponModels.info(sword_model).blade
	return [x * Vector3(0, b[0], 0), x * Vector3(0, b[1], 0)]


## The second blade of a pair, while it is in hand ([] otherwise).
func off_blade_segment() -> Array:
	if off_hand == null or WeaponModels.info(sword_model).off != "twin" or not off_hand.visible:
		return []
	var x := off_hand.global_transform
	var b: Array = WeaponModels.info(sword_model).blade
	return [x * Vector3(0, b[0], 0), x * Vector3(0, b[1], 0)]


const LIMB_FROM := {"LeftHand": "LeftLowerArm", "RightHand": "RightLowerArm", "LeftFoot": "LeftLowerLeg", "RightFoot": "RightLowerLeg"}


## A punch or a kick: from the middle of the forearm (or shin) to just past the fist (or foot).
func _limb_segment(name: String) -> Array:
	var tip := skeleton.find_bone(name)
	var root_i := skeleton.find_bone(LIMB_FROM.get(name, name))
	if tip < 0 or root_i < 0:
		return [global_position, global_position]
	var a: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(root_i).origin
	var b: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(tip).origin
	return [a.lerp(b, 0.5), b + (b - a).normalized() * 0.16]


## Makes both copies of the blade glow (quest reward). On a modelled sword
## only the inlay and the stones light up ("Accent", "Gem"), never the steel.
func set_blade_glow(c: Color) -> void:
	_glow = c
	for m in _glow_mats():
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.6 if m == blade_mat else 0.9


func clear_blade_glow() -> void:
	_glow = Color(0, 0, 0, 0)
	for m in _glow_mats():
		m.emission_enabled = false


var _glow := Color(0, 0, 0, 0)

func _glow_mats() -> Array:
	var out := []
	if blade_mat:
		out.append(blade_mat)
	if sword_hand:
		for mi: MeshInstance3D in sword_hand.find_children("*", "MeshInstance3D", true, false):
			for k in mi.get_surface_override_material_count():
				var m := mi.get_active_material(k) as StandardMaterial3D
				if m and m.resource_name in ["Accent", "Gem"] and not m in out:
					out.append(m)
	return out


## Shows the sword in the hand (fighting) or in its scabbard (exploring).
## The prop in hand: "" (none), "rod" (fishing rod, right hand; its "Tip"
## node is where the line leaves), "bow" (left hand, held upright), "mug"
## (right hand). Holding something puts a drawn sword away.
var held: Node3D
var held_kind := ""

func hold(kind: String) -> void:
	if kind == held_kind or _model == null:
		return
	if held:
		held.get_parent().queue_free()
		held = null
	held_kind = kind
	if kind == "":
		return
	set_sword_drawn(false)
	var wood := _fabric(Color(0.42, 0.28, 0.15), 0.6)
	var dark := _fabric(Color(0.12, 0.1, 0.08), 0.5)
	held = Node3D.new()
	match kind:
		"paper":
			_attach("LeftHand").add_child(held)
			held.position = Vector3(0.0, 0.10, 0.035)
			held.rotation = Vector3(-0.35, 0.2, 0.1)
			_piece(held, WeighingCourt.tag_mesh(), WeighingCourt.tag_mat(), Vector3(0, 0.05, 0)).scale = Vector3.ONE * 1.25
		"rod":
			_attach("RightHand").add_child(held)
			held.position = Vector3(-0.01, 0.08, 0.02)
			held.rotation = Vector3(0, 0, PI * 0.5)
			var rod := CylinderMesh.new()
			rod.top_radius = 0.006
			rod.bottom_radius = 0.016
			rod.height = 2.3
			rod.radial_segments = 6
			_piece(held, rod, wood, Vector3(0, 0.95, 0))
			var reel := CylinderMesh.new()
			reel.top_radius = 0.035
			reel.bottom_radius = 0.035
			reel.height = 0.04
			_piece(held, reel, dark, Vector3(0.04, 0.02, 0), Vector3(0, 0, PI * 0.5))
			var tip := Node3D.new()
			tip.name = "Tip"
			tip.position = Vector3(0, 2.1, 0)
			held.add_child(tip)
		"bow":
			_attach("LeftHand").add_child(held)
			held.position = Vector3(0, 0.07, 0.01)
			var model := WeaponModels.build("bow")
			model.position.z = -0.045
			held.add_child(model)
			var cord := StandardMaterial3D.new()
			cord.albedo_color = Color(0.78, 0.74, 0.62)
			cord.roughness = 0.8
			_string.clear()
			for k in 2:
				var half := CylinderMesh.new()
				half.top_radius = 0.0018
				half.bottom_radius = 0.0018
				half.height = 1.0
				half.radial_segments = 4
				half.rings = 0
				_string.append(_piece(held, half, cord, Vector3.ZERO))
			_nocked = WeaponModels.build("arrow")
			held.add_child(_nocked)
		"mug":
			_attach("RightHand").add_child(held)
			held.position = Vector3(0.0, 0.06, 0.05)
			var mug := CylinderMesh.new()
			mug.top_radius = 0.045
			mug.bottom_radius = 0.04
			mug.height = 0.12
			_piece(held, mug, _fabric(Color(0.55, 0.38, 0.2), 0.7), Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
		"pipe", "comb", "net", "snare", "hat", "ladle", "stick", "goat", "stone":      # (what the dead left behind, act 4)
			_attach("LeftHand").add_child(held)
			held.position = Vector3(0.0, 0.085, 0.035)
			held.rotation = Vector3(-0.35, 0.2, 0.1)
			var what := KinYard.thing(kind.capitalize())
			held.add_child(what)
			what.rotation = {"pipe": Vector3(0, 1.2, 0), "hat": Vector3(0.5, 0, 0), "ladle": Vector3(0.9, 0, 0), "goat": Vector3(0, 1.57, 0)}.get(kind, Vector3.ZERO)
			what.scale = Vector3.ONE * {"stone": 1.5, "pipe": 1.15, "goat": 1.15}.get(kind, 1.0)
		"broom":      # (the clip Sweep holds both hands to it: tools/bake_anims.gd)
			_attach("RightHand").add_child(held)
			held.position = Vector3(0.0, 0.075, 0.025)
			var b := WeaponModels.build("broom")
			held.add_child(b)


## The two halves of the bowstring, and the arrow on it.
var _string: Array = []
var _nocked: Node3D
var _bow_t := 0.0
var _bow_ready := true
const BOW_TIP := Vector3(0, 0.666, -0.145)


## How far the bow is drawn (0..1; the pose Bow_Draw follows) and whether an arrow is on the string.
func set_bow(t: float, ready := true) -> void:
	_bow_t = t
	_bow_ready = ready


## Where an arrow leaves the bow.
func bow_position() -> Vector3:
	return held.global_position + global_transform.basis.z * 0.25 if held and held_kind == "bow" else global_position + Vector3.UP * 1.45


## The bow stands upright whatever the wrist does (bows are held that way); the string
## follows the hand that draws it.
func _process_held() -> void:
	if held == null or held_kind != "bow":
		return
	var fwd := global_transform.basis.z * Vector3(1, 0, 1)
	if fwd.length() > 0.01:
		held.global_basis = Basis.looking_at(-fwd.normalized(), Vector3.UP)
	if current == "Bow_Draw" and anim:
		anim.seek(clampf(_bow_t, 0.0, 0.97), true)
	var pulled := (current in ["Bow_Draw", "Bow_Aim"] or upper_pose == "Bow_Draw") and skeleton != null
	var nock := Vector3(0, 0.0, BOW_TIP.z)
	if pulled:
		var hand := skeleton.find_bone("RightHand")
		if hand >= 0:
			var at: Vector3 = held.global_transform.affine_inverse() * (skeleton.global_transform * (skeleton.get_bone_global_pose(hand) * Vector3(0, 0.075, 0.02)))
			nock = Vector3(clampf(at.x, -0.12, 0.12), clampf(at.y, -0.08, 0.10), minf(at.z, BOW_TIP.z))
	for k in _string.size():
		var tip := BOW_TIP * Vector3(1, 1.0 if k == 0 else -1.0, 1)
		var seg: MeshInstance3D = _string[k]
		var way := nock - tip
		seg.transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(1, way.length(), 1)), tip + way * 0.5)
	if _nocked:
		_nocked.visible = pulled and _bow_ready
		if _nocked.visible:
			var to := Vector3(0.012, 0.02, 0.0) - nock
			_nocked.transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP), nock + to.normalized() * 0.36)


func set_sword_drawn(drawn: bool) -> void:
	if sword_hand:
		sword_hand.visible = drawn
		sword_hip.visible = not drawn
	if off_hand:
		off_hand.visible = drawn
	if off_away:
		off_away.visible = not drawn


# ---------- Accessories ----------

var _mark: Node3D
var _mark_on := false
static var _mark_mat: StandardMaterial3D


## The Oath's mark on the right forearm: five small lights round a sixth, gold.
## The left hand has been paid with (act 3), and stays gold.
var gold_hand := false

func set_gold_hand(on: bool) -> void:
	gold_hand = on
	if skeleton == null:
		return
	Gilded.drop_hand(self)
	if on:
		Gilded.hand_of(self, 3.0)


func set_mark(on: bool) -> void:
	_mark_on = on
	if skeleton == null:
		return
	if _mark and is_instance_valid(_mark):
		_mark.get_parent().queue_free()
		_mark = null
	if not on:
		return
	if _mark_mat == null:
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.albedo_color = Color(1.0, 0.8, 0.42)
		_mark_mat.emission_enabled = true
		_mark_mat.emission = Color(1.0, 0.74, 0.3)
		_mark_mat.emission_energy_multiplier = 2.0
	_mark = Node3D.new()
	_attach("RightLowerArm").add_child(_mark)
	_mark.position = Vector3(0, 0.17, 0)
	for i in 6:
		var a := TAU * i / 5.0
		var r := 0.018 if i < 5 else 0.0
		# Laid on the outside of the arm, bent round it.
		for side in [-1.0, 1.0]:
			_piece(_mark, WeaponModels._ball(0.0048 if i < 5 else 0.0062, 0.8), _mark_mat, Vector3(sin(a) * r, cos(a) * r, side * (0.044 - r * 0.12)))


func _attach(bone: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	skeleton.add_child(ba)
	ba.bone_name = bone
	return ba


static var _weave: NoiseTexture2D


static func _fabric(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.normal_enabled = true
	if _weave == null:
		# One weave for every person: a 512x512 normal map each cost ~1.4 MB per prop.
		_weave = NoiseTexture2D.new()
		var n := FastNoiseLite.new()
		n.frequency = 0.25
		_weave.noise = n
		_weave.seamless = true
		_weave.as_normal_map = true
		_weave.bump_strength = 3.0
	m.normal_texture = _weave
	m.uv1_scale = Vector3(6, 6, 1)
	return m


# ---------- Outfit (modelled clothes, head, hair) ----------

## Swaps the clothes, hair and head props for another outfit; skeleton,
## animation and held weapons stay as they are.
func set_outfit(o: Dictionary) -> void:
	if _model and o.get("model", "male") != outfit.get("model", "male"):
		# The other body has its own proportions: a new skeleton, same person's gear.
		var drawn := sword_hand != null and sword_hand.visible
		outfit = o
		sleep()
		wake()
		if sword_hand:
			set_sword_drawn(drawn)
			if _glow.a > 0.0:
				set_blade_glow(_glow)
		return
	for n in _outfit_nodes:
		if is_instance_valid(n):
			n.free()
	_outfit_nodes.clear()
	face = null
	outfit = o
	if _model:
		_build_outfit()
		# (the long gun on his back is a part of the clothes: there is a new one)
		if gun_hand != null and str(o.get("gun", "")) != "" and not is_instance_valid(gun_hip):
			gun_hip = costume_part("rifle")
			set_gun_drawn(gun_hand.visible)


## Armour worn over the clothes: [{"set", "slot", "level", "wear"}, ...] (see Armour).
var armour: Array = []
## More of the set's meshes to show (an empty knight's "visor" and "light").
var armour_extra: Array = []
## Nobody inside: only the armour is drawn, round something black (the Oathless).
var empty := false

func set_armour(pieces: Array) -> void:
	if armour == pieces:
		return
	armour = pieces.duplicate(true)
	if _model:
		set_outfit(outfit)


## A guard's "helmet" is the watch's kettle hat, unless something else is on that head.
const KETTLE_HAT := {"set": "watch", "slot": "head", "level": 1, "wear": 0.15}


func _build_outfit() -> void:
	var asked := outfit
	if not empty:
		outfit = Wardrobe.dress(asked, scale.x)
	_dress()
	look["stance"] = outfit.get("stance", "")
	outfit = asked


func _dress() -> void:
	var g: String = outfit.get("model", "male")
	var acc: Array = outfit.get("accessories", [])
	var armour := self.armour
	if "helmet" in acc and not armour.any(func(a: Dictionary) -> bool: return a.get("slot", "") == "head"):
		armour = armour + [KETTLE_HAT]
	var covered := Armour.hidden(armour)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(outfit.get("seed", 1))
	var skin_i := clampi(int(outfit.get("skin", rng.randi() % SKIN_TONES.size())), 0, SKIN_TONES.size() - 1)
	var tone: Color = SKIN_TONES[skin_i]
	_tone = tone
	var face_i := int(outfit.get("face", rng.randi() % FACES))
	# Photo face (tools/creatures/refmodel/faces.py): its own skin tone for the body.
	var photo := _photo_face(g, outfit, rng)
	if not photo.is_empty():
		var t: Array = photo.skin_tint
		tone = Color(minf(t[0], 1.3), minf(t[1], 1.3), minf(t[2], 1.3))
		_tone = tone
	var kit: String = outfit.get("kit", "ranger" if acc.any(func(a): return a in ["sword", "spear", "helmet"]) else "peasant")
	var cloth_kit := "peasant" if kit == "coat" else kit
	var armoured: bool = "helmet" in acc or "armor" in acc
	var costume: String = outfit.get("costume", "")
	if costume != "":
		_add_costume(costume, tone, covered)
	for part in _kit_parts(KIT_DIR + OUTFIT_FILES[g][cloth_kit]) if costume == "" else []:
		var nm: String = part.name
		if covered.any(func(e: String) -> bool: return nm.ends_with(e)):
			continue
		if nm.ends_with("Hood") and not ("hood" in acc or "headscarf" in acc):
			continue
		if (nm.contains("Pauldron") or nm.contains("Bracer")) and not armoured:
			continue
		if kit == "coat" and (nm.ends_with("Feet") or nm.ends_with("Arms")):
			continue   # ranger boots and full-length sleeves instead
		if nm.ends_with("Legs") and "skirt" in acc:
			continue   # under a long skirt only the boots show (the thighs would poke through it)
		_add_part(part, _cloth_colour(nm, kit))
	if kit == "coat" and costume == "":
		for part in _kit_parts(KIT_DIR + OUTFIT_FILES[g]["ranger"]):
			if part.name.ends_with("Boots"):
				_add_part(part, {"tint": outfit.get("boots", Color(0.08, 0.07, 0.07)), "green_only": false})
			elif part.name.ends_with("Arms"):
				_add_part(part, {"tint": outfit.get("shirt", Color(0.07, 0.07, 0.08)), "green_only": false})
	# A peasant in a hood or headscarf borrows the ranger's hood.
	if ("hood" in acc or "headscarf" in acc) and cloth_kit == "peasant":
		for part in _kit_parts(KIT_DIR + OUTFIT_FILES[g]["ranger"]):
			if part.name.ends_with("Hood"):
				_add_part(part, _cloth_colour(part.name, kit))
	if kit == "coat" and costume == "":
		_add_coat(g)
	# Head: a person with a modelled head of their own brings it, hair and all; everyone else has
	# face, eyes and ears from the base body. The neck tucks under the collar.
	# (headless: the costume brings a head of its own, and it isn't a person's)
	var own := own_head(photo.get("id", ""))
	if outfit.get("headless", false):
		own = true
	elif own:
		_add_own_head(photo.id, not acc.any(func(a): return a in HATS) and Armour.hair(armour) == "")
	else:
		var head: Dictionary = _head(g, face_i)
		_add_part({"mesh": head.mesh, "skin": head.skin}, {"skin_tone": tone, "photo": photo.get("id", "")})
		_add_part({"mesh": head.eyes, "skin": head.skin}, {})
	# Hair: style by gender and headwear, brows always, a beard on some men.
	var hair_col: Color = outfit.get("hair", Color(0.15, 0.1, 0.06))
	var style: String = outfit.get("hair_style", "")
	if "bun" in acc:
		style = "buns"
	elif acc.any(func(a): return a in HATS):
		style = "buzzed" if g == "male" else "buzzed_f"
	elif style == "":
		var pool: Array = ["parted", "parted", "buzzed", "long"] if g == "male" else ["long", "long", "buns", "buzzed_f"]
		style = pool[rng.randi() % pool.size()]
	var under := Armour.hair(armour)
	if under != "":
		style = under if under == "none" else ("buzzed" if g == "male" else "buzzed_f")
	if style != "none" and not own:
		_add_hair(style, hair_col)
	# A photo face already has its own brows (and beard, if any): the kit's
	# flat black brow and beard cards over it read as ink drawn on a photo.
	if photo.is_empty() and not outfit.get("headless", false):
		_add_hair("brows" if g == "male" else "brows_f", hair_col.darkened(0.1))
	var beard: bool = g == "male" and photo.is_empty() and not outfit.get("headless", false) and ("beard" in acc or outfit.get("beard", rng.randf() < 0.3 and not "explorer" in acc))
	if beard:
		_add_hair("beard", hair_col)
	if empty:
		for n in _outfit_nodes:
			n.free()
		_outfit_nodes.clear()
		for part in _kit_parts(MODELS[g]):
			if part.name.to_lower().begins_with("superhero"):
				var dark := MeshInstance3D.new()
				dark.mesh = part.mesh
				dark.skin = part.skin
				dark.material_override = _shadow_flesh()
				skeleton.add_child(dark)
				dark.skeleton = NodePath("..")
				_outfit_nodes.append(dark)
	for a: Dictionary in Armour.meshes(armour, g, armour_extra):
		var mi := MeshInstance3D.new()
		mi.mesh = a.mesh
		mi.skin = a.skin
		mi.material_override = a.material
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		_outfit_nodes.append(mi)
	look = {"kit": kit, "face": face_i, "skin": skin_i, "hair": style, "beard": beard, "photo_face": photo.get("id", "")}
	_add_villager_props(acc)
	if outfit.has("wan"):
		_make_wan(float(outfit.wan))


func _add_hair(style: String, col: Color) -> void:
	for part in _kit_parts(KIT_DIR + HAIR_FILES[style]):
		_add_part(part, {"hair": col})


## A part's dye: which outfit colour, and how the shader applies it.
func _cloth_colour(part_name: String, kit: String) -> Dictionary:
	for k in PART_COLOUR:
		if part_name.ends_with(k) or part_name.contains("_" + k):
			var key: String = PART_COLOUR[k]
			var c = outfit.get(key, outfit.get("scarf_color" if key == "hood_color" else "jacket", outfit.get("jacket", Color(0.5, 0.4, 0.3))))
			if k == "Arms" and outfit.has("sleeves"):
				c = outfit.sleeves
			if kit == "coat":
				# Under the coat: dark shirt and sleeves, dark trousers, black boots.
				c = {"jacket": outfit.get("shirt", Color(0.07, 0.07, 0.08)), "pants": outfit.pants, "boots": outfit.boots}.get(key, c)
			return {"tint": c, "green_only": kit == "ranger" and key != "boots", "keep_dark": k == "Arms", "no_hands": k == "Arms" and "hands" in Armour.hidden(armour)}
	return {}


static var _dark: StandardMaterial3D

## What fills an empty suit of armour: nothing that light comes back from.
static func _shadow_flesh() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.006, 0.004, 0.010)
		_dark.roughness = 1.0
		_dark.metallic_specular = 0.0
		_dark.grow = true
		_dark.grow_amount = -0.012
	return _dark


static var _none: ShaderMaterial

## A material that draws nothing (the bare hands inside a gauntlet).
static func _nothing() -> ShaderMaterial:
	if _none == null:
		_none = ShaderMaterial.new()
		_none.shader = Shader.new()
		_none.shader.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid vertex() { VERTEX = vec3(0.0); }\nvoid fragment() { discard; }\n"
	return _none


## Adds one skinned mesh to the skeleton with per-person materials.
## style: {} as painted, {"tint", "green_only"} dyed cloth, {"skin_tone"}, {"hair"}.
func _add_part(part: Dictionary, style: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = part.mesh
	mi.skin = part.skin
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	_outfit_nodes.append(mi)
	var mesh: Mesh = part.mesh
	for s in mesh.get_surface_count():
		var src := mesh.surface_get_material(s)
		var nm := src.resource_name if src else ""
		var m: Material = src
		if style.get("no_hands", false) and nm.contains("Regular"):
			m = _nothing()
		elif (nm.contains("Regular") or nm.contains("Superhero")) and style.get("photo", "") != "":
			m = _photo_material(src, style.photo)
		elif nm.contains("Regular") or nm.contains("Superhero"):
			m = _skin_material(src, style.get("skin_tone", _tone))
		elif style.has("hair"):
			m = _hair_material(src, style.hair)
		elif style.has("tint") and src is BaseMaterial3D:
			m = _cloth_material(src, style.tint, style.green_only, false, style.get("keep_dark", false))
		mi.set_surface_override_material(s, m)
	return mi


const FACES_DIR := "res://assets/character/faces/"
## Heads made from a person's own reference sheet (tools/creatures/refmodel/heads.py):
## <id>.glb has <id>_head, <id>_hair and <id>_eyes; <id>.jpg, _normal.png and _eye.png go on them.
const HEADS_DIR := "res://assets/character/heads/"


static func own_head(id: String) -> bool:
	return id != "" and ResourceLoader.exists(HEADS_DIR + id + ".glb")


## What of a head is only there while you are close (metres).
const NEAR_ONLY := {"strands": 13.0, "lashes": 6.0, "teeth": 9.0}
## The life in the face (blinking, looking, speaking), for people who have a head of their own; else null.
var face: FaceLife


## Heads and costumes that somebody has worn lately stay loaded, so that a street doesn't wait for the same face twice.
## The others go as soon as nobody near wears them: a phone can't hold every face in the world at once.
static var kept := 48
static var _lately: Array[String] = []


static func _worn(path: String) -> void:
	_lately.erase(path)
	_lately.append(path)
	while _lately.size() > kept:
		var gone: String = _lately.pop_front()
		_parts_cache.erase(gone)
		var id := gone.get_file().get_basename()
		var mark := ("o:%s:" if gone.begins_with(HEADS_DIR) else "c:%s|") % id
		for key: String in _mat_cache.keys():
			if key.begins_with(mark):
				_mat_cache.erase(key)


## The same two eyes with one of them marked in the vertex colours (the eye's shader makes that one white): "right" or
## "left", their own.
static func _one_blind(eyes: Mesh, side: String) -> Mesh:
	var key := "blind:%s:%d" % [side, eyes.get_instance_id()]
	if not _blind.has(key):
		var a := eyes.surface_get_arrays(0)
		var c := PackedColorArray()
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			c.append(Color.WHITE if (p.x < 0.0) == (side == "right") else Color.BLACK)
		a[Mesh.ARRAY_COLOR] = c
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_blind[key] = m
	return _blind[key]


static var _blind := {}


## Hair that has gone grey, as a copy of its mesh. age: x all of it, y at the temples, z one white streak (0..1 each).
## Painted hair keeps it in COLOR.g (1 = as painted; spatial_char_face), strands have their colour in the mesh.
static func _aged(hair: Mesh, what: String, age: Vector3) -> Mesh:
	var key := "aged:%s:%s:%d" % [what, age, hair.get_instance_id()]
	if _blind.has(key):
		return _blind[key]
	var m := ArrayMesh.new()
	for s in hair.get_surface_count():
		var a := hair.surface_get_arrays(s)
		var was: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var c := PackedColorArray()
		var i := 0
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			# (a head stands with its eyes at 1.70, looking along +z)
			var temple := smoothstep(0.046, 0.066, absf(p.x)) * (1.0 - smoothstep(1.755, 1.785, p.y)) * smoothstep(-0.075, -0.02, p.z)
			var streak := (1.0 - smoothstep(0.010, 0.017, absf(p.x - 0.036 - 0.10 * maxf(0.0, 0.05 - p.z)))) * smoothstep(-0.07, 0.0, p.z) * smoothstep(1.70, 1.74, p.y)
			var g := clampf(maxf(age.x, maxf(age.y * temple, age.z * streak)), 0.0, 1.0)
			var w := was[i] if i < was.size() else Color.WHITE
			if what == "strands":
				var l := w.r * 0.30 + w.g * 0.55 + w.b * 0.15
				c.append(Color(lerpf(w.r, 0.40 + l, g), lerpf(w.g, 0.39 + l, g), lerpf(w.b, 0.375 + l, g), w.a))
			else:
				c.append(Color(w.r, 1.0 - g, w.b, w.a))
			i += 1
		a[Mesh.ARRAY_COLOR] = c
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_blind[key] = m
	return m


## Somebody who has died and come back (outfit "wan", 0..1): the colour goes out of skin and cloth.
func _make_wan(amount: float) -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		var m: ShaderMaterial = (n as MeshInstance3D).material_override as ShaderMaterial
		if m == null or not m.shader.resource_path.get_file() in ["spatial_char_face.gdshader", "spatial_costume.gdshader"]:
			continue
		(n as MeshInstance3D).material_override = _with(m, "wan", amount)


## A material that many share, with one thing about it changed.
static func _with(m: ShaderMaterial, what: String, value: float) -> ShaderMaterial:
	var key := "%s:%.2f:%d" % [what, value, m.get_instance_id()]
	if not _mat_cache.has(key):
		var w: ShaderMaterial = m.duplicate()
		w.set_shader_parameter(what, value)
		_mat_cache[key] = w
	return _mat_cache[key]


func _add_own_head(id: String, hair: bool) -> void:
	_worn(HEADS_DIR + id + ".glb")
	var alive := []
	var eyes: ShaderMaterial
	for part: Dictionary in _kit_parts(HEADS_DIR + id + ".glb"):
		var nm: String = part.name
		var what := nm.trim_prefix(id + "_")
		if what in ["hair", "strands"] and not hair:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = part.mesh
		mi.skin = part.skin
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.material_override = _own_material(id, what, outfit.get("shade", Vector3.ONE), outfit.get("hair_tint", Vector3.ONE))
		if outfit.has("age") and what in ["hair", "strands"]:
			mi.mesh = _aged(part.mesh, what, outfit.age)
			if what == "hair":
				mi.material_override = _with(mi.material_override, "aged", 1.0)
		if what == "head" and outfit.has("marked"):
			mi.material_override = _marked_material(mi.material_override, str(outfit.marked))
		if NEAR_ONLY.has(what):
			mi.visibility_range_end = NEAR_ONLY[what]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.lod_bias = 1000.0
		else:
			mi.lod_bias = 2.5      # a face goes to pieces sooner than a barrel does
		if what == "eyes":
			mi.material_override = mi.material_override.duplicate()      # (everybody looks somewhere of their own)
			eyes = mi.material_override
			if outfit.has("blind"):
				mi.mesh = _one_blind(mi.mesh, str(outfit.blind))
				eyes.set_shader_parameter("blind", 1.0)
		if mi.get_blend_shape_count() > 0:
			alive.append(mi)
		_outfit_nodes.append(mi)
	if not alive.is_empty():
		face = FaceLife.new()
		add_child(face)
		face.setup(self, alive, eyes, int(outfit.get("seed", hash(id))))
		_outfit_nodes.append(face)


## Clothes made from a person's own reference sheet (tools/creatures/refmodel/costumes.py): one modelled
## outfit, hands and all, instead of the kit's parts. <id>.glb has <id>_cloth, or a mesh per kit slot so that
## armour can cover it (_Body, _Arms, _Legs, _Feet, ...), and pieces that come off (_crown, _hilt, _cloak):
## outfit.without names those to leave out.
const COSTUMES_DIR := "res://assets/character/costumes/"
## Clothes with fire in their cracks, and how bright it is.
const EMBERS := {"soneri_gold": 3.5, "uninvited": 2.2}
const EMBER_COLORS := {"uninvited": Vector3(0.30, 0.08, 1.0)}
## Pieces of the grey townsfolk's clothes that only those who have them among their accessories put on.
const WORN_IF_ASKED := ["apron", "kasa", "satchel", "veil", "waistcoat", "shawl"]


static func has_costume(id: String) -> bool:
	return id != "" and ResourceLoader.exists(COSTUMES_DIR + id + ".glb")


func _add_costume(id: String, tone: Color, covered: Array) -> void:
	_worn(COSTUMES_DIR + id + ".glb")
	var off: Array = outfit.get("without", [])
	var grey := id.begins_with("kimono") or id.begins_with("folk") or id.begins_with("kesar") or id.begins_with("kwaeso")
	var skin: Vector3 = Wardrobe.skin_tint(id, outfit) if id.begins_with("folk") or id.begins_with("kesar") or id.begins_with("kwaeso") else Vector3.ONE
	var worn: Array = (outfit.get("accessories", []) as Array).duplicate()
	if "shoulder_bag" in worn:
		worn.append("satchel")
	for part: Dictionary in _kit_parts(COSTUMES_DIR + id + ".glb"):
		var nm: String = part.name
		if grey and WORN_IF_ASKED.any(func(e: String) -> bool: return nm.ends_with("_" + e) and not e in worn):
			continue
		if covered.any(func(e: String) -> bool: return nm.ends_with(e)) or off.any(func(e: String) -> bool: return nm.to_lower().ends_with("_" + e.to_lower())):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = part.mesh
		mi.skin = part.skin
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.name = nm
		mi.lod_bias = 2.0
		mi.material_override = _costume_material(id, _dyes(id), skin, 0.0 if nm.ends_with("_shawl") else float(outfit.get("turn", 0.0)))
		_outfit_nodes.append(mi)


## One piece of what is worn, by the end of its name ("stone", "crown", "hilt"), or null.
func costume_part(what: String) -> MeshInstance3D:
	for n in _outfit_nodes:
		if is_instance_valid(n) and n is MeshInstance3D and String(n.name).ends_with("_" + what):
			return n
	return null


## The colours a grey costume is dyed with (kimono_m, kimono_f): the outfit's jacket, its pants for the hakama or
## the apron, and its sash. Empty for clothes that have colours of their own.
func _dyes(id: String) -> Array:
	if outfit.has("dyes"):
		return outfit.dyes
	if not id.begins_with("kimono"):
		return []
	var j: Color = outfit.get("jacket", Color(0.4, 0.4, 0.42))
	var b: Color = outfit.get("pants", j.darkened(0.3)).lightened(0.10)
	return [j, outfit.get("apron_color", b) if "female" == outfit.get("model", "male") else b, outfit.get("sash", j.darkened(0.45))]


## turn: the same weave in other colours (how far round, in radians).
static func _costume_material(id: String, dyes: Array = [], skin := Vector3.ONE, turn := 0.0) -> Material:
	var key := "c:%s|%s%s%s" % [id, dyes if dyes else "", skin if skin != Vector3.ONE else "", "t%.2f" % turn if turn else ""]
	if not _mat_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/spatial_costume.gdshader")
		var sheet := COSTUMES_DIR + id.trim_suffix("_parts")
		m.set_shader_parameter("look", load(sheet + ".jpg"))
		m.set_shader_parameter("bumps", load(sheet + "_normal.png"))
		m.set_shader_parameter("stuff", load(sheet + "_mask.png"))
		m.set_shader_parameter("embers", EMBERS.get(id, 0.0))
		m.set_shader_parameter("turn", turn)
		if EMBER_COLORS.has(id):
			m.set_shader_parameter("ember_color", EMBER_COLORS[id])
		if skin != Vector3.ONE:
			m.set_shader_parameter("skin", skin)
		if dyes:
			m.set_shader_parameter("dyed", 1.0)
			m.set_shader_parameter("skin", skin)
			for i in 3:
				var c: Color = dyes[i].srgb_to_linear()
				m.set_shader_parameter(["dye_a", "dye_b", "dye_c"][i], Vector3(c.r, c.g, c.b))
		_mat_cache[key] = m
	return _mat_cache[key]


## The same face with something in it that wasn't there before (outfit "marked": a sheet of its own in heads/).
static func _marked_material(was: ShaderMaterial, sheet: String) -> ShaderMaterial:
	var key := "m:" + sheet
	if not _mat_cache.has(key):
		var m := was.duplicate() as ShaderMaterial
		m.set_shader_parameter("look", load(HEADS_DIR + sheet + ".jpg"))
		m.set_shader_parameter("bumps", load(HEADS_DIR + sheet + "_normal.png"))
		_mat_cache[key] = m
	return _mat_cache[key]


## shade: how light their skin is against the photographs'; dyed: the same for their hair (as light, both).
static func _own_material(id: String, what: String, shade := Vector3.ONE, dyed := Vector3.ONE) -> Material:
	var key := "o:%s:%s" % [id, what]
	if what == "head" and shade != Vector3.ONE:
		key += str(shade)
	elif what == "hair" and dyed != Vector3.ONE:
		key += str(dyed)
	if not _mat_cache.has(key):
		if what == "eyes":
			var e := ShaderMaterial.new()
			e.shader = preload("res://shaders/spatial_char_eye.gdshader")
			e.set_shader_parameter("look", load(HEADS_DIR + id + "_eye.png"))
			_mat_cache[key] = e
		elif what in ["strands", "lashes"]:
			key = "o:" + what      # one sheet of strands for everybody; the colour is in the mesh
			if what == "strands" and dyed != Vector3.ONE:
				key += str(dyed)
			if not _mat_cache.has(key):
				var h := ShaderMaterial.new()
				h.shader = preload("res://shaders/spatial_char_strands.gdshader")
				h.set_shader_parameter("sheet", load(HEADS_DIR + "strands.png"))
				h.set_shader_parameter("gone_at", NEAR_ONLY[what])
				h.render_priority = 0 if what == "strands" else 1
				if what == "strands":
					h.set_shader_parameter("tint", dyed)
				_mat_cache[key] = h
			return _mat_cache[key]
		elif what == "teeth":
			var t := StandardMaterial3D.new()
			t.vertex_color_use_as_albedo = true
			t.roughness = 0.35
			t.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mat_cache[key] = t
		else:
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/spatial_char_face.gdshader")
			m.set_shader_parameter("look", load(HEADS_DIR + id + ".jpg"))
			m.set_shader_parameter("bumps", load(HEADS_DIR + id + "_normal.png"))
			m.set_shader_parameter("hair", 0.0 if what == "head" else 1.0)
			m.set_shader_parameter("rough", 0.62 if what == "head" else 0.5)
			m.set_shader_parameter("tint", Vector3(0.787, 0.757, 0.737) * shade if what == "head" else Vector3(0.747, 0.747, 0.747))
			if what == "hair":
				m.set_shader_parameter("dye", dyed)
			_mat_cache[key] = m
	return _mat_cache[key]
static var _faces: Dictionary = {}


## The photo face for this outfit: outfit "photo_face" (an id in
## faces/faces.json, or "" for none), else one picked by kit and seed.
## Returns {id, skin_tint, hair, model} or {}.
static func _photo_face(g: String, o: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if _faces.is_empty() and FileAccess.file_exists(FACES_DIR + "faces.json"):
		_faces = JSON.parse_string(FileAccess.get_file_as_string(FACES_DIR + "faces.json"))
	var id: String = o.get("photo_face", "auto")
	# The photo faces are all light-skinned people: someone given a darker
	# skin (index 3+, e.g. Kwaeso's townsfolk) keeps their own face and tone.
	# (Kofi and his neighbours came out white when the photo's tone won.)
	if id == "auto" and int(o.get("skin", 0)) >= 3:
		return {}
	if id == "auto":
		var acc: Array = o.get("accessories", [])
		var kit: String = o.get("kit", "")
		var pick := rng.randi()
		if "helmet" in acc:
			id = "kettle_guard" if g == "male" else ""
		elif kit == "coat" and g == "male":
			id = "noble"
		elif kit == "ranger" and g == "male":
			id = "red_guard"
		elif g == "male":
			id = ["villager_man", "male_lead"][pick % 2]
		else:
			id = ["villager_woman", "female_lead"][pick % 2]
	if id != "" and own_head(id) and Wardrobe.heads().get(id, {}).get("model", g) == g:
		return {"id": id, "skin_tint": [1.0, 1.0, 1.0], "model": g}
	if id == "" or not _faces.has(id) or _faces[id].get("model", "") != g:
		return {}
	var f: Dictionary = _faces[id].duplicate()
	f.id = id
	return f


## The head's painted material with the photo face texture in place of the skin.
static func _photo_material(src: Material, id: String) -> Material:
	var key := "p:%s:%s" % [src.get_instance_id(), id]
	if not _mat_cache.has(key):
		var m: BaseMaterial3D = src.duplicate()
		m.albedo_texture = load(FACES_DIR + id + ".jpg")
		m.albedo_color = Color.WHITE
		_skin_soft(m)
		_mat_cache[key] = m
	return _mat_cache[key]


static func _key(c: Color) -> String:
	return "%.2f,%.2f,%.2f" % [c.r, c.g, c.b]


static func _skin_material(src: Material, tone: Color) -> Material:
	var m := _tinted(src, tone)
	_skin_soft(m)
	return m


## A copy of a painted material with its colour multiplied (skin tones, hair colour).
## Hair: the kit's strand texture tinted, but never crushed to a flat black
## silhouette (real black hair still shows its strands and a soft sheen).
static func _hair_material(src: Material, c: Color) -> Material:
	var key := "h:%s:%s" % [src.get_instance_id(), _key(c)]
	if not _mat_cache.has(key):
		var m: BaseMaterial3D = src.duplicate()
		var floor_v := 0.16
		var lift := maxf(floor_v - c.get_luminance(), 0.0)
		m.albedo_color = Color(c.r + lift, c.g + lift * 0.9, c.b + lift * 0.8)
		m.roughness = 0.45
		m.metallic_specular = 0.6
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		if m.get("anisotropy_enabled") != null:
			m.anisotropy_enabled = true
			m.anisotropy = 0.6
		_mat_cache[key] = m
	return _mat_cache[key]


## Skin: light scatters under it (soft, warm shading instead of a plastic look).
static func _skin_soft(m: BaseMaterial3D) -> void:
	m.subsurf_scatter_enabled = true
	m.subsurf_scatter_strength = 0.35
	m.subsurf_scatter_skin_mode = true
	m.roughness = maxf(m.roughness, 0.55)


static func _tinted(src: Material, c: Color) -> Material:
	var key := "t:%s:%s" % [src.get_instance_id(), _key(c)]
	if not _mat_cache.has(key):
		var m: BaseMaterial3D = src.duplicate()
		m.albedo_color = c
		_mat_cache[key] = m
	return _mat_cache[key]


## Dyed cloth: the kit's painted texture recoloured by spatial_char_kit.
static func _cloth_material(src: BaseMaterial3D, c: Color, green_only: bool, whiten := false, keep_dark := false) -> Material:
	var key := "c:%s:%s:%s:%s:%s" % [src.get_instance_id(), _key(c), green_only, whiten, keep_dark]
	if not _mat_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/spatial_char_kit.gdshader")
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
		m.set_shader_parameter("normal_tex", src.normal_texture)
		m.set_shader_parameter("orm_tex", src.roughness_texture)
		m.set_shader_parameter("tint", c)
		m.set_shader_parameter("recolor", 1.0)
		m.set_shader_parameter("green_only", 1.0 if green_only else 0.0)
		m.set_shader_parameter("whiten", 1.0 if whiten else 0.0)
		m.set_shader_parameter("keep_dark", 1.0 if keep_dark else 0.0)
		_mat_cache[key] = m
	return _mat_cache[key]


## The skinned meshes of a kit file: [{name, mesh, skin}], loaded once.
static func _kit_parts(path: String) -> Array:
	if not _parts_cache.has(path):
		var n: Node = load(path).instantiate()
		var out := []
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			out.append({"name": String(mi.name), "mesh": mi.mesh, "skin": mi.skin})
		n.free()
		_parts_cache[path] = out
	return _parts_cache[path]


## Face shapes: each one nudges the base face (nose, jaw, cheekbones, chin,
## brow) so townsfolk don't share one face. Values are metres, kept small.
const FACES := 6
## Triangles whose corners carry at least this much head + neck weight belong
## to the head (lower = the neck reaches further down under open collars).
const NECK_KEEP := 0.15
const FACE_SHAPES := [
	{"nose": 0.0, "jaw": 0.0, "cheek": 0.0, "chin": 0.0, "brow": 0.0},
	{"nose": 0.006, "jaw": 0.07, "cheek": 0.02, "chin": -0.006, "brow": 0.003},
	{"nose": 0.003, "jaw": -0.04, "cheek": 0.04, "chin": 0.004, "brow": 0.002},
	{"nose": -0.003, "jaw": 0.03, "cheek": -0.03, "chin": -0.01, "brow": -0.002},
	{"nose": 0.008, "jaw": -0.06, "cheek": -0.02, "chin": 0.008, "brow": 0.004},
	{"nose": -0.002, "jaw": 0.1, "cheek": 0.05, "chin": -0.004, "brow": 0.0},
]


## The base body's head and neck (face, ears, skin) as its own mesh, reshaped
## by FACE_SHAPES[face], plus the eyes. {mesh, eyes, skin}; built once per shape.
static func _head(g: String, face: int) -> Dictionary:
	var key := "%s:%d" % [g, face]
	if _head_cache.has(key):
		return _head_cache[key]
	var src: Node = load(MODELS[g]).instantiate()
	var sk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var body: MeshInstance3D = null
	var eyes: MeshInstance3D = null
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		if mi.name.contains("Eyes"):
			eyes = mi
		elif mi.name.to_lower().contains("superhero"):
			body = mi
	var arrays := body.mesh.surface_get_arrays(0)
	var mat := body.mesh.surface_get_material(0)
	var head_bones := {}
	for i in body.skin.get_bind_count():
		var nm := String(body.skin.get_bind_name(i))
		if nm == "":
			nm = sk.get_bone_name(body.skin.get_bind_bone(i))
		if nm in ["Head", "Neck"]:
			head_bones[i] = nm
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / verts.size()
	var hw := PackedFloat32Array()   # weight on head + neck
	var headonly := PackedFloat32Array()   # weight on the head bone alone
	hw.resize(verts.size())
	headonly.resize(verts.size())
	for v in verts.size():
		for k in per:
			var b := bones[v * per + k]
			if head_bones.has(b):
				hw[v] += weights[v * per + k]
				if head_bones[b] == "Head":
					headonly[v] += weights[v * per + k]
	_shape_face(verts, headonly, FACE_SHAPES[face % FACE_SHAPES.size()])
	# Under the collar the back of the neck draws in, so that no skin shows through the cloth; in
	# front the skin goes on down behind the opening of a shirt.
	var collar := sk.get_bone_global_rest(sk.find_bone("Head")).origin.y - 0.085
	var throat := PackedByteArray()
	throat.resize(verts.size())
	for v in verts.size():
		var c := verts[v]
		var under := collar - c.y
		if c.z > 0.0 and absf(c.x) < 0.085 and under > -0.03 and under < 0.105:
			throat[v] = 1
			c.z -= 0.016 * smoothstep(0.0, 0.05, under)
		elif under > -0.025 and hw[v] >= NECK_KEEP:
			var k := 0.46 * smoothstep(-0.025, 0.03, under)
			c.x *= 1.0 - k
			c.z = lerpf(c.z, -0.015, k)
		verts[v] = c
	arrays[Mesh.ARRAY_VERTEX] = verts
	# Keep triangles that are mostly head or neck.
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if hw[idx[t]] >= NECK_KEEP and hw[idx[t + 1]] >= NECK_KEEP and hw[idx[t + 2]] >= NECK_KEEP or throat[idx[t]] + throat[idx[t + 1]] + throat[idx[t + 2]] == 3:
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
	arrays[Mesh.ARRAY_INDEX] = keep
	for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		arrays[c] = null
	# Through ImporterMesh so the head gets distance LODs like the imported parts.
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, "", body.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	var out := {"mesh": mesh, "eyes": eyes.mesh, "skin": body.skin}
	src.free()
	_head_cache[key] = out
	return out


## Moves face vertices for one face shape. Landmarks (nose tip, chin) are
## found on the mesh itself, so the same shapes work on both base heads.
static func _shape_face(verts: PackedVector3Array, w: PackedFloat32Array, f: Dictionary) -> void:
	var nose := Vector3(0, 0, -INF)
	var chin := Vector3(0, INF, 0)
	var top := -INF
	for v in verts.size():
		if w[v] < 0.9:
			continue
		var p := verts[v]
		top = maxf(top, p.y)
		if absf(p.x) < 0.012 and p.z > nose.z:
			nose = p
	for v in verts.size():
		var p := verts[v]
		if w[v] >= 0.9 and absf(p.x) < 0.012 and p.z > nose.z - 0.05 and p.y < chin.y:
			chin = p
	if nose.z == -INF:
		return
	var face_h := nose.y - chin.y
	for v in verts.size():
		if w[v] <= 0.0:
			continue
		var p := verts[v]
		var front := clampf((p.z - (nose.z - 0.12)) / 0.08, 0.0, 1.0)
		# Nose length: pull the tip and bridge forward.
		p.z += f.nose * exp(-p.distance_squared_to(nose) / (2.0 * 0.018 * 0.018))
		# Jaw width: widen the lower face, most at the jaw angle.
		var below := clampf((nose.y - p.y) / face_h, 0.0, 1.0)
		p.x *= 1.0 + f.jaw * below * (1.0 - below * 0.4) * w[v]
		# Cheekbones: wider at nose height, fading up and down.
		var cheek_k := exp(-pow((p.y - nose.y) / 0.025, 2.0)) * front
		p.x *= 1.0 + f.cheek * cheek_k * w[v]
		# Chin: longer or shorter.
		p.y -= f.chin * exp(-p.distance_squared_to(chin) / (2.0 * 0.025 * 0.025))
		# Brow ridge: forward above the eyes.
		var brow_y := nose.y + face_h * 0.75
		p.z += f.brow * exp(-pow((p.y - brow_y) / 0.015, 2.0)) * front
		verts[v] = p


## The white coat outfit: dark peasant shirt, sleeves and trousers under a
## white coat (the shirt's own mesh pushed out and opened at the front, with
## long white sleeves), a flared skirt to mid-calf with folds, silver trim
## along its opening and hem, and a wide dark sash with a hanging tail.
## Everything is skinned to the same skeleton, so it moves with the animations.
func _add_coat(g: String) -> void:
	var body: Dictionary = {}
	var arms: Dictionary = {}
	for p in _kit_parts(KIT_DIR + OUTFIT_FILES[g]["peasant"]):
		if p.name.ends_with("Body"):
			body = p
	for p in _kit_parts(KIT_DIR + OUTFIT_FILES[g]["ranger"]):
		if p.name.ends_with("Arms"):
			arms = p   # full-length sleeves
	var white: Color = outfit.get("jacket", Color(0.95, 0.95, 0.93))
	var src_mat: BaseMaterial3D = body.mesh.surface_get_material(0)
	var coat_mat := _cloth_material(src_mat, white, false, true)
	var key := "coat:" + g
	if not _head_cache.has(key):
		_head_cache[key] = _build_coat(g, body, arms)
	var built: Dictionary = _head_cache[key]
	var trim := StandardMaterial3D.new()
	trim.albedo_color = outfit.get("trim", Color(0.78, 0.8, 0.84))
	trim.metallic = 0.85
	trim.roughness = 0.32
	var sash := _fabric(outfit.get("sash", Color(0.16, 0.16, 0.18)), 0.7)
	sash.cull_mode = BaseMaterial3D.CULL_DISABLED
	var skirt_mat := _fabric(white, 0.85)
	skirt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	skirt_mat.rim_enabled = true
	skirt_mat.rim = 0.15
	_add_part({"mesh": built.torso, "skin": body.skin}, {}).set_surface_override_material(0, coat_mat)
	_add_part({"mesh": built.sleeves, "skin": arms.skin}, {}).set_surface_override_material(0, coat_mat)
	var skirt := _add_part({"mesh": built.skirt, "skin": body.skin}, {})
	skirt.set_surface_override_material(0, skirt_mat)
	skirt.set_surface_override_material(1, trim)
	_add_part({"mesh": built.sash, "skin": body.skin}, {}).set_surface_override_material(0, sash)


## Coat meshes for one body model: {torso, sleeves, skirt, sash}. Built once.
static func _build_coat(_g: String, body: Dictionary, arms: Dictionary) -> Dictionary:
	# Torso: the shirt pushed 1.4 cm out, opened in a V from the collar down.
	var torso := _shell(body.mesh, 0, 0.014, func(c: Vector3) -> bool:
		return c.z > 0.0 and c.y < 1.43 and absf(c.x) < 0.045 + (1.43 - c.y) * 0.16)
	var sleeves := _shell(arms.mesh, 0, 0.011, func(_c: Vector3) -> bool: return false)
	var skin: Skin = body.skin
	var b := {}
	for nm in ["Hips", "Spine", "LeftUpperLeg", "RightUpperLeg"]:
		b[nm] = _bind_of(skin, nm)
	return {"torso": torso, "sleeves": sleeves, "skirt": _skirt(b), "sash": _sash(b)}


## A work apron: cloth hanging in front from the waist to the knees, skinned
## so it swings with the legs.
func _add_apron(col: Color) -> void:
	var g: String = outfit.get("model", "male")
	var body: Dictionary = _kit_parts(KIT_DIR + OUTFIT_FILES[g]["peasant"]).filter(func(p): return p.name.ends_with("Body"))[0]
	var over: bool = "skirt" in outfit.get("accessories", [])
	var key := "apron:%s:%s" % [g, over]
	if not _head_cache.has(key) and over:
		var binds := _hip_binds(body.skin)
		binds["follow"] = 0.5       # it hangs with the skirt, two fingers in front of it
		_head_cache[key] = _drape(binds, func(_f: float, _r: Vector2) -> float: return -1.02, func(_f: float, _r: Vector2) -> float: return 1.02,
			1.066, 0.36, Vector2(0.168, 0.150), Vector2(0.287, 0.270), 0.02, 14, 20)[0]
	elif not _head_cache.has(key):
		var b := {}
		for nm in ["Hips", "Spine", "LeftUpperLeg", "RightUpperLeg"]:
			b[nm] = _bind_of(body.skin, nm)
		var w := 1.0 if g == "male" else 0.94
		_head_cache[key] = _drape(b, func(_f: float, _r: Vector2) -> float: return -1.15, func(_f: float, _r: Vector2) -> float: return 1.15,
			1.06 * w, 0.5 * w, Vector2(0.185, 0.155) * w, Vector2(0.22, 0.2) * w, 0.04, 8, 16)[0]
	var mat := _fabric(col, 0.9)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_part({"mesh": _head_cache[key], "skin": body.skin}, {}).set_surface_override_material(0, mat)


## Like _shell, but cut cleanly along a line instead of round whole triangles:
## `field` gives a signed distance (positive = keep) for a point on the cloth.
static func _shell_cut(mesh: Mesh, surface: int, push: float, field: Callable) -> ArrayMesh:
	var a := mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var d := PackedFloat32Array()
	d.resize(v.size())
	for i in v.size():
		v[i] += nr[i] * push
		d[i] = field.call(v[i])
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	var made := {}
	for t in range(0, idx.size(), 3):
		var poly := []
		for k in 3:
			var i := idx[t + k]
			var j := idx[t + (k + 1) % 3]
			if d[i] >= 0.0:
				poly.append(i)
			if (d[i] >= 0.0) != (d[j] >= 0.0):
				var key := Vector2i(mini(i, j), maxi(i, j))
				if not made.has(key):
					var p := key.x
					var q := key.y
					var f := d[p] / (d[p] - d[q])
					made[key] = v.size()
					v.append(v[p].lerp(v[q], f))
					nr.append(nr[p].lerp(nr[q], f).normalized())
					uv.append(uv[p].lerp(uv[q], f))
					var src := p if f < 0.5 else q
					for b in per:
						bones.append(bones[src * per + b])
						weights.append(weights[src * per + b])
				poly.append(made[key])
		for k in range(1, poly.size() - 1):
			out.append_array([poly[0], poly[k], poly[k + 1]])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = out
	var res := ArrayMesh.new()
	res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return res


func _hip_binds(skin: Skin) -> Dictionary:
	var b := {}
	for nm in ["Hips", "Spine", "LeftUpperLeg", "RightUpperLeg"]:
		b[nm] = _bind_of(skin, nm)
	return b


func _peasant_body() -> Dictionary:
	return _kit_parts(KIT_DIR + OUTFIT_FILES[outfit.get("model", "male")]["peasant"]).filter(func(p): return p.name.ends_with("Body"))[0]


## A leather waistcoat (open down the front) or a laced bodice (closed, cut
## low at the neck) over the shirt: the shirt's own cloth pushed out a little.
func _add_vest(col: Color, bodice: bool) -> void:
	var g: String = outfit.get("model", "male")
	var body := _peasant_body()
	var key := "vest:%s:%s" % [g, bodice]
	if not _head_cache.has(key):
		var wide := 0.168 if g == "male" else 0.142
		_head_cache[key] = _shell_cut(body.mesh, 0, 0.012, func(c: Vector3) -> float:
			# Arm holes: in at the shoulder, out under the arm.
			var arm := wide - absf(c.x) + (0.0 if bodice else 0.012) * smoothstep(1.3, 1.45, c.y) + 0.04 * smoothstep(1.3, 1.15, c.y)
			if bodice:
				var neck := 1.33 if c.z > 0.0 else 1.4
				var dip := neck + maxf(0.0, absf(c.x) - 0.062) * 3.4 - c.y
				return minf(minf(arm, c.y - 1.045), dip)
			var gap := absf(c.x) - (0.03 + maxf(0.0, c.y - 1.12) * 0.13) if c.z > 0.0 else 1.0
			return minf(minf(arm, c.y - 1.0), minf(gap, 1.49 - c.y)))
	var mat := _fabric(col, 0.62 if not bodice else 0.9)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_part({"mesh": _head_cache[key], "skin": body.skin}, {}).set_surface_override_material(0, mat)
	if bodice:
		# Laces down the front.
		var chest := _attach("Chest")
		_outfit_nodes.append(chest)
		chest.set_meta("laces", true)


## A full skirt from the waist to the shins, moving with the legs.
func _add_skirt(col: Color) -> void:
	var body := _peasant_body()
	var key := "longskirt:" + String(outfit.get("model", "male"))
	if not _head_cache.has(key):
		var binds := _hip_binds(body.skin)
		binds["follow"] = 0.5   # a full skirt hangs between the legs instead of clinging to each
		_head_cache[key] = _drape(binds, func(_f: float, _r: Vector2) -> float: return 0.0, func(_f: float, _r: Vector2) -> float: return TAU,
			1.07, 0.24, Vector2(0.152, 0.135), Vector2(0.275, 0.26), 0.08, 14, 48)[0]
	var mat := _fabric(col, 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_part({"mesh": _head_cache[key], "skin": body.skin}, {}).set_surface_override_material(0, mat)


## A broad leather belt with a brass buckle, a hanging tongue and two pouches.
func _add_belt(over_skirt: bool) -> void:
	var body := _peasant_body()
	var g: String = outfit.get("model", "male")
	var key := "belt:%s:%s" % [g, over_skirt]
	var r := Vector2(0.166, 0.147) if g == "female" else Vector2(0.186, 0.158)
	if not _head_cache.has(key):
		_head_cache[key] = _drape(_hip_binds(body.skin), func(_f: float, _r: Vector2) -> float: return 0.0, func(_f: float, _r: Vector2) -> float: return TAU,
			1.075, 1.03, r, r * 1.02, 0.0, 2, 40)[0]
	var mat := _fabric(Color(0.22, 0.13, 0.08), 0.6)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_part({"mesh": _head_cache[key], "skin": body.skin}, {}).set_surface_override_material(0, mat)
	var hips := _attach("Hips")
	_outfit_nodes.append(hips)
	var base: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) - base
	_piece(hips, _box(Vector3(0.05, 0.05, 0.012)), WeaponModels.brass(), at.call(0.02, 1.052, r.y - 0.018))
	_piece(hips, _box(Vector3(0.032, 0.17, 0.008)), mat, at.call(-0.03, 0.965, r.y - 0.022), Vector3(-0.06, 0, 0.08))
	for sx in [-1.0, 1.0]:
		var p := Node3D.new()
		p.position = at.call(sx * (r.x - 0.028), 0.985, 0.055)
		p.rotation = Vector3(0, sx * 0.95, 0)
		hips.add_child(p)
		_piece(p, _box(Vector3(0.095, 0.105, 0.05)), mat, Vector3.ZERO)
		_piece(p, _box(Vector3(0.1, 0.05, 0.057)), _fabric(Color(0.27, 0.165, 0.1), 0.6), Vector3(0, 0.032, 0.002))
		_piece(p, WeaponModels._ball(0.008), WeaponModels.brass(), Vector3(0, 0.012, 0.032))


## A herbalist's bag at the left hip on a strap over the right shoulder, with
## sprigs sticking out of it.
func _add_shoulder_bag() -> void:
	var mat := _fabric(Color(0.3, 0.17, 0.1), 0.65)
	var hips := _attach("Hips")
	_outfit_nodes.append(hips)
	var base: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin
	var bag := Node3D.new()
	bag.position = Vector3(0.215, 0.93, -0.02) - base
	bag.rotation = Vector3(0, 1.45, 0)
	hips.add_child(bag)
	if not _head_cache.has("bag"):
		_head_cache["bag"] = _extrude(_round_rect(0.19, 0.24, 0.045), 0.09, 0.02)
		_head_cache["bag_flap"] = _extrude(_round_rect(0.12, 0.25, 0.04), 0.1, 0.018)
	_piece(bag, _head_cache["bag"], mat, Vector3.ZERO, Vector3(0, PI * 0.5, 0))
	_piece(bag, _head_cache["bag_flap"], _fabric(Color(0.36, 0.21, 0.125), 0.65), Vector3(0, 0.045, 0.002), Vector3(0, PI * 0.5, 0))
	for x in [-0.07, 0.07]:
		_piece(bag, _box(Vector3(0.022, 0.13, 0.1)), _fabric(Color(0.2, 0.12, 0.07), 0.6), Vector3(x, 0.02, 0.002))
		_piece(bag, WeaponModels._ball(0.009), WeaponModels.brass(), Vector3(x, -0.03, 0.053))
	var green := _fabric(Color(0.3, 0.42, 0.2), 0.9)
	for i in 7:
		_piece(bag, WeaponModels._rod(0.002, 0.004, 0.13, 5), green, Vector3(-0.08 + i * 0.02, 0.15, -0.02), Vector3(0.25 * sin(i * 2.1), 0, 0.3 * cos(i * 1.7)))
	# The strap: a band round the torso, following the chest.
	var body := _peasant_body()
	var chest_i := _bind_of(body.skin, "Chest")
	var up_i := _bind_of(body.skin, "UpperChest")
	var hip_i := _bind_of(body.skin, "Hips")
	var key := "strap:" + String(outfit.get("model", "male"))
	if not _head_cache.has(key):
		var st := SurfaceTool.new()
		st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 28
		for i in n + 1:
			var a := TAU * i / n
			# A loop leaning from the right shoulder to the left hip.
			var up := cos(a)
			var c := Vector3(0.035 - 0.145 * up, 1.215 + 0.275 * up, 0.0)
			var front := sin(a)
			c.z = -0.018 + front * lerpf(0.125, 0.142, absf(up))
			c.x += 0.0
			var side := Vector3(0.9, 0.42, 0).normalized() * 0.019
			for s in [-1.0, 1.0]:
				var h := clampf((c.y - 1.0) / 0.45, 0.0, 1.0)
				st.set_uv(Vector2(s * 0.5 + 0.5, i * 0.2))
				st.set_bones(PackedInt32Array([hip_i, chest_i, up_i, 0]))
				st.set_weights(PackedFloat32Array([maxf(0.0, 1.0 - h * 2.0), 1.0 - absf(h * 2.0 - 1.0), maxf(0.0, h * 2.0 - 1.0), 0.0]))
				st.add_vertex(c + side * s)
		for i in n:
			for k in [0, 1, 2, 1, 3, 2]:
				st.add_index(i * 2 + k)
		st.generate_normals()
		_head_cache[key] = st.commit()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_part({"mesh": _head_cache[key], "skin": body.skin}, {}).set_surface_override_material(0, mat)


## Copies one surface of a skinned mesh, every vertex pushed out along its
## normal, minus the triangles whose centre `drop` rejects.
static func _shell(mesh: Mesh, surface: int, push: float, drop: Callable) -> ArrayMesh:
	var a := mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] += n[i] * push
	a[Mesh.ARRAY_VERTEX] = v
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if not drop.call((v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0):
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
	a[Mesh.ARRAY_INDEX] = keep
	for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		a[c] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return out


static func _bind_of(skin: Skin, bone: String) -> int:
	for i in skin.get_bind_count():
		if String(skin.get_bind_name(i)) == bone:
			return i
	return 0


## Hanging cloth around the hips (coat skirt, apron): rows from `top` down to
## `hem`, an arc from angle th0 to th1 (0 = straight ahead, +PI/2 = left),
## radii growing from r_top to r_hem, with folds that deepen towards the hem.
## Returns the mesh and its vertex grid ([row][col] positions).
## Top rows follow the hips; lower rows follow the thigh on their side.
static func _drape(b: Dictionary, th0: Callable, th1: Callable, top: float, hem: float, r_top: Vector2, r_hem: Vector2, fold_amt: float, rows := 14, cols := 40) -> Array:
	var grid := []
	var st := SurfaceTool.new()
	st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows + 1:
		var f := float(r) / rows
		var y := lerpf(top, hem, f)
		var rad := r_top.lerp(r_hem, pow(f, 0.85))
		var row := []
		for c in cols + 1:
			var th := lerpf(th0.call(f, rad), th1.call(f, rad), float(c) / cols)
			var fold := 1.0 + fold_amt * f * sin(th * 9.0 + 0.6) + fold_amt * 0.5 * f * sin(th * 17.0)
			var p := Vector3(rad.x * fold * sin(th), y, -0.03 + rad.y * fold * cos(th))
			row.append(p)
			st.set_uv(Vector2(float(c) / cols * 4.0, f * 2.0))
			_skirt_weights(st, p, f, b)
			st.add_vertex(p)
		grid.append(row)
	for r in rows:
		for c in cols:
			var i := r * (cols + 1) + c
			st.add_index(i)
			st.add_index(i + cols + 1)
			st.add_index(i + 1)
			st.add_index(i + 1)
			st.add_index(i + cols + 1)
			st.add_index(i + cols + 2)
	st.generate_normals()
	st.generate_tangents()
	return [st.commit(), grid]


## Coat skirt from the waist to mid-calf, open at the front. Surface 0 is
## cloth, surface 1 the silver trim on the opening and hem.
const SKIRT_TOP := 1.07
const SKIRT_HEM := 0.36
static func _skirt(b: Dictionary) -> ArrayMesh:
	var rows := 14
	var cols := 40
	var gap := func(f: float, rad: Vector2) -> float: return atan2(lerpf(0.11, 0.2, f), rad.y)
	var d := _drape(b, gap, func(f: float, rad: Vector2) -> float: return TAU - gap.call(f, rad),
		SKIRT_TOP, SKIRT_HEM, Vector2(0.185, 0.15), Vector2(0.31, 0.27), 0.06, rows, cols)
	var mesh: ArrayMesh = d[0]
	var grid: Array = d[1]
	# Trim: thin bands along both front edges and the hem, just proud of the cloth.
	var tr := SurfaceTool.new()
	tr.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strips := [[], [], []]
	for r in rows + 1:
		strips[0].append([grid[r][0], grid[r][1], float(r) / rows])
		strips[1].append([grid[r][cols], grid[r][cols - 1], float(r) / rows])
	for c in cols + 1:
		strips[2].append([grid[rows][c], grid[rows - 1][c], 1.0])
	var base := 0
	for s in strips:
		for e in s:
			var edge: Vector3 = e[0]
			var inward: Vector3 = (e[1] - edge).normalized() * 0.03
			var out_n := Vector3(edge.x, 0, edge.z + 0.03).normalized() * 0.004
			for p in [edge + out_n, edge + inward + out_n]:
				tr.set_uv(Vector2.ZERO)
				_skirt_weights(tr, p, e[2], b)
				tr.add_vertex(p)
		for k in s.size() - 1:
			var i: int = base + k * 2
			tr.add_index(i)
			tr.add_index(i + 2)
			tr.add_index(i + 1)
			tr.add_index(i + 1)
			tr.add_index(i + 2)
			tr.add_index(i + 3)
		base += s.size() * 2
	tr.generate_normals()
	return tr.commit(mesh)


static func _skirt_weights(st: SurfaceTool, p: Vector3, f: float, b: Dictionary) -> void:
	# Weight moves from the hips to the thigh on the same side as you go down;
	# the back seam stays mostly on the hips so the two halves don't tear apart.
	var leg := clampf(f * 1.6, 0.0, 1.0) * clampf(absf(p.x) / 0.12, 0.0, 1.0) * float(b.get("follow", 0.9))
	var thigh: int = b.LeftUpperLeg if p.x > 0.0 else b.RightUpperLeg
	st.set_bones(PackedInt32Array([b.Hips, thigh, b.Spine, 0]))
	st.set_weights(PackedFloat32Array([1.0 - leg, leg, 0.0, 0.0]))


## Wide sash around the waist with a knot and a hanging tail at the left hip.
static func _sash(b: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 36
	for r in 3:
		var y := lerpf(1.0, 1.13, r / 2.0)
		var bulge := 1.0 + 0.04 * sin(PI * r / 2.0)   # cloth bunches out in the middle
		for c in cols + 1:
			var th := TAU * c / cols
			var p := Vector3(0.19 * bulge * sin(th), y, -0.025 + 0.165 * bulge * cos(th))
			st.set_uv(Vector2(float(c) / cols * 6.0, r / 2.0))
			st.set_bones(PackedInt32Array([b.Hips, b.Spine, 0, 0]))
			st.set_weights(PackedFloat32Array([1.0 - r * 0.25, r * 0.25, 0.0, 0.0]))
			st.add_vertex(p)
	for r in 2:
		for c in cols:
			var i := r * (cols + 1) + c
			st.add_index(i)
			st.add_index(i + cols + 1)
			st.add_index(i + 1)
			st.add_index(i + 1)
			st.add_index(i + cols + 1)
			st.add_index(i + cols + 2)
	# Two tails from the knot at the front-left of the waist.
	var base := 3 * (cols + 1)
	for tail in [[0.11, 0.62, 0.065, 0.0], [0.135, 0.7, 0.055, 0.3]]:
		var rows := 8
		for r in rows + 1:
			var f := float(r) / rows
			var y := lerpf(1.05, tail[1], f)
			var cx: float = tail[0] + 0.03 * f + 0.01 * sin(f * 5.0 + tail[3])
			var cz := 0.15 - 0.03 * f
			for side in [-1.0, 1.0]:
				var p := Vector3(cx + side * tail[2] * (0.6 + 0.4 * f), y, cz + 0.02 * side * f)
				st.set_uv(Vector2(side * 0.5 + 0.5, f * 2.0))
				var leg := clampf(f * 1.3, 0.0, 0.8)
				st.set_bones(PackedInt32Array([b.Hips, b.LeftUpperLeg, 0, 0]))
				st.set_weights(PackedFloat32Array([1.0 - leg, leg, 0.0, 0.0]))
				st.add_vertex(p)
		for r in rows:
			var i := base + r * 2
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(i + 2)
			st.add_index(i + 1)
			st.add_index(i + 3)
			st.add_index(i + 2)
		base += (rows + 1) * 2
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## A side braid from behind the left ear down over the collarbone, tied with a ribbon.
## Head-bone space: +Y up, +Z forward, +X the character's left.
func _add_braid(hair: Color, tie: Color) -> void:
	var head := _attach("Head")
	_outfit_nodes.append(head)
	var mat := _tinted_hair_mat(hair.darkened(0.22))   # flat colour reads brighter than the textured hair
	var bead := SphereMesh.new()
	bead.radius = 0.03
	bead.height = 0.07
	var n := 8
	for i in n:
		var t := float(i) / float(n - 1)
		# Out from behind the ear, over the shoulder and down onto the collarbone.
		var p := Vector3(0.095 + 0.01 * t, 0.0 - 0.27 * t, -0.03 + 0.14 * t)
		# Alternate the twist so it reads as plaited strands, thinning to the tip.
		_piece(head, bead, mat, p, Vector3(0, 0, 0.5 if i % 2 == 0 else -0.5), Vector3(1.0, 1.15, 0.85) * lerpf(1.0, 0.7, t))
	var band := CylinderMesh.new()
	band.top_radius = 0.026
	band.bottom_radius = 0.026
	band.height = 0.035
	_piece(head, band, _fabric(tie, 0.6), Vector3(0.105, -0.285, 0.115))
	var tip := SphereMesh.new()
	tip.radius = 0.026
	tip.height = 0.09
	_piece(head, tip, mat, Vector3(0.106, -0.33, 0.12))


func _tinted_hair_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.65
	return m


func _piece(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 8
	return t


# ---------- Weapons and villager props ----------

## Which modelled sword this person carries (assets/weapons/<name>.glb, from
## tools/blender/sword.py): the hero's red blade, or a plain arming sword.
## A weapon can name its own (data/items.json "model").
var sword_model := ""

## Builds a sword. Blade points along +Y of the returned node.
func _sword_mesh() -> Node3D:
	var name := sword_model if sword_model != "" else ("hero_sword" if "explorer" in outfit.get("accessories", []) else "plain_sword")
	if WeaponModels.has(name):
		var made := WeaponModels.build(name)
		for mi: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			for k in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(k) as StandardMaterial3D
				if m and m.resource_name == "Accent":
					mi.set_surface_override_material(k, _hero_mat(m))   # its glow is this body's own
		return made
	var path := "res://assets/weapons/%s.glb" % name
	if ResourceLoader.exists(path):
		var model: Node3D = (load(path) as PackedScene).instantiate()
		if name.begins_with("hero"):
			# Each hero sword gets its own glow materials (the inlay and the stones).
			for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				for k in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(k) as StandardMaterial3D
					if m and m.resource_name in ["Accent", "Gem"]:
						mi.set_surface_override_material(k, _hero_mat(m))
		return model
	return _box_sword()


var _hero_mats := {}

func _hero_mat(m: StandardMaterial3D) -> StandardMaterial3D:
	if not _hero_mats.has(m.resource_name):
		var c := m.duplicate() as StandardMaterial3D
		c.resource_name = m.resource_name
		_hero_mats[m.resource_name] = c
	return _hero_mats[m.resource_name]


## Swaps the sword in hand and at the hip for another model (a different weapon).
func set_sword_model(name: String) -> void:
	var current := sword_model if sword_model != "" else ("hero_sword" if "explorer" in outfit.get("accessories", []) else "plain_sword")
	if name == current or sword_hand == null:
		sword_model = name
		return
	sword_model = name
	var drawn := sword_hand.visible
	var hand := sword_hand.get_parent()
	var hip := sword_hip
	sword_hand.queue_free()
	for c in hip.get_children():
		if not c.has_meta("scabbard"):
			c.queue_free()
	sword_hand = _sword_mesh()
	sword_hand.position = Vector3(-0.01, 0.08, 0.02)
	sword_hand.rotation = Vector3(0, 0, PI * 0.5)
	hand.add_child(sword_hand)
	hip.add_child(_sword_mesh())
	_carry()
	set_sword_drawn(drawn)
	if _glow.a > 0.0:
		set_blade_glow(_glow)


## The left hand's half of the kit: a shield (Color pair), the second of a pair
## of blades, or nothing. Also puts the weapon where it rides when not in hand.
var off_hand: Node3D
var off_away: Node3D
var _gauntlets: Array[Node3D] = []
## {"face": Color, "trim": Color} while a shield is carried, else empty.
var shield_look: Dictionary = {}


## Gives or takes away the shield on the left arm.
func set_shield(look_in: Dictionary) -> void:
	if look_in == shield_look:
		return
	shield_look = look_in
	if sword_hand:
		_carry()
		set_sword_drawn(sword_hand.visible)


func _carry() -> void:
	var info := WeaponModels.info(sword_model)
	if sword_hip:
		var back: bool = info.carry == "back"
		var bone_name := "UpperChest" if back else "Hips"
		var holder := sword_hip.get_parent() as BoneAttachment3D
		if holder.bone_name != bone_name:
			var to := _attach(bone_name)
			holder.remove_child(sword_hip)
			to.add_child(sword_hip)
		if back:
			var long: bool = float(info.blade[1]) > 1.0
			sword_hip.position = Vector3(-0.16, -0.12, -0.15) if long else Vector3(-0.12, -0.18, -0.15)
			sword_hip.rotation = Vector3(0, 0, -0.5)
		else:
			sword_hip.position = Vector3(0.19, -0.02, 0.04)
			sword_hip.rotation = Vector3(0.35, 0, PI * 0.88)
		for c in sword_hip.get_children():
			if c.has_meta("scabbard"):
				c.visible = not WeaponModels.has(sword_model)
	for n in [off_hand, off_away] + _gauntlets:
		if n and is_instance_valid(n):
			n.get_parent().queue_free()   # with its bone attachment
	off_hand = null
	off_away = null
	_gauntlets.clear()
	if info.off == "twin":
		off_hand = WeaponModels.build(sword_model)
		off_hand.position = Vector3(0.01, 0.08, 0.02)
		off_hand.rotation = Vector3(0, 0, -PI * 0.5)
		_attach("LeftHand").add_child(off_hand)
		off_away = WeaponModels.build(sword_model)
		off_away.position = Vector3(-0.19, -0.02, 0.04)
		off_away.rotation = Vector3(0.35, 0, -PI * 0.88)
		_attach("Hips").add_child(off_away)
	elif not shield_look.is_empty() and info.carry != "worn" and not float(info.blade[1]) > 1.0:
		var face: Color = shield_look.get("face", Color(0.3, 0.12, 0.1))
		var trim: Color = shield_look.get("trim", Color(0.7, 0.6, 0.35))
		off_hand = WeaponModels.shield(face, trim)
		off_hand.position = SHIELD_ARM
		off_hand.rotation = SHIELD_ARM_ROT
		_attach("LeftLowerArm").add_child(off_hand)
		off_away = WeaponModels.shield(face, trim)
		off_away.position = Vector3(0, -0.04, -0.2)
		off_away.rotation = Vector3(0, PI, 0)
		_attach("UpperChest").add_child(off_away)
	if sword_model == "gauntlets":
		for side in ["Left", "Right"]:
			var g := Node3D.new()
			_attach(side + "Hand").add_child(g)
			_gauntlets.append(g)
			_piece(g, _box(Vector3(0.095, 0.05, 0.05)), WeaponModels.iron(), Vector3(0, 0.085, 0.004))
			for k in 4:
				_piece(g, WeaponModels._ball(0.012), WeaponModels.steel(), Vector3(-0.033 + k * 0.022, 0.108, 0.012))
			_piece(g, WeaponModels._rod(0.043, 0.05, 0.1), WeaponModels.leather(), Vector3(0, -0.02, 0))
			for y in [-0.06, 0.02]:
				_piece(g, WeaponModels._rod(0.051, 0.051, 0.012), WeaponModels.iron(), Vector3(0, y, 0))



## The old sword of boxes (if the models are missing).
func _box_sword() -> Node3D:
	var root := Node3D.new()
	if blade_mat == null:
		blade_mat = StandardMaterial3D.new()
	var steel := blade_mat
	steel.albedo_color = Color(0.72, 0.74, 0.78)
	steel.metallic = 0.9
	steel.roughness = 0.28
	var leather := _fabric(Color(0.22, 0.14, 0.08), 0.7)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.62, 0.48, 0.22)
	brass.metallic = 0.8
	brass.roughness = 0.4
	_piece(root, _box(Vector3(0.045, 0.62, 0.008)), steel, Vector3(0, 0.42, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.045, 0.07, 0.008)
	_piece(root, tip, steel, Vector3(0, 0.765, 0))
	_piece(root, _box(Vector3(0.16, 0.025, 0.03)), brass, Vector3(0, 0.1, 0))
	var grip := CylinderMesh.new()
	grip.top_radius = 0.016
	grip.bottom_radius = 0.016
	grip.height = 0.14
	_piece(root, grip, leather, Vector3(0, 0.02, 0))
	var pommel := SphereMesh.new()
	pommel.radius = 0.024
	pommel.height = 0.048
	_piece(root, pommel, brass, Vector3(0, -0.06, 0))
	return root


func _add_sword() -> void:
	var hand := _attach("RightHand")
	sword_hand = _sword_mesh()
	# Hand bone: +Y runs along the fingers; the grip crosses the palm.
	sword_hand.position = Vector3(-0.01, 0.08, 0.02)
	sword_hand.rotation = Vector3(0, 0, PI * 0.5)
	hand.add_child(sword_hand)
	var hips := _attach("Hips")
	sword_hip = Node3D.new()
	hips.add_child(sword_hip)
	var sheathed := _sword_mesh()
	sword_hip.add_child(sheathed)
	var scab_path := "res://assets/weapons/hero_scabbard.glb"
	if "explorer" in outfit.get("accessories", []) and ResourceLoader.exists(scab_path):
		var scab_model: Node3D = (load(scab_path) as PackedScene).instantiate()
		scab_model.set_meta("scabbard", true)
		sword_hip.add_child(scab_model)
	else:
		var scab := _box(Vector3(0.06, 0.62, 0.025))
		var holder := Node3D.new()
		holder.set_meta("scabbard", true)
		sword_hip.add_child(holder)
		_piece(holder, scab, _fabric(Color(0.2, 0.13, 0.08), 0.7), Vector3(0, 0.42, 0))
	sword_hip.position = Vector3(0.19, -0.02, 0.04)
	sword_hip.rotation = Vector3(0.35, 0, PI * 0.88)
	_carry()
	set_sword_drawn(false)
	if "explorer" in outfit.get("accessories", []):
		_add_pistol(hand, hips)


const SHIELD_ARM := Vector3(0.0, 0.16, 0.07)
const SHIELD_ARM_ROT := Vector3(0, 0, 0)


## A pump-action shotgun: blued steel receiver, barrel and magazine tube,
## walnut fore-end (the "Pump" node slides back and forward), pistol grip and
## stock with a rubber butt pad, trigger and guard, ejection port and bead
## sight. Barrel along local +Y (like the sword blade), top of the gun +Z, the
## grip in the hand at the origin.
func _shotgun_mesh() -> Node3D:
	var root := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.17, 0.18, 0.21)   # blued steel
	steel.metallic = 0.85
	steel.roughness = 0.33
	var walnut := StandardMaterial3D.new()
	walnut.albedo_color = Color(0.3, 0.16, 0.07)
	walnut.roughness = 0.45
	walnut.clearcoat_enabled = true
	walnut.clearcoat = 0.4
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.05, 0.05, 0.05)
	rubber.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.02, 0.02)
	dark.roughness = 0.6
	for m in [steel, walnut, rubber]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED   # extruded parts are seen from both sides
	# Receiver: side profile (y along the gun, z up), 3.6 cm thick.
	_piece(root, _extrude(PackedVector2Array([Vector2(-0.03, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.072),
		Vector2(0.15, 0.08), Vector2(-0.02, 0.08), Vector2(-0.03, 0.065)]), 0.036, 0.004), steel, Vector3.ZERO)
	_piece(root, _box(Vector3(0.003, 0.07, 0.03)), dark, Vector3(-0.0185, 0.07, 0.05))   # ejection port
	_piece(root, _box(Vector3(0.02, 0.06, 0.004)), dark, Vector3(0.0, 0.06, 0.0))         # loading gate underneath
	# Barrel, magazine tube under it, cap and bead sight.
	_piece(root, _cyl(0.0115, 0.0115, 0.49), steel, Vector3(0, 0.415, 0.058))
	_piece(root, _cyl(0.0125, 0.0125, 0.39), steel, Vector3(0, 0.365, 0.026))
	_piece(root, _cyl(0.014, 0.014, 0.02), steel, Vector3(0, 0.565, 0.026))
	_piece(root, _cyl(0.0125, 0.0125, 0.03), steel, Vector3(0, 0.55, 0.042), Vector3.ZERO, Vector3(0.6, 1, 1))   # barrel band
	var bead := SphereMesh.new()
	bead.radius = 0.004
	bead.height = 0.008
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.8, 0.62, 0.28)
	brass.metallic = 0.9
	brass.roughness = 0.3
	_piece(root, bead, brass, Vector3(0, 0.655, 0.071))
	# Fore-end: ribbed walnut sleeve around the magazine tube; slides when pumped.
	var pump := Node3D.new()
	pump.name = "Pump"
	root.add_child(pump)
	_piece(pump, _cyl(0.024, 0.022, 0.15), walnut, Vector3(0, 0.33, 0.03), Vector3.ZERO, Vector3(0.9, 1, 1.1))
	for k in 6:
		_piece(pump, _cyl(0.0255, 0.0255, 0.006), walnut, Vector3(0, 0.275 + k * 0.022, 0.03), Vector3.ZERO, Vector3(0.92, 1, 1.12))
	var grip_mark := Marker3D.new()
	grip_mark.name = "ForeGrip"
	grip_mark.position = Vector3(0, 0.29, 0.0)
	pump.add_child(grip_mark)
	# Trigger and guard.
	_piece(root, _torus(0.016, 0.02), steel, Vector3(0, 0.02, -0.008), Vector3(0, 0, PI * 0.5), Vector3(1, 1.3, 1))
	_piece(root, _box(Vector3(0.005, 0.006, 0.022)), steel, Vector3(0, 0.022, -0.006), Vector3(0.3, 0, 0))
	# Pistol grip and stock in walnut, black rubber butt pad.
	# Stock: comb dropping gently to the heel, a curved pistol grip, a slim wrist.
	_piece(root, _extrude(PackedVector2Array([Vector2(-0.03, 0.068), Vector2(-0.03, 0.0), Vector2(-0.042, -0.045), Vector2(-0.058, -0.088),
		Vector2(-0.078, -0.106), Vector2(-0.1, -0.104), Vector2(-0.112, -0.075), Vector2(-0.13, -0.045), Vector2(-0.25, -0.06),
		Vector2(-0.37, -0.085), Vector2(-0.372, 0.045), Vector2(-0.2, 0.058), Vector2(-0.08, 0.068)]), 0.04, 0.008), walnut, Vector3.ZERO)
	_piece(root, _extrude(PackedVector2Array([Vector2(-0.37, -0.085), Vector2(-0.392, -0.088), Vector2(-0.392, 0.047), Vector2(-0.372, 0.045)]), 0.043, 0.004), rubber, Vector3.ZERO)
	var tip := Marker3D.new()
	tip.name = "Muzzle"
	tip.position = Vector3(0, 0.665, 0.058)
	root.add_child(tip)
	var port := Marker3D.new()
	port.name = "Port"
	port.position = Vector3(-0.02, 0.07, 0.05)
	root.add_child(port)
	return root


## The characters' arms are a little short for a full-size long gun.
const GUN_SCALE := 0.9


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 14
	return c


## A flat shape (points in the gun's y/z side view) extruded `thick` wide in x,
## its outline edges bevelled by `bevel`.
## A rectangle (height, width) with rounded corners, for _extrude.
static func _round_rect(h: float, w: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in 4:
		var cx := (h * 0.5 - r) * (1.0 if c in [0, 3] else -1.0)
		var cy := (w * 0.5 - r) * (1.0 if c in [0, 1] else -1.0)
		for k in 5:
			var ang := PI * 0.5 * (c + k / 4.0)
			out.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r))
	return out


static func _extrude(poly: PackedVector2Array, thick: float, bevel: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(poly)
	var inner := Geometry2D.offset_polygon(poly, -bevel)
	var face: PackedVector2Array = inner[0] if inner.size() > 0 else poly
	var ftri := Geometry2D.triangulate_polygon(face)
	var hx := thick * 0.5
	for side in [-1.0, 1.0]:
		for i in range(0, ftri.size(), 3):
			var v := [Vector3(side * hx, face[ftri[i]].x, face[ftri[i]].y), Vector3(side * hx, face[ftri[i + 1]].x, face[ftri[i + 1]].y),
				Vector3(side * hx, face[ftri[i + 2]].x, face[ftri[i + 2]].y)]
			# Keep every face wound the same way as the bevel strips (front side outwards).
			if (v[1] - v[0]).cross(v[2] - v[0]).x * side < 0.0:
				v.reverse()
			for q in v:
				st.add_vertex(q)
	# Bevelled sides: outline at half-thickness - bevel, face outline at full thickness.
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var fa := _nearest(face, a)
		var fb := _nearest(face, b)
		for side in [-1.0, 1.0]:
			var ra := Vector3(side * (hx - bevel), a.x, a.y)
			var rb := Vector3(side * (hx - bevel), b.x, b.y)
			var qa := Vector3(side * hx, fa.x, fa.y)
			var qb := Vector3(side * hx, fb.x, fb.y)
			var quad := [ra, rb, qb, qa] if side > 0 else [rb, ra, qa, qb]
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(quad[k])
		var la := Vector3(-(hx - bevel), a.x, a.y)
		var lb := Vector3(-(hx - bevel), b.x, b.y)
		var ra2 := Vector3(hx - bevel, a.x, a.y)
		var rb2 := Vector3(hx - bevel, b.x, b.y)
		for v in [la, ra2, rb2, la, rb2, lb]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _nearest(pts: PackedVector2Array, q: Vector2) -> Vector2:
	var best := pts[0]
	for p in pts:
		if p.distance_squared_to(q) < best.distance_squared_to(q):
			best = p
	return best


func _add_pistol(hand: BoneAttachment3D, _hips: BoneAttachment3D) -> void:
	gun_hand = _shotgun_mesh()
	gun_hand.scale = Vector3.ONE * GUN_SCALE
	# Same hand frame as the sword: the barrel runs out past the knuckles.
	gun_hand.position = Vector3(-0.01, 0.07, 0.02)
	gun_hand.rotation = Vector3(0, 0, PI * 0.5)
	hand.add_child(gun_hand)
	# Slung across the back, muzzle up over the right shoulder.
	var back := _attach("UpperChest")
	gun_hip = Node3D.new()
	back.add_child(gun_hip)
	gun_hip.add_child(_shotgun_mesh())
	gun_hip.scale = Vector3.ONE * GUN_SCALE
	gun_hip.position = Vector3(0.0, 0.02, -0.17)
	gun_hip.rotation = Vector3(0.0, PI, -0.6)
	_aim_mod = AimLean.new()
	skeleton.add_child(_aim_mod)
	_aim_mod.body = self
	_grip_ik = ForeGripIK.new()
	skeleton.add_child(_grip_ik)
	_grip_ik.body = self
	set_gun_drawn(false)


## Osei's long gun, off his own back: how it lies there (the grip, the way it points, which side of it is up).
const RIFLE_GRIP := Vector3(0.1286, 1.499, -0.2005)
const RIFLE_ALONG := Vector3(-0.463, -0.886, 0.007)
const RIFLE_UP := Vector3(0.882, -0.460, 0.105)
static var _rifle: ArrayMesh

func _add_rifle() -> void:
	var worn := costume_part("rifle")
	if worn == null:
		return
	if _rifle == null:
		var along := RIFLE_ALONG.normalized()
		var side := along.cross(RIFLE_UP).normalized()
		var turn := Basis(side, along, side.cross(along)).transposed()
		var a := worn.mesh.surface_get_arrays(0)
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in pv.size():
			pv[i] = turn * (pv[i] - RIFLE_GRIP)
			pn[i] = turn * pn[i]
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = pv
		out[Mesh.ARRAY_NORMAL] = pn
		for k in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			out[k] = a[k]
		if out[Mesh.ARRAY_TANGENT] != null:
			var pt: PackedFloat32Array = out[Mesh.ARRAY_TANGENT]
			for i in range(0, pt.size(), 4):
				var q := turn * Vector3(pt[i], pt[i + 1], pt[i + 2])
				pt[i] = q.x
				pt[i + 1] = q.y
				pt[i + 2] = q.z
			out[Mesh.ARRAY_TANGENT] = pt
		_rifle = ArrayMesh.new()
		_rifle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var hand := _attach("RightHand")
	gun_hand = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _rifle
	mi.material_override = worn.material_override
	gun_hand.add_child(mi)
	var pump := Node3D.new()
	pump.name = "Pump"
	gun_hand.add_child(pump)
	var grip := Marker3D.new()
	grip.name = "ForeGrip"
	grip.position = Vector3(0, 0.34, -0.01)
	pump.add_child(grip)
	var tip := Marker3D.new()
	tip.name = "Muzzle"
	tip.position = Vector3(0, 0.90, 0.03)
	gun_hand.add_child(tip)
	gun_hand.position = Vector3(-0.01, 0.07, 0.02)
	gun_hand.rotation = Vector3(0, 0, PI * 0.5)
	hand.add_child(gun_hand)
	gun_hip = worn
	_aim_mod = AimLean.new()
	skeleton.add_child(_aim_mod)
	_aim_mod.body = self
	_grip_ik = ForeGripIK.new()
	skeleton.add_child(_grip_ik)
	_grip_ik.body = self
	set_gun_drawn(false)


## Shows the shotgun in the hands (aiming) or slung on the back.
func set_gun_drawn(drawn: bool) -> void:
	if gun_hand:
		gun_hand.visible = drawn
		if is_instance_valid(gun_hip):
			gun_hip.visible = not drawn


## World position of the muzzle (shots and the flash start here).
func muzzle_position() -> Vector3:
	if gun_hand == null:
		return global_position + Vector3.UP * 1.4
	return (gun_hand.get_node("Muzzle") as Node3D).global_position


## Pump stroke, 0 = forward, 0.5 = all the way back, 1 = forward again.
func set_pump(t: float) -> void:
	if gun_hand:
		(gun_hand.get_node("Pump") as Node3D).position.y = -0.08 * sin(clampf(t, 0.0, 1.0) * PI)


## Recoil: the gun jumps up and back for a moment.
func kick() -> void:
	if gun_hand == null:
		return
	var tw := create_tween()
	gun_hand.rotation.x = 0.0
	tw.tween_property(gun_hand, "rotation:x", -0.35, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(gun_hand, "rotation:x", 0.0, 0.25).set_trans(Tween.TRANS_SINE)


## A spent red hull flies out of the ejection port and falls away.
func eject_shell() -> void:
	if gun_hand == null or not gun_hand.visible:
		return
	var port: Node3D = gun_hand.get_node("Port")
	var shell := _shell_mesh()
	get_tree().current_scene.add_child(shell) if get_tree().current_scene else add_child(shell)
	shell.global_transform = port.global_transform
	var side := -gun_hand.global_basis.x.normalized()
	var to := shell.global_position + side * 0.6 + Vector3.UP * 0.25
	var tw := shell.create_tween().set_parallel()
	tw.tween_property(shell, "global_position", to, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(shell, "rotation", shell.rotation + Vector3(6, 3, 0), 0.6)
	tw.chain().tween_property(shell, "global_position:y", to.y - 1.6, 0.4).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(shell.queue_free)


## A fresh shell appears under the receiver and slides into the loading gate.
func load_shell() -> void:
	if gun_hand == null or not gun_hand.visible:
		return
	var shell := _shell_mesh()
	gun_hand.add_child(shell)
	shell.position = Vector3(0.0, 0.0, -0.09)
	var tw := shell.create_tween()
	tw.tween_property(shell, "position", Vector3(0.0, 0.08, 0.0), 0.14)
	tw.tween_callback(shell.queue_free)


static func _shell_mesh() -> Node3D:
	var root := Node3D.new()
	var hull := StandardMaterial3D.new()
	hull.albedo_color = Color(0.62, 0.08, 0.06)
	hull.roughness = 0.5
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.82, 0.64, 0.3)
	brass.metallic = 0.9
	brass.roughness = 0.3
	var h := MeshInstance3D.new()
	h.mesh = _cyl(0.0105, 0.0105, 0.055)
	h.material_override = hull
	root.add_child(h)
	var b := MeshInstance3D.new()
	b.mesh = _cyl(0.0115, 0.0115, 0.014)
	b.material_override = brass
	b.position.y = -0.03
	root.add_child(b)
	return root


func anim_length(name: String) -> float:
	return anim.get_animation(name).length if anim and anim.has_animation(name) else 0.0


## Holds the drawn shotgun like a long gun, after the animation: the right
## hand pulls back so the stock sits at the shoulder (the gun keeps pointing
## where the animation aimed it), then the left hand reaches the fore-end.
## Two-bone IK on each arm; elbows stay on the side the animation gave them.
## Weight fades in and out (off while loading shells).
class ForeGripIK:
	extends SkeletonModifier3D
	var body: ExplorerBody
	var weight := 0.0
	## How far in front of the right shoulder the grip hand sits (metres).
	const GRIP_FORWARD := 0.34
	## Shooter's stance: the chest turns this far (radians) to bring the left shoulder forward.
	const TWIST := -0.55
	const GRIP_DOWN := 0.07

	func _process_modification() -> void:
		if body == null or body.gun_hand == null:
			return
		var want := 1.0 if body.gun_hand.visible and body.current != "Pistol_Reload" else 0.0
		weight = move_toward(weight, want, 0.12)
		if weight <= 0.0:
			return
		var sk := get_skeleton()
		var r := [sk.find_bone("RightUpperArm"), sk.find_bone("RightLowerArm"), sk.find_bone("RightHand")]
		var l := [sk.find_bone("LeftUpperArm"), sk.find_bone("LeftLowerArm"), sk.find_bone("LeftHand")]
		if -1 in r or -1 in l:
			return
		# Where the animation points the barrel (skeleton space).
		var hand_g: Transform3D = sk.get_bone_global_pose(r[2])
		var gun_local: Transform3D = body.gun_hand.transform
		var barrel := (hand_g.basis * (gun_local.basis * Vector3.UP)).normalized()
		# Bladed stance: turn the chest (half each on Chest and UpperChest) about the up axis.
		for nm in ["Chest", "UpperChest"]:
			var i := sk.find_bone(nm)
			if i >= 0:
				var parent := sk.get_bone_parent(i)
				var pg := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
				var axis := (pg.basis.inverse() * Vector3.UP).normalized()
				sk.set_bone_pose_rotation(i, Quaternion(axis, TWIST * 0.5 * weight) * sk.get_bone_pose_rotation(i))
		var shoulder: Vector3 = sk.get_bone_global_pose(r[0]).origin
		var grip_target := shoulder + barrel * GRIP_FORWARD + Vector3.DOWN * GRIP_DOWN
		_reach(sk, r, hand_g.origin.lerp(grip_target - hand_g.basis * gun_local.origin, weight))
		# Keep the hand (and so the gun) turned the way the animation had it.
		_set_global_basis(sk, r[2], hand_g.basis)
		# Left hand to the fore-end, wherever the gun now is.
		var grip: Node3D = body.gun_hand.get_node("Pump/ForeGrip")
		var fore: Vector3 = sk.get_bone_global_pose(r[2]) * (gun_local * ((grip.get_parent() as Node3D).transform * grip.position))
		var lh: Vector3 = sk.get_bone_global_pose(l[2]).origin
		_reach(sk, l, lh.lerp(fore, weight))

	## Two-bone IK: bones [upper, lower, end] so `end` reaches `target`.
	func _reach(sk: Skeleton3D, b: Array, target: Vector3) -> void:
		var a: Vector3 = sk.get_bone_global_pose(b[0]).origin
		var e: Vector3 = sk.get_bone_global_pose(b[1]).origin
		var c: Vector3 = sk.get_bone_global_pose(b[2]).origin
		var l1 := a.distance_to(e)
		var l2 := e.distance_to(c)
		var to := target - a
		var d := clampf(to.length(), 0.05, l1 + l2 - 0.001)
		var dir := to.normalized()
		var pole := (e - a) - dir * (e - a).dot(dir)
		if pole.length_squared() < 1e-6:
			pole = Vector3.DOWN
		pole = pole.normalized()
		var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var elbow := a + dir * (cos_a * l1) + pole * (sqrt(1.0 - cos_a * cos_a) * l1)
		_aim_bone(sk, b[0], e - a, elbow - a)
		_aim_bone(sk, b[1], sk.get_bone_global_pose(b[2]).origin - sk.get_bone_global_pose(b[1]).origin, a + dir * d - elbow)

	func _set_global_basis(sk: Skeleton3D, i: int, basis: Basis) -> void:
		var parent := sk.get_bone_parent(i)
		var pg := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
		sk.set_bone_pose_rotation(i, (pg.basis.orthonormalized().inverse() * basis.orthonormalized()).get_rotation_quaternion())

	## Turns a bone so its child, now along `from`, lies along `to` (skeleton space).
	func _aim_bone(sk: Skeleton3D, i: int, from: Vector3, to: Vector3) -> void:
		if from.length_squared() < 1e-8 or to.length_squared() < 1e-8:
			return
		var q := Quaternion(from.normalized(), to.normalized())
		var g := sk.get_bone_global_pose(i)
		var parent := sk.get_bone_parent(i)
		var pg := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
		var new_basis := Basis(q) * g.basis
		sk.set_bone_pose_rotation(i, (pg.basis.inverse() * new_basis).get_rotation_quaternion())


## Puts the feet on the real ground: each ankle is raycast down to the
## surface under it (slopes, steps, stairs, bridges, floors). The pelvis
## drops for the foot that has further to go and the other leg bends (two-bone
## IK), so neither foot sinks in or hangs in the air. Off when foot_plant is
## false (seated, riding, in the air) and faded in and out.
class FootPlant:
	extends ForeGripIK
	const ANKLE := 0.085        ## ankle bone above the sole (Idle)
	const MAX_DROP := 0.28
	var drop := 0.0
	## World ankle positions after planting (the pose is only modified while
	## the skeleton draws, so this is where to read where the feet ended up).
	var planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

	func _process_modification() -> void:
		if body == null:
			return
		weight = move_toward(weight, 1.0 if body.foot_plant else 0.0, 0.1)
		if weight <= 0.0 or not body.is_inside_tree():
			drop = 0.0
			return
		var sk := get_skeleton()
		var legs := [[sk.find_bone("LeftUpperLeg"), sk.find_bone("LeftLowerLeg"), sk.find_bone("LeftFoot")],
			[sk.find_bone("RightUpperLeg"), sk.find_bone("RightLowerLeg"), sk.find_bone("RightFoot")]]
		var hips := sk.find_bone("Hips")
		if hips < 0 or -1 in legs[0] or -1 in legs[1]:
			return
		var xf := sk.global_transform
		var scale := xf.basis.get_scale().y
		var space := body.get_world_3d().direct_space_state
		var deltas := []
		var root_y := body.global_position.y
		for leg in legs:
			var f: Vector3 = xf * sk.get_bone_global_pose(leg[2]).origin
			var q := PhysicsRayQueryParameters3D.create(Vector3(f.x, root_y + 0.55, f.z), Vector3(f.x, root_y - 0.45, f.z))
			q.exclude = body.plant_exclude
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.5:
				deltas.append(0.0)
				continue
			# How far the ankle must move (world, metres): up into a rise, down into a dip.
			var lift: float = (hit.position as Vector3).y + ANKLE * scale - f.y
			deltas.append(clampf(lift, -MAX_DROP, 0.35) if f.y - root_y < 0.25 * scale else 0.0)   # a raised foot (stepping) is left alone
		var want := minf(minf(deltas[0], deltas[1]), 0.0)
		drop = lerpf(drop, want, 0.35)
		var d := drop * weight / scale
		sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + Vector3(0, d, 0))
		for k in 2:
			var leg: Array = legs[k]
			var f: Vector3 = sk.get_bone_global_pose(leg[2]).origin
			var target := f + Vector3(0, (float(deltas[k]) * weight) / scale - d, 0)
			if absf(target.y - f.y) > 0.004:
				var foot_basis := sk.get_bone_global_pose(leg[2]).basis
				_reach(sk, leg, target)
				_set_global_basis(sk, leg[2], foot_basis)
			planted[k] = xf * sk.get_bone_global_pose(leg[2]).origin


## Holds the arms (and the set of the chest) in one animation's pose while another walks.
class UpperPose:
	extends SkeletonModifier3D
	const BONES := {"LeftShoulder": 1.0, "LeftUpperArm": 1.0, "LeftLowerArm": 1.0, "LeftHand": 1.0, "RightShoulder": 1.0, "RightUpperArm": 1.0, "RightLowerArm": 1.0, "RightHand": 1.0,
		"Spine": 0.5, "Chest": 0.6, "UpperChest": 0.6, "Head": 0.8}
	var body: ExplorerBody
	var weight := 0.0
	var _anim: Animation
	var _name := ""
	var _tracks := {}

	func _process_modification() -> void:
		if body == null:
			return
		var want := body.upper_pose
		if want == "" and body.carry_pose != "" and not body.busy() and not (body.current.begins_with("Sit") or body.current.begins_with("Sleep") or body.current.begins_with("Kneel")):
			want = body.carry_pose
		weight = move_toward(weight, 1.0 if want != "" else 0.0, 0.14)
		if weight <= 0.0:
			return
		var sk := get_skeleton()
		if want != "" and want != _name:
			_name = want
			_anim = body.anim.get_animation(_name) if body.anim and body.anim.has_animation(_name) else null
			_tracks.clear()
			for t in _anim.get_track_count() if _anim else 0:
				var b := str(_anim.track_get_path(t)).get_slice(":", 1)
				if _anim.track_get_type(t) == Animation.TYPE_ROTATION_3D and BONES.has(b):
					_tracks[sk.find_bone(b)] = [t, BONES[b]]
		if _anim == null:
			return
		for i: int in _tracks:
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(_anim.rotation_track_interpolate(_tracks[i][0], body.upper_time), weight * float(_tracks[i][1])))


## Closes a hand round whatever is in it: the peaceful clips have open hands. (What is in a hand hangs from a
## BoneAttachment3D there: a sword, a spear, a mug, a lantern, a bow, a book.)
class Grip:
	extends SkeletonModifier3D
	const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Little"]
	const JOINTS := ["Metacarpal", "Proximal", "Intermediate", "Distal"]
	static var _fist := {}            # bone name -> rotation, out of a clip that has fists
	var _bones := {"Left": [], "Right": []}
	var _full := {"Left": false, "Right": false}
	var _look := 0.0

	func _ready() -> void:
		var sk := get_skeleton()
		if _fist.is_empty():
			var a: Animation = load(ANIM_DIR + "Sword_Idle.res")
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					_fist[str(a.track_get_path(t)).get_slice(":", 1)] = a.track_get_key_value(t, 0)
		for side: String in _bones:
			for f: String in FINGERS:
				for j: String in JOINTS:
					var i := sk.find_bone(side + f + j)
					if i >= 0 and _fist.has(side + f + j):
						_bones[side].append([i, _fist[side + f + j]])
		check()

	## Looks what is in the hands (by itself, four times a second).
	func check() -> void:
		for side: String in _full:
			_full[side] = false
		for c in get_skeleton().get_children():
			if c is BoneAttachment3D and c.bone_name in ["LeftHand", "RightHand"]:
				for held: Node in c.get_children():
					if held is Node3D and held.visible:
						_full[c.bone_name.trim_suffix("Hand")] = true

	func _process_modification() -> void:
		_look -= get_process_delta_time()
		if _look <= 0.0:
			_look = 0.25
			check()
		var sk := get_skeleton()
		for side: String in _full:
			if _full[side]:
				for b: Array in _bones[side]:
					sk.set_bone_pose_rotation(b[0], b[1])


## Leans the upper body to aim up or down (SkeletonModifier3D, after the animation).
class AimLean:
	extends SkeletonModifier3D
	var body: ExplorerBody

	func _process_modification() -> void:
		if body == null or absf(body.aim_pitch) < 0.001:
			return
		var sk := get_skeleton()
		for b in [["Spine", 0.3], ["Chest", 0.35], ["UpperChest", 0.35]]:
			var i := sk.find_bone(b[0])
			if i < 0:
				continue
			# Pitch about the character's right (-X) axis, expressed in the bone's parent space.
			var parent := sk.get_bone_parent(i)
			var pg := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
			var axis := (pg.basis.inverse() * Vector3(-1, 0, 0)).normalized()
			var pose := sk.get_bone_pose_rotation(i)
			sk.set_bone_pose_rotation(i, Quaternion(axis, body.aim_pitch * b[1]) * pose)


## Turns the neck and the head by body.head_turn, on top of whatever the movement does with them.
class HeadTurn:
	extends SkeletonModifier3D
	const SHARE := [["Neck", 0.4], ["Head", 0.6]]
	var body: ExplorerBody

	func _process_modification() -> void:
		if body == null:
			return
		var sk := get_skeleton()
		var yaw := deg_to_rad(body.head_turn.x)
		var pitch := deg_to_rad(body.head_turn.y)
		var side := Vector3(-cos(yaw), 0, sin(yaw))       # their right, once they have turned
		for b: Array in SHARE:
			var i := sk.find_bone(b[0])
			if i < 0:
				continue
			var k: float = b[1]
			var turn := Basis(side, pitch * k) * Basis(Vector3.UP, yaw * k)
			var parent := sk.get_bone_parent(i)
			var held := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
			sk.set_bone_pose_rotation(i, (held.inverse() * turn * held).get_rotation_quaternion() * sk.get_bone_pose_rotation(i))


## Hats (tools/blender/hats.py): which piece of hats.glb, which outfit colour dyes it, and its own.
const HAT_PIECES := {"hat": ["Felt", "hat_color", Color(0.3, 0.22, 0.15)], "cap": ["Cap", "cap_color", Color(0.3, 0.2, 0.15)],
	"chef_hat": ["Chef", "hat_color", Color(0.80, 0.78, 0.72)], "coif": ["Coif", "coif_color", Color(0.80, 0.77, 0.70)],
	"turban": ["Turban", "turban_color", Color(0.62, 0.24, 0.10)], "safa": ["Safa", "turban_color", Color(0.62, 0.24, 0.10)],
	"headwrap": ["Headwrap", "headwrap_color", Color(0.9, 0.9, 0.9)], "headwrap_white": ["HeadwrapWhite", "headwrap_color", Color(0.62, 0.61, 0.58)]}
const HATS_FILE := "res://assets/character/hats"
## (Turbans have a file of their own, tools/creatures/refmodel/costumes/kesar.py.)
const TURBANS_FILE := "res://assets/character/turban"
const TURBANS := ["Turban", "Safa"]
## (And so have the headcloths of Kwaeso, kwaeso.py beside it; those keep the colours they were woven in.)
const HEADWRAPS := {"Headwrap": "res://assets/character/headwrap", "HeadwrapWhite": "res://assets/character/headwrap_white"}
static var _hats := {}


static func _hat_file(piece: String) -> String:
	return HEADWRAPS.get(piece, TURBANS_FILE if piece in TURBANS else HATS_FILE)


static func hat_mesh(piece: String) -> Mesh:
	if not _hats.has(piece):
		var scene := (load(_hat_file(piece) + ".glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_hats[piece if piece in HEADWRAPS else String(mi.name)] = mi.mesh
		scene.free()
	return _hats.get(piece)


func _add_hat(piece: String, col: Color) -> void:
	var head := _attach("Head")
	_outfit_nodes.append(head)
	var file := _hat_file(piece)
	var turn := float(outfit.get("turn", 0.0)) if piece == "Headwrap" else 0.0
	var key := "hat:%s%s%.2f" % [file.get_file(), _key(col), turn]
	if not _mat_cache.has(key) and piece in HEADWRAPS:
		var w := ShaderMaterial.new()          # (the same weave as her dress, so the same shader)
		w.shader = preload("res://shaders/spatial_costume.gdshader")
		w.set_shader_parameter("look", load(file + "_albedo.png"))
		w.set_shader_parameter("bumps", load(file + "_normal.png"))
		w.set_shader_parameter("stuff", load(file + "_mask.png"))
		w.set_shader_parameter("tint", col)
		w.set_shader_parameter("threads", 420.0)
		w.set_shader_parameter("turn", turn)
		_mat_cache[key] = w
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(file + "_albedo.png")
		m.albedo_color = Color(col.r * 1.1, col.g * 1.1, col.b * 1.1)      # (the picture is a light grey)
		m.normal_enabled = true
		m.normal_texture = load(file + "_normal.png")
		m.roughness = 0.94
		m.metallic_specular = 0.25
		_mat_cache[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = hat_mesh(piece)
	mi.material_override = _mat_cache[key]
	head.add_child(mi)


## Props for villagers: hats, apron, beard, cane, basket, hammer, hair bun.
func _add_villager_props(acc: Array) -> void:
	carry_pose = "Staff_Idle" if "spear" in acc else ""
	for kind: String in HAT_PIECES:
		if kind in acc:
			_add_hat(HAT_PIECES[kind][0], outfit.get(HAT_PIECES[kind][1], HAT_PIECES[kind][2]))
	if "spear" in acc:
		var hand4 := _attach("RightHand")
		var sp := Node3D.new()
		sp.position = Vector3(-0.01, 0.08, 0.02)
		sp.rotation = Vector3(0, 0, PI * 0.5)
		hand4.add_child(sp)
		var pole := WeaponModels.build("spear")
		pole.position.y = -0.5        # held high, its foot on the ground
		sp.add_child(pole)
	if "staff" in acc:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.014
		cyl.bottom_radius = 0.017
		cyl.height = 1.7
		_piece(self, cyl, _fabric(Color(0.25, 0.2, 0.18), 0.8), Vector3(-0.3, 0.85, 0.15), Vector3(0.05, 0, 0.05))
		_piece(self, WeaponModels._ball(0.045), WeaponModels.brass(), Vector3(-0.343, 1.72, 0.193))
	if ("satchel" in acc or "shoulder_bag" in acc) and costume_part("satchel") == null:
		_add_shoulder_bag()
	if "book" in acc:
		var lh := _attach("LeftHand")
		var red := _fabric(Color(0.40, 0.13, 0.10), 0.7)
		for y in [-0.018, 0.018]:
			_piece(lh, _box(Vector3(0.155, 0.005, 0.215)), red, Vector3(0, 0.08 + y, 0.04))
		_piece(lh, _box(Vector3(0.006, 0.040, 0.215)), red, Vector3(-0.077, 0.08, 0.04))
		_piece(lh, _box(Vector3(0.142, 0.031, 0.200)), _fabric(Color(0.82, 0.77, 0.64), 0.95), Vector3(0.003, 0.08, 0.04))
	if "vest" in acc or "bodice" in acc:
		_add_vest(outfit.get("vest_color", Color(0.3, 0.19, 0.12)), "bodice" in acc)
	if "skirt" in acc:
		_add_skirt(outfit.get("skirt_color", Color(0.27, 0.19, 0.14)))
	if "belt" in acc:
		_add_belt("skirt" in acc)
	if "apron" in acc and not String(outfit.get("costume", "")).begins_with("kimono") and not String(outfit.get("costume", "")).begins_with("folk"):
		_add_apron(outfit.get("apron_color", Color(0.9, 0.88, 0.82)))
	if "braid" in acc:
		_add_braid(outfit.get("hair", Color(0.85, 0.7, 0.42)), outfit.get("braid_tie", Color(0.55, 0.12, 0.1)))
	if "cane" in acc:
		# Held upright at the right side (character's right is -X).
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.017
		cyl.bottom_radius = 0.014
		cyl.height = 0.92
		_piece(self, cyl, _fabric(Color(0.32, 0.2, 0.1), 0.8), Vector3(-0.3, 0.46, 0.12), Vector3(0.05, 0, 0.06))
	if "hammer" in acc:
		var hand2 := _attach("RightHand")
		var handle := CylinderMesh.new()
		handle.top_radius = 0.016
		handle.bottom_radius = 0.016
		handle.height = 0.4
		var h := Node3D.new()
		h.position = Vector3(0, 0.08, 0.02)
		h.rotation = Vector3(0, 0, PI * 0.5)
		hand2.add_child(h)
		_piece(h, handle, _fabric(Color(0.35, 0.22, 0.12)), Vector3(0, 0.1, 0))
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color(0.25, 0.25, 0.27)
		iron.metallic = 0.8
		iron.roughness = 0.5
		_piece(h, _box(Vector3(0.14, 0.06, 0.06)), iron, Vector3(0, 0.3, 0))
	if "basket" in acc:
		var hand3 := Node3D.new()   # carried at the left hip
		hand3.position = Vector3(0.33, 0.78, 0.05)
		add_child(hand3)
		var bk := CylinderMesh.new()
		bk.top_radius = 0.16
		bk.bottom_radius = 0.12
		bk.height = 0.14
		var wicker := _fabric(Color(0.55, 0.4, 0.22), 1.0)
		_piece(hand3, bk, wicker, Vector3.ZERO)
		_piece(hand3, _torus(0.12, 0.135), wicker, Vector3(0, 0.12, 0), Vector3(0, 0, PI * 0.5))
		var bread := CapsuleMesh.new()
		bread.radius = 0.04
		bread.height = 0.18
		_piece(hand3, bread, _fabric(Color(0.75, 0.52, 0.25)), Vector3(0.0, 0.07, 0.03), Vector3(0, 0, PI * 0.5))
