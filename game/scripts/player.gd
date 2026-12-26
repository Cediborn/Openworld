class_name Player
extends CharacterBody3D
## Third-person explorer. Keyboard and mouse on PC, joystick and buttons on phone.
## Speeds come from data/game_config.json. Animations follow the real speed.

const LOOK_SENS := 0.0025
## Slopes whose normal points up more than this (cos 72°) can be scrambled up.
const SCRAMBLE_MIN_NORMAL_Y := 0.31
const SCRAMBLE_SPEED := 2.6
## Speed (m/s) at which each animation looks right at normal playback rate.
const ANIM_SPEED := {"Walk": 1.45, "Jog_Fwd": 3.6, "Sprint": 6.2}

var walk_speed := 2.2
var jog_speed := 4.6
var sprint_speed := 7.5
var jump_velocity := 5.0
var gravity := 18.0
var camera_distance := 4.0

var move_input := Vector2.ZERO     # set by touch joystick
## Stick and keys together this frame (what the player is trying to do, even when blocked).
var move_intent := Vector2.ZERO
var look_input := Vector2.ZERO     # set by touch drag, consumed each frame
var sprint_held := false
var jump_pressed := false

var yaw := 0.0
var pitch := -0.2
var cam_pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var body: ExplorerBody
var air_time := 0.0
var land_timer := 0.0

## Emitted whenever health changes (for the HUD).
signal health_changed(health: float, max_health: float)
## Emitted when health reaches zero; the world respawns the player.
signal died
## Emitted on each hit taken, with true when it is lava burning.
signal hurt(burn: bool)

var data: WorldData          # injected by the world, for lava checks
var combat: Dictionary = {}
var max_health := 100.0
var health := 100.0
var dead := false
var attack_pressed := false   # set by the touch attack button
var technique_pressed := false   # the technique button, or Z
var oath_pressed := false        # the Oath button, or O
var oath_next_pressed := false   # the next Oath power on that button, or I
var dodge_pressed := false    # set by the touch dodge button
var block_held := false       # set by the touch block button
var potion_pressed := false   # set by the touch potion button
var gun_toggle_pressed := false  # G / touch gun button: draw or holster the shotgun
var reload_pressed := false      # R / touch reload button
var aim_held := false            # touch: hold to aim (PC: right mouse while the pistol is drawn)
var whistle_pressed := false     # T / touch horse button: whistle for your horse
## Keyboard combat: A swings the sword, S shoots, D defends (holds a block).
## Each one puts away the other weapon first if it is out.
var sword_key_pressed := false
var shoot_key_pressed := false
var _shot_queued := 0.0          # S with the pistol holstered: draw it, then fire
## The pump-action shotgun (see Firearm); null until the world sets it up.
var gun: Firearm
## The bow (null until the world sets it up), and everything you could draw: `gun` is the one in hand.
var bow: Bow
var guns: Array = []


var _armed := false      # has anything been drawn yet


## What the gun button would bring out while nothing is in your hands: what you had last, to
## begin with the bow if you have one. Null with nothing to shoot with.
func at_hand() -> Firearm:
	var have := guns.filter(func(g: Firearm) -> bool: return g.owned())
	if have.is_empty():
		return null
	return gun if _armed and gun in have else have[0]


## The gun button: what is at hand, then the next, then away.
func next_gun() -> void:
	var have := guns.filter(func(g: Firearm) -> bool: return g.owned())
	if have.is_empty():
		gun.toggle()   # says you have nothing to shoot with
		return
	if not gun.drawn:
		gun = at_hand()
		_armed = true
		gun.set_drawn(true)
		return
	var i := have.find(gun)
	gun.set_drawn(false)
	gun = have[(i + 1) % have.size()]
	if i + 1 < have.size():
		gun.set_drawn(true)
	gun.ammo_changed.emit()
## Emitted when the explorer whistles for a horse.
signal whistled
var since_damage := 99.0
var since_attack := 99.0
var burn_tick := 0.0
var damage_mult := 1.0
## Weapon traits (Gear): swing speed, blade reach, element ("frost", "fire",
## "drain" or ""), staggers what it hits; and how fast your armour lets you move.
var weapon_speed := 1.0
var weapon_reach := 1.0
var weapon_element := ""
var weapon_stagger := false
var move_mult := 1.0
## Damage taken is multiplied by this (armour); per-element extra factors below.
var armor_mult := 1.0
var resist := {"frost": 1.0, "fire": 1.0}
## Camera look speed multiplier from the settings menu.
var look_mult := 1.0
## Set by the Story node while a conversation is open: no attacking or moving.
var in_conversation := false:
	set(yes):
		in_conversation = yes
		if camera:      # (no marks over people's heads while somebody is talking)
			camera.set_cull_mask_value(Villager.MARKER_LAYER, not yes)
## The chair, bench or bed you're on (null when standing). Moving, jumping,
## attacking or dodging gets you up again.
var seat: Node3D
var _stand_at := Vector3.ZERO
## How far the sitting pose sinks so the hips rest on a 0.46 m seat.
const SIT_DROP := -0.05

# Sword combo state. Each swing comes from combat.combo in game_config.json:
# the animation, when the blade is "live" (fractions of the clip) and how far
# the explorer steps in. Damage is dealt only where the blade's real path
# crosses a creature's body, so hits land when the sword visibly connects.
var swing := -1               # index into the combo, -1 when not attacking
var swing_t := 0.0            # seconds into the current swing
var swing_len := 0.0
var swing_queued := false
var swing_hit := {}           # creatures already struck by this swing
var swing_yaw := 0.0          # facing locked for the swing
var swing_step := Vector3.ZERO
var prev_blade: Array = []
var combo_reset := 0.0
var dodge_t := -1.0
var dodge_dir := Vector3.ZERO
var blocking := false
var heal_left := 0.0
## Called to use a healing potion; returns true if one was used (set by the world).
var use_potion: Callable
## How many healing things you carry (set by the world; the touch button counts them).
var healing_left: Callable
## Emitted when a swing connects (for sounds and effects).
signal struck(target: Node3D, pos: Vector3)
## Emitted when a blocked hit is absorbed.
signal blocked_hit
## Stepped or fell into water (for the splash).
signal splashed
## How deep the water is where you stand (0 on land); you wade slower in it.
var water_depth := 0.0
## Emitted when a swing starts (combo index) and when a dodge roll starts.
signal swung(index: int)
signal dodged
var trail: SwordTrail

# Riding (see Horse and Stable; tuning in data/horses.json "ride").
## The horse being ridden, or null.
var horse: Horse
## Riding tuning, set by the Stable.
var ride: Dictionary = {}
var ride_speed := 0.0
var ride_yaw := 0.0
var _turn_rate := 0.0   # smoothed turning speed while riding (rad/s)
var _foot_shape: CollisionShape3D
var _horse_shape: CollisionShape3D
## 0..1: how far the camera has moved in to the aiming position.
var _aim_blend := 0.0
const AIM_CAMERA_DISTANCE := 2.1
## Emitted when getting on (true) or off (false) a horse.
signal ridden(on: bool)
## A short message for the screen (e.g. no room to get off the horse).
signal said(text: String)

# ---------- Unarmed fighting (the Pit, see FightClub) ----------
## Fight rules while in the ring (data/fight_club.json); empty outside a match.
var brawl: Dictionary = {}
## The opponent (a Brawler) while brawling.
var brawl_target: Node3D
## Damage multiplier for fists and feet (iron knuckles).
var brawl_mult := 1.0
var kick_pressed := false        # C / K, touch "kick" in the ring
var crouch_pressed := false      # C outside the ring: crouch into a slide (sprinting downhill)
var heavy_pressed := false       # X, touch "heavy" in the ring
var strike := ""                 # move being thrown ("" = none)
var strike_t := 0.0
var strike_len := 0.0
var strike_landed := false
var strike_queued := ""
var _punch_i := 0
var _kick_i := 0
var _strike_chain := 0.0
var strike_step := Vector3.ZERO   # stepping in behind a strike
var _last_kind := ""             # "punch" or "kick": combos alternate within a kind
var guarding := false
var slip_t := -1.0
var floored := false             # knocked down in the ring: no control
## Something that takes over movement (a boat, fishing): controller.control(player, stick, delta).
## It also has a give_up() for when you are suddenly gone from it (see let_go).
var controller: Node = null
## Touch button captions while a controller is active ({"attack": "REEL", "dodge": "STOP"}).
var touch_labels: Dictionary = {}
## The touch attack button is being held (reeling in a fish).
var attack_held := false
var max_stamina := 100.0
## Breath in the ring: strikes, slips and blocked hits spend it; it comes back
## when you stop throwing (slower behind your guard). Tired, you hit softer.
var stamina := 100.0
## Seconds of Well Rested left (a sunset on the pier with Mira): health and swimming stamina come back faster.
var well_rested := 0.0
## Seconds left to land a counter (after a block or a slip): it hits harder.
var counter_t := 0.0
var _downs := 0
## Camera shake (metres), decays; heavy hits set it.
var shake := 0.0
var _cam_idle := 0.0              # seconds since you last turned the camera (combat framing)
## Knocked out in the ring (FightClub ends the match).
signal knocked_out
## Knocked down but not out (gets back up).
signal knocked_down
## A fist or foot landed: (target, move id, damage).
signal landed(target: Node3D, move: String, damage: float)


func setup(config: Dictionary) -> void:
	walk_speed = config.get("walk_speed", walk_speed)
	jog_speed = config.get("jog_speed", jog_speed)
	sprint_speed = config.get("sprint_speed", sprint_speed)
	jump_velocity = config.get("jump_velocity", jump_velocity)
	gravity = config.get("gravity", gravity)
	camera_distance = config.get("camera_distance", camera_distance)
	combat = config.get("combat", {})
	max_health = combat.get("max_health", 100.0)
	health = max_health
	swim_cfg = config.get("swim", {})
	climb_cfg = config.get("climb", {})
	stamina_climb = float(climb_cfg.get("stamina", 100.0))
	slide_cfg = config.get("slide", {})
	stamina_swim = float(swim_cfg.get("stamina", 100.0))
	breath = float(swim_cfg.get("breath", 28.0))


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	_foot_shape = col
	# The horse's body while riding: a capsule lying along its back.
	_horse_shape = CollisionShape3D.new()
	var hc := CapsuleShape3D.new()
	hc.radius = 0.3
	hc.height = 1.9
	_horse_shape.shape = hc
	_horse_shape.position.y = 1.15
	_horse_shape.disabled = true
	add_child(_horse_shape)
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(58)

	FaceLife.you = self
	body = ExplorerBody.new()
	add_child(body)
	body.rotation.y = PI   # face away from the camera at spawn

	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	cam_pivot.top_level = true
	cam_pivot.global_position = global_position + Vector3(0, 1.6, 0)
	spring = SpringArm3D.new()
	spring.spring_length = camera_distance
	spring.margin = 0.3
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	spring.shape = probe
	spring.add_excluded_object(get_rid())
	cam_pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.far = 5000.0
	camera.position.x = 0.55   # over-the-shoulder
	spring.add_child(camera)
	camera.current = true
	fx = ImpactFx.new()
	add_child(fx)
	oath = OathPowers.new()
	oath.player = self
	add_child(oath)
	trail = SwordTrail.new()
	trail.body = body
	add_child(trail)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_cam_idle = 0.0
		yaw -= event.relative.x * LOOK_SENS * look_mult
		pitch = clampf(pitch - event.relative.y * LOOK_SENS * look_mult, -1.2, 0.6)
	elif event is InputEventMouseButton and event.pressed and not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		attack_pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		heavy_pressed = true
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F:
		attack_pressed = true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_A:
			attack_pressed = true
			sword_key_pressed = true
		elif event.physical_keycode == KEY_S:
			shoot_key_pressed = true
		elif event.keycode == KEY_Q:
			dodge_pressed = true
		elif event.keycode == KEY_H:
			potion_pressed = true
		elif event.keycode == KEY_G:
			gun_toggle_pressed = true
		elif event.keycode == KEY_R:
			reload_pressed = true
		elif event.keycode == KEY_T:
			whistle_pressed = true
		elif event.keycode == KEY_C or event.keycode == KEY_K:
			kick_pressed = true
			if event.keycode == KEY_C:
				crouch_pressed = true
		elif event.keycode == KEY_X:
			heavy_pressed = true
		elif event.keycode == KEY_Z:
			technique_pressed = true
		elif event.keycode == KEY_O:
			oath_pressed = true
		elif event.keycode == KEY_I:
			oath_next_pressed = true


