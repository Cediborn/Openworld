// What the grass blades and the ground under them agree on: where grass grows,
// its colour, and the waves the wind rolls across it. Author: Claude (NAMAROTH).
// Included by spatial_veg_grass and spatial_env_terrain, so that from far away
// the bare ground carries on as the same meadow.

const vec2 WIND_DIR = vec2(0.83, 0.557);

// 0..1: how well grass grows here. b: zone map (snow, lava, glow, village); pm: trails, roads and water.
float grass_cover(vec4 b, vec2 pm, float slope, float height) {
	float c = 1.0 - b.r * 2.6 - b.g * 3.0;
	c *= 1.0 - smoothstep(0.26, 0.52, max(pm.r, pm.g));
	c *= 1.0 - smoothstep(0.17, 0.30, slope);          // the ground shader turns to rock from 0.3
	return clamp(c, 0.0, 1.0) * (1.0 - smoothstep(95.0, 112.0, height));
}

// The colour of a blade's upper half. broad and fine: slow and quick noise, 0..1.
vec3 grass_colour(vec4 b, float broad, float fine) {
	vec3 meadow = mix(vec3(0.098, 0.178, 0.038), vec3(0.262, 0.345, 0.080), broad);
	vec3 village = mix(vec3(0.118, 0.195, 0.048), vec3(0.255, 0.330, 0.092), broad);
	vec3 glow = mix(vec3(0.10, 0.09, 0.25), vec3(0.15, 0.28, 0.38), broad);
	vec3 c = mix(mix(meadow, village, b.a), glow, b.b);
	float dry = smoothstep(0.60, 0.90, fine * 0.55 + broad * 0.45) * (1.0 - b.b);
	c = mix(c, vec3(0.42, 0.36, 0.15), dry * 0.45);
	// Towards the Ember Wastes the grass dries and scorches before it gives out;
	// towards the snow it pales and frosts. Patchy, so the edge is ragged, not a line.
	float patch = fine * 0.5 + broad * 0.5;
	float scorch = smoothstep(0.0, 0.28, b.g + (patch - 0.5) * 0.12);
	c = mix(c, mix(vec3(0.36, 0.27, 0.11), vec3(0.20, 0.14, 0.08), smoothstep(0.15, 0.35, b.g)), scorch * 0.85);
	float frost = smoothstep(0.05, 0.4, b.r + (patch - 0.5) * 0.15);
	return mix(c, vec3(0.40, 0.45, 0.40), frost * 0.55);
}

// Gusts: long soft fronts that travel with the wind, 0 calm .. 1 the crest of a wave.
float grass_gust(sampler2D noise, vec2 xz, float t, float strength) {
	vec2 q = vec2(dot(xz, WIND_DIR), dot(xz, vec2(-WIND_DIR.y, WIND_DIR.x)) * 0.45);
	float speed = 0.6 + strength * 0.5;
	float a = texture(noise, q * 0.0105 - vec2(t * 0.050 * speed, 0.0)).r;
	float c = texture(noise, q * 0.031 - vec2(t * 0.105 * speed, 0.2)).r;
	return smoothstep(0.34, 0.74, a * 0.72 + c * 0.28);
}

// ---- The dry countries: the desert of Kesargarh and the savanna of Kwaeso (scripts/desert.gd, savanna.gd) ----
uniform sampler2D desert_map : filter_linear, repeat_disable;   // red: sand, green: red rock, blue: loose sand or forest floor, alpha: savanna
uniform vec4 desert_box = vec4(0.0);                             // its corner (x, z) and its size (0: none)

vec4 desert_at(vec2 xz) {
	vec2 q = (xz - desert_box.xy) / max(desert_box.zw, vec2(0.01));
	return desert_box.z > 0.0 && q == clamp(q, 0.0, 1.0) ? textureLod(desert_map, q, 0.0) : vec4(0.0);
}

// How the sand's edge runs: in tongues, not along a line.
float desert_ground(vec4 desert, float broad) {
	return smoothstep(0.36, 0.64, desert.r + (broad - 0.5) * 0.55 * step(0.004, desert.r));
}

// Straw grows there in tufts, none on the dunes.
float straw_cover(vec4 desert, float broad, float fine) {
	return smoothstep(0.52, 0.70, fine * 0.72 + broad * 0.28) * (1.0 - smoothstep(0.1, 0.5, desert.b)) * 0.62;
}

vec3 straw_colour(float broad, float fine) {
	return mix(vec3(0.60, 0.44, 0.20), vec3(0.40, 0.32, 0.135), smoothstep(0.35, 0.75, broad * 0.6 + fine * 0.4));
}

// The savanna's edge, in tongues too.
float savanna_ground(vec4 desert, float broad) {
	return smoothstep(0.36, 0.64, desert.a + (broad - 0.5) * 0.55 * step(0.004, desert.a));
}

// Its grass stands thick, with bald red places in it; under the trees of the forest only some comes up.
float savanna_cover(vec4 desert, float broad, float fine) {
	float open = smoothstep(0.30, 0.42, fine * 0.62 + broad * 0.38);
	return mix(open, smoothstep(0.50, 0.66, fine * 0.75 + broad * 0.25) * 0.55, smoothstep(0.35, 0.75, desert.b));
}

// Gold in the open, green where the river's trees begin, dark under the forest.
vec3 savanna_colour(vec4 desert, float broad, float fine) {
	vec3 gold = mix(vec3(0.640, 0.430, 0.150), vec3(0.440, 0.300, 0.105), smoothstep(0.30, 0.72, broad * 0.55 + fine * 0.45));
	vec3 fresh = mix(vec3(0.230, 0.270, 0.070), vec3(0.330, 0.310, 0.095), fine);
	vec3 dark = mix(vec3(0.052, 0.098, 0.024), vec3(0.115, 0.165, 0.040), fine);
	return mix(mix(gold, fresh, smoothstep(0.06, 0.34, desert.b)), dark, smoothstep(0.35, 0.75, desert.b));
}
