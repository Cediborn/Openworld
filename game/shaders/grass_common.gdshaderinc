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