func _physics_process(delta: float) -> void:
	yaw -= look_input.x * LOOK_SENS * 1.6 * look_mult
	pitch = clampf(pitch - look_input.y * LOOK_SENS * 1.6 * look_mult, -1.2, 0.6)
	if look_input.length() > 0.5:
		_cam_idle = 0.0   # you're turning the camera yourself
	look_input = Vector2.ZERO
	if controller and is_instance_valid(controller):
		body.foot_plant = false
		var keys := Vector2(
			float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
		controller.control(self, (move_input + keys).limit_length(1.0) if not (dead or in_conversation) else Vector2.ZERO, delta)
		attack_pressed = false
		dodge_pressed = false
		jump_pressed = false
		kick_pressed = false
		heavy_pressed = false
		return

	if not mount_anim.is_empty():
		# Getting on or off a horse: nothing else happens until it's done.
		attack_pressed = false
		dodge_pressed = false
		jump_pressed = false
		kick_pressed = false
		heavy_pressed = false
		_update_mount(delta)
		return

	# Arrow keys move; W sprints (Shift still works too).
	var kb := Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	var stick: Vector2 = (move_input + kb).limit_length(1.0)
	move_intent = stick
	var running: bool = sprint_held or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SHIFT)
	var walking: bool = Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_ALT)
	var want_jump: bool = jump_pressed or Input.is_physical_key_pressed(KEY_SPACE)
	jump_pressed = false
	var want_attack := attack_pressed
	attack_pressed = false
	var want_dodge := dodge_pressed
	dodge_pressed = false
	var want_potion := potion_pressed
	potion_pressed = false
	var key_block := Input.is_physical_key_pressed(KEY_D)
	var want_block: bool = block_held or key_block or (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var want_sword_key := sword_key_pressed
	sword_key_pressed = false
	var want_shoot_key := shoot_key_pressed
	shoot_key_pressed = false
	var want_gun := gun_toggle_pressed
	gun_toggle_pressed = false
	var want_reload := reload_pressed
	reload_pressed = false
	var want_whistle := whistle_pressed
	whistle_pressed = false
	# Outside the ring X (middle mouse, the HEAVY touch button) is the heavy attack and C crouches.
	var want_heavy := heavy_pressed and brawl.is_empty()
	var want_technique := technique_pressed and brawl.is_empty()
	technique_pressed = false
	var want_oath := oath_pressed and brawl.is_empty()
	oath_pressed = false
	if oath_next_pressed:
		oath_next_pressed = false
		_next_oath()
	var want_crouch := crouch_pressed and brawl.is_empty()
	crouch_pressed = false
	since_damage += delta
	since_attack += delta
	if not brawl.is_empty():
		# In the ring: fists and feet only. S / gun button kick, X / reload button throw the heavy.
		var want_kick := kick_pressed or want_shoot_key or want_gun
		var want_heavy_ring := heavy_pressed or want_reload
		kick_pressed = false
		heavy_pressed = false
		if in_conversation or dead:
			want_kick = false
			want_heavy_ring = false
			want_attack = false
		_brawl_update(delta, want_attack, want_kick, want_heavy_ring, want_block, want_dodge)
		want_attack = false
		want_dodge = false
		want_block = false
		want_potion = false
		want_gun = false
		want_reload = false
		want_whistle = false
		want_sword_key = false
		want_shoot_key = false
		key_block = false
		want_jump = false   # fists and feet: no leaping over the ropes
		if floored:
			stick = Vector2.ZERO
	kick_pressed = false
	heavy_pressed = false
	if dead or in_conversation:
		stick = Vector2.ZERO
		want_jump = false
		want_attack = false
		want_dodge = false
		want_block = false
		want_potion = false
		want_gun = false
		want_reload = false
		want_whistle = false
		want_sword_key = false
		want_shoot_key = false
		key_block = false
		want_heavy = false
		want_technique = false
		want_oath = false
		want_crouch = false
		_shot_queued = 0.0
	if bound_t > 0.0:
		# Held where you stand (Lord Odran's order): only an oath of your own breaks it.
		bound_t = maxf(0.0, bound_t - delta)
		stick = Vector2.ZERO
		want_jump = false
		want_attack = false
		want_dodge = false
		want_heavy = false
		want_technique = false
		want_crouch = false
	if want_whistle:
		whistle()
	if seat:
		if stick.length() > 0.3 or want_jump or want_attack or want_heavy or want_dodge or not is_instance_valid(seat):
			stand_up()
		else:
			velocity = Vector3.ZERO
			if seat.has_meta("rides"):        # (a seat on something that walks takes you along)
				global_position = seat.global_transform * (_seat_ride[0] as Vector3)
				_stand_at = seat.global_transform * (_seat_ride[2] as Vector3)
				if pose_busy <= 0.0:
					body.global_transform = seat.global_transform * (_seat_ride[1] as Transform3D)
			cam_pivot.global_position = cam_pivot.global_position.lerp(global_position + Vector3(0, 1.2, 0), 1.0 - exp(-10.0 * delta))
			cam_pivot.rotation = Vector3(pitch, yaw, 0)
			return
	var wish: Vector3 = Basis(Vector3.UP, yaw) * Vector3(stick.x, 0, stick.y)
	if gun:
		if want_gun and horse == null and swing < 0:
			next_gun()
		# A (sword) and D (defend) put the pistol away so the sword is used.
		if horse == null and gun.drawn and (want_sword_key or key_block):
			gun.set_drawn(false)
		# S shoots: if the pistol is holstered, draw it and fire a moment later.
		var want_shot := false
		if want_shoot_key and horse == null and swing < 0:
			if gun.drawn:
				want_shot = true
			elif gun.owned():
				gun.set_drawn(true)
				_shot_queued = 0.25
			else:
				gun.toggle()   # says you don't have a firearm yet
		if _shot_queued > 0.0:
			_shot_queued -= delta
			if _shot_queued <= 0.0 and gun.drawn and horse == null:
				want_shot = true
		var drawn := gun.drawn and horse == null
		# With the pistol out, attack fires and block (right mouse) aims instead.
		var aim_input: bool = aim_held or (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		gun.update(delta, (want_attack or want_shot) and drawn, (aim_input or (want_block and not key_block)) and drawn, want_reload and drawn)
		if drawn:
			want_attack = false
			want_block = false
			want_heavy = false
	if horse:
		body.foot_plant = false
		_update_combat(delta, false, false, false, want_potion, wish)
		if horse:   # (a fall into lava can end the ride)
			_ride(delta, stick, wish, running, walking, want_jump)
		return
	# Deep water: swim (and dive) instead of walking; no sword fighting.
	var wet := Water.depth_at(global_position) if not Water.bodies.is_empty() else 0.0
	if wet > 0.12 and water_depth <= 0.12:
		splashed.emit()
	water_depth = wet
	if _swim_check(wet):
		_update_combat(delta, false, false, false, want_potion, wish)
		_swim(delta, stick, wish, running, want_jump, want_dodge or want_crouch, wet)
		return
	stamina_swim = minf(float(swim_cfg.get("stamina", 100.0)), stamina_swim + float(swim_cfg.get("land_regen", 30.0)) * delta)
	breath = minf(float(swim_cfg.get("breath", 28.0)), breath + float(swim_cfg.get("breath_regen", 12.0)) * delta * 2.0)
	# Climbing: push into rock too steep to walk. While on the rock nothing slides you.
	if _climb_check(stick, wish):
		_update_combat(delta, false, false, false, want_potion, wish)
		if _rope.is_empty():
			_rock_climb(delta, stick, want_jump, want_dodge or want_crouch)
		else:
			_rope_climb(delta, stick, want_jump, want_dodge or want_crouch)
		return
	if is_on_floor():
		stamina_climb = minf(float(climb_cfg.get("stamina", 100.0)), stamina_climb + float(climb_cfg.get("ground_regen", 30.0)) * delta)
	# Sliding down a slope (on its own on steep snow and scree, or crouching from a downhill sprint).
	if _slide_check(stick, wish, running, want_dodge or want_crouch, wet):
		_update_combat(delta, false, false, false, want_potion, wish)
		_slide(delta, stick, wish, want_jump)
		return
	if want_technique and not dead and stagger_t <= 0.0 and dodge_t < 0.0 and not move_id.begins_with("tech:"):
		use_technique(wish)
		want_attack = false
		want_heavy = false
	if want_oath and not dead and not move_id.begins_with("oath:"):
		use_oath(wish)
		want_attack = false
		want_heavy = false
		want_dodge = false
	_update_combat(delta, want_attack, want_dodge, want_block, want_potion, wish, want_heavy)

	# Push the stick a little to walk, all the way to jog; sprint button to run.
	var speed := 0.0
	var amount := stick.length()
	if amount > 0.05:
		if running and not blocking:
			speed = sprint_speed
		elif walking:
			speed = walk_speed
		elif amount < 0.6:
			speed = walk_speed * clampf(amount / 0.6, 0.4, 1.0)
		else:
			speed = jog_speed
		speed *= move_mult
	if swing >= 0:
		speed *= combat.get("attack_move_factor", 0.3)
	if stagger_t > 0.0:
		speed *= 0.2
	if not brawl.is_empty():
		speed = minf(speed, float(brawl.player.get("move_speed", 2.4))) * (0.25 if strike != "" or guarding else 1.0)
		want_jump = false
	if blocking or (gun and gun.drawn and (gun.aiming or gun.reloading())):
		speed = minf(speed, walk_speed)
	var in_lava := _in_lava()
	if in_lava:
		speed *= combat.get("lava_speed_factor", 0.55)
	speed *= lerpf(1.0, 0.5, clampf(wet / 0.9, 0.0, 1.0))   # wading
	if is_on_floor() and amount > 0.05:
		var fn := get_floor_normal()
		if wish.normalized().dot(Vector3(fn.x, 0, fn.z)) < -0.1:   # uphill: steeper is slower
			speed *= lerpf(1.0, 0.55, clampf((rad_to_deg(acos(clampf(fn.y, -1.0, 1.0))) - 25.0) / 33.0, 0.0, 1.0))
	var target := wish.normalized() * speed if amount > 0.05 else Vector3.ZERO
	if swing >= 0:
		target += swing_step
	if strike != "" and strike_t < strike_len * 0.35:
		target += strike_step
	if dodge_t >= 0.0:
		target = dodge_dir * combat.get("dodge_speed", 7.5) * perk("roll") * (1.0 - smoothstep(0.35, 0.6, dodge_t))
	var accel: float = 14.0 if is_on_floor() else 3.0
	if dodge_t >= 0.0 or move.has("lunge"):
		accel = 40.0
	if move.has("dash"):
		accel = 400.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta * 4.0)
	velocity.z = move_toward(velocity.z, target.z, accel * delta * 4.0)
	var was_air := air_time
	if is_on_floor():
		if air_time > 0.35:
			land_timer = 0.25
		air_time = 0.0
		if want_jump and not body.busy() and swing < 0:
			velocity.y = jump_velocity
			body.play("Jump_Start", 0.08)
	else:
		air_time += delta
		velocity.y -= gravity * delta
	move_and_slide()
	# Landing on a steep slope (or fast) goes straight into a slide.
	if is_on_floor() and was_air > 0.3:
		_landed_on_slope(stick)
	# Scramble up slopes that are steep but not cliffs, so you can always climb
	# out of hollows and craters by pushing towards the slope.
	if is_on_wall() and amount > 0.3 and not is_on_floor():
		var n := get_wall_normal()
		if n.y > SCRAMBLE_MIN_NORMAL_Y and wish.dot(-Vector3(n.x, 0, n.z).normalized()) > 0.3:
			velocity.y = maxf(velocity.y, SCRAMBLE_SPEED)

	var flat := Vector2(velocity.x, velocity.z)
	if not brawl.is_empty() and is_instance_valid(brawl_target) and not floored:
		var to := brawl_target.global_position - global_position
		body.rotation.y = lerp_angle(body.rotation.y, atan2(to.x, to.z), 1.0 - exp(-16.0 * delta))
	elif swing >= 0:
		if move.get("spin", 0.0) <= 0.0:
			body.rotation.y = lerp_angle(body.rotation.y, swing_yaw, 1.0 - exp(-22.0 * delta))
	elif blocking or (gun and gun.drawn and (gun.aiming or gun.cooldown > 0.0)):
		body.rotation.y = lerp_angle(body.rotation.y, yaw + PI, 1.0 - exp(-14.0 * delta))
	elif dodge_t >= 0.0:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dodge_dir.x, dodge_dir.z), 1.0 - exp(-25.0 * delta))
	elif flat.length() > 0.3:
		var face: float = atan2(flat.x, flat.y)
		body.rotation.y = lerp_angle(body.rotation.y, face, 1.0 - exp(-10.0 * delta))
	_animate(flat.length(), delta)
	body.foot_plant = is_on_floor() and air_time <= 0.05 and dodge_t < 0.0 and not floored
	if body.plant_exclude.is_empty():
		body.plant_exclude = [get_rid()]
	_update_camera(delta)


## Follows the explorer with the camera (the ring's two-shot, aiming over the shoulder, shake).
func _update_camera(delta: float) -> void:
	var follow := global_position + Vector3(0, 1.6, 0)
	if not brawl.is_empty() and is_instance_valid(brawl_target):
		follow = _combat_camera(delta)
	shake = move_toward(shake, 0.0, delta * 0.8)
	camera.h_offset = randf_range(-shake, shake)
	camera.v_offset = randf_range(-shake, shake) * 0.6
	var aim_k := 1.0 if gun and gun.drawn and gun.aiming else 0.0
	_aim_blend = move_toward(_aim_blend, aim_k, delta * 5.0)
	# Over the right shoulder while aiming, so the crosshair isn't behind your head.
	follow += Basis(Vector3.UP, yaw) * Vector3(0.55, 0.05, 0) * _aim_blend
	cam_pivot.global_position = cam_pivot.global_position.lerp(follow, 1.0 - exp(-18.0 * delta))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)
	if brawl.is_empty():
		spring.spring_length = lerpf(camera_distance, AIM_CAMERA_DISTANCE, _aim_blend)
	body.aim_pitch = lerpf(body.aim_pitch, clampf(pitch + 0.12, -0.9, 0.9) * aim_k, 1.0 - exp(-14.0 * delta))


# ---------- Combat ----------

## Moves the camera pivot towards `target` (controllers use it).
func follow_camera(target: Vector3, delta: float) -> void:
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, 1.0 - exp(-12.0 * delta))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)
	spring.spring_length = lerpf(spring.spring_length, camera_distance, 1.0 - exp(-4.0 * delta))


func _hips_world() -> Vector3:
	var i := body.skeleton.find_bone("Hips") if body.skeleton else -1
	return body.skeleton.global_transform * body.skeleton.get_bone_global_pose(i).origin if i >= 0 else global_position + Vector3(0, 0.9, 0)


## The ring camera: aims between you and your opponent, pulls back as you
## part, and (until you turn it yourself) swings round to a three-quarter view
## behind your shoulder so both of you stay in frame. The spring arm keeps it
## off the walls and barrier.
func _combat_camera(delta: float) -> Vector3:
	var o := brawl_target.global_position
	var to := (o - global_position) * Vector3(1, 0, 1)
	var d := to.length()
	_cam_idle += delta
	if _cam_idle > 1.2 and d > 0.3:
		var f := to / d
		var want := atan2(-f.x, -f.z) + 0.55
		yaw = lerp_angle(yaw, want, 1.0 - exp(-2.2 * delta))
		pitch = lerpf(pitch, -0.28, 1.0 - exp(-2.0 * delta))
	spring.spring_length = lerpf(spring.spring_length, clampf(3.4 + d * 0.7, 3.4, 5.6), 1.0 - exp(-4.0 * delta))
	return global_position.lerp(o, 0.4) + Vector3(0, 1.4, 0)


func _in_lava() -> bool:
	if data == null:
		return false
	var p := global_position
	return p.y < WorldData.LAVA_LEVEL + 0.05 and data.zone(p.x, p.z)[2] > 0.3


## The move being swung (empty when not attacking); see data/game_config.json "moves".
var move: Dictionary = {}
var move_id := ""
## Light ("L") and heavy ("H") inputs of the combo so far, and one buffered input.
var combo_seq := ""
var _queued := ""
var swing_live: Array = [0.3, 0.55]
var since_dodge := 99.0
## Seconds left reeling from a heavy blow (no attacks or rolls).
var stagger_t := 0.0
var _spin_cd := 0.0
var _spin_from := 0.0
var _variant_n := {}
var _swings := 0
## "normal", "quick" or "long" (the equipped weapon's style; Gear sets it).
var weapon_style := "normal"
## A move started: its id and "light" / "heavy" (sounds).
signal swung_move(id: String, kind: String)
## The blade met a raised guard or shield.
signal struck_shield(target: Node3D, pos: Vector3)
## A blow turned aside by a guard raised at the right moment.
signal parried(from: Node3D)

## What the hero's class adds (Hero.class_of(hero).perks; Gear sets it).
var perks: Dictionary = {}
## Is there a shield on the arm? (Gear sets it: knights, with a one-handed weapon.)
var has_shield := false
## Effects where blows land (made with the player).
var fx: ImpactFx
## Seconds a blow holds both fighters still (hit-stop).
var _hold_t := 0.0
## Seconds since the guard went up, and how long a riposte stays open after a parry.
var _guard_age := 99.0
var riposte_t := 0.0
## The second blade of a pair, a moment behind the first: [[target, damage, seconds left], ...].
var _echoes: Array = []


func perk(name: String, fallback := 1.0) -> float:
	return float(perks.get(name, fallback))


## What the blade is made to hurt ("blight": whatever the Breach has touched; Gear sets it).
var weapon_bane := ""
## Hits landed in a row (perk "flow") and seconds until the row is broken.
var _flow := 0
var _flow_t := 0.0
## Seconds left to use the opening from rolling through a blow (perk "slip").
var opening_t := 0.0
## Seconds until "Stand Your Ground" can save you again.
var last_stand_cd := 0.0
signal stood_ground


## What makes a blow on this foe harder: its state, yours, and the skills you have learned.
func blow_mult(cr: Node3D) -> float:
	var m := 1.0
	if cr.has_method("is_staggered") and cr.is_staggered():
		m *= perk("reeling")
	if health < max_health * 0.35:
		m *= perk("low")
	if perks.has("flow"):
		m *= 1.0 + float(perks.flow) * mini(_flow, 5)
	if opening_t > 0.0:
		m *= perk("slip")
		opening_t = 0.0
	if cr is Creature:
		m *= perk("beast")
	if weapon_bane == "blight" and cr.get("blighted") == true:
		m *= 1.25
	return m * oath.after_step() * oath.against(cr)


## A blow of yours landed: what the skills give back.
func landed_blow(cr: Node3D) -> void:
	oath.count_blow(cr)
	_flow += 1
	_flow_t = 3.0
	if not cr.alive() and perks.has("kill_heal"):
		_mend(max_health * float(perks.kill_heal))


func _mend(hp: float) -> void:
	health = minf(max_health, health + hp)
	health_changed.emit(health, max_health)


## Somebody beside you who may hold a blow off that would have killed you (Companion.last_breath).
var saver: Callable

## A blow that would have killed: a friend, or "Stand Your Ground", keeps you up, once in a while.
func _saved() -> bool:
	if saver.is_valid() and saver.call():
		health = max_health * 0.3
		since_damage = 0.0
		return true
	if perk("last_stand", 0.0) <= 0.0 or last_stand_cd > 0.0:
		return false
	last_stand_cd = 120.0
	health = max_health * 0.25
	since_damage = 0.0
	stood_ground.emit()
	return true


## Seconds the blight is still in a wound: it won't close by itself until then.
var sick_t := 0.0
signal sickened


## Freezes the swing (and what it hit) for a moment: the weight of the blow.
func hit_stop(secs: float, other: Node3D = null) -> void:
	_hold_t = maxf(_hold_t, secs)
	if other and "hold_t" in other:
		other.hold_t = maxf(other.hold_t, secs)


