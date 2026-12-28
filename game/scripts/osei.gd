class_name Osei
extends Ronin
## Osei on the road with you: the twin who shoots first. He keeps well back from whoever is after you, takes his time over
## a shot, and hits. Now and then he puts something of himself in the barrel, and the shot goes through everybody in its
## way (Oathpiercer). If they come too near he uses the other end of the gun. Numbers and words: data/osei.json.
## Kaizen's shoes for all the rest: following, waiting at the camp, being where you are after a ride (Ronin).

const HIM := "osei"
const SPARK := Color(1.0, 0.80, 0.45)
const SOUL := Color(0.45, 0.95, 0.85)

var _shot_t := 1.0
var _big_t := 6.0
var _butt_t := 0.0
var _aim := 0.0               # how long he has been aiming
var _charge := 0.0            # > 0: the big one is on its way
var _spark: MeshInstance3D
var _light: OmniLight3D
var _light_t := 0.0


func _enter_tree() -> void:
	all[HIM] = self


func _exit_tree() -> void:
	if all.get(HIM) == self:
		all.erase(HIM)


func who_id() -> String:
	return HIM


func flag_name() -> String:
	return "osei"


func _file() -> String:
	return "res://data/osei.json"


func _looks() -> Dictionary:
	return {"name": "Osei", "cast": ActThree.osei_now(state), "sword": "", "lines": ["What?"], "seed": 7310, "walk": 1.6}


## Oathpiercer (act 4, flag "pierce_given"): there is light in the lines of the lock and along the barrel.
static func pierce_look(b: ExplorerBody, on_: bool) -> void:
	if b == null:
		return
	var parts: Array = [b.costume_part("rifle")] + (b.gun_hand.find_children("*", "MeshInstance3D", true, false) if b.gun_hand else [])
	for mi: Variant in parts:
		var m: ShaderMaterial = (mi as MeshInstance3D).material_override as ShaderMaterial if mi else null
		if m and m.shader.resource_path.ends_with("spatial_costume.gdshader") and (float(m.get_shader_parameter("shine") if m.get_shader_parameter("shine") != null else 0.0) > 0.5) != on_:
			(mi as MeshInstance3D).material_override = ExplorerBody._with(m, "shine", 1.0 if on_ else 0.0)


func pierce() -> bool:
	return state != null and state.has_flag("pierce_given")


## A number of his big shot, better with the gun his grandfather buried.
func _big(what: String) -> float:
	var better: Dictionary = cfg.big.get("pierce", {}) if pierce() else {}
	return float(better.get(what, cfg.big[what]))


## The gun is off his back only while there is something to use it on.
func _sheathe() -> void:
	if v.body == null or v.body.is_asleep():
		return
	var want := fighting and post == Vector3.INF
	if want != _drawn:
		_drawn = want
		v.body.set_gun_drawn(want)
		if not want:
			v.body.aim_pitch = 0.0
			_charge = 0.0
		elif world.audio:
			world.audio.play_at("shotgun_pump", v.global_position + Vector3.UP, -10.0, 0.8, 25.0)


var _look_t := 0.0

func _process(delta: float) -> void:
	super(delta)
	_look_t -= delta
	if _look_t <= 0.0 and v and is_instance_valid(v) and v.body and not v.body.is_asleep():
		_look_t = 2.0
		if pierce():
			pierce_look(v.body, true)
	if _light and _light_t > 0.0:
		_light_t -= delta
		_light.visible = _light_t > 0.0
		_spark.visible = _light_t > 0.03


