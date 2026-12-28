// Distant mountain ring. Author: Claude (Openworld).
// Forward+ and Mobile. Rock with snow on high, flat ground; fog does the rest.
// The rock is the cliff photo texture projected from three sides at two
// scales (big strata + finer cracks), so the ring reads as rock, not clay.
// Snow follows the weather too: global snow_cover brings it further down.
shader_type spatial;

#include "res://shaders/rock_common.gdshaderinc"

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = false;
uniform vec3 rock_color : source_color = vec3(0.36, 0.36, 0.38);
uniform vec3 rock_tint : source_color = vec3(0.6, 0.61, 0.66);
uniform vec3 snow_color : source_color = vec3(0.92, 0.94, 0.98);
uniform float snow_height = 330.0;   // snow starts around this height (metres)

global uniform float snow_cover;

const float BIG_SCALE = 0.012;       // texture repeats per metre, strata
const float FINE_SCALE = 0.05;       // texture repeats per metre, cracks
const float SNOW_DROP = 160.0;       // how far a full snowfall brings the snow line down (m)
const float DESATURATE = 0.35;     // how much colour the distant rock photo keeps (0 = full colour)

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 tri(vec3 p, vec3 bw, float s) {
	return texture(rock_tex, p.zy * s).rgb * bw.x + texture(rock_tex, p.xz * s).rgb * bw.y + texture(rock_tex, p.xy * s).rgb * bw.z;
}

void fragment() {
	float n = texture(macro_noise, wpos.xz * 0.003).r;
	float flat_ground = smoothstep(0.55, 0.8, wnrm.y);
	// The mountains behind Tsukimi, in the south-west, are white right down.
	float high_country = smoothstep(0.72, 0.92, dot(normalize(wpos.xz), vec2(-0.7071, 0.7071)));
	float line = snow_height - max(snow_cover * SNOW_DROP, high_country * 330.0);
	float snow = smoothstep(line - 80.0, line + 40.0, wpos.y + n * 120.0) * mix(0.35, 1.0, flat_ground);
	vec3 bw = pow(abs(wnrm), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	vec3 photo = tri(wpos, bw, BIG_SCALE) * 0.6 + tri(wpos, bw, FINE_SCALE) * 0.4;
	photo = mix(photo, vec3(dot(photo, vec3(0.3, 0.59, 0.11))), DESATURATE) * rock_tint;
	vec3 stone = crag(macro_noise, wpos, bw, 3.2);
	vec3 rock = (use_tex ? photo : rock_color) * stone * 1.15;
	float steep = 1.0 - smoothstep(0.35, 0.75, wnrm.y);
	snow *= mix(1.0, smoothstep(0.35, 0.8, stone.g), steep);       // bare ribs stand out of the snow
	// Their lower slopes are wooded: a dark, broken cover that thins out as they go up.
	float woods = high_country * smoothstep(0.42, 0.62, texture(macro_noise, wpos.xz * 0.0065).r + (0.5 - stone.g) * 0.3) * (1.0 - smoothstep(230.0, 380.0, wpos.y + n * 90.0));
	vec3 white = mix(snow_color, snow_color * vec3(0.70, 0.735, 0.80), high_country);
	ALBEDO = mix(mix(rock, white, snow), vec3(0.085, 0.115, 0.115), woods * 0.72);
	vec3 cut = crag_normal(macro_noise, wpos, wnrm, bw, 3.2, n);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(cut, wnrm, snow * 0.6), 0.0)).xyz);
	ROUGHNESS = 0.9 - snow * 0.2;
	AO = mix(0.65, 1.0, stone.g);
}
