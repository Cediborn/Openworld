// Carved stone that the Oath can light: the stones between the Stone Hart's antlers and the
// standing stones of its ring. Author: Claude (NAMAROTH). Targets Forward+, Mobile and
// Compatibility. Budget: 3 texture reads.
// runes: rgb the stone, alpha the cut lines. COLOR tints it (the strings they hang by).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D runes : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float normal_depth = 0.0;         // 0: no normal map on this one
uniform float detail = 0.0;               // repeats of fine grain (0: none)
uniform float glow = 0.0;                 // 0 dead .. 1 all awake
uniform vec3 gold : source_color = vec3(1.0, 0.68, 0.26);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 s = texture(runes, UV);
	vec3 c = s.rgb * COLOR.rgb;
	float g = 0.5;
	if (detail > 0.0) {
		g = texture(grain, UV * detail).r;
		c *= 0.72 + 0.56 * g;
	}
	ALBEDO = c * (1.0 - 0.45 * s.a);
	ROUGHNESS = clamp(0.88 + 0.2 * (g - 0.5), 0.0, 1.0);
	SPECULAR = 0.3;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	// The light climbs from the ground up, and never quite stands still.
	float climb = smoothstep(0.0, 0.35, glow * 1.4 - 0.06 * fract(at.y * 0.11));
	EMISSION = gold * s.a * glow * climb * 3.0 * (0.8 + 0.2 * sin(TIME * 1.3 + at.y * 1.7 + at.x));
}
