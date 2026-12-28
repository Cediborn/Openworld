class_name SkyCycle
extends Node3D
## Day and night: moves the sun and moon, colours the sky, light and fog for
## the time of day, tints the air per zone (cold blue in Frost Peaks, smoky
## orange in Ember Wastes, violet in Glow Hollow) and shows the aurora at night.
##
## Nights are moonlit, not black: a stronger blue moon (with shadows on PC, so
## forests are dappled), a moonlit ambient instead of the dark night sky's,
## and per-zone night air: moonlight off the snow in Frost Peaks, a warm lava
## glow in Ember Wastes, a violet glow in Glow Hollow. Dawn and dusk pass
## through a short blue hour. A cloud layer drifts overhead; Weather sets how
## overcast it is (`overcast`, `coverage`), adds fog (`weather_fog`) and
## lightning (`flash`).

signal night_changed(amount: float)

var cfg := {}
var time_of_day := 8.0          ## hours, 0..24
## Days since the adventure began (0 on the first day; saved). The Lantern Festival keys off it.
var day := 0
## Emitted after skip_to() (sleeping): the hours that passed.
signal time_skipped(hours: float)
var day_minutes := 16.0         ## real minutes for a full day
var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var aurora: MeshInstance3D
var aurora_mat: ShaderMaterial
var mobile := false
var night := 0.0
var zone_w := [1.0, 0.0, 0.0, 0.0, 0.0]
const MOON_ENERGY := 0.95
const NIGHT_AMBIENT := Color(0.42, 0.5, 0.72)
const NIGHT_AMBIENT_ENERGY := 0.6
## Daytime ambient: high enough that walls and faces in shade stay readable.
const DAY_AMBIENT_ENERGY := 1.55
## How much of the sky's own colour falls on the world.
const SKY_CAST := 0.42

## Set by Weather: 0 clear .. 1 dark storm sky; cloud amount; extra fog density; lightning 0..1.
var overcast := 0.0
var coverage := 0.3
var weather_fog := 0.0
var flash := 0.0
## 0..1, by Weather: how far into Tsukimi's valley you are. A paler sky, and shade that the snow all round lights up.
var winter := 0.0
## 0..1, by Weather: how far into the desert of Kesargarh. The dust in the air takes the blue out of the sky.
var dust := 0.0
var clouds: MeshInstance3D
var cloud_mat: ShaderMaterial
const CLOUDS_AT := 650.0          ## metres above the sea
var _clouds_to := 2900.0          # how far off they have faded out


func setup(is_mobile: bool, config: Dictionary) -> void:
	mobile = is_mobile
	cfg = config
	day_minutes = cfg.get("day_minutes", 16.0)
	time_of_day = cfg.get("start_hour", 8.0)

	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky_day_night.gdshader")
	sky_mat.set_shader_parameter("stars", _stars())
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_64 if mobile else Sky.RADIANCE_SIZE_256

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = NIGHT_AMBIENT
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# AgX keeps detail in both bright sky and deep shade (ACES crushed shade to black).
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.8
	env.fog_sky_affect = 0.2
	env.adjustment_enabled = true
	env.adjustment_saturation = SAT
	env.adjustment_contrast = 1.05
	# Film grade: cool shade, warm light,
	# gently lifted blacks, so the world reads like a photograph, not a toy.
	env.adjustment_color_correction = grade_lut(mobile)
	env.glow_intensity = 0.55
	env.glow_bloom = 0.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_aerial_perspective = 0.9
	env.fog_sky_affect = 0.3
	if not mobile:
		# Soft bounce light in corners and under eaves (half resolution).
		env.ssil_enabled = true
		env.ssil_radius = 4.0
		env.ssil_intensity = 0.8
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.6
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.005
		env.volumetric_fog_anisotropy = 0.6
		env.volumetric_fog_length = 120.0
		env.volumetric_fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if mobile else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 55.0 if mobile else 200.0
	sun.light_volumetric_fog_energy = 1.4
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.shadow_enabled = not mobile
	moon.shadow_blur = 2.0
	moon.directional_shadow_max_distance = 80.0
	moon.light_volumetric_fog_energy = 0.6
	add_child(moon)
	for l: DirectionalLight3D in [sun, moon]:
		l.light_cull_mask &= ~StoneModel.SUNLESS
	_build_aurora()
	_build_clouds()
	_apply()


func _build_clouds() -> void:
	clouds = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6000, 6000)
	clouds.mesh = pm
	cloud_mat = ShaderMaterial.new()
	cloud_mat.shader = load("res://shaders/spatial_sky_clouds.gdshader")
	cloud_mat.set_shader_parameter("noise_tex", Props.noise())
	clouds.material_override = cloud_mat
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.extra_cull_margin = 4000.0
	add_child(clouds)