## The combat state, for tests, the HUD and debugging: idle, windup,
## attacking, recovering, blocking, dodging, staggered or finishing.
func combat_state() -> String:
	if stagger_t > 0.0:
		return "staggered"
	if dodge_t >= 0.0:
		return "dodging"
	if swing >= 0:
		if move.get("finisher", false):
			return "finishing"
		var f := swing_t / maxf(swing_len, 0.001)
		return "windup" if f < float(swing_live[0]) else ("attacking" if f <= float(swing_live[1]) else "recovering")
	return "blocking" if blocking else "idle"


func _style() -> Dictionary:
	return combat.get("styles", {}).get(weapon_style, {})


## The move a combo sequence leads to (longest match; otherwise start again from the last input).
func tree_move(seq: String) -> String:
	var tree: Dictionary = combat.get("tree", {"L": "light_a"})
	if tree.has(seq):
		return tree[seq]
	combo_seq = seq.right(1)
	return tree.get(combo_seq, tree.get("L", "light_a"))


## A move that the situation calls for, ahead of the combo tree ("" = none).
func _context_move(want: String, aim: Vector3) -> String:
	var tgt := _pick_target(aim)
	if riposte_t > 0.0 and tgt:
		return "riposte"
	if tgt and tgt.has_method("is_staggered") and tgt.is_staggered():
		return "finisher"
	if want == "H" and not is_on_floor() and air_time > 0.1:
		return "leap"
	if want == "L" and since_dodge < float(combat.get("backstep_after_roll", 0.35)):
		return "backstep"
	if want == "L" and Vector2(velocity.x, velocity.z).length() > float(combat.get("lunge_speed", 6.4)) * move_mult:
		return "lunge"
	if want == "L" and _spin_cd <= 0.0 and _foes_near(float(combat.get("surround_radius", 3.4))) >= int(combat.get("surround_count", 3)):
		_spin_cd = float(combat.get("spin_cooldown", 4.0))
		return "spin"
	return ""


# ---------- The powers of the First Oath (OathPowers) ----------

## What the mark on your arm can do, and the seconds you are still held by somebody else's.
var oath: OathPowers
var bound_t := 0.0
signal oath_changed(name: String)


## Uses the Oath power on the button. False if it can't be.
func use_oath(wish := Vector3.ZERO) -> bool:
	var why := oath.block()
	if why != "":
		said.emit(why)
		return false
	if gun and gun.drawn:
		gun.set_drawn(false)
	_end_swing()
	blocking = false
	dodge_t = -1.0
	stagger_t = 0.0
	_start_move("oath:" + oath.current, wish)
	_tech_done = false
	_tech_sound = ""
	_dash_from = global_position if move.has("dash") else Vector3.INF
	if move.has("dash") and wish.length() > 0.1:      # where you want to go, whoever stands where
		swing_yaw = atan2(wish.x, wish.z)
	oath.begin()
	return true


func _next_oath() -> void:
	var n := oath.next()
	if n != "":
		oath_changed.emit(oath.current)
		said.emit(n)


# ---------- Techniques (data/skills.json) ----------

var _tech_sound := ""
var _tech_sound_at := 0.0
## The technique on the button (Gear sets it) and the seconds until it can be used again.
var technique := ""
var tech_cd := 0.0
var _tech_done := false
var _dash_from := Vector3.INF
signal technique_used(id: String)


## Why the technique can't be used right now ("" = it can).
func technique_block() -> String:
	var t := Skills.technique(technique)
	if t.is_empty():
		return "You haven't learned a technique yet: open the journal, Skills."
	if tech_cd > 0.0:
		return "%s: %d s" % [t.name, ceili(tech_cd)]
	if t.get("needs", "") == "shield" and not has_shield:
		return "You need your shield for that."
	if t.get("needs", "") == "bow" and (bow == null or not bow.owned()):
		return "You need a bow for that."
	return ""


## Uses it. False if it couldn't be.
func use_technique(wish := Vector3.ZERO) -> bool:
	var why := technique_block()
	if why != "":
		said.emit(why)
		return false
	var t := Skills.technique(technique)
	_tech_sound = str(t.get("sound", ""))
	_tech_sound_at = float(t.get("sound_at", 0.0))
	if t.has("call"):
		if not call(t.call):
			return false
		_say_technique()
	else:
		if gun and gun.drawn:
			gun.set_drawn(false)
		_end_swing()
		blocking = false
		_start_move("tech:" + technique, wish)
		_tech_done = false
		_dash_from = global_position if move.has("dash") else Vector3.INF
	tech_cd = float(t.get("cooldown", 10.0)) * perk("cooldown")
	technique_used.emit(technique)
	return true


## What it sounds like, at the right moment of the move.
func _say_technique() -> void:
	if _tech_sound != "":
		_sfx(_tech_sound, -3.0)
		_tech_sound = ""


## The parts of a technique that aren't the blade's own path: everything in front, everything
## round, or everything run through.
func _technique_hits(f: float) -> void:
	if f >= _tech_sound_at:
		_say_technique()
	if move.has("sweep") and not _tech_done and f >= float(swing_live[0]) + 0.02:
		_tech_done = true
		var arc := cos(deg_to_rad(float(move.sweep[1]) * 0.5))
		var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		for cr in _foes():
			var to: Vector3 = (cr.global_position - global_position) * Vector3(1, 0, 1)
			if to.length() - cr.hit_radius() < float(move.sweep[0]) and (to.length() < 0.2 or to.normalized().dot(fwd) > arc):
				_technique_blow(cr)
		fx.ring(global_position + fwd * 1.1 + Vector3.UP * 1.15, 1.3, Color(1.0, 0.9, 0.7, 0.5))
	if move.has("wave") and not _tech_done and f >= float(move.wave[1]) and (is_on_floor() or not move.has("leap") or f > float(swing_live[1])):
		_tech_done = true
		var r := float(move.wave[0])
		var ground := data.height(global_position.x, global_position.z) if data else global_position.y
		for cr in _foes():
			if not swing_hit.has(cr) and ((cr.global_position - global_position) * Vector3(1, 0, 1)).length() - cr.hit_radius() < r and absf(cr.global_position.y - global_position.y) < 3.0:
				_technique_blow(cr)
		if not move.has("spin"):
			fx.slam(Vector3(global_position.x, maxf(ground, global_position.y - 0.3), global_position.z), r)
		shake = maxf(shake, float(move.get("shake", 0.3)))
	if _dash_from != Vector3.INF and f >= float(swing_live[0]):
		var here := global_position
		for cr in _foes():
			var at := Geometry3D.get_closest_point_to_segment(cr.global_position, _dash_from, here)
			if not swing_hit.has(cr) and at.distance_to(cr.global_position) < cr.hit_radius() + 1.1:
				_technique_blow(cr)


func _foes() -> Array:
	return (get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes")).filter(func(c: Node3D) -> bool:
		return c.visible and c.alive() and c.is_hostile_to_player())


func _technique_blow(cr: Node3D) -> void:
	swing_hit[cr] = true
	var dmg: float = combat.get("sword_damage", 34.0) * damage_mult * float(move.get("damage", 1.0)) * blow_mult(cr)
	if move.get("through_guard", false) and "guard_t" in cr:
		cr.guard_t = 0.0
	var axis: Array = cr.body_axis()
	var at: Vector3 = Geometry3D.get_closest_point_to_segment(global_position + Vector3.UP * 1.1, axis[0], axis[1])
	var way: Vector3 = (cr.global_position - global_position) * Vector3(1, 0, 1)
	cr.take_hit(dmg, global_position)
	landed_blow(cr)
	_weapon_effect(cr, dmg)
	if cr.has_method("stagger") and not move.get("soft", false):
		cr.stagger()
		if "stagger_t" in cr:
			cr.stagger_t *= perk("stagger") * float(move.get("reel", 1.0))
	if cr is Creature and cr.alive() and move.has("knock"):
		cr.shove += way.normalized() * float(move.knock) / maxf(float(cr.cfg.get("mass", 1.0)), 0.5)
	hit_stop(float(combat.get("hit_stop_heavy", 0.12)), cr)
	fx.hit(at - way.normalized() * cr.hit_radius() * 0.7, way, ImpactFx.made_of(cr), 0.8)
	struck.emit(cr, at)


## Sets an iron snare a step ahead (Snare): the first beast or foe to tread in it is held.
func set_snare() -> bool:
	if not is_on_floor() or body.busy():
		said.emit("Not here.")
		return false
	var at := global_position + Vector3(sin(body.rotation.y), 0, cos(body.rotation.y)) * 0.9
	body.set_sword_drawn(false)
	body.play_once("PickUp_Table", 0.1, 1.3)
	Snare.lay(self, at)
	return true


## One arrow through everything in its way (Bow).
func power_shot() -> bool:
	if gun != bow or not bow.drawn:
		if gun and gun.drawn:
			gun.set_drawn(false)
		gun = bow
		bow.set_drawn(true)
	return bow.power_shot()


func _foes_near(r: float) -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes"):
		if c.visible and c.alive() and c.is_hostile_to_player() and c.global_position.distance_to(global_position) - c.hit_radius() < r:
			n += 1
	return n


## True while the explorer cannot be hurt (mid-roll).
func invulnerable() -> bool:
	var iv: Array = combat.get("dodge_iframes", [0.05, 0.4])
	return (dodge_t >= iv[0] and dodge_t <= iv[1]) or (swing >= 0 and move.has("dash") and swing_t < swing_len * float(swing_live[1]))


func _update_combat(delta: float, want_attack: bool, want_dodge: bool, want_block: bool, want_potion: bool, wish: Vector3, want_heavy := false) -> void:
	riposte_t = maxf(0.0, riposte_t - delta)
	opening_t = maxf(0.0, opening_t - delta)
	last_stand_cd = maxf(0.0, last_stand_cd - delta)
	tech_cd = maxf(0.0, tech_cd - delta)
	_flow_t -= delta
	if _flow_t <= 0.0:
		_flow = 0
	if _hold_t > 0.0:
		_hold_t -= delta
		delta *= 0.05   # the blade bites: everything about the swing all but stops
	if body.anim:
		body.anim.speed_scale = 0.05 if _hold_t > 0.0 else 1.0
	# Health comes back slowly once you've been out of harm for a while.
	well_rested = maxf(0.0, well_rested - delta)
	sick_t = maxf(0.0, sick_t - delta)
	if not dead and brawl.is_empty() and sick_t <= 0.0 and since_damage > combat.get("regen_delay", 6.0) and health < max_health:
		health = minf(max_health, health + combat.get("regen_per_second", 5.0) * delta * (2.0 if well_rested > 0.0 else 1.0))
		health_changed.emit(health, max_health)
	if heal_left > 0.0 and not dead:
		var h := minf(heal_left, delta * 45.0)
		heal_left -= h
		health = minf(max_health, health + h)
		health_changed.emit(health, max_health)
	if not dead and _in_lava():
		burn_tick -= delta
		take_damage(combat.get("lava_damage_per_second", 30.0) * delta, Vector3.INF, true)
	if want_potion and use_potion.is_valid() and not dead:
		if health >= max_health:
			said.emit("You're in full health: the draught keeps.")   # it used to do nothing, and look broken
		else:
			var had := heal_left
			if use_potion.call():
				heal_left += float(combat.get("potion_heal", 45.0))
				heal_left = had + (heal_left - had) * perk("potion")
	combo_reset -= delta
	since_dodge += delta
	_spin_cd -= delta
	stagger_t = maxf(0.0, stagger_t - delta)
	if combo_reset <= 0.0 and swing < 0:
		combo_seq = ""
	var want := "H" if want_heavy else ("L" if want_attack else "")
	# Dodge roll: a quick roll in the stick direction (or backwards) with a moment of invulnerability.
	if dodge_t >= 0.0:
		dodge_t += delta
		# A light attack late in the roll comes out of it as a back-step slash.
		if want == "L" and dodge_t > float(combat.get("dodge_time", 0.62)) * 0.45:
			dodge_t = -1.0
			since_dodge = 0.0
		elif dodge_t > combat.get("dodge_time", 0.62):
			dodge_t = -1.0
			since_dodge = 0.0
	elif want_dodge and is_on_floor() and not dead and stagger_t <= 0.0:
		_end_swing()
		blocking = false
		dodge_dir = wish.normalized() if wish.length() > 0.1 else -Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		dodge_t = 0.0
		body.play_once("Roll", 0.06, combat.get("dodge_anim_speed", 1.5))
		dodged.emit()
		return
	var was_blocking := blocking
	blocking = want_block and dodge_t < 0.0 and swing < 0 and is_on_floor() and not dead and stagger_t <= 0.0
	_guard_age = _guard_age + delta if blocking and was_blocking else 0.0
	if not blocking:
		_guard_age = 99.0
	if blocking:
		body.set_sword_drawn(true)
		since_attack = 0.0
	# Sword combos: light and heavy inputs, context moves, a buffered next input.
	if want != "" and dodge_t < 0.0 and not dead and stagger_t <= 0.0:
		var aim := wish.normalized() if wish.length() > 0.1 else -Vector3(sin(yaw), 0, cos(yaw))
		if swing < 0:
			var ctx := _context_move(want, aim)
			if ctx != "":
				combo_seq = ""
				_start_move(ctx, wish)
			elif is_on_floor() and (not body.busy() or body.current in ["Hit_Chest", "Jump_Land", "Roll"]):
				combo_seq = want if combo_reset <= 0.0 else combo_seq + want
				_start_move(tree_move(combo_seq), wish)
		elif swing_t > swing_len * 0.15 and _queued.length() < 2:
			_queued += want   # quick taps queue up (two at most)
	for e in _echoes.duplicate():
		e[2] -= delta
		if e[2] <= 0.0:
			_echoes.erase(e)
			_second_cut(e[0], e[1])
	if swing >= 0:
		swing_t += delta
		var f := swing_t / swing_len
		# The step in covers its gap and no more (a quick jab must not run through its target).
		if _step_left < INF:
			_step_left -= Vector2(velocity.x, velocity.z).length() * delta
			if _step_left <= 0.0:
				swing_step = Vector3.ZERO
				velocity.x *= 0.5
				velocity.z *= 0.5
		# Step in during the wind-up, then plant the feet (a lunge keeps driving).
		var settle: float = float(swing_live[0]) if not move.has("lunge") else float(swing_live[1])
		swing_step = swing_step.move_toward(Vector3.ZERO, delta * 6.0) if f > settle else swing_step
		if move.get("spin", 0.0) > 0.0:
			# The spin: the body turns round through the cut.
			var k := smoothstep(float(swing_live[0]) - 0.08, float(swing_live[1]), f)
			swing_yaw = _spin_from + TAU * float(move.spin) * k
			body.rotation.y = swing_yaw
		if move_id.begins_with("oath:"):
			oath.at(f)
		if move_id.begins_with("tech:") or move.has("dash"):
			_technique_hits(f)
		if move.has("dash"):
			# Gone and back again: a burst through whatever stood in front.
			var on := f >= float(swing_live[0]) and _dash_from != Vector3.INF and _dash_from.distance_to(global_position) < float(move.dash[1])
			swing_step = Vector3(sin(swing_yaw), 0, cos(swing_yaw)) * (float(move.dash[0]) if on else 0.0)
			if not on and f > float(swing_live[0]) and _dash_from != Vector3.INF:
				fx.streak(_dash_from + Vector3.UP * 1.1, global_position + Vector3.UP * 1.1)
				_dash_from = Vector3.INF
				velocity.x = 0.0
				velocity.z = 0.0
		if f >= float(swing_live[0]) and f <= float(swing_live[1]):
			if not (move.has("sweep") or move.has("wave") or move.has("dash") or move.has("oath")):
				_blade_sweep(move)
			if trail:
				trail.limb = move.get("limb", "")
				trail.strength = 1.0 if move.get("kind", "") == "heavy" else 0.0
				trail.emitting = true
		elif trail:
			trail.emitting = false
		prev_blade = body.blade_segment(move.get("limb", ""))
		# Chain into the next move once this one has cut through.
		if _queued != "" and f >= float(_style().get("chain_at", combat.get("combo_chain_at", 0.6))):
			var aim2 := wish.normalized() if wish.length() > 0.1 else -Vector3(sin(yaw), 0, cos(yaw))
			var tgt := _pick_target(aim2)
			var nxt := combo_seq + _queued.left(1)
			_queued = _queued.substr(1)
			if tgt and tgt.has_method("is_staggered") and tgt.is_staggered() and move_id != "finisher":
				combo_seq = ""
				_start_move("finisher", wish)
			else:
				combo_seq = nxt
				_start_move(tree_move(combo_seq), wish)
		elif swing_t >= swing_len:
			_end_swing()
	if since_attack > combat.get("sheathe_after", 6.0) and brawl.is_empty():
		body.set_sword_drawn(false)


