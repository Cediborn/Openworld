shader_type spatial;
// Clothes cut from a character's own reference sheet (tools/creatures/refmodel/costumes.py).
// The photographs give colour and folds; close by, thread and grain come from the shader.
// Targets Forward+, Mobile and Compatibility. Budget: 3 texture reads.
//   stuff red  shine     green  metal     blue  how much the weave shows
// Clothes painted in plain grey are dyed (dyed = 1): blue above 0.875 takes dye_a, above 0.625 dye_b, above
// 0.375 dye_c; round 0.125 it is skin and takes skin; the rest keeps its own colour (boots, socks, straw).
render_mode cull_disabled;

uniform sampler2D look : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stuff : filter_linear_mipmap, repeat_disable;
uniform float threads = 1500.0;    // threads across the whole sheet
uniform vec3 tint : source_color = vec3(0.86);
uniform float dyed = 0.0;
uniform vec3 dye_a = vec3(0.21);    // (as light, not as painted)
uniform vec3 dye_b = vec3(0.21);
uniform vec3 dye_c = vec3(0.21);
uniform vec3 skin = vec3(1.0);     // whose skin it is, against the skin in the picture
uniform float embers = 0.0;        // fire in the cracks of it: where the sheet says all shine and no metal
uniform vec3 ember_color = vec3(1.0, 0.27, 0.035);
uniform float turn = 0.0;          // the same weave in other colours: how far round, in radians (skin stays skin)
uniform float shine = 0.0;         // light in whatever is metal on it (Oathpiercer)
uniform float wan = 0.0;           // worn by somebody who has died and come back: the colour has gone out of it
uniform vec3 glow = vec3(0.0);    // light of its own, in the picture's colours (the stone of the Law)

void fragment() {
	vec3 c = texture(look, UV).rgb * tint;
	vec3 s = texture(stuff, UV).rgb;
	vec3 n = texture(bumps, UV).rgb;
	if (dyed > 0.5 && s.b > 0.375) {
		vec3 d = s.b > 0.875 ? dye_a : (s.b > 0.625 ? dye_b : dye_c);
		c *= 4.6 * mix(vec3(dot(d, vec3(0.30, 0.55, 0.15))), d, 0.78);   // 4.6: the grey is 0.5 as painted, 0.22 as light; plant dyes are never pure
	}
	if (s.b > 0.07 && s.b < 0.18) {
		c *= skin;
	}
	if (turn != 0.0 && s.b > 0.18) {
		vec3 k = vec3(0.57735);
		c = max(c * cos(turn) + cross(k, c) * sin(turn) + k * dot(k, c) * (1.0 - cos(turn)), vec3(0.0));
	}
	vec2 t = UV * threads;
	vec2 w = fwidth(t);
	float near = (1.0 - smoothstep(0.18, 0.5, max(w.x, w.y))) * s.b * (1.0 - s.g);
	if (near > 0.01) {
		vec2 f = fract(t) - 0.5;
		float over = step(0.5, fract((floor(t.x) + floor(t.y)) * 0.5));   // warp over weft, and under
		vec2 g = mix(vec2(f.x * 1.5, f.y * 0.5), vec2(f.x * 0.5, f.y * 1.5), over);
		n.xy += g * 0.12 * near;
		c *= 1.0 - near * 0.16 * smoothstep(0.30, 0.5, max(abs(f.x), abs(f.y)));
		c *= 1.0 + near * 0.04;
	}
	c = max(c, mix(c, sqrt(c) * 0.25, 0.45));    // black cloth keeps its folds in the shade
	if (!FRONT_FACING) {
		c *= 0.45;
	}
	if (wan > 0.0) {
		c = mix(c, vec3(dot(c, vec3(0.30, 0.55, 0.15)) * 0.95 + 0.02) * vec3(0.96, 1.0, 1.05), wan * 0.72);
	}
	ALBEDO = c;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.0;
	METALLIC = s.g * 0.72;
	ROUGHNESS = clamp(0.97 - 0.72 * s.r, 0.2, 1.0);
	SPECULAR = 0.25 + 0.3 * s.r;
	EMISSION = c * c * glow + vec3(0.20, 0.26, 0.30) * wan * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.35;
	if (shine > 0.0) {
		float l = pow(0.5 + 0.5 * sin(UV.x * 210.0 + UV.y * 160.0 - TIME * 1.6), 3.0);
		EMISSION += vec3(1.0, 0.66, 0.22) * shine * s.g * (0.10 + 0.55 * l);
	}
	if (embers > 0.0) {
		float e = smoothstep(0.74, 0.96, s.r) * (1.0 - smoothstep(0.08, 0.40, s.g));
		EMISSION += ember_color * e * embers * (0.78 + 0.22 * sin(TIME * 2.3 + UV.x * 37.0 + UV.y * 23.0));
	}
}