## Procedural star field for the night sky (equirectangular).
func _stars() -> ImageTexture:
	var w := 2048 if not mobile else 1024
	var img := Image.create(w, w / 2, false, Image.FORMAT_RGB8)
	img.fill(Color(0.004, 0.006, 0.014))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in (6000 if not mobile else 2500):
		var x := rng.randi_range(0, w - 1)
		var y := int(acos(rng.randf_range(-1.0, 1.0)) / PI * (w / 2 - 1))
		var b := pow(rng.randf(), 6.0) * 0.9 + 0.08
		var tint := Color(0.8 + rng.randf() * 0.2, 0.85, 1.0 - rng.randf() * 0.2)
		img.set_pixel(x, y, tint * b)
	return ImageTexture.create_from_image(img)


func _build_aurora() -> void:
	aurora = MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Three wavy curtains high above Frost Peaks.
	for c in 3:
		var segs := 48
		for s in segs:
			var u0 := float(s) / segs
			var u1 := float(s + 1) / segs
			var p0 := _curtain(u0, c)
			var p1 := _curtain(u1, c)
			var hgt := 380.0 + c * 60.0
			var quad := [[p0, Vector2(u0, 0)], [p1, Vector2(u1, 0)], [p0 + Vector3(0, hgt, 0), Vector2(u0, 1)], [p1 + Vector3(0, hgt, 0), Vector2(u1, 1)]]
			for k in [0, 1, 2, 2, 1, 3]:
				st.set_uv(quad[k][1])
				st.set_color(Color(float(c) / 3.0, 0, 0))
				st.add_vertex(quad[k][0])
	aurora.mesh = st.commit()
	aurora_mat = ShaderMaterial.new()
	aurora_mat.shader = load("res://shaders/spatial_sky_aurora.gdshader")
	aurora_mat.set_shader_parameter("noise_tex", Props.noise())
	aurora.material_override = aurora_mat
	aurora.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aurora.custom_aabb = AABB(Vector3(-2000, 0, -2500), Vector3(4000, 2200, 2600))
	add_child(aurora)


func _curtain(u: float, c: int) -> Vector3:
	var x := lerpf(-1400.0, 1400.0, u)
	var z := -650.0 - c * 150.0 + sin(u * 9.0 + c) * 140.0 + sin(u * 23.0) * 40.0
	# High enough to clear the far mountain ring (peaks reach ~850 m).
	return Vector3(x, 900.0 + c * 80.0, z)


func set_zone(weights: Array) -> void:
	for i in 5:
		zone_w[i] = lerpf(zone_w[i], weights[i], 0.02)


## The clock waits at this hour, once it gets there: the light a scene is played in (INF = it runs on).
var hold_at := INF
## How much of the moon there is to see by (somebody can put it out: Nightfall).
var moon_left := 1.0

func _process(delta: float) -> void:
	var t := time_of_day + delta * 24.0 / (day_minutes * 60.0)
	if hold_at != INF and t >= hold_at and t < hold_at + 0.5:
		t = maxf(time_of_day, hold_at)
	if t >= 24.0:
		day += 1
	time_of_day = fmod(t, 24.0)
	var cam := get_viewport().get_camera_3d()
	if cam:
		clouds.global_position = Vector3(cam.global_position.x, CLOUDS_AT, cam.global_position.z)
		# Whatever the view distance: the clouds are gone before the camera stops seeing them.
		var up := CLOUDS_AT - cam.global_position.y
		var seen := minf(2900.0, sqrt(maxf(cam.far * cam.far - up * up, 1.0)) * 0.94)
		if absf(seen - _clouds_to) > 20.0:
			_clouds_to = seen
			cloud_mat.set_shader_parameter("fade_start", seen * 0.48)
			cloud_mat.set_shader_parameter("fade_end", seen)
	_apply()


## Moves the clock on to the next `hour` o'clock (tomorrow if it has passed),
## counting the day. Returns the hours skipped.
func skip_to(hour: float) -> float:
	var hours := fposmod(hour - time_of_day, 24.0)
	if hours < 0.05:
		hours = 24.0
	if time_of_day + hours >= 24.0:
		day += 1
	time_of_day = fmod(time_of_day + hours, 24.0)
	_apply()
	time_skipped.emit(hours)
	return hours