func _in_a_fight(delta: float) -> void:
	_shot_t -= delta
	_big_t -= delta
	_butt_t -= delta
	var at := _foe.global_position
	var to := (at - v.global_position) * Vector3(1, 0, 1)
	var d: float = to.length() - _foe.hit_radius()
	if _calm > 0.5:
		_big_t = maxf(_big_t, _big("wait"))
	_calm = 0.0
	var b := v.body
	b.aim_pitch = lerpf(b.aim_pitch, atan2(at.y + 0.9 - (v.global_position.y + 1.4), maxf(d, 1.0)), 1.0 - exp(-8.0 * delta))
	if d < 1.7 and _butt_t <= 0.0:
		_butt_t = 2.6
		_aim = 0.0
		_charge = 0.0
		_face(at)
		var foe := _foe
		_swish("sword_swing_1", -6.0, 0.8)
		_gesture("Shield_Bash", 0.28, func() -> void:
			if is_instance_valid(foe) and foe.alive() and foe.global_position.distance_to(v.global_position) - foe.hit_radius() < 2.4:
				_strike(foe, float(cfg.butt.k), 0.4)
				if is_instance_valid(foe) and foe.alive() and foe.has_method("stagger"):
					foe.stagger())
		return
	var see := _clear_to(at)
	if _charge > 0.0:
		_charge += delta
		_face(at)
		b.play("Pistol_Aim", 0.12)
		_speed = 0.0
		if player.fx and fmod(_charge, 0.16) < delta:
			player.fx._glow(b.muzzle_position(), SOUL, 0.8 + _charge)
		if _charge > _big("charge"):
			_charge = 0.0
			_fire(true)
		return
	# A good place to shoot from: far enough off, and a clear line.
	var good := see and d > float(cfg.near) and d < float(cfg.far)
	if good:
		_speed = move_toward(_speed, 0.0, delta * 16.0)
		_face(at)
		_aim += delta
		b.play("Pistol_Aim" if _shot_t < 1.0 else "Pistol_Idle", 0.2)
		if _aim > 0.55 and _big_t <= 0.0:
			_big_t = _big("every")
			_charge = 0.01
			bark("draw")
			if world.audio:
				world.audio.play_at("oath_turn", b.global_position + Vector3.UP * 1.4, -4.0, 0.7, 40.0)
		elif _aim > 0.55 and _shot_t <= 0.0:
			_shot_t = rng.randf_range(float(cfg.shot.every[0]), float(cfg.shot.every[1]))
			_fire(false)
		_crumbs.clear()
		return
	_aim = 0.0
	var away := -to.normalized() if to.length() > 0.1 else Vector3.RIGHT
	var spot := Vector3.INF
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.7, -1.7]:
		var s: Vector3 = at + away.rotated(Vector3.UP, a * (1.0 if see else 1.6)) * (float(cfg.fight_distance) + _foe.hit_radius())
		s.y = _floor(s)
		if absf(s.y - at.y) < 3.0 and not v._deep_at(s) and s.distance_to(player.global_position) < 26.0:
			spot = s
			if a != 0.0 or see:
				break
	if spot == Vector3.INF:
		_follow(delta)
		return
	_step(spot, clampf(((spot - v.global_position) * Vector3(1, 0, 1)).length() * 1.6, 2.6, 7.0), delta)
	_crumbs.clear()


## Crack, a flash, and somebody has been hit. The big one goes on through them.
func _fire(big: bool) -> void:
	var b := v.body
	var foe := _foe
	_busy = 0.35
	b.play_once("Pistol_Shoot", 0.04)
	b.kick()
	var from := b.muzzle_position()
	var aim: Vector3 = foe.global_position + Vector3.UP * 0.95
	var way := (aim - from).normalized()
	_flash_at(from + way * 0.1, SOUL if big else SPARK)
	if world.audio:
		world.audio.play_at("rifle_soul" if big else "rifle_shot", from, 3.0 if big else 0.0, rng.randf_range(0.96, 1.04), 120.0)
	var end := aim
	if big:
		end = from + way * _big("reach")
		var met := []
		for f in player._foes():
			if not f.alive():
				continue
			var p: Vector3 = f.global_position + Vector3.UP * 0.95
			var along := clampf((p - from).dot(way), 0.0, _big("reach"))
			if p.distance_to(from + way * along) < 0.7 + f.hit_radius():
				met.append(f)
		for f in met:
			_strike(f, _big("k"), 0.9)
	elif is_instance_valid(foe) and foe.alive():
		_strike(foe, float(cfg.shot.k), 0.5)
	if player.fx:
		player.fx.streak(from, end, SOUL if big else SPARK)


func _flash_at(at: Vector3, c: Color) -> void:
	if _spark == null:
		_spark = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.42, 0.42)
		_spark.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = Firearm._flash_texture()
		_spark.material_override = m
		_spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spark.top_level = true
		add_child(_spark)
		_light = Structures.flame_light(self, Vector3.ZERO, c, 3.0, 7.0)
		_light.top_level = true
	(_spark.material_override as StandardMaterial3D).albedo_color = c
	_light.light_color = c
	_spark.global_position = at
	_light.global_position = at
	_light_t = 0.09
	_spark.visible = true
	_light.visible = true
