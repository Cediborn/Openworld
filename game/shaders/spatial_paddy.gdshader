shader_type spatial;
// Water a hand deep over mud, dead still: a rice paddy (scripts/terraces.gd). It gives back the sky, which it is
// told (nothing here can look at it), more of it the flatter you look; from above you see the mud.
// Targets Forward+, Mobile and Compatibility. No texture reads.
render_mode cull_disabled, shadows_disabled;

uniform vec3 horizon = vec3(0.60, 0.68, 0.74);     // linear
uniform vec3 zenith = vec3(0.16, 0.30, 0.52);
uniform vec3 mud : source_color = vec3(0.40, 0.42, 0.27);
uniform float rain = 0.0;

varying vec3 where;

void vertex() {
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// A breath of wind over it now and then.
	float t = TIME * 0.35;
	float breath = smoothstep(0.25, 1.0, sin(where.x * 0.11 + t) * sin(where.z * 0.09 - t * 0.7));
	vec2 r = vec2(sin(where.x * 5.1 + where.z * 2.3 + TIME * 2.1), sin(where.z * 5.7 - where.x * 1.9 + TIME * 1.8)) * (0.006 + 0.022 * breath + rain * 0.05);
	vec3 n = normalize(vec3(r.x, 1.0, r.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - where);
	float up = clamp(dot(n, v), 0.0, 1.0);
	float back = 0.20 + 0.80 * pow(1.0 - up, 2.3);
	vec3 to = reflect(-v, n);
	vec3 sky = mix(horizon, zenith, pow(clamp(to.y, 0.0, 1.0), 0.65));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mud * (1.0 - back);
	EMISSION = sky * back;
	ROUGHNESS = 0.08 + rain * 0.2;
	SPECULAR = 0.6;
}