func _apply() -> void:
	# Sun path: rises in the east (+x) at 6:00, crosses the south (+z) at noon,
	# sets in the west at 18:00. The moon sits opposite.
	var t := (time_of_day - 6.0) / 12.0 * PI
	var elev := sin(t) * 60.0
	var e := deg_to_rad(elev)
	var to_sun := Vector3(cos(t) * cos(e), sin(e), absf(sin(t)) * 0.7 * cos(e) + 0.25).normalized()
	if to_sun.y > -0.99:
		sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	var to_moon := Vector3(-to_sun.x, absf(to_sun.y) * 0.8 + 0.5, 0.3).normalized()
	moon.basis = Basis.looking_at(-to_moon, Vector3.UP)
	var day := clampf(smoothstep(-6.0, 10.0, elev), 0.0, 1.0)
	var golden := clampf(1.0 - absf(elev - 8.0) / 22.0, 0.0, 1.0) * day
	night = 1.0 - smoothstep(-10.0, 2.0, elev)
	RenderingServer.global_shader_parameter_set("daylight", lerpf(0.16, 1.0, day) * (1.0 - overcast * 0.45))      # (what an eye has of the sky in it)

	sun.light_energy = 1.7 * day * (1.0 - overcast * 0.6) * (1.0 - winter * 0.10) + flash * 6.0
	sun.visible = day > 0.01 or flash > 0.01
	sun.light_color = Color(1.0, 0.97, 0.92).lerp(Color(1.0, 0.68, 0.38), golden)
	# Moonlight, and an ambient that keeps people and paths readable at night.
	moon.light_energy = MOON_ENERGY * night * (1.0 + zone_w[1] * 0.35) * moon_left
	moon.visible = night > 0.05
	# Lava country glows at night; the hollow's plants and crystals too.
	env.ambient_light_energy = lerpf((NIGHT_AMBIENT_ENERGY + zone_w[2] * 0.6 + zone_w[3] * 0.2) * lerpf(0.72, 1.0, moon_left), DAY_AMBIENT_ENERGY * (1.0 + overcast * 0.2) * (1.0 + winter * 0.50), day) + flash * 2.0
	# By day part of the ambient is a fixed warm-grey fill, so shade never goes black.
	env.ambient_light_sky_contribution = lerpf(0.25, lerpf(0.7, 0.42, winter), day)
	var amb := NIGHT_AMBIENT.lerp(Color(0.75, 0.85, 1.0), zone_w[1] * 0.6)
	amb = amb.lerp(Color(0.95, 0.45, 0.22), zone_w[2] * 0.85).lerp(Color(0.5, 0.35, 0.8), zone_w[3] * 0.6)
	env.ambient_light_color = amb.lerp(Color(0.78, 0.76, 0.72).lerp(Color(0.62, 0.66, 0.72), overcast).lerp(Color(0.74, 0.78, 0.86), winter), day)
	# The sky keeps its light a while after the land has lost the sun: afterglow, then the blue hour.
	var sky_day := smoothstep(-13.0, 4.0, elev)
	# Its fire is at its height as the sun touches the edge, and it comes and goes without a step.
	var sky_gold := maxf(golden, smoothstep(26.0, 3.0, elev) * smoothstep(-14.0, -3.0, elev))
	for k: Array in [["sun_dir", to_sun], ["moon_dir", to_moon], ["day", sky_day], ["golden", sky_gold], ["night", night], ["overcast", overcast], ["flash", flash], ["cast", SKY_CAST], ["winter", winter], ["dust", dust], ["moon_left", moon_left]]:
		sky_mat.set_shader_parameter(k[0], k[1])

	# Base fog for the time of day, then tinted by the zone the player is in.
	var blue_hour := clampf(1.0 - absf(elev + 4.0) / 6.0, 0.0, 1.0)
	var fog := Color(0.70, 0.78, 0.88).lerp(Color(0.95, 0.7, 0.5), lerpf(golden, sky_gold, 0.5)).lerp(Color(0.32, 0.38, 0.6), blue_hour * 0.7).lerp(Color(0.08, 0.1, 0.17), night)
	var density := 0.0006
	var zone_fog := [Color(0, 0, 0, 0), Color(0.75, 0.85, 1.0), Color(0.55, 0.38, 0.3), Color(0.35, 0.2, 0.55), Color(0.8, 0.78, 0.72)]
	var zone_density := [0.0, 0.0012, 0.0016, 0.0024, 0.0004]
	for i in range(1, 5):
		var zc: Color = zone_fog[i]
		if i != 1 and i != 4:
			zc = zc.lerp(zc * 0.35, night)
		else:
			zc = zc.lerp(Color(0.06, 0.08, 0.14), night)
		fog = fog.lerp(zc, zone_w[i] * 0.85)
		density += zone_density[i] * zone_w[i]
	fog = fog.lerp(Color(0.90, 0.79, 0.64).lerp(Color(0.95, 0.66, 0.44), golden * 0.7).lerp(Color(0.10, 0.10, 0.14), night), dust * 0.8)
	density += 0.0005 * dust
	fog = fog.lerp(Color(0.55, 0.58, 0.62).lerp(Color(0.07, 0.08, 0.1), night), overcast * 0.7)
	env.fog_light_color = fog
	env.fog_density = density + weather_fog
	if not mobile:
		env.volumetric_fog_density = 0.004 + zone_w[3] * 0.01 + zone_w[2] * 0.008
		env.volumetric_fog_albedo = Color(0.95, 0.92, 0.85).lerp(Color(0.6, 0.4, 1.0), zone_w[3]).lerp(Color(1.0, 0.5, 0.25), zone_w[2])
		env.volumetric_fog_emission = Color(0.05, 0.02, 0.08) * zone_w[3] + Color(0.12, 0.03, 0.0) * zone_w[2]
	env.adjustment_saturation = SAT - night * 0.3 - overcast * 0.2
	# Clouds: white tops and blue-grey bellies by day, sunset pink at golden hour, dark at night.
	var lit := Color(1.0, 0.98, 0.95).lerp(Color(1.0, 0.72, 0.52), golden).lerp(Color(0.12, 0.13, 0.18), night)
	var shade := Color(0.6, 0.64, 0.72).lerp(Color(0.62, 0.45, 0.5), golden).lerp(Color(0.05, 0.06, 0.09), night)
	lit = lit.lerp(Color(0.6, 0.62, 0.66).lerp(Color(0.08, 0.09, 0.11), night), overcast * 0.8)
	shade = shade.lerp(Color(0.44, 0.46, 0.5).lerp(Color(0.04, 0.04, 0.06), night), overcast)
	cloud_mat.set_shader_parameter("lit_color", lit.lerp(Color(0.9, 0.92, 1.0), flash))
	cloud_mat.set_shader_parameter("shade_color", shade.lerp(Color(0.7, 0.72, 0.8), flash))
	cloud_mat.set_shader_parameter("coverage", coverage)
	cloud_mat.set_shader_parameter("sun_dir", to_sun)

	aurora_mat.set_shader_parameter("strength", night * (0.6 + zone_w[1] * 0.8))
	aurora.visible = night > 0.02
	night_changed.emit(night)


