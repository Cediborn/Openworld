class_name Weather
extends Node3D
## Weather that changes every few in-game hours: clear, cloudy, rain, storm
## (heavy rain, strong wind, lightning and thunder), snow and fog. What falls
## depends on where you are: rain becomes snow in Frost Peaks and ash in the
## Ember Wastes. Rain wets the ground, roofs and grass (darker, shinier);
## snow settles on the ground and grass and melts afterwards. Drops and flakes
## stop on roofs (a height-field collider follows the camera), so it doesn't
## rain indoors, and the rain sounds muffled inside. Saved with the game.
## Tuning: data/game_config.json "weather".

signal changed(kind: String)

## overcast: how dark and grey the sky is; coverage: cloud amount; fog: extra
## fog density; precip: how hard it rains or snows (0..1); wind: grass and rain sway.
const KINDS := {
	"clear": {"overcast": 0.0, "coverage": 0.3, "fog": 0.0, "precip": 0.0, "wind": 0.8},
	"cloudy": {"overcast": 0.35, "coverage": 0.7, "fog": 0.0004, "precip": 0.0, "wind": 1.0},
	"rain": {"overcast": 0.7, "coverage": 0.9, "fog": 0.0015, "precip": 0.6, "wind": 1.3},
	"storm": {"overcast": 0.95, "coverage": 0.98, "fog": 0.002, "precip": 1.0, "wind": 2.3},
	"snow": {"overcast": 0.55, "coverage": 0.85, "fog": 0.0025, "precip": 0.7, "wind": 1.0},
	"fog": {"overcast": 0.4, "coverage": 0.6, "fog": 0.012, "precip": 0.0, "wind": 0.5},
}
## Seconds for the sky and the rain to change over from one weather to the next.
const BLEND_TIME := 25.0
## Seconds of rain to soak the ground fully, and to dry it again.
const WET_TIME := 60.0
const DRY_TIME := 240.0
const SNOW_TIME := 90.0
const MELT_TIME := 300.0

var cfg := {}
var kind := "clear"
## In-game hours until the weather changes again.
var hours_left := 4.0
var wetness := 0.0
var snow := 0.0
## 0..1 blend from the previous weather's look to this one's.
var blend := 1.0
var indoors := false
## 0..1: in Tsukimi's valley, which has a winter of its own whatever the weather is elsewhere: a veiled
## sky and a little snow in the air.
var valley := 0.0
## The same for the desert of Kesargarh: dust in the air, few clouds, and no rain in nine years.
var desert := 0.0
var _was_at := Vector3.INF      # (whoever is suddenly somewhere else finds the light as it is there)
## "rain", "snow" or "ash": what falls here (by zone).
var precip_type := "rain"

var sky: SkyCycle
var data: WorldData
var audio: GameAudio
var village: Village
var mobile := false
var rain: GPUParticles3D
var snowfall: GPUParticles3D
var _from := {}
var _last_hour := -1.0
var _rng := RandomNumberGenerator.new()
var _thunder_in := 8.0
var _flash := 0.0
var _indoor_check := 0.0
var _wet_mats_at := -1.0


func setup(sky_cycle: SkyCycle, world_data: WorldData, is_mobile: bool, config: Dictionary) -> void:
	sky = sky_cycle
	data = world_data
	mobile = is_mobile
	cfg = config.get("weather", {})
	_rng.randomize()
	_from = KINDS.clear
	kind = str(cfg.get("start", "clear"))
	hours_left = _rng.randf_range(2.0, 5.0)
	rain = _make_rain()
	snowfall = _make_snow()
	var hf := GPUParticlesCollisionHeightField3D.new()
	hf.size = Vector3(70, 60, 70)
	hf.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256 if mobile else GPUParticlesCollisionHeightField3D.RESOLUTION_512
	hf.follow_camera_enabled = true
	hf.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(hf)