## A move's settings for the equipped weapon's style: one of its animation
## variants (taken in turn), and its speed and damage.
func move_def(id: String) -> Dictionary:
	var moves: Dictionary = combat.get("moves", {})
	var m: Dictionary = moves.get(id, moves.get("light_a", {"variants": [{"anim": "Sword_Slash1", "live": [0.27, 0.56]}], "damage": 1.0})).duplicate()
	var st := _style()
	var variants: Array = st.get("variants", {}).get(id, m.get("variants", []))
	var n: int = _variant_n.get(id, 0)
	var v: Dictionary = variants[n % variants.size()]
	if v.anim == body.current and variants.size() > 1:
		n += 1   # never the same swing twice running
		v = variants[n % variants.size()]
	_variant_n[id] = n + 1
	m["anim"] = v.anim
	m["live"] = v.live
	m["limb"] = v.get("limb", "")
	m["speed"] = float(combat.get("sword_anim_speed", 1.0)) * weapon_speed * float(st.get("speed", 1.0))
	var mult := float(st.get("damage", 1.0))
	if id in ["overhead", "break", "finisher", "leap"]:
		mult *= float(st.get("finisher_mult", 1.0)) * perk("finish")
	if str(m.get("kind", "")) == "heavy":
		mult *= perk("heavy")
	if id == "riposte":
		mult *= perk("riposte")
	m["damage"] = float(m.get("damage", 1.0)) * mult
	if st.get("stagger", false) and str(m.get("kind", "")) == "heavy":
		m["stagger"] = true
	if st.has("knock"):
		m["knock"] = float(m.get("knock", 0.0)) + float(st.knock)
	m["hits"] = int(st.get("hits", 1))
	return m


## A technique as a move: its own animation at its own pace, whatever is in your hands.
func _technique_def(id: String) -> Dictionary:
	var m: Dictionary = (Skills.technique(id).move as Dictionary).duplicate()
	var v: Dictionary = m.variants[0]
	m["anim"] = v.anim
	m["live"] = v.live
	m["limb"] = v.get("limb", "")
	m["speed"] = 1.0
	m["hits"] = 1
	return m


func _start_move(id: String, wish: Vector3) -> void:
	var c: Dictionary = OathPowers.move(id.trim_prefix("oath:")) if id.begins_with("oath:") else (_technique_def(id.trim_prefix("tech:")) if id.begins_with("tech:") else move_def(id))
	move = c
	move_id = id
	body.set_sword_drawn(true)
	swing = _swings % 3
	_swings += 1
	_last_swing = swing
	swing_t = 0.0
	swing_hit.clear()
	if id == "riposte":
		riposte_t = 0.0
	swing_live = c.live
	body.cancel_action()
	swing_len = body.play_once(c.anim, 0.06, c.speed)
	swung.emit(swing)
	swung_move.emit(id, str(c.get("kind", "light")))
	since_attack = 0.0
	combo_reset = swing_len + float(_style().get("window", combat.get("combo_window", 0.45)))
	# Turn towards the most likely target: the closest creature roughly where
	# the stick (or camera) points, so the sword cuts towards it.
	var aim := wish.normalized() if wish.length() > 0.1 else -Vector3(sin(yaw), 0, cos(yaw))
	var tgt := _pick_target(aim)
	var face := aim
	swing_step = Vector3.ZERO
	var reach_t := maxf(swing_len * float(swing_live[0]), 0.05)
	if tgt:
		var to: Vector3 = tgt.global_position - global_position
		to.y = 0
		face = to.normalized()
		var gap: float = to.length() - tgt.hit_radius() - float(_style().get("gap", combat.get("ideal_gap", 1.15)))
		if gap > 0.0 and not c.has("back") and not c.has("spin"):
			swing_step = face * clampf(gap, 0.0, maxf(float(c.get("step", 0.6)) * 1.6, 0.3)) / reach_t
	elif c.get("step", 0.0) > 0.0:
		swing_step = face * float(c.step) * 0.5 / reach_t
	_step_left = swing_step.length() * reach_t
	swing_step = swing_step.limit_length(6.5)
	if c.has("back"):
		swing_step = -face * float(c.back) / reach_t
		_step_left = INF
	if c.has("lunge"):
		swing_step = face * float(c.lunge)
		_step_left = INF
	if c.has("leap"):
		velocity.y = maxf(velocity.y, float(c.leap)) if is_on_floor() else minf(velocity.y, -2.0)
	swing_yaw = atan2(face.x, face.z)
	_spin_from = swing_yaw
	prev_blade = []


var _last_swing := -1
## Metres of the step-in still to go (INF: a lunge or a back-step runs its own course).
var _step_left := INF


func _end_swing() -> void:
	swing = -1
	_queued = ""
	move = {}
	move_id = ""
	swing_step = Vector3.ZERO
	if trail:
		trail.emitting = false


