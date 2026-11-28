// spatial_sky_clouds: a cloud layer drawn on one big plane high above the camera.
// Author: Claude (Openworld). Forward+ and Mobile. 4 noise samples per pixel,
// unshaded, no branching. Coverage, colour and wind come from Weather/SkyCycle.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// 0 = clear sky, 1 = solid overcast.
uniform float coverage : hint_range(0.0, 1.0) = 0.35;
// Lit tops and shaded bellies of the clouds (set per time of day and weather).
uniform vec4 lit_color : source_color = vec4(1.0, 0.98, 0.95, 1.0);
uniform vec4 shade_color : source_color = vec4(0.62, 0.66, 0.74, 1.0);
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float wind_speed = 6.0;          // metres per second the clouds drift
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);   // towards the sun, world space
// Clouds thin out towards the horizon so the plane's edge never shows.
uniform float fade_start = 1400.0;
uniform float fade_end = 2900.0;

// Size of one noise tile in metres, for the big shapes and the detail.
const float BIG_SCALE = 2600.0;
const float DETAIL_SCALE = 700.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 drift = wind_dir * wind_speed * TIME;
	vec2 p = world_pos.xz + drift;
	float n = texture(noise_tex, p / BIG_SCALE).r * 0.55
		+ texture(noise_tex, p / BIG_SCALE * 2.1 + 0.37).r * 0.25
		+ texture(noise_tex, (p + drift * 0.6) / DETAIL_SCALE).r * 0.13
		+ texture(noise_tex, (p - drift * 0.4) / DETAIL_SCALE * 2.3).r * 0.07;
	// More coverage lowers the threshold the noise has to clear to be cloud.
	float thresh = mix(0.78, 0.18, coverage);
	float density = smoothstep(thresh, thresh + 0.22, n);
	// Thick parts are darker underneath; the side facing the sun is brighter.
	float thick = smoothstep(thresh + 0.1, thresh + 0.45, n);
	float sunlit = clamp(sun_dir.y * 0.6 + 0.4, 0.0, 1.0);
	vec3 col = mix(lit_color.rgb, shade_color.rgb, thick * (1.0 - 0.4 * sunlit));
	float dist = length(world_pos.xz - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);
	ALBEDO = col;
	ALPHA = density * fade * mix(0.85, 0.97, coverage);
}