## Switches to a weather now (blending over BLEND_TIME). Unknown kinds are ignored.
func set_weather(k: String, hours := -1.0) -> void:
	if not KINDS.has(k):
		return
	_from = current()
	blend = 0.0
	kind = k
	hours_left = hours if hours > 0.0 else _rng.randf_range(float(cfg.get("min_hours", 2.0)), float(cfg.get("max_hours", 6.0)))
	changed.emit(kind)


## The look right now, blended between the last weather and this one.
func current() -> Dictionary:
	var to: Dictionary = KINDS[kind]
	var out := {}
	for key in to:
		out[key] = lerpf(float(_from.get(key, 0.0)), float(to[key]), blend)
	return out


## Picks the next weather from the chances in the config, by the zone you're in.
func pick_next(zone: int) -> String:
	var chances: Dictionary = cfg.get("chances", {"clear": 0.4, "cloudy": 0.25, "rain": 0.2, "storm": 0.06, "snow": 0.03, "fog": 0.06})
	var extra: Dictionary = cfg.get("zone_bias", {}).get(str(zone), {})
	var total := 0.0
	for k in chances:
		total += float(chances[k]) * float(extra.get(k, 1.0))
	var r := _rng.randf() * total
	for k in chances:
		r -= float(chances[k]) * float(extra.get(k, 1.0))
		if r <= 0.0:
			return k
	return "clear"


func _process(delta: float) -> void:
	if sky == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Time passes with the in-game clock (so sleeping moves the weather on too).
	var hour := sky.time_of_day
	if _last_hour >= 0.0:
		hours_left -= fposmod(hour - _last_hour, 24.0)
	_last_hour = hour
	var zone := data.dominant_zone(cam.global_position.x, cam.global_position.z) if data else 0
	if hours_left <= 0.0:
		set_weather(pick_next(zone))
	blend = minf(blend + delta / BLEND_TIME, 1.0)
	var w := current()
	var here := 1.0 if Tsukimi.covers(cam.global_position.x, cam.global_position.z) else 0.0
	valley = here if cam.global_position.distance_to(_was_at) > 80.0 else move_toward(valley, here, delta / 8.0)
	var dry := 1.0 if Desert.sand(cam.global_position.x, cam.global_position.z) > 0.5 else 0.0
	desert = dry if cam.global_position.distance_to(_was_at) > 80.0 else move_toward(desert, dry, delta / 10.0)
	_was_at = cam.global_position
	precip_type = "snow" if zone == 1 or kind == "snow" or valley > 0.5 else ("ash" if zone == 2 else "rain")
	var falling: float = w.precip * (1.0 - desert)
	if desert > 0.0:
		w.overcast *= 1.0 - 0.8 * desert
		w.coverage *= 1.0 - 0.5 * desert
	sky.dust = desert
	if valley > 0.0:
		w.overcast = maxf(w.overcast, 0.24 * valley * (1.0 - sky.night))
		w.coverage = maxf(w.coverage, 0.62 * valley)
		w.fog = maxf(w.fog, 0.0006 * valley)
	sky.winter = valley
	# Ground: soaks while it rains, dries slowly; snow settles and melts.
	if precip_type == "rain" and falling > 0.05:
		wetness = minf(wetness + delta / WET_TIME * falling * 1.5, 1.0)
	else:
		wetness = maxf(wetness - delta / DRY_TIME, 0.0)
	if precip_type == "snow" and falling > 0.05:
		snow = minf(snow + delta / SNOW_TIME * falling * 1.4, 1.0)
	else:
		snow = maxf(snow - delta / MELT_TIME, 0.0)
	RenderingServer.global_shader_parameter_set("wetness", wetness)
	RenderingServer.global_shader_parameter_set("snow_cover", snow)
	RenderingServer.global_shader_parameter_set("wind", w.wind)
	sky.overcast = w.overcast
	sky.coverage = w.coverage
	sky.weather_fog = w.fog
	_lightning(delta, falling)
	sky.flash = _flash
	# Rain and snow fall around the camera, a little upwind.
	var at := cam.global_position
	rain.global_position = at + Vector3(0, 14, 0)
	snowfall.global_position = at + Vector3(0, 9, 0)
	_set_amount(rain, falling if precip_type == "rain" else 0.0)
	_set_amount(snowfall, maxf(falling, 0.20 * valley) if precip_type != "rain" else 0.0)
	var pm: ParticleProcessMaterial = rain.process_material
	pm.direction = Vector3(0.18 * w.wind, -1.0, 0.07 * w.wind).normalized()
	var flake: StandardMaterial3D = (snowfall.draw_pass_1 as QuadMesh).material
	flake.albedo_color = Color(0.32, 0.3, 0.3, 0.9) if precip_type == "ash" else Color(1, 1, 1, 0.9)
	flake.emission = Color(1.0, 0.35, 0.05) if precip_type == "ash" else Color(0, 0, 0)
	_indoor_check -= delta
	if _indoor_check <= 0.0:
		_indoor_check = 0.5
		indoors = _roof_over(at)
	if audio:
		audio.set_weather_sound(falling if precip_type == "rain" else 0.0, clampf((w.wind - 1.0) / 1.3, 0.0, 1.0), indoors)
	if village and absf(wetness - _wet_mats_at) > 0.03:
		_wet_mats_at = wetness
		_wet_village(wetness)