func _pick_target(aim: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var reach: float = combat.get("lock_range", 4.5)
	for c in get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes"):
		if not c.visible or not c.alive() or not c.is_hostile_to_player():
			continue
		var to: Vector3 = c.global_position - global_position
		to.y = 0
		var d: float = to.length() - c.hit_radius()
		if d > reach:
			continue
		var facing: float = aim.dot(to.normalized()) if to.length() > 0.01 else 1.0
		if facing < 0.2:
			continue
		var score: float = d - facing * 1.5
		if score < best_score:
			best_score = score
			best = c
	return best


## Damages creatures the blade passes through this frame (once per swing).
func _blade_sweep(c: Dictionary) -> void:
	var seg := body.blade_segment(c.get("limb", ""))
	seg[1] = seg[0] + (seg[1] - seg[0]) * weapon_reach   # longer and shorter blades
	var segs := [seg]
	var off := body.off_blade_segment()
	if not off.is_empty():
		segs.append(off)
	# A thrust, punch or kick goes where it is aimed: down at a wolf, up at a troll.
	if c.get("limb", "") != "" or "Thrust" in str(c.get("anim", "")) or "Lunge" in str(c.get("anim", "")):
		var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		var tgt := _pick_target(fwd)
		if tgt:
			var axis: Array = tgt.body_axis()
			var to: Vector3 = Geometry3D.get_closest_point_to_segment(seg[0], axis[0], axis[1]) - seg[0]
			var flat := Vector3(to.x, 0, to.z)
			if flat.length() < 0.3 or flat.normalized().dot(fwd) > 0.75:
				segs.append([seg[0], seg[0] + to.normalized() * (seg[1] - seg[0]).length()])
	if prev_blade.size() == 2:
		# Fast swings travel far between frames; also test the swept area.
		segs.append([prev_blade[1], seg[1]])
		segs.append([(prev_blade[0] + prev_blade[1]) * 0.5, (seg[0] + seg[1]) * 0.5])
	for cr in get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes"):
		if swing_hit.has(cr) or not cr.visible or not cr.alive() or cr.get("ally") == true:
			continue
		var a: Vector3 = cr.body_axis()[0]
		var b: Vector3 = cr.body_axis()[1]
		var r: float = cr.hit_radius() + 0.08
		for sgm in segs:
			var pts := Geometry3D.get_closest_points_between_segments(sgm[0], sgm[1], a, b)
			if pts[0].distance_to(pts[1]) < r:
				swing_hit[cr] = true
				var mult := float(c.get("damage", 1.0))
				if c.get("finisher", false) and not (cr.has_method("is_staggered") and cr.is_staggered()):
					mult = 1.6   # the foe got its guard back: a hard blow, not a finisher
				var dmg: float = combat.get("sword_damage", 34.0) * damage_mult * mult * blow_mult(cr)
				var guarded := _guarding_against(cr)
				var way: Vector3 = seg[1] - (prev_blade[1] if prev_blade.size() == 2 else global_position)
				cr.take_hit(dmg, global_position)
				landed_blow(cr)
				_weapon_effect(cr, dmg)
				if int(c.get("hits", 1)) > 1:
					_echoes.append([cr, dmg, 0.1])
				if c.get("stagger", false) and cr.has_method("stagger") and not guarded:
					cr.stagger()
					if "stagger_t" in cr:
						cr.stagger_t *= perk("stagger")
				if c.has("knock") and cr is Creature and cr.alive():
					var away: Vector3 = (cr.global_position - global_position) * Vector3(1, 0, 1)
					cr.shove += away.normalized() * float(c.knock) / maxf(float(cr.cfg.get("mass", 1.0)), 0.5)
				shake = maxf(shake, float(c.get("shake", 0.05)) + minf(dmg / 600.0, 0.12))
				# The weight of it: heavier moves (and the last blow) hold longer.
				var power := clampf(float(c.get("shake", 0.05)) * 2.4 + (0.2 if not cr.alive() else 0.0), 0.0, 1.0)
				hit_stop(lerpf(float(combat.get("hit_stop", 0.05)), float(combat.get("hit_stop_heavy", 0.12)), power), cr)
				fx.hit(pts[0], way, ImpactFx.made_of(cr), power, guarded)
				if c.has("leap") or move_id == "break":
					fx.slam(Vector3(pts[0].x, data.height(pts[0].x, pts[0].z) if data else global_position.y, pts[0].z), 1.6)
				if guarded:
					struck_shield.emit(cr, pts[0])
				struck.emit(cr, pts[0])
				break


func _second_cut(cr: Node3D, dmg: float) -> void:
	if not is_instance_valid(cr) or not cr.alive() or cr.global_position.distance_to(global_position) - cr.hit_radius() > 2.8:
		return
	cr.take_hit(dmg, global_position)
	var axis: Array = cr.body_axis()
	var at: Vector3 = (axis[0] + axis[1]) * 0.5 + (global_position - cr.global_position).normalized() * cr.hit_radius()
	fx.hit(at, cr.global_position - global_position, ImpactFx.made_of(cr), 0.15)
	struck.emit(cr, at)


## Is this foe's guard up and facing the blade (bandits, sparring partners)?
func _guarding_against(cr: Node3D) -> bool:
	if not "guard_t" in cr or float(cr.guard_t) <= 0.0:
		return false
	var to := global_position - cr.global_position
	to.y = 0
	return Vector3(sin(cr.rotation.y), 0, cos(cr.rotation.y)).dot(to.normalized()) > 0.2


## The blade's element and weight on whatever it cut.
func _weapon_effect(cr: Node3D, dmg: float) -> void:
	match weapon_element:
		"frost":
			if cr.has_method("chill"):
				cr.chill(3.0)
		"fire":
			if cr.has_method("ignite"):
				cr.ignite(4.0, dmg * 0.08)
		"drain":
			health = minf(max_health, health + dmg * 0.08)
			health_changed.emit(health, max_health)
	if weapon_stagger and cr.has_method("stagger"):
		cr.stagger()


## The old single-strike entry point, kept for tests and scripted sequences.
func _strike() -> void:
	for cr in get_tree().get_nodes_in_group("creatures"):
		if not cr.visible or not cr.alive():
			continue
		var to: Vector3 = cr.global_position - global_position
		to.y = 0
		if to.length() - cr.hit_radius() < combat.get("sword_range", 2.6):
			cr.take_hit(combat.get("sword_damage", 34.0) * damage_mult, global_position)


## Damage from monsters (from_pos set) or lava (burn). element: "", "frost" or "fire".
func take_damage(amount: float, from_pos: Vector3, burn := false, element := "") -> void:
	if dead:
		return
	if not brawl.is_empty() and not burn:
		brawl_hit(amount, from_pos, "")
		return
	if not burn and invulnerable():
		if from_pos != Vector3.INF:
			opening_t = 2.0   # rolled right through it
		return
	if not burn and (oath.answers(from_pos) or oath.stops(from_pos)):
		return
	if burn:
		amount *= resist.get("fire", 1.0)
	else:
		amount *= armor_mult * float(resist.get(element, 1.0)) * oath.weaken(from_pos)
		if blocking and from_pos != Vector3.INF:
			var to := from_pos - global_position
			to.y = 0
			var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
			if fwd.dot(to.normalized()) > 0.25:
				if _guard_age <= perk("parry", float(combat.get("parry_window", 0.14))):
					_parry(from_pos)
					return
				amount *= (perk("block", float(combat.get("block_factor", 0.25))) if has_shield else float(combat.get("block_factor", 0.25))) * perk("guard")
				fx.hit(global_position + fwd * 0.5 + Vector3.UP * 1.2, -fwd, "flesh", 0.0, true)
				shake = maxf(shake, 0.06)
				blocked_hit.emit()
	health -= amount
	since_damage = 0.0
	if element == "blight" and not blocking:
		if sick_t <= 0.0:
			sickened.emit()
		sick_t = float(combat.get("blight_time", 12.0))
	if not burn:
		if swing < 0 and dodge_t < 0.0 and not blocking and horse == null:
			body.play_once("Hit_Chest", 0.05)
		if from_pos != Vector3.INF and horse == null:
			var away := global_position - from_pos
			away.y = 0
			var kb: float = combat.get("knockback", 5.0) * (0.35 if blocking else 1.0)
			velocity += away.normalized() * kb + Vector3.UP * (0.8 if blocking else 2.5)
		hurt.emit(false)
	elif burn_tick <= 0.0:
		burn_tick = 0.5
		hurt.emit(true)
	if health <= 0.0 and not burn and _saved():
		amount = 0.0
	health_changed.emit(maxf(health, 0.0), max_health)
	if health <= 0.0:
		_die()
	elif not burn and amount >= float(combat.get("player_stagger_damage", 24.0)) * perk("poise") and not blocking and horse == null and brawl.is_empty():
		# A heavy blow knocks you off balance: no attacks or rolls for a moment.
		stagger_t = float(combat.get("player_stagger_time", 0.5))
		_end_swing()
		body.play_once("Hit_Chest", 0.05)


## The guard met the blow just as it came in: no harm done, the attacker is
## thrown off balance and the next attack is a riposte.
func _parry(from_pos: Vector3) -> void:
	var by: Node3D = null
	var near := 2.5
	for c in get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes"):
		var d: float = c.global_position.distance_to(from_pos)
		if d < near and c.alive():
			near = d
			by = c
	var dir := (from_pos - global_position) * Vector3(1, 0, 1)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
	fx.parry(global_position + dir * 0.6 + Vector3.UP * 1.25, dir)
	riposte_t = float(combat.get("riposte_window", 1.3))
	_guard_age = 0.0   # a second blow close behind is turned aside too
	shake = maxf(shake, 0.1)
	if by:
		if by.has_method("stagger"):
			by.stagger()
			if "stagger_t" in by:
				by.stagger_t *= perk("stagger")
	hit_stop(float(combat.get("hit_stop_heavy", 0.12)), by)
	if perks.has("parry_heal"):
		_mend(float(perks.parry_heal))
	parried.emit(by)


## A blow made to open a guard: the arm is knocked aside, and you with it for a moment.
func break_guard(from_pos: Vector3) -> void:
	if oath.guard_t > 0.0:
		return
	blocking = false
	_guard_age = 99.0
	stagger_t = maxf(stagger_t, 0.75 / maxf(1.0, perk("poise")))
	_end_swing()
	body.cancel_action()
	body.play_once("Hit_Chest", 0.04)
	fx.hit(global_position + (from_pos - global_position).normalized() * 0.5 + Vector3.UP * 1.2, global_position - from_pos, "flesh", 0.0, true)
	shake = maxf(shake, 0.2)


func _die() -> void:
	health = 0.0
	dead = true
	bound_t = 0.0
	sick_t = 0.0
	oath.clear()
	if horse:
		dismount()
	_end_swing()
	if sliding:
		_end_slide()
	if climbing:
		_end_climb()
	blocking = false
	dodge_t = -1.0
	body.cancel_action()
	body.play_once("Death01", 0.1)
	died.emit()


## Quest reward: a stronger sword whose blade glows.
func set_sword_upgrade(mult: float, glow: Color) -> void:
	damage_mult = mult
	body.set_blade_glow(glow)


## Whatever has your hands (a boat, a rod, a contest: see controller) lets go of you. Nothing is
## won or lost by it.
func let_go() -> void:
	if controller == null:
		return
	if is_instance_valid(controller) and controller.has_method("give_up"):
		controller.give_up()
	controller = null
	touch_labels = {}
	body.hold("")
	_reset_body(body.global_rotation.y)


## Brings the explorer back to life at a safe spot, with nothing holding him any more.
func respawn(at: Vector3) -> void:
	let_go()
	in_conversation = false
	stand_up(true)
	if horse:
		dismount()
	dead = false
	health = max_health
	since_damage = 99.0
	stagger_t = 0.0
	if sliding:
		_end_slide()
	if climbing:
		_end_climb()
	if swim_state != "dry":
		_leave_water()
	stamina_swim = float(swim_cfg.get("stamina", 100.0))
	breath = float(swim_cfg.get("breath", 28.0))
	velocity = Vector3.ZERO
	global_position = at
	cam_pivot.global_position = at + Vector3(0, 1.6, 0)
	_end_swing()
	dodge_t = -1.0
	heal_left = 0.0
	body.cancel_action()
	body.set_sword_drawn(false)
	health_changed.emit(health, max_health)


## Walking while facing something: forwards, or backwards when that is the way you go.
func _walk(speed: float) -> void:
	var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
	var back := velocity.dot(fwd) < -0.4
	body.play("Walk", 0.2, speed / ANIM_SPEED.Walk * (-1.0 if back else 1.0))


func _animate(speed: float, delta: float) -> void:
	if dead or body.busy():
		return
	land_timer -= delta
	var drawn := body.sword_hand != null and body.sword_hand.visible
	var pistol := gun != null and gun.drawn
	body.upper_pose = ""
	if pistol and air_time <= 0.2 and land_timer <= 0.0:
		if speed < 0.25:
			body.play(gun.pose(), 0.15)
			return
		if gun.aiming:   # the arms aim, the legs walk
			body.upper_pose = gun.pose()
			body.upper_time = gun.pose_time()
			_walk(speed)
			return
	if not brawl.is_empty():
		if floored:
			return
		if guarding:
			body.play("Fight_Block", 0.1)
		elif speed < 0.25:
			body.play("Fight_Idle", 0.2)
		else:
			body.play("Walk", 0.2, speed / ANIM_SPEED.Walk)
		return
	if blocking and speed >= 0.35:
		body.upper_pose = "Fight_Block" if weapon_style == "fists" else "Sword_Block"
		body.upper_time = 0.0
		_walk(speed)
	elif blocking:
		body.play("Fight_Block" if weapon_style == "fists" else "Sword_Block", 0.12)
	elif air_time > 0.2:
		body.play("Jump", 0.2)
	elif land_timer > 0.0:
		body.play("Jump_Land", 0.08)
	elif speed < 0.25:
		body.play(("Fight_Idle" if weapon_style == "fists" else "Sword_Idle") if drawn else "Idle", 0.25)
	elif speed < walk_speed + 0.4:
		body.play("Walk", 0.25, speed / ANIM_SPEED.Walk)
	elif speed < jog_speed + 0.8:
		body.play("Jog_Fwd", 0.2, speed / ANIM_SPEED.Jog_Fwd)
	else:
		body.play("Sprint", 0.2, speed / ANIM_SPEED.Sprint)


# ---------- Sliding (data/game_config.json "slide") ----------
# On a steep enough slope of snow or scree you slide on your own; crouch (C)
# or roll while sprinting downhill to slide on purpose. Gravity along the
# slope pulls you on, each surface has its own friction, turning costs a
# little speed, jumping ends it, a wall at speed stumbles you, and you bowl
# over whatever stands in your way (once each). Only ever downhill.

var slide_cfg: Dictionary = {}
var sliding := false
var slide_surface := ""
## Tests: the surface under you ("snow", "scree", "grass", "rock"), or "" to read it from the map.
var slide_surface_override := ""
var _slide_hit := {}
var _slide_air := 0.0
var _slide_fx: CPUParticles3D
var _slide_snd: AudioStreamPlayer3D
signal slide_changed(on: bool)


## What the ground is made of here, for sliding.
func surface_at(p: Vector3, n: Vector3) -> String:
	if slide_surface_override != "":
		return slide_surface_override
	if data == null:
		return "grass"
	var z := data.zone(p.x, p.z)
	if z[1] > 0.45:
		return "snow"
	if z[2] > 0.35 or Desert.loose(p.x, p.z) > 0.4:
		return "scree"   # lava country's cinders, and the dunes
	if n.y < cos(deg_to_rad(36.0)):
		return "rock"    # steep hillsides: grippy, you only slide on them on purpose
	return "grass"


func _slide_ok() -> bool:
	return brawl.is_empty() and horse == null and controller == null and not dead and not in_conversation and seat == null \
		and swing < 0 and dodge_t < 0.0 and stagger_t <= 0.0 and swim_state == "dry"


## Starts a slide when the slope (or you) call for one. True while sliding.
func _slide_check(_stick: Vector2, _wish: Vector3, running: bool, want_crouch: bool, wet: float) -> bool:
	if sliding:
		return true
	if not _slide_ok() or wet > 0.3 or not is_on_floor():
		return false
	var n := get_floor_normal()
	var down := Vector3(n.x, 0, n.z)
	if down.length() < 0.02:
		return false
	down = down.normalized()
	var ang := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	var surf := surface_at(global_position, n)
	var flat := Vector3(velocity.x, 0, velocity.z)
	# Walking up a steep slope never starts a slide (it used to pull climbers back
	# down mid-mountain); stop or turn downhill on steep snow and it takes you.
	var uphill := _wish.length() > 0.2 and _wish.normalized().dot(down) < -0.2
	if not uphill and ang >= float(slide_cfg.get("auto_angle", 34.0)) and surf in slide_cfg.get("auto_surfaces", ["snow", "scree"]):
		_start_slide(surf, down)
		return true
	if want_crouch and running and ang >= float(slide_cfg.get("deliberate_angle", 12.0)) and flat.length() > jog_speed * 0.8 and flat.normalized().dot(down) > 0.4:
		_start_slide(surf, down)
		return true
	return false


## Landing from a jump or fall on a steep slope (or fast, downhill) carries on as a slide.
func _landed_on_slope(_stick: Vector2) -> void:
	if not _slide_ok():
		return
	var n := get_floor_normal()
	var down := Vector3(n.x, 0, n.z)
	if down.length() < 0.02:
		return
	down = down.normalized()
	var ang := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	var surf := surface_at(global_position, n)
	var flat := Vector3(velocity.x, 0, velocity.z)
	if (ang >= float(slide_cfg.get("auto_angle", 34.0)) and surf in slide_cfg.get("auto_surfaces", ["snow", "scree"])) \
			or (ang >= float(slide_cfg.get("deliberate_angle", 12.0)) + 8.0 and flat.length() > jog_speed and flat.normalized().dot(down) > 0.5):
		_start_slide(surf, down)


func _start_slide(surf: String, down: Vector3) -> void:
	sliding = true
	slide_surface = surf
	_slide_hit.clear()
	_slide_air = 0.0
	_end_swing()
	blocking = false
	if gun and gun.drawn:
		gun.set_drawn(false)
	body.cancel_action()
	body.play("Slide", 0.2)
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.dot(down) < 1.0:
		flat += down * 1.5   # tip over the edge and go
	velocity.x = flat.x
	velocity.z = flat.z
	floor_snap_length = 1.0
	_slide_effects(true)
	slide_changed.emit(true)


func _end_slide() -> void:
	sliding = false
	floor_snap_length = 0.6
	_slide_effects(false)
	slide_changed.emit(false)


func _slide(delta: float, _stick: Vector2, wish: Vector3, want_jump: bool) -> void:
	var g := gravity
	var v := Vector3(velocity.x, 0, velocity.z)
	var on := is_on_floor()
	if on:
		_slide_air = 0.0
		var n := get_floor_normal()
		var ang := acos(clampf(n.y, -1.0, 1.0))
		var down := Vector3(n.x, 0, n.z)
		down = down.normalized() if down.length() > 0.001 else Vector3.ZERO
		slide_surface = surface_at(global_position, n)
		var mu := float(slide_cfg.get("friction", {}).get(slide_surface, 0.3))
		v += down * g * sin(ang) * delta
		var sp := v.length()
		sp = maxf(0.0, sp - (mu * g * cos(ang) + float(slide_cfg.get("drag", 0.04)) * sp * sp) * delta)
		if wish.length() > 0.1 and sp > 0.2:
			# Steer: lean into the turn, and pay for it in speed.
			var cur := atan2(v.x, v.z)
			var dif := wrapf(atan2(wish.x, wish.z) - cur, -PI, PI)
			var rate := float(slide_cfg.get("turn_rate", 1.8)) * delta
			var turn := clampf(dif, -rate, rate)
			cur += turn
			sp *= 1.0 - float(slide_cfg.get("turn_loss", 0.22)) * absf(turn)
			v = Vector3(sin(cur), 0, cos(cur)) * sp
		elif sp > 0.001:
			v = v.normalized() * sp
		v = v.limit_length(float(slide_cfg.get("max_speed", 15.0)))
		velocity.x = v.x
		velocity.z = v.z
		velocity.y = minf(velocity.y, -1.0)
		if want_jump:
			# Jump out of it, keeping the momentum.
			velocity.y = jump_velocity
			_end_slide()
			body.play("Jump_Start", 0.08)
			move_and_slide()
			_update_camera(delta)
			return
		var deg := rad_to_deg(ang)
		if (sp < float(slide_cfg.get("stop_speed", 1.4)) and deg < float(slide_cfg.get("keep_angle", 7.0))) \
				or (down != Vector3.ZERO and v.normalized().dot(down) < -0.3 and sp < 3.0) or sp < 0.3:
			_end_slide()   # run out on the flat (never up a slope)
	else:
		_slide_air += delta
		velocity.y -= g * delta
		if _slide_air > 0.35:
			_end_slide()   # off a ledge: fall the usual way
	var pre := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	# A hard knock against a wall or a tree puts you on your backside.
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var wn := c.get_normal()
		if wn.y < 0.45 and pre.length() > float(slide_cfg.get("stumble_speed", 6.5)) and pre.normalized().dot(-Vector3(wn.x, 0, wn.z).normalized()) > 0.5:
			velocity.x *= 0.15
			velocity.z *= 0.15
			if sliding:
				_end_slide()
			body.play_once("Hit_Chest", 0.05)
			shake = maxf(shake, 0.15)
			_update_camera(delta)
			return
	if sliding:
		_slide_knock()
		var flat := Vector2(velocity.x, velocity.z)
		if flat.length() > 0.3:
			body.rotation.y = lerp_angle(body.rotation.y, atan2(flat.x, flat.y), 1.0 - exp(-10.0 * delta))
		body.play("Slide", 0.2)
		body.foot_plant = false
		if _slide_fx:
			_slide_fx.emitting = is_on_floor() and flat.length() > 1.5
		if _slide_snd:
			_slide_snd.volume_db = linear_to_db(clampf(flat.length() / 10.0, 0.15, 1.0)) - 4.0
	_update_camera(delta)


## Bowls over what stands in the way, once each per slide.
func _slide_knock() -> void:
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() < float(slide_cfg.get("knock_min_speed", 3.5)):
		return
	var fwd := v.normalized()
	for c in get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes"):
		if _slide_hit.has(c) or not c.visible or not c.alive() or c is Horse:
			continue
		var to: Vector3 = (c.global_position - global_position) * Vector3(1, 0, 1)
		if to.length() - c.hit_radius() > float(slide_cfg.get("knock_radius", 1.3)) or (to.length() > 0.3 and fwd.dot(to.normalized()) < 0.2):
			continue
		_slide_hit[c] = true
		c.take_hit(float(slide_cfg.get("knock_damage", 16.0)) * clampf(v.length() / 8.0, 0.6, 1.5), global_position)
		if c.has_method("stagger"):
			c.stagger()
		shake = maxf(shake, 0.18)
		struck.emit(c, c.global_position + Vector3(0, 0.6, 0))


func _slide_effects(on: bool) -> void:
	if _slide_fx == null:
		_slide_fx = CPUParticles3D.new()
		_slide_fx.amount = 24
		_slide_fx.lifetime = 0.8
		_slide_fx.direction = Vector3(0, 1, -1)
		_slide_fx.spread = 35.0
		_slide_fx.initial_velocity_min = 0.8
		_slide_fx.initial_velocity_max = 2.2
		_slide_fx.gravity = Vector3(0, -1.5, 0)
		_slide_fx.scale_amount_min = 0.25
		_slide_fx.scale_amount_max = 0.6
		var q := QuadMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = Water._puff()
		q.material = mat
		_slide_fx.mesh = q
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.7))
		fade.set_color(1, Color(1, 1, 1, 0.0))
		_slide_fx.color_ramp = fade
		body.add_child(_slide_fx)
		_slide_fx.position = Vector3(0, 0.15, -0.3)
		_slide_snd = AudioStreamPlayer3D.new()
		_slide_snd.unit_size = 6.0
		_slide_snd.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		add_child(_slide_snd)
	_slide_fx.emitting = on
	_slide_fx.color = Color(0.95, 0.97, 1.0) if slide_surface == "snow" else (Color(0.3, 0.28, 0.27) if slide_surface == "scree" else Color(0.55, 0.47, 0.36))
	if on:
		var path := "res://assets/audio/ambience/%s.ogg" % ("slide_snow" if slide_surface == "snow" else "slide_dirt")
		if ResourceLoader.exists(path):
			var st: AudioStreamOggVorbis = load(path)
			st.loop = true
			_slide_snd.stream = st
			_slide_snd.play()
	else:
		_slide_snd.stop()


# ---------- Swimming and diving (data/game_config.json "swim") ----------
# Deeper than swim_depth you float with your chest at the surface: tread water
# standing still (stamina comes back), breaststroke along, front crawl at a
# sprint. Roll or crouch dives; under the water the stick swims where the
# camera looks and jump swims up. Your swords stay sheathed. Swimming uses
# stamina; at zero you slowly sink. Under water your breath runs down, then
# your health does, a little at a time. Push against a pier, a boat or a
# bank at the waterline to climb out.

var swim_cfg: Dictionary = {}
## "dry" (on your feet, wading included), "swim" (at the surface) or "dive" (under).
var swim_state := "dry"
var stamina_swim := 100.0
var breath := 28.0
var _sink := 0.0
var _stroke := 0.0
var _climb_t := -1.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _drown_tick := 0.0
## Out of swimming stamina: sinking until it comes back.
var exhausted := false
var _dive_t := 0.0
signal swim_changed(state: String)
## Plays a sound effect (name, dB); the world sets it.
var sfx_hook: Callable = Callable()


## The water surface above (or around) a point, or -INF where there is none.
static func surface_y(p: Vector3) -> float:
	var d := Water.depth_at(Vector3(p.x, -1000.0, p.z))
	return -1000.0 + d if d > 0.0 else -INF


## Depth of water from its surface to the bottom here (0 on land).
func water_column(p: Vector3) -> float:
	var s := surface_y(p)
	if s == -INF:
		return 0.0
	var g := -INF
	if data:
		g = data.height(p.x, p.z)
	else:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, s + 2.0, p.z), Vector3(p.x, s - 60.0, p.z))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		g = (hit.position as Vector3).y if not hit.is_empty() else s - 60.0
	return maxf(0.0, s - g)


## Enters or stays in the water states. True while swimming, diving or climbing out.
func _swim_check(wet: float) -> bool:
	if controller or horse or seat or dead:
		return false
	if _climb_t >= 0.0:
		return true
	var deep := float(swim_cfg.get("swim_depth", 1.25))
	if swim_state != "dry":
		if swim_state == "swim" and water_column(global_position) < deep - 0.15:
			_leave_water()
			return false
		return true
	if wet > float(swim_cfg.get("float_offset", 1.32)) - 0.2 and water_column(global_position) > deep:
		_enter_water()
		return true
	return false


