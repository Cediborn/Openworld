shader_type spatial;
// Whoever has been told their price: gold, with everything they wore still to be seen in it. The picture they had
// gives folds and features (light and dark only); the gold's shine is worked out here, so that a phone needs no
// reflections for it.
// Targets Forward+, Mobile and Compatibility. Budget: 2 texture reads.
render_mode cull_disabled;

global uniform float daylight;

uniform sampler2D look : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap;
uniform float level = 100.0;       // how far up it has come (metres over the feet); above that there is nothing of it
uniform float side = 0.0;          // 1: only on one half of the body, with a ragged edge (the Paid)
uniform float painted = 0.0;       // 1: light and dark are in the corners (statues made beforehand)
uniform float heat = 0.0;          // glowing from inside
uniform float dull = 0.0;          // 0 gold .. 1 a thin old coat of it
uniform float alive = 0.0;         // painted statues only: 0 gold .. 1 people again (cloth, skin and hair by height)

varying vec3 at;
varying flat vec3 cloth;

void vertex() {
	at = VERTEX;
	float h = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5453);
	cloth = h < 0.2 ? vec3(0.62, 0.30, 0.10) : (h < 0.4 ? vec3(0.50, 0.10, 0.09) : (h < 0.6 ? vec3(0.66, 0.58, 0.44) : (h < 0.8 ? vec3(0.14, 0.24, 0.34) : vec3(0.52, 0.40, 0.12))));
}

float ragged(vec3 p) {
	return 0.013 * sin(p.y * 23.0 + 3.0 * sin(p.y * 7.0)) + 0.009 * sin(p.y * 61.0 + p.z * 40.0) + 0.008 * sin(p.z * 31.0);
}

void fragment() {
	float edge = 0.0;
	if (side > 0.5) {
		float d = at.x + ragged(at);
		if (d < 0.0) { discard; }
		edge = 1.0 - smoothstep(0.0, 0.02, d);
	}
	if (level < 50.0) {
		float d = level + 4.0 * ragged(vec3(0.0, at.x * 2.0 + at.z, at.z)) - at.y;
		if (d < 0.0) { discard; }
		edge = max(edge, (1.0 - smoothstep(0.0, 0.07, d)) * 1.6);
	}
	vec3 c = painted > 0.5 ? COLOR.rgb : texture(look, UV).rgb;
	float l = sqrt(clamp(dot(c, vec3(0.35, 0.50, 0.15)), 0.0, 1.0));
	float t = smoothstep(0.08, 0.86, l);
	if (painted < 0.5) {
		NORMAL_MAP = texture(bumps, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	}
	vec3 gold = mix(vec3(0.20, 0.075, 0.012), vec3(1.0, 0.56, 0.135), 0.24 + 0.76 * t);
	METALLIC = 0.78 - 0.25 * dull;
	ROUGHNESS = mix(0.44, 0.27, t) + 0.25 * dull;
	SPECULAR = 0.6;
	// what it stands in, seen in it: a bright sky, a band of dark at the horizon, warm ground
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 r = reflect(-VIEW, n);
	float up = (INV_VIEW_MATRIX * vec4(r, 0.0)).y;
	float sky = smoothstep(0.05, 0.55, up) * 0.55 + smoothstep(0.55, 0.95, up) * 0.35;
	float low = smoothstep(-0.15, -0.8, up) * 0.22;
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	EMISSION = gold * (0.10 + 0.55 * sky + 0.40 * low + 0.25 * rim) * 0.80 * daylight * (1.0 - 0.5 * dull);      // (it shines a little too much, even with the sun behind it)
	ALBEDO = gold * mix(1.0, 0.8, dull) * (0.52 + 1.15 * (sky + low) + 0.30 * rim);
	EMISSION += vec3(1.0, 0.62, 0.18) * edge * 2.2 + vec3(1.0, 0.25, 0.03) * heat * (0.35 + 0.65 * (1.0 - t));
	if (alive > 0.0) {
		float k = smoothstep(0.0, 0.18, alive * 2.3 - (2.0 - at.y));      // from the top down
		vec3 whose = at.y > 1.66 ? vec3(0.10, 0.07, 0.06) : (at.y > 1.44 ? vec3(0.42, 0.24, 0.15) : cloth);
		ALBEDO = mix(ALBEDO, whose * 0.52 * (0.12 + 1.15 * l * l), k);
		METALLIC *= 1.0 - k;
		EMISSION *= 1.0 - k;
		ROUGHNESS = mix(ROUGHNESS, 0.92, k);
		EMISSION += vec3(1.0, 0.62, 0.18) * 2.0 * k * (1.0 - k);
	}
}
