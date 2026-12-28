shader_type spatial;
// A clipped tea hedge (scripts/terraces.gd): small stiff leaves, each its own tone and turned its own way, light
// on top where it is picked and dark down the sides. Far away the leaves run together into their mean.
// COLOR.g: how high on the hedge (0 foot .. 1 top). Targets Forward+, Mobile and Compatibility. No texture reads.
uniform vec3 young : source_color = vec3(0.50, 0.66, 0.24);
uniform vec3 old : source_color = vec3(0.13, 0.24, 0.10);

varying vec3 where;
varying vec3 out_of;

vec2 dice(vec2 c) {
	vec3 q = fract(vec3(c.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void vertex() {
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a = abs(out_of);
	vec2 p = a.y > 0.62 ? where.xz : (a.x > a.z ? where.zy : where.xy);
	p *= 16.0;
	float blur = clamp(max(fwidth(p.x), fwidth(p.y)) * 1.1, 0.0, 1.0);
	vec2 cell = floor(p);
	float best = 9.0;
	vec2 own = vec2(0.5);
	vec2 off = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 d = dice(c);
			vec2 v = p - c - 0.15 - d * 0.7;
			float turn = d.x * 6.283;
			vec2 q = vec2(cos(turn) * v.x + sin(turn) * v.y, cos(turn) * v.y - sin(turn) * v.x);
			float far = length(q * vec2(1.0, 1.9));      // (long leaves)
			if (far < best) {
				best = far;
				own = d;
				off = v;
			}
		}
	}
	float leaf = smoothstep(1.05, 0.25, best);
	leaf = mix(leaf, 0.62, blur);
	float tone = mix(own.y, 0.5, blur);
	float high = COLOR.g;
	vec3 col = mix(old, young, clamp(high * 0.75 + (tone - 0.5) * 0.7, 0.0, 1.0));
	ALBEDO = col * mix(0.16, 1.05, leaf) * mix(0.55, 1.0, high);
	vec3 n = out_of + vec3(off.x, 0.25, off.y) * 0.75 * (1.0 - blur) * (a.y > 0.62 ? 1.0 : 0.6);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
	ROUGHNESS = mix(0.52, 0.9, blur);
	SPECULAR = 0.35;
}