func _enter_water() -> void:
	swim_state = "swim"
	if sliding:
		_end_slide()
	_end_swing()
	blocking = false
	dodge_t = -1.0
	# Weapons go away in deep water.
	body.set_sword_drawn(false)
	if gun and gun.drawn:
		gun.set_drawn(false)
	body.cancel_action()
	floor_snap_length = 0.0
	velocity.y *= 0.25
	swim_changed.emit(swim_state)


func _leave_water() -> void:
	swim_state = "dry"
	_climb_t = -1.0
	_sink = 0.0
	floor_snap_length = 0.6
	body.position = Vector3.ZERO
	body.rotation.x = 0.0
	body.rotation.z = 0.0
	swim_changed.emit(swim_state)


func _sfx(n: String, db := -6.0) -> void:
	if sfx_hook.is_valid():
		sfx_hook.call(n, db)


func _swim(delta: float, stick: Vector2, wish: Vector3, running: bool, want_jump: bool, want_dive: bool, _wet: float) -> void:
	var sc := swim_cfg
	if _climb_t >= 0.0:
		_climb(delta)
		return
	var surf := surface_y(global_position)
	if surf == -INF:
		_leave_water()
		return
	var float_y := surf - float(sc.get("float_offset", 1.32))
	var max_st := float(sc.get("stamina", 100.0))
	var moving := stick.length() > 0.1
	var under := global_position.y + 1.62 < surf - 0.05
	# Stamina: strokes cost it, treading water gives it back.
	if stamina_swim <= 0.0:
		exhausted = true
	_dive_t += delta
	if swim_state == "swim":
		var drain := float(sc.get("sprint_drain", 11.0)) if running and moving else (float(sc.get("drain", 2.5)) if moving else -float(sc.get("tread_regen", 5.0)))
		if well_rested > 0.0:
			drain *= 0.5 if drain > 0.0 else 1.5
		stamina_swim = clampf(stamina_swim - drain * delta, 0.0, max_st)
		# Spent: you go under a little until you've got your wind back (a third of it).
		if stamina_swim <= 0.0:
			exhausted = true
		elif stamina_swim > max_st * 0.3:
			exhausted = false
		if exhausted:
			_sink = minf(_sink + float(sc.get("sink_speed", 0.3)) * delta, 4.0)
		else:
			_sink = maxf(0.0, _sink - 0.8 * delta)
		if want_dive and not exhausted:
			swim_state = "dive"
			_dive_t = 0.0
			velocity.y = -1.6
			_sfx("dive", -8.0)
			swim_changed.emit(swim_state)
	else:
		stamina_swim = clampf(stamina_swim - float(sc.get("drain", 2.5)) * 0.5 * delta, 0.0, max_st)
	# Breath: runs down with your head under, then the water takes health (never all at once).
	var max_br := float(sc.get("breath", 28.0))
	if under:
		breath = maxf(0.0, breath - delta)
		if breath <= 0.0:
			health -= float(sc.get("drown_dps", 7.0)) * delta
			since_damage = 0.0
			health_changed.emit(maxf(health, 0.0), max_health)
			_drown_tick -= delta
			if _drown_tick <= 0.0:
				_drown_tick = 1.0
				hurt.emit(false)
			if health <= 0.0:
				_die()
				return
	else:
		if breath < max_br * 0.5 and swim_state == "swim":
			_sfx("gasp", -10.0)
		breath = minf(max_br, breath + float(sc.get("breath_regen", 12.0)) * delta)
	var dir := Vector3.ZERO
	if swim_state == "swim":
		var spd := float(sc.get("sprint_speed", 3.4)) if running and not exhausted else float(sc.get("speed", 2.1))
		if exhausted:
			spd *= 0.5
		var tgt := wish.normalized() * spd * minf(stick.length(), 1.0)
		velocity.x = move_toward(velocity.x, tgt.x, 6.0 * delta)
		velocity.z = move_toward(velocity.z, tgt.z, 6.0 * delta)
		velocity.y = clampf((float_y - _sink - global_position.y) * 3.0, -1.5, 1.5)
		dir = tgt
	else:
		# Under water: swim where the camera looks; jump swims up.
		dir = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(stick.x, 0, stick.y)
		var spd2 := float(sc.get("under_sprint", 3.2)) if running else float(sc.get("under_speed", 2.3))
		var tgt2 := dir * spd2
		if want_jump:
			tgt2.y = maxf(tgt2.y, spd2)
		if exhausted and not want_jump:
			tgt2.y = minf(tgt2.y, -float(sc.get("sink_speed", 0.3)))
		velocity = velocity.move_toward(tgt2, 5.0 * delta)
		if _dive_t > 0.6 and global_position.y >= float_y - 0.02 and velocity.y >= -0.05:
			swim_state = "swim"   # broke the surface
			velocity.y = 0.0
			if breath < max_br * 0.6:
				_sfx("gasp", -8.0)
			swim_changed.emit(swim_state)
	move_and_slide()
	if global_position.y > float_y + 0.05 and swim_state == "dive":
		global_position.y = float_y
	# Pushing at a pier, a boat or a bank at the waterline climbs out.
	if swim_state == "swim" and stick.length() > 0.5:
		_try_climb(wish.normalized())
	# Strokes, facing and the swimming body.
	if moving:
		_stroke -= delta
		if _stroke <= 0.0 and swim_state == "swim":
			_stroke = 0.9 if not running else 0.6
			_sfx("swim_stroke", -14.0)
	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() > 0.2:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(flat.x, flat.y), 1.0 - exp(-8.0 * delta))
	var anim := "Swim_Idle"
	var lift := 0.0
	var tilt := 0.0
	if swim_state == "swim":
		if moving:
			anim = "Swim_Crawl" if running and stamina_swim > 0.0 else "Swim_Fwd"
			lift = 0.38 if anim == "Swim_Fwd" else 0.42
	else:
		if dir.length() > 0.1:
			anim = "Swim_Fwd"
			lift = 0.3
			tilt = -asin(clampf(dir.normalized().y, -0.95, 0.95))
	body.position.y = lerpf(body.position.y, lift, 1.0 - exp(-6.0 * delta))
	body.rotation.x = lerp_angle(body.rotation.x, tilt, 1.0 - exp(-6.0 * delta))
	body.foot_plant = false
	body.play(anim, 0.3, 1.25 if anim == "Swim_Crawl" else 1.0)
	_update_camera(delta)


## Something solid at the waterline straight ahead (a pier, a boat, a bank or
## a shelf under the surface), low enough to haul yourself on to?
func _try_climb(fwd: Vector3) -> void:
	var surf := surface_y(global_position)
	var space := get_world_3d().direct_space_state
	var reach := 0.35 + float(swim_cfg.get("climb_reach", 0.9))
	var high := float(swim_cfg.get("climb_height", 1.7))
	for h: float in [0.2, -0.55, -1.05]:
		var from := Vector3(global_position.x, surf + h, global_position.z)
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * reach)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y > 0.7:
			continue
		var top := (hit.position as Vector3) + fwd * 0.4
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(top.x, surf + high + 0.3, top.z), Vector3(top.x, surf - 1.1, top.z))
		q2.exclude = [get_rid()]
		var h2 := space.intersect_ray(q2)
		if h2.is_empty() or (h2.normal as Vector3).y < 0.7:
			continue
		var y: float = (h2.position as Vector3).y
		if y < surf - 1.0 or y > surf + high:
			continue
		# A boat: get in it.
		var n: Node = h2.collider
		while n and not n.has_method("board"):
			n = n.get_parent()
		if n and n.has_method("board"):
			_leave_water()
			global_position = (h2.position as Vector3) + Vector3(0, 0.1, 0)
			n.board()
			return
		_climb_t = 0.0
		_climb_from = global_position
		_climb_to = (h2.position as Vector3) + Vector3(0, 0.05, 0)
		body.position = Vector3.ZERO
		body.rotation.x = 0.0
		body.play_once("Jump_Land", 0.15, 0.7)
		velocity = Vector3.ZERO
		return


func _climb(delta: float) -> void:
	_climb_t += delta / 0.7
	var k := clampf(_climb_t, 0.0, 1.0)
	var p := _climb_from.lerp(_climb_to, smoothstep(0.0, 1.0, k))
	p.y = lerpf(_climb_from.y, _climb_to.y, smoothstep(0.0, 0.6, k))   # up first, then over the edge
	global_position = p
	if _climb_t >= 1.0:
		_leave_water()
		velocity = Vector3.ZERO
	_update_camera(delta)


# ---------- Sitting and lying ----------
# Seats carry their real size (Furniture.usable meta): "seat_h" (top of the
# seat above the floor), "back" (distance from the spot to the front of the
# backrest, 0 = none) and "span" (half the length of a bench, so you sit where
# you stand along it). Beds carry "bed_w" and "bed_l". The baked poses
# (tools/bake_anims.gd) were measured: SIT_POSE gives, for each, the height of
# the hip joints and how far behind the feet's origin they are. The body is
# placed so the backs of the thighs rest on the seat and the pelvis meets the
# backrest; lying, the back rests on the mattress and the head on the pillow.

const SIT_POSE := Furniture.SIT_POSE
const THIGH_R := Furniture.THIGH_R
const SEAT_BACK := Furniture.SEAT_BACK
const LIE_BACK := 0.17      ## the back behind the body's origin plane (lying: below)
const LIE_HEAD := 1.57      ## the head bone above the feet
const SIT_TIME := 0.55
const LIE_TIME := 0.95
const EDGE_Z := -0.7         ## where you sit on a bed's edge, from its spot (foot end)

## True while lying on a bed (seat is the bed's spot).
var lying := false
## Seconds left in a sit / lie / get-up transition (no control meanwhile).
var pose_busy := 0.0
var _bed_side := Vector3.ZERO     ## world point beside the bed you got in from
var _seat_xf := Transform3D()     ## body's world transform while seated / lying
var _seat_ride := []              ## where you and your body are on a seat that moves, in its own space


## Where the body goes to sit on `spot` (world), using its real size.
func seat_transform(spot: Node3D, pose := "Sit_Rest", from := Vector3.INF) -> Transform3D:
	return Furniture.seat_transform(spot, pose, from)


## Sits on a chair, bench or pew (lie = true: lies down on a bed instead).
## Ignored while riding, dead or already seated.
func sit_on(spot: Node3D, lie := false) -> void:
	if lie:
		lie_on(spot)
		return
	if not _can_rest():
		return
	_rest_prep()
	seat = spot
	spot.set_meta("taken", "player")   # villagers won't sit in your lap
	_stand_at = global_position
	var from := body.global_transform
	var pose := str(spot.get_meta("pose", "Sit_Rest"))
	_seat_xf = seat_transform(spot, pose, global_position)
	global_position = Vector3(_seat_xf.origin.x, spot.global_position.y, _seat_xf.origin.z)
	body.anim.play(pose, SIT_TIME)
	body.current = pose
	if spot.has_meta("rides"):
		var inv := spot.global_transform.affine_inverse()
		_seat_ride = [inv * global_position, inv * _seat_xf, inv * _stand_at]
		body.foot_plant = false          # (the feet hang; there is no floor for them to look for)
	await _move_body(from, _seat_xf, SIT_TIME, spot if spot.has_meta("rides") else null)


## Lies down on a bed: sits on the edge on the side you came from (or the
## free side), swings the legs up and lies back, head on the pillow.
func lie_on(spot: Node3D) -> void:
	if not _can_rest():
		return
	_rest_prep()
	seat = spot
	lying = true
	_stand_at = global_position
	var bed := spot.global_transform.orthonormalized()
	var w := float(spot.get_meta("bed_w", 1.3))
	var side := 1.0 if (bed.affine_inverse() * global_position).x >= 0.0 else -1.0
	# (spot space: the bed's middle is EDGE_Z behind the spot, which is at the foot end)
	if _blocked(bed * Vector3(0, -0.3, EDGE_Z), bed * Vector3(side * (w * 0.5 + 0.55), -0.3, EDGE_Z)):
		side = -side
	var floor_y := spot.global_position.y - float(spot.get_meta("spot_y", 0.78))
	_bed_side = bed * Vector3(side * (w * 0.5 + 0.42), 0, EDGE_Z)
	_bed_side.y = floor_y
	global_position = _bed_side
	var edge := _edge_transform(spot, side)
	_seat_xf = lie_transform(spot)
	var from := body.global_transform
	body.anim.play("Sit_Bed", SIT_TIME)
	body.current = "Sit_Bed"
	await _move_body(from, edge, SIT_TIME)
	if seat != spot:
		return
	body.anim.play("Lie_Rest", LIE_TIME * 0.8)
	body.current = "Lie_Rest"
	await _move_body(edge, _seat_xf, LIE_TIME)


## The body sitting on the bed's edge, facing out on `side` (+1 = bed's +x).
func _edge_transform(spot: Node3D, side: float) -> Transform3D:
	var bed := spot.global_transform.orthonormalized()
	var w := float(spot.get_meta("bed_w", 1.3))
	var sp: Dictionary = SIT_POSE["Sit_Bed"]
	var basis := bed.basis * Basis(Vector3.UP, side * PI * 0.5)
	# Hip joints 0.12 m in from the edge; body origin is in front of them.
	var hip := bed * Vector3(side * (w * 0.5 - 0.12), 0, EDGE_Z)
	var origin: Vector3 = hip + basis.z * -float(sp.hip_z)
	origin.y = bed.origin.y - float(spot.get_meta("spot_y", 0.78)) + float(spot.get_meta("seat_h", 0.66)) + THIGH_R - float(sp.hip_y)
	return Transform3D(basis, origin)


## The body lying on its back on the bed, head on the pillow (world).
func lie_transform(spot: Node3D) -> Transform3D:
	var bed := spot.global_transform.orthonormalized()
	var floor_y := bed.origin.y - float(spot.get_meta("spot_y", 0.78))
	var basis := bed.basis * Basis(Vector3.RIGHT, -PI * 0.5)
	var origin: Vector3 = bed * Vector3(0, 0, float(spot.get_meta("pillow_z", -1.6)) + LIE_HEAD)
	origin.y = floor_y + float(spot.get_meta("seat_h", 0.66)) - 0.02 + LIE_BACK
	return Transform3D(basis, origin)


func _can_rest() -> bool:
	return not dead and horse == null and seat == null and brawl.is_empty() and pose_busy <= 0.0


func _rest_prep() -> void:
	if gun and gun.drawn:
		gun.set_drawn(false)
	_end_swing()
	blocking = false
	dodge_t = -1.0
	body.cancel_action()
	body.set_sword_drawn(false)
	velocity = Vector3.ZERO