## Day saturation after the grade (the grade already warms the light).
const SAT := 0.96


## A 3D colour lookup for the film grade (17^3; 9^3 when small). Shadows lean
## teal, highlights warm, a soft S-curve on brightness, blacks lifted a touch.
static func grade_lut(small := false) -> ImageTexture3D:
	var n := 9 if small else 17
	var imgs: Array[Image] = []
	for bz in n:
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		for gy in n:
			for rx in n:
				var c := Vector3(rx, gy, bz) / float(n - 1)
				var l := c.dot(Vector3(0.2126, 0.7152, 0.0722))
				var curve := l + 0.08 * l * (1.0 - l) * (2.0 * l - 1.0) * 2.0   # gentle S
				var k := curve / maxf(l, 0.0001) if l > 0.0001 else 1.0
				var o := c * k
				var shade := pow(1.0 - l, 2.0)
				var light := l * l
				o += Vector3(-0.02, 0.01, 0.035) * shade + Vector3(0.03, 0.012, -0.025) * light
				o = o * 0.968 + Vector3.ONE * 0.028
				img.set_pixel(rx, gy, Color(clampf(o.x, 0, 1), clampf(o.y, 0, 1), clampf(o.z, 0, 1)))
		imgs.append(img)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, n, n, n, false, imgs)
	return t


## "HH:MM" for the clock in the corner.
## Shadows setting: "off", "low" (near you only) or "high" (this device's full set).
## Screen-space shade (SSAO), bounce light (SSIL) and volumetric fog by preset
## ("low", "medium", "high"); phones and laptop mode never had them.
func set_effects(level: String) -> void:
	if mobile:
		return
	env.ssao_enabled = level != "low"
	env.ssil_enabled = level == "high"
	env.volumetric_fog_enabled = level == "high"
	# High: real bounce light from the sun and sky (SDFGI) and screen-space
	# reflections on water and wet stone. A graphics card's job, PC only.
	env.sdfgi_enabled = level == "high"
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_energy = 0.9
	env.ssr_enabled = level == "high"
	env.ssr_max_steps = 48


func set_shadow_quality(q: String) -> void:
	sun.shadow_enabled = q != "off"
	moon.shadow_enabled = q != "off" and not mobile
	var far := 55.0 if mobile else 200.0
	sun.directional_shadow_max_distance = far * (0.45 if q == "low" else 1.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if (mobile or q == "low") else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


func clock_text() -> String:
	var h := int(time_of_day)
	var m := int((time_of_day - h) * 60.0)
	return "%02d:%02d" % [h, m]
