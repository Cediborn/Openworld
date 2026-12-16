// Crags for steep rock: gullies, buttresses and strata, so a mountainside reads as
// stone at any distance. Author: Claude (NAMAROTH). Included by spatial_env_terrain
// (the island's cliffs) and spatial_env_far_mountains (the peaks on the horizon).

// Noise laid on a steep face. s: repeats per metre, across and up.
float face_noise(sampler2D n, vec3 p, vec3 bw, vec2 s) {
	float w = max(bw.x + bw.z, 0.0001);
	return (texture(n, vec2(p.z, p.y) * s).r * bw.x + texture(n, vec2(p.x, p.y) * s + 0.37).r * bw.z) / w;
}

// 0 in the crease of a gully, 1 on the rock between.
float gully(float n, float width) {
	return smoothstep(0.0, width, abs(n * 2.0 - 1.0));
}

// The stone's colour factor on a steep face.
vec3 crag(sampler2D n, vec3 p, vec3 bw, float size) {
	float big = gully(face_noise(n, p, bw, vec2(0.0034, 0.0011) / size), 0.42);
	float mid = gully(face_noise(n, p, bw, vec2(0.0105, 0.0036) / size), 0.38);
	float fine = face_noise(n, p, bw, vec2(0.041, 0.024) / size);
	float warp = face_noise(n, p, bw, vec2(0.0021, 0.0013) / size);
	float beds = smoothstep(0.30, 0.62, texture(n, vec2((p.x + p.z) * 0.0006, p.y * 0.0105 + warp * 0.55) / size).r);
	vec3 tone = mix(vec3(0.74, 0.78, 0.86), vec3(1.05, 0.93, 0.78), smoothstep(0.32, 0.68, warp));
	tone = mix(tone, vec3(0.62, 0.58, 0.55), (1.0 - beds) * 0.35);
	return tone * mix(0.42, 1.08, big) * mix(0.60, 1.06, mid) * mix(0.76, 1.20, fine);
}

// Metres the gullies cut in at q (along the face, up).
float crag_relief(sampler2D n, vec2 q, float size) {
	return (gully(texture(n, q * vec2(0.0034, 0.0011) / size).r, 0.42) * 7.0
		+ gully(texture(n, q * vec2(0.0105, 0.0036) / size).r, 0.38) * 1.5
		+ texture(n, q * vec2(0.041, 0.024) / size).r * 2.2) * size;
}

// The world normal nrm of a steep face, tilted by its gullies. Measured a couple of
// metres apart on the rock itself, as the noise is too coarse to compare neighbouring
// pixels. pick (0..1 noise) breaks up the line where the two side projections meet.
vec3 crag_normal(sampler2D n, vec3 p, vec3 nrm, vec3 bw, float size, float pick) {
	float sideways = step(0.5, bw.x / max(bw.x + bw.z, 0.0001) + (pick - 0.5) * 0.5);
	vec2 q = mix(vec2(p.x, p.y) + 0.37 / vec2(0.0034, 0.0011), vec2(p.z, p.y), sideways);
	vec3 across = mix(vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0), sideways);
	float e = 2.2 * size;
	float h = crag_relief(n, q, size);
	float dx = (crag_relief(n, q + vec2(e, 0.0), size) - h) / e;
	float dy = (crag_relief(n, q + vec2(0.0, e), size) - h) / e;
	return normalize(nrm - across * clamp(dx, -0.9, 0.9) * 0.6 - vec3(0.0, 1.0, 0.0) * clamp(dy, -0.6, 0.6) * 0.4);
}