func _blocked(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var ray := PhysicsRayQueryParameters3D.create(a, b)
	ray.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Moves the body (world transform) from a to b over secs, eased. `on`: both are places on something that is moving itself.
func _move_body(a: Transform3D, b: Transform3D, secs: float, on: Node3D = null) -> void:
	pose_busy = secs
	var tw := create_tween()
	var to_on := on.global_transform.affine_inverse() if on else Transform3D()
	tw.tween_method(func(t: float) -> void:
		body.global_transform = (on.global_transform if is_instance_valid(on) else Transform3D()) * (to_on * a).interpolate_with(to_on * b, t), 0.0, 1.0, secs) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	pose_busy = 0.0


## Gets up: off the chair back to where you stood, or out of bed (sit up,
## feet down, stand) beside it. instant: no animation (a fight, a load).
func stand_up(instant := false) -> void:
	if seat == null:
		return
	var was_lying := lying
	var spot := seat
	seat = null
	lying = false
	if is_instance_valid(spot) and spot.get_meta("taken", "") == "player":
		spot.remove_meta("taken")
	if instant or not is_instance_valid(spot) or not is_inside_tree():
		pose_busy = 0.0
		var yaw := body.global_rotation.y
		if was_lying:
			yaw = spot.global_rotation.y if is_instance_valid(spot) else 0.0
			if global_position.distance_to(_bed_side) < 0.5:
				global_position = _bed_side
		elif global_position.distance_to(_stand_at) < 1.5:
			global_position = _stand_at
		_reset_body(yaw)
		return
	var from := body.global_transform
	if was_lying:
		var bed := spot.global_transform.orthonormalized()
		var side := 1.0 if (bed.affine_inverse() * _bed_side).x >= 0.0 else -1.0
		var edge := _edge_transform(spot, side)
		body.anim.play("Sit_Bed", LIE_TIME * 0.8)
		body.current = "Sit_Bed"
		await _move_body(from, edge, LIE_TIME)
		from = edge
	else:
		global_position = _stand_at
		if spot.has_meta("rides"):            # (it goes on while you get up: you are simply on your feet)
			_reset_body(from.basis.get_euler().y)
			return
	var yaw2 := from.basis.get_euler().y
	var up := Transform3D(Basis(Vector3.UP, yaw2), global_position)
	body.anim.play("Idle", SIT_TIME)
	body.current = "Idle"
	await _move_body(from, up, SIT_TIME)
	if seat == null:
		_reset_body(yaw2)


func _reset_body(yaw: float) -> void:
	body.position = Vector3.ZERO
	body.rotation = Vector3(0.0, yaw - global_rotation.y, 0.0)
	body.cancel_action()
	body.play("Idle", 0.2)


# ---------- Riding ----------

## Two fingers to the lips: a sharp whistle that calls your horse (see Stable.whistle).
func whistle() -> void:
	if dead or in_conversation:
		return
	if horse == null and is_on_floor() and swing < 0 and dodge_t < 0.0:
		if gun and gun.reloading():
			return
		body.play_once("Whistle", 0.1)
	whistled.emit()


## Climbs onto a horse: the explorer sits in the saddle and the stick now
## steers the horse (walk, trot; sprint to gallop).
func mount(h: Horse, from_anim := false) -> void:
	if horse != null or dead:
		return
	if not mount_anim.is_empty() and not from_anim:
		mount_anim = {}
	horse = h
	if gun and gun.drawn:
		gun.set_drawn(false)
	_end_swing()
	blocking = false
	dodge_t = -1.0
	body.cancel_action()
	body.set_sword_drawn(false)
	ride_speed = 0.0
	ride_yaw = h.rotation.y
	global_position = h.global_position
	velocity = Vector3.ZERO
	body.rotation.y = ride_yaw + PI
	body.position.y = float(ride.get("saddle_height", 1.56)) - float(ride.get("rider_hips", 0.62))
	body.play("Ride", 0.0 if from_anim else 0.25)
	spring.spring_length = float(ride.get("camera_distance", 6.0))
	_horse_shape.disabled = false
	h.set_ridden(self)
	ridden.emit(true)


## Getting on or off with animation: {kind: "mount"|"dismount", phase:
## "walk"|"turn"|"brake"|"play", horse, spot, side (1 left, -1 right), t, ...}.
var mount_anim: Dictionary = {}

const MOUNT_SIDE := 0.75   # metres from the horse's centre line (tools/bake_anims.gd)


## True while the explorer is climbing on or off a horse.
func is_mounting() -> bool:
	return not mount_anim.is_empty()


## Walks to the horse's left side (or right, if the left is blocked), puts a
## foot in the stirrup and climbs into the saddle. The horse stands still.
func begin_mount(h: Horse) -> void:
	if horse != null or dead or is_mounting() or h.rider != null:
		return
	var side := _free_side(h)
	if side == 0:
		said.emit("There's no room to get on here.")
		return
	if gun and gun.drawn:
		gun.set_drawn(false)
	_end_swing()
	blocking = false
	dodge_t = -1.0
	body.cancel_action()
	body.set_sword_drawn(false)
	h.speed = 0.0
	h.set_ridden(self)   # holds the horse still while you get on
	mount_anim = {"kind": "mount", "phase": "walk", "horse": h, "side": side, "t": 0.0, "yaw": h.rotation.y,
		"via": _round_the_horse(h, side)}


## Waypoints that lead round the horse's head or tail when you start on the
## far side (walking straight would bump into the horse).
func _round_the_horse(h: Horse, side: int) -> Array:
	var yaw := h.rotation.y
	var left := Vector3(-cos(yaw), 0, sin(yaw))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var rel := global_position - h.global_position
	if rel.dot(left) * side > 0.3:
		return []   # already on the right side
	var end := 1.0 if rel.dot(fwd) > 0.0 else -1.0
	var ends := 1.7 if end > 0.0 else 1.9   # the tail end is longer
	var tip := h.global_position + fwd * ends * end
	return [tip - left * side * 0.9, tip + left * side * 0.9]


## Stops the horse, then climbs down on its left side (or right).
func begin_dismount() -> void:
	if horse == null or is_mounting():
		return
	mount_anim = {"kind": "dismount", "phase": "brake", "horse": horse, "side": 0, "t": 0.0, "yaw": ride_yaw}


## Which side of the horse has room to stand: 1 left, -1 right, 0 neither.
func _free_side(h: Horse) -> int:
	var space := get_world_3d().direct_space_state
	for side in [1, -1]:
		var spot := _mount_spot(h, h.rotation.y, side)
		var ray := PhysicsRayQueryParameters3D.create(h.global_position + Vector3.UP * 1.0, spot + Vector3.UP * 1.0)
		ray.exclude = [get_rid()]
		if space.intersect_ray(ray).is_empty():
			return side
	return 0


func _mount_spot(h: Horse, yaw: float, side: int) -> Vector3:
	var left := Vector3(-cos(yaw), 0, sin(yaw))
	return h.global_position + left * MOUNT_SIDE * side


func _update_mount(delta: float) -> void:
	var m := mount_anim
	var h: Horse = m.horse
	if not is_instance_valid(h):
		mount_anim = {}
		return
	m.t += delta
	var follow := global_position + Vector3(0, 1.6 if m.phase != "play" else 2.2, 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(follow, 1.0 - exp(-10.0 * delta))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)
	var anim := ("Mount" if m.kind == "mount" else "Dismount") + ("" if m.side == 1 else "_R")
	match m.phase:
		"walk":
			# Walk round to the stirrup (never a jump): steer, step, re-check.
			var spot := _mount_spot(h, m.yaw, m.side)
			var via: Array = m.via
			if not via.is_empty():
				spot = via[0]
				var d := spot - global_position
				d.y = 0.0
				if d.length() < 0.35:
					via.pop_front()
					m.t = 0.0
					return
			var to := spot - global_position
			to.y = 0.0
			if via.is_empty() and (to.length() < 0.12 or m.t > 3.0) or m.t > 4.0:
				if to.length() > 0.6:   # couldn't get there: give up rather than snap
					_cancel_mount("Something's in the way.")
					return
				m.phase = "turn"
				m.t = 0.0
				m.from = global_position
				m.from_yaw = body.rotation.y
				return
			var v := to.normalized() * minf(walk_speed, to.length() / delta)
			velocity = Vector3(v.x, velocity.y - gravity * delta, v.z)
			move_and_slide()
			body.rotation.y = lerp_angle(body.rotation.y, atan2(to.x, to.z), clampf(delta * 10.0, 0.0, 1.0))
			body.play("Walk", 0.2)
		"turn":
			# Last step into place, facing the way the horse faces.
			var k := clampf(m.t / 0.25, 0.0, 1.0)
			var spot := _mount_spot(h, m.yaw, m.side)
			spot.y = h.global_position.y
			global_position = (m.from as Vector3).lerp(spot, k)
			body.rotation.y = lerp_angle(m.from_yaw, m.yaw + PI, k)
			body.play("Idle", 0.2)
			if k >= 1.0:
				m.phase = "play"
				m.t = 0.0
				velocity = Vector3.ZERO
				m.dur = body.play_once(anim, 0.15)
		"brake":
			# Rein in first; the horse slows to a stand before you climb down.
			_ride(delta, Vector2.ZERO, Vector3.ZERO, false, false, false)
			if ride_speed < 0.3 or m.t > 3.0:
				var side := _free_side(h)
				if side == 0:
					_cancel_mount("There's no room to get off here.")
					return
				m.side = side
				m.yaw = ride_yaw
				anim = "Dismount" + ("" if side == 1 else "_R")
				# From here the body stands on the ground beside the horse, in the
				# saddle pose the animation starts with (the same pose as Ride).
				horse = null
				_horse_shape.disabled = true
				ride_speed = 0.0
				h.speed = 0.0
				spring.spring_length = camera_distance
				var spot := _mount_spot(h, ride_yaw, side)
				spot.y = h.global_position.y
				global_position = spot
				velocity = Vector3.ZERO
				body.position = Vector3.ZERO
				body.rotation.y = ride_yaw + PI
				m.phase = "play"
				m.t = 0.0
				m.dur = body.play_once(anim, 0.0)
		"play":
			# The horse and the explorer hold still while the animation plays.
			h.speed = 0.0
			h.rotation.y = m.yaw
			if m.t >= float(m.get("dur", 1.4)) - 0.02:
				mount_anim = {}
				body.cancel_action()   # the last frame is the Ride / standing pose
				if m.kind == "mount":
					h.rider = null
					mount(h, true)
				else:
					h.set_ridden(null)
					body.play("Idle", 0.15)
					ridden.emit(false)


func _cancel_mount(msg: String) -> void:
	var h: Horse = mount_anim.horse
	var kind: String = mount_anim.kind
	mount_anim = {}
	if kind == "mount" and is_instance_valid(h):
		h.set_ridden(null)
	said.emit(msg)


## Gets off beside the horse, which stays where it is.
func dismount() -> void:
	if not mount_anim.is_empty():
		var h: Horse = mount_anim.horse
		mount_anim = {}
		if is_instance_valid(h) and h.rider == self and horse == null:
			h.set_ridden(null)
			body.position = Vector3.ZERO
			return
	if horse == null:
		return
	var h := horse
	horse = null
	h.speed = 0.0
	h.set_ridden(null)
	_horse_shape.disabled = true
	body.position.y = 0.0
	spring.spring_length = camera_distance
	# Step down on the horse's left side (or right, if the left is a wall).
	var left := Vector3(-cos(ride_yaw), 0, sin(ride_yaw))
	var spot := h.global_position + left * 1.0
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(h.global_position + Vector3.UP, spot + Vector3.UP)
	ray.exclude = [get_rid()]
	if not space.intersect_ray(ray).is_empty():
		spot = h.global_position - left * 1.0
	var ground: float = data.height(spot.x, spot.z) if data else spot.y
	global_position = Vector3(spot.x, maxf(ground, h.global_position.y) + 0.1, spot.z)
	velocity = Vector3.ZERO
	body.rotation.y = ride_yaw + PI
	body.play("Idle", 0.2)
	ridden.emit(false)


func _ride(delta: float, stick: Vector2, wish: Vector3, running: bool, walking: bool, want_jump: bool) -> void:
	var amount := stick.length()
	var want := 0.0
	if amount > 0.05:
		if running:
			want = float(ride.get("gallop_speed", 13.0))
		elif walking:
			want = float(ride.get("walk_speed", 2.4))
		elif amount < 0.6:
			want = float(ride.get("walk_speed", 2.4)) * clampf(amount / 0.6, 0.5, 1.0)
		else:
			want = float(ride.get("trot_speed", 6.5))
		# The horse turns towards where the stick points (no spinning on the spot at a gallop).
		var goal := atan2(-wish.x, -wish.z)
		var diff := wrapf(goal - ride_yaw, -PI, PI)
		var rate: float = float(ride.get("turn_rate", 3.2)) * lerpf(1.4, 0.8, clampf(ride_speed / 13.0, 0.0, 1.0))
		var step := clampf(diff, -rate * delta, rate * delta)
		ride_yaw += step
		_turn_rate = lerpf(_turn_rate, absf(step) / maxf(delta, 0.001), 1.0 - exp(-4.0 * delta))
		# Pulling hard round slows the horse down instead of skidding.
		want *= clampf(1.0 - absf(diff) / PI * 0.8, 0.25, 1.0)
		# A horse can only lean so far: a bend taken at speed needs grip
		# (speed x turn rate, smoothed over the last quarter second or so).
		if _turn_rate > 0.05:
			want = minf(want, maxf(float(ride.get("grip", 4.6)) / _turn_rate, float(ride.get("trot_speed", 6.5))))
	else:
		_turn_rate = lerpf(_turn_rate, 0.0, 1.0 - exp(-4.0 * delta))
	if in_conversation or dead:
		want = 0.0
	if _in_lava():
		want *= combat.get("lava_speed_factor", 0.75)
	var rate2: float = float(ride.get("accel", 5.0)) if want > ride_speed else float(ride.get("brake", 9.0))
	ride_speed = move_toward(ride_speed, want, rate2 * delta)
	var fwd := Vector3(-sin(ride_yaw), 0, -cos(ride_yaw))
	velocity.x = fwd.x * ride_speed
	velocity.z = fwd.z * ride_speed
	if is_on_floor():
		air_time = 0.0
		if want_jump and ride_speed > 0.5:
			velocity.y = float(ride.get("jump_velocity", 6.2))
	else:
		air_time += delta
		velocity.y -= gravity * delta
	_horse_shape.basis = Basis(Vector3.UP, ride_yaw) * Basis(Vector3.RIGHT, PI * 0.5)
	move_and_slide()
	# Bumping into a wall stops the horse rather than letting it run on the spot.
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if is_on_wall() and real < ride_speed * 0.5:
		ride_speed = move_toward(ride_speed, real, 20.0 * delta)
	horse.global_position = global_position
	horse.rotation.y = ride_yaw
	horse.speed = ride_speed
	body.rotation.y = ride_yaw + PI
	body.position.y = float(ride.get("saddle_height", 1.56)) - float(ride.get("rider_hips", 0.62)) + horse.saddle_bob() * 1.6 - horse.stride_drop
	body.play("Ride", 0.25)
	var follow := global_position + Vector3(0, float(ride.get("camera_height", 2.5)), 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(follow, 1.0 - exp(-14.0 * delta))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)


# ---------- Unarmed fighting ----------

## Starts or ends brawl mode (FightClub). rules: data/fight_club.json; {} ends it.
func set_brawl(rules: Dictionary, opponent: Node3D) -> void:
	brawl = rules
	brawl_target = opponent
	max_stamina = float(rules.get("player", {}).get("stamina", 100.0)) if not rules.is_empty() else 100.0
	stamina = max_stamina
	counter_t = 0.0
	_downs = 0
	strike = ""
	strike_queued = ""
	guarding = false
	slip_t = -1.0
	floored = false
	_end_swing()
	blocking = false
	dodge_t = -1.0
	if gun and gun.drawn:
		gun.set_drawn(false)
	body.set_sword_drawn(false)
	if body.sword_hip:
		body.sword_hip.visible = rules.is_empty()   # fists only: the sword stays outside
	body.cancel_action()
	body.play("Fight_Idle" if not rules.is_empty() else "Idle", 0.2)


## True while slipping a punch (it misses).
func slipping() -> bool:
	var iv: Array = brawl.get("slip_iframes", [0.04, 0.32])
	return slip_t >= iv[0] and slip_t <= iv[1]


func _brawl_update(delta: float, want_punch: bool, want_kick: bool, want_heavy: bool, want_guard: bool, want_slip: bool) -> void:
	if floored:
		guarding = false
		return
	var p: Dictionary = brawl.player
	_strike_chain -= delta
	counter_t -= delta
	if strike == "":
		stamina = minf(max_stamina, stamina + float(brawl.get("stamina_regen", 16.0)) * (0.45 if guarding else 1.0) * delta)
	if slip_t >= 0.0:
		slip_t += delta
		if slip_t > 0.5:
			slip_t = -1.0
	guarding = want_guard and strike == "" and slip_t < 0.0
	var next := ""
	if want_heavy:
		next = str(p.heavy)
	elif want_kick:
		var kicks: Array = p.kicks
		_kick_i = (_kick_i + 1) % kicks.size() if _strike_chain > 0.0 and _last_kind == "kick" else 0
		_last_kind = "kick"
		next = kicks[_kick_i]
	elif want_punch:
		var punches: Array = p.punches
		_punch_i = (_punch_i + 1) % punches.size() if _strike_chain > 0.0 and _last_kind == "punch" else 0
		_last_kind = "punch"
		next = punches[_punch_i]
	if want_slip and strike == "" and slip_t < 0.0 and stamina >= 6.0:
		slip_t = 0.0
		stamina -= float(brawl.get("slip_stamina", 8.0))
		body.cancel_action()
		body.play_once("Fight_Slip", 0.05, 1.2)
		var side := Basis(Vector3.UP, body.rotation.y) * Vector3(-1.0 if randf() < 0.5 else 1.0, 0, -0.6)
		velocity += side.normalized() * 3.0
		dodged.emit()
	elif next != "":
		if strike == "":
			_throw(next)
		elif strike_t > strike_len * float(p.get("chain_at", 0.55)) * 0.5:
			strike_queued = next
	if strike != "":
		strike_t += delta
		var m: Dictionary = brawl.moves[strike]
		var f := strike_t / strike_len
		if not strike_landed and f >= m.live[0] and f <= m.live[1]:
			_strike_check(m)
		if strike_queued != "" and f >= float(p.get("chain_at", 0.55)):
			var q := strike_queued
			_throw(q)
		elif strike_t >= strike_len:
			strike = ""
			strike_queued = ""


func _throw(move: String) -> void:
	var m: Dictionary = brawl.moves[move]
	stamina = maxf(0.0, stamina - float(m.get("stamina", 8.0)))
	strike = move
	strike_t = 0.0
	strike_landed = false
	strike_queued = ""
	body.cancel_action()
	strike_len = maxf(body.play_once(m.anim, 0.05, 1.0), 0.1)
	_strike_chain = strike_len + float(brawl.player.get("combo_window", 0.5))
	var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
	if is_instance_valid(brawl_target):
		fwd = (brawl_target.global_position - global_position) * Vector3(1, 0, 1)
		# Only step as far as needed: stop short of the opponent.
		var room := fwd.length() - 1.05
		fwd = fwd.normalized() * clampf(room / maxf(float(m.get("step", 0.0)), 0.01), 0.0, 1.0)
	strike_step = fwd * float(m.get("step", 0.0)) / (strike_len * 0.35)
	swung.emit(0)


## Where a fist or foot is (world), from its bone.
func limb_position(bone: String) -> Vector3:
	var sk := body.skeleton
	var i := sk.find_bone(bone)
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else global_position + Vector3(0, 1.2, 0)


func _strike_check(m: Dictionary) -> void:
	if not is_instance_valid(brawl_target) or not brawl_target.has_method("take_strike"):
		return
	var at := limb_position(m.limb)
	var axis: Array = brawl_target.body_axis()
	var near := Geometry3D.get_closest_point_to_segment(at, axis[0], axis[1])
	if at.distance_to(near) <= brawl_target.hit_radius() + 0.14:
		strike_landed = true
		var dmg := strike_damage(strike)
		counter_t = 0.0
		var head := at.y > (axis[1] as Vector3).y - 0.3
		var landed_dmg: float = brawl_target.take_strike(dmg * (1.2 if head else 1.0), global_position, m, head)
		landed.emit(brawl_target, strike, landed_dmg)


## Damage in the ring: blocks and slips count; at zero health you go down (not die).
func brawl_hit(amount: float, from_pos: Vector3, move: String, head := false) -> float:
	if floored or dead:
		return 0.0
	if slipping():
		counter_t = float(brawl.get("counter_window", 0.6))
		return 0.0
	var to := from_pos - global_position
	to.y = 0
	var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
	var blocked := guarding and to.length() > 0.01 and fwd.dot(to.normalized()) > 0.2
	if blocked:
		amount *= float(brawl.get("block_factor", 0.2))
		stamina = maxf(0.0, stamina - float(brawl.get("block_stamina", 6.0)))
		counter_t = float(brawl.get("counter_window", 0.6))
		blocked_hit.emit()
	health -= amount
	since_damage = 0.0
	if not blocked:
		strike = ""
		strike_queued = ""
		body.cancel_action()
		body.play_once("Hit_Head" if head else "Hit_Chest", 0.05)
		hurt.emit(false)
	var away := global_position - from_pos
	away.y = 0
	if away.length() > 0.01:
		velocity += away.normalized() * (0.8 if blocked else 2.2)
	health_changed.emit(maxf(health, 0.0), max_health)
	if health <= 0.0:
		health = 0.0
		floored = true
		guarding = false
		strike = ""
		body.cancel_action()
		body.play_once("Knockdown", 0.08)
		knocked_out.emit()
	elif not blocked and amount >= 12.0 and stamina < max_stamina * 0.2 and _downs < int(brawl.get("max_knockdowns", 2)):
		_knockdown()
	return amount


## Dropped (big shot while exhausted): on the canvas a moment, then up again.
func _knockdown() -> void:
	_downs += 1
	floored = true
	guarding = false
	strike = ""
	body.cancel_action()
	var t := body.play_once("Knockdown", 0.08)
	knocked_down.emit()
	await get_tree().create_timer(t + 0.5).timeout
	if brawl.is_empty() or health <= 0.0:
		return
	body.play_once("Get_Up", 0.1)
	await get_tree().create_timer(1.3).timeout
	if brawl.is_empty() or health <= 0.0:
		return
	floored = false
	stamina = maxf(stamina, max_stamina * 0.5)


## Damage of one of your strikes now: the move, iron knuckles, how tired you
## are and whether it's a counter.
func strike_damage(move: String) -> float:
	var m: Dictionary = brawl.moves[move]
	var fatigue := lerpf(float(brawl.get("tired_damage", 0.55)), 1.0, clampf(stamina / max_stamina * 2.0, 0.0, 1.0))
	return float(m.damage) * brawl_mult * fatigue * (float(brawl.get("counter_mult", 1.5)) if counter_t > 0.0 else 1.0)


# ---------- Climbing (data/game_config.json "climb") ----------
# Push into rock too steep to walk on (the island's own ground, marked
# "climbable"; never buildings, walls or ice) to grab on. Up, down, left and
# right along the face, round corners onto the next face, a leap up with jump,
# a pull-up onto any ledge you reach, let go with roll / crouch. Stamina drains
# while you hang on and comes back on the ground (slowly resting still on a
# face that isn't sheer); run out and you hold on a moment, then fall.

var climb_cfg: Dictionary = {}
var climbing := false
var stamina_climb := 100.0
var climb_normal := Vector3.BACK
var _grip_left := 0.0
var _pull_t := -1.0
var _pull_from := Vector3.ZERO
var _pull_to := Vector3.ZERO
signal climb_changed(on: bool)


## A climbable face under this ray hit: the island's rock, steeper than you can walk, not an overhang.
func _climbable(hit: Dictionary) -> bool:
	if hit.is_empty() or not (hit.collider is Node and (hit.collider as Node).has_meta("climbable")):
		return false
	var n: Vector3 = hit.normal
	return n.y < cos(floor_max_angle) + 0.02 and n.y > -0.3


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


## Grabs the rock when you push into a face you can climb. True while climbing.
func _climb_check(stick: Vector2, wish: Vector3) -> bool:
	if climbing:
		return true
	if sliding or not _slide_ok() or stick.length() < 0.3 or stamina_climb < float(climb_cfg.get("min_start", 12.0)):
		return false
	var dir := Vector3(wish.x, 0, wish.z).normalized()
	var chest := global_position + Vector3(0, 1.0, 0)
	var hit := _ray(chest, chest + dir * float(climb_cfg.get("reach", 0.85)))
	if not _climbable(hit):
		return false
	var flat_n := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	if dir.dot(-flat_n) < 0.55:
		return false   # brushing past, not pushing into it
	_start_climb(hit.normal)
	return true


func _start_climb(n: Vector3) -> void:
	climbing = true
	climb_normal = n
	_grip_left = float(climb_cfg.get("grip_grace", 0.9))
	_pull_t = -1.0
	velocity = Vector3.ZERO
	air_time = 0.0
	_end_swing()
	body.set_sword_drawn(false)
	body.foot_plant = false
	touch_labels = {"dodge": "LET GO"}
	climb_changed.emit(true)


func _end_climb(push := 0.0) -> void:
	climbing = false
	_rope = {}
	_pull_t = -1.0
	velocity = climb_normal * push
	if touch_labels.get("dodge", "") == "LET GO":
		touch_labels = {}
	climb_changed.emit(false)


## What you hang on, if it isn't rock: {"ride": the thing it hangs from, which may move, "at": func(s) -> Vector3, a place
## s metres down it, "length": metres, "out": func() -> Vector3, away from the wall behind it, "top": where you stand
## when you are up, in the ride's own space}.
var _rope := {}
var _rope_s := 0.0


## Takes hold of a chain or a rope at its end (from the ground, or out of the saddle beside it).
func grab_rope(r: Dictionary) -> bool:
	if dead or climbing or sliding or seat != null or is_mounting() or not brawl.is_empty():
		return false
	if horse:
		dismount()
	_start_climb(r.out.call())
	_rope = r
	_rope_s = float(r.length)
	body.play("Climb_Idle", 0.2)
	return true


## Up and down hand over hand, swinging with it; roll or crouch lets go, jump leaps off, and at the top you pull
## yourself up on to whatever it hangs from, wherever that has got to by then.
func _rope_climb(delta: float, stick: Vector2, want_jump: bool, want_release: bool) -> void:
	var ride: Node3D = _rope.ride
	if not is_instance_valid(ride):
		_end_climb(0.5)
		return
	if _pull_t >= 0.0:
		_pull_t += delta / 0.95
		var k := clampf(_pull_t, 0.0, 1.0)
		var a: Vector3 = ride.global_transform * _pull_from
		var b: Vector3 = ride.global_transform * _pull_to
		var up := a.lerp(Vector3(a.x, b.y, a.z), minf(1.0, k * 1.6))
		global_position = up.lerp(b, smoothstep(0.45, 1.0, k))
		velocity = Vector3.ZERO
		if _pull_t >= 1.0:
			_end_climb()
			body.play("Idle", 0.2)
		_update_camera(delta)
		return
	if want_release or want_jump:
		_end_climb(3.0 if want_jump else 0.6)
		if want_jump:
			velocity.y = 3.2
		body.play("Jump", 0.15)
		_update_camera(delta)
		return
	var moving := absf(stick.y) > 0.15
	var tired := stamina_climb < float(climb_cfg.get("stamina", 100.0)) * 0.2
	stamina_climb = maxf(0.0, stamina_climb - (3.0 if moving else 0.8) * delta)
	if stamina_climb <= 0.0:
		_grip_left -= delta
		if _grip_left <= 0.0:
			_end_climb(0.6)
			body.play("Jump", 0.15)
			_update_camera(delta)
			return
	if moving:
		_rope_s = clampf(_rope_s + stick.y * float(climb_cfg.get("speed", 1.7)) * (0.6 if tired else 1.0) * delta, 0.3, float(_rope.length))
	climb_normal = climb_normal.slerp((_rope.out.call() as Vector3).normalized(), 1.0 - exp(-6.0 * delta))
	var hold: Vector3 = _rope.at.call(_rope_s)
	global_position = global_position.lerp(hold - Vector3.UP * 1.62 + climb_normal * 0.24, 1.0 - exp(-16.0 * delta))
	velocity = Vector3.ZERO
	if _rope_s <= 0.75 and stick.y < -0.2:
		_pull_from = ride.global_transform.affine_inverse() * global_position
		_pull_to = _rope.top
		_pull_t = 0.0
		body.play_once("Climb_PullUp", 0.12)
		_update_camera(delta)
		return
	body.rotation.y = lerp_angle(body.rotation.y, atan2(-climb_normal.x, -climb_normal.z), 1.0 - exp(-10.0 * delta))
	if not body.busy():
		if moving:
			body.play("Climb_Up", 0.2, signf(-stick.y) * maxf(0.6, absf(stick.y)))
		else:
			body.play("Climb_Idle", 0.25)
	_update_camera(delta)


func _rock_climb(delta: float, stick: Vector2, want_jump: bool, want_release: bool) -> void:
	var cfg := climb_cfg
	# Hauling up over a ledge: follow the arc, then stand.
	if _pull_t >= 0.0:
		_pull_t += delta / 0.85
		var k := clampf(_pull_t, 0.0, 1.0)
		var up := _pull_from.lerp(Vector3(_pull_from.x, _pull_to.y, _pull_from.z), minf(1.0, k * 1.6))
		global_position = up.lerp(_pull_to, smoothstep(0.45, 1.0, k))
		velocity = Vector3.ZERO
		if _pull_t >= 1.0:
			_end_climb()
			body.play("Idle", 0.2)
		_update_camera(delta)
		return
	if want_release:
		_end_climb(1.5)
		body.play("Jump", 0.15)
		_update_camera(delta)
		return
	var chest := global_position + Vector3(0, 1.0, 0)
	var hit := _ray(chest + climb_normal * 0.3, chest - climb_normal * 1.3)
	if hit.is_empty() or not (hit.collider as Node).has_meta("climbable"):
		# The face ended above the chest: a ledge to pull up onto, or nothing to hold.
		var top := _ray(chest + Vector3(0, 1.3, 0) - climb_normal * 0.7, chest + Vector3(0, -0.6, 0) - climb_normal * 0.7)
		if not top.is_empty() and top.normal.y > cos(floor_max_angle) and -stick.y > -0.2:
			_pull_from = global_position
			_pull_to = top.position + Vector3(0, 0.05, 0)
			_pull_t = 0.0
			body.play_once("Climb_PullUp", 0.12)
			stamina_climb = maxf(0.0, stamina_climb - 5.0)
		else:
			_end_climb(0.8)
		_update_camera(delta)
		return
	var n: Vector3 = hit.normal
	if n.y >= cos(floor_max_angle) + 0.02:
		# Eased off into ground you can walk: step off onto it.
		_end_climb()
		velocity = -Vector3(n.x, 0, n.z).normalized() * 1.5 + Vector3(0, 1.5, 0)
		_update_camera(delta)
		return
	climb_normal = climb_normal.slerp(n.normalized(), 1.0 - exp(-12.0 * delta))   # round corners smoothly
	var up_dir := (Vector3.UP - climb_normal * climb_normal.y).normalized()
	var side := (Basis(Vector3.UP, yaw) * Vector3.RIGHT)
	side = (side - climb_normal * side.dot(climb_normal) - up_dir * side.dot(up_dir)).normalized()
	var moving := stick.length() > 0.15
	# Stamina: hanging on costs, moving more; a still rest on a face that isn't sheer gives some back.
	var steep_deg := rad_to_deg(acos(clampf(climb_normal.y, -1.0, 1.0)))
	if not moving and steep_deg < float(cfg.get("rest_angle", 66.0)):
		stamina_climb = minf(float(cfg.get("stamina", 100.0)), stamina_climb + float(cfg.get("rest_regen", 4.0)) * delta)
	else:
		stamina_climb = maxf(0.0, stamina_climb - float(cfg.get("cost" if moving else "idle_cost", 7.0)) * delta)
	if stamina_climb <= 0.0:
		_grip_left -= delta
		if _grip_left <= 0.0:
			_end_climb(1.2)   # the fingers give out
			body.play("Jump", 0.15)
			_update_camera(delta)
			return
	else:
		_grip_left = float(cfg.get("grip_grace", 0.9))
	var v := up_dir * (-stick.y) * float(cfg.get("speed", 1.7)) + side * stick.x * float(cfg.get("side_speed", 1.5))
	if stamina_climb < float(cfg.get("stamina", 100.0)) * 0.2:
		v *= 0.6   # tired arms
	if want_jump and stamina_climb >= float(cfg.get("jump_cost", 16.0)):
		stamina_climb -= float(cfg.get("jump_cost", 16.0))
		v += up_dir * float(cfg.get("jump_speed", 4.2))
	# Hold the body a hand's breadth off the rock.
	var gap: float = (hit.position as Vector3).distance_to(chest) - 0.42
	velocity = v - climb_normal * clampf(gap * 8.0, -2.0, 2.0)
	move_and_slide()
	if is_on_floor() and -stick.y < -0.3:
		_end_climb()   # climbed down to the ground
	body.rotation.y = lerp_angle(body.rotation.y, atan2(-climb_normal.x, -climb_normal.z), 1.0 - exp(-14.0 * delta))
	if not body.busy():
		if not moving:
			body.play("Climb_Idle", 0.25)
		elif absf(stick.y) >= absf(stick.x):
			body.play("Climb_Up", 0.2, signf(-stick.y) * maxf(0.6, absf(stick.y)))
		else:
			body.play("Climb_Side", 0.2, signf(stick.x) * maxf(0.6, absf(stick.x)))
	_update_camera(delta)