func _set_amount(p: GPUParticles3D, amount: float) -> void:
	p.emitting = amount > 0.03
	p.amount_ratio = clampf(amount, 0.0, 1.0)


## Storms: a flash across the sky, then thunder a moment later.
func _lightning(delta: float, falling: float) -> void:
	_flash = maxf(_flash - delta * 5.0, 0.0)
	if kind != "storm" or blend < 0.6 or precip_type != "rain":
		return
	_thunder_in -= delta
	if _thunder_in > 0.0:
		return
	_thunder_in = _rng.randf_range(float(cfg.get("thunder_min", 6.0)), float(cfg.get("thunder_max", 16.0)))
	_flash = 1.0
	# A second flicker after the first.
	get_tree().create_timer(0.18).timeout.connect(func() -> void: _flash = 0.7)
	var delay := _rng.randf_range(0.4, 2.5)
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if audio:
			audio.sfx("thunder", -2.0 - delay * 3.0 - (8.0 if indoors else 0.0), _rng.randf_range(0.85, 1.1)))


## True when something solid is overhead (a roof or ceiling).
func _roof_over(at: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.UP * 25.0)
	return not space.intersect_ray(q).is_empty()


## Wet plaster, timber and tiles: darker and shinier.
func _wet_village(w: float) -> void:
	for key in village.mats:
		var m: StandardMaterial3D = village.mats[key]
		if not m.has_meta("dry"):
			m.set_meta("dry", [m.albedo_color, m.roughness])
		var dry: Array = m.get_meta("dry")
		m.albedo_color = (dry[0] as Color).darkened(0.15 * w)
		m.roughness = lerpf(dry[1], 0.35, w)


func _make_rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 1400 if mobile else 5000
	p.lifetime = 1.0
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-32, -40, -32), Vector3(64, 60, 64))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 1, 30)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 27.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.022, 0.75)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.82, 0.9, 0.32)
	# Drops right in front of the lens would be giant streaks: fade them out up close.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.6
	m.distance_fade_max_distance = 3.0
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	return p


func _make_snow() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 900 if mobile else 3500
	p.lifetime = 7.0
	p.preprocess = 4.0
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 50, 60))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 1, 26)
	pm.direction = Vector3(0.3, -1, 0.1)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0.4, -0.9, 0.15)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.4
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.emission_enabled = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	g.gradient = grad
	m.albedo_texture = g
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	return p


func save_state() -> Dictionary:
	return {"kind": kind, "hours_left": hours_left, "wetness": wetness, "snow": snow}


func load_state(s: Dictionary) -> void:
	if s.is_empty():
		return
	kind = str(s.get("kind", "clear")) if KINDS.has(str(s.get("kind", ""))) else "clear"
	_from = KINDS[kind]
	blend = 1.0
	hours_left = float(s.get("hours_left", 3.0))
	wetness = float(s.get("wetness", 0.0))
	snow = float(s.get("snow", 0.0))
	_last_hour = -1.0
