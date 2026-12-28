class_name Bow
extends Firearm
## A bow, handled like the gun (G or the gun button draws it, attack looses): hold attack
## to draw, let go to loose. A half-drawn arrow is slow and weak; at full draw it flies flat.
## Arrows are real: they drop with distance, stop in the first thing they meet, and stay
## there for a while to be picked up. Quiet, so only what is hit (or right beside it) minds.
## Tuning: data/game_config.json "bow"; the bow itself: data/items.json (ranged: true).

const ARROW_ITEM := "arrow"
const NOTHING_SEEN := [Creature.State.IDLE, Creature.State.GRAZE, Creature.State.WALK]

## How far it is drawn, 0..1.
var draw_t := 0.0
var drawing := false
var _held_before := false
var _power := false


func owned() -> bool:
	return state != null and state.ranged != ""


func ammo() -> int:
	return state.count(ARROW_ITEM) if state else 0


func capacity() -> int:
	return 1


func pumping() -> bool:
	return false


func reloading() -> bool:
	return false


func _build_effects() -> void:
	shells = 0


## The pose the body holds while it is out.
func pose() -> String:
	return "Bow_Draw" if aiming else "Idle"


func pose_time() -> float:
	return clampf(draw_t, 0.0, 0.97)


func set_drawn(on: bool) -> void:
	drawn = on and owned()
	aiming = false
	drawing = false
	draw_t = 0.0
	player.body.hold("bow" if drawn else "")
	if drawn:
		player.body.set_sword_drawn(false)
		if ammo() <= 0:
			message.emit("No arrows. Any shop sells them.")
	ammo_changed.emit()


func update(delta: float, want_fire: bool, want_aim: bool, _want_reload: bool) -> void:
	cooldown -= delta
	if not drawn:
		return
	var held: bool = player.attack_held or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_S) \
			or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if not drawing and want_fire and cooldown <= 0.0:
		if ammo() <= 0:
			message.emit("No arrows. Any shop sells them.")
			cooldown = 0.5
			return
		drawing = true
		draw_t = 0.0
		_sfx("bow_draw", -12.0, _rng.randf_range(0.95, 1.05))
	if drawing:
		draw_t = minf(1.0, draw_t + delta / maxf(0.1, float(cfg.get("draw_time", 0.8)) * player.perk("draw")))
		# A tap still draws a little; held, it waits at full draw for as long as you like.
		if not held and draw_t >= float(cfg.get("least", 0.35)):
			loose()
	aiming = drawing or want_aim or cooldown > float(cfg.get("again", 0.35)) * 0.4
	player.body.set_bow(draw_t if drawing else 0.0, drawing or cooldown <= 0.0)


## Lets the arrow go. Returns it.
func loose() -> Arrow:
	var k := draw_t
	drawing = false
	draw_t = 0.0
	cooldown = float(cfg.get("again", 0.35))
	if not state.remove_item(ARROW_ITEM, 1):
		return null
	var a := Arrow.new()
	a.bow = self
	a.damage = float(cfg.get("damage", 50.0)) * lerpf(0.3, 1.0, k) * state.damage_of(state.ranged) * (1.0 + 0.03 * (state.level - 1)) * player.perk("bow")
	a.pierce = _power
	if _power:
		a.damage *= float(cfg.get("power", 2.5))
	a.full = k >= 0.98
	var from: Vector3 = player.body.bow_position()
	var way := (aim_point() - from).normalized()
	a.velocity = way * lerpf(float(cfg.get("slow", 22.0)), float(cfg.get("fast", 58.0)), k)
	player.get_parent().add_child(a)
	a.global_position = from
	_power = false
	player.body.play_once("Bow_Shoot", 0.03)
	player.pitch = clampf(player.pitch + 0.008, -1.2, 0.6)
	_sfx("arrow_loose", -7.0, lerpf(0.85, 1.1, k))
	ammo_changed.emit()
	fired.emit(null, aim_point())
	return a


## The technique: straight to full draw, and the arrow goes through everything.
func power_shot() -> bool:
	if ammo() <= 0:
		message.emit("No arrows. Any shop sells them.")
		return false
	_power = true
	draw_t = 1.0
	player.shake = maxf(player.shake, 0.18)
	loose()
	return true


## An arrow in flight, then in whatever stopped it.
class Arrow extends Node3D:
	var bow: Bow
	var velocity := Vector3.ZERO
	var damage := 40.0
	var pierce := false
	var full := false
	var stuck := false
	var life := 0.0
	var _hit := {}
	const FOE_BODIES := 2      # the layer the Oathless walk on

	func _ready() -> void:
		add_child(WeaponModels.build("arrow"))
		if pierce:
			var tail := OmniLight3D.new()
			tail.light_color = Color(1.0, 0.8, 0.45)
			tail.light_energy = 2.0
			tail.omni_range = 4.0
			add_child(tail)

	func _physics_process(delta: float) -> void:
		life += delta
		if stuck:
			# Walk over it to have it back.
			if life > 0.4 and bow and is_instance_valid(bow.player) and bow.player.global_position.distance_to(global_position) < 1.5:
				bow.state.add_item(ARROW_ITEM, 1, true)
				bow._sfx("pickup", -14.0, 1.2)
				queue_free()
			elif life > 45.0:
				queue_free()
			return
		if life > 4.0:
			queue_free()
			return
		velocity.y -= 9.8 * delta * (0.35 if pierce else 1.0)
		var from := global_position
		var to := from + velocity * delta
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [bow.player.get_rid()]
		q.collision_mask = ~FOE_BODIES      # those are found by where their bodies really are, below
		var wall := get_world_3d().direct_space_state.intersect_ray(q)
		if not wall.is_empty():
			to = wall.position
		for c: Node3D in get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("foes"):
			if _hit.has(c) or not c.visible or not c.alive() or c.get("ally") == true:
				continue
			var ax: Array = c.body_axis()
			var pts := Geometry3D.get_closest_points_between_segments(from, to, ax[0], ax[1])
			if pts[0].distance_to(pts[1]) < c.hit_radius() + 0.06:
				_strike(c, pts[0])
				if not pierce:
					return
		global_position = to
		if velocity.length() > 0.1:
			look_at(to + velocity.normalized(), Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT)
		if not wall.is_empty():
			stuck = true
			life = 0.0
			bow._sfx("arrow_hit", -12.0, 1.0)

	func _strike(c: Node3D, at: Vector3) -> void:
		_hit[c] = true
		var p := bow.player
		var dmg := damage * p.blow_mult(c)
		if full and c is Creature and c.state in Bow.NOTHING_SEEN:
			dmg *= p.perk("unseen")
		if pierce and "guard_t" in c:
			c.guard_t = 0.0
		c.take_hit(dmg, p.global_position)
		p.landed_blow(c)
		if pierce and c.has_method("stagger"):
			c.stagger()
		p.fx.hit(at, velocity.normalized(), ImpactFx.made_of(c), 0.7 if pierce else 0.3)
		p.struck.emit(c, at)
		bow.fired.emit(c, at)
		bow._sfx("arrow_hit", -6.0, 1.05)
		if not pierce:
			if bow._rng.randf() < 0.6:   # it can be had back from where it fell
				global_position = Vector3(at.x, c.global_position.y + 0.05, at.z)
				rotation = Vector3(0.0, bow._rng.randf() * TAU, 0.0)
				stuck = true
				life = 0.0
			else:
				queue_free()
