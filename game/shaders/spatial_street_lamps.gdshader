shader_type spatial;
// Hanakawa's paper lanterns while they go out one after another (scripts/nightfall.gd): those further up the street than
// dark_to (metres along it, in the town's own frame) are out. Targets Forward+, Mobile and Compatibility.
render_mode unshaded, shadows_disabled;

uniform vec3 color = vec3(1.0, 0.35, 0.15);
uniform float energy = 3.2;
uniform float dark_to = 60.0;

varying float along;

void vertex() {
	along = VERTEX.z;
}

void fragment() {
	float on = smoothstep(dark_to + 0.2, dark_to - 0.6, along);
	float gutter = smoothstep(dark_to - 5.0, dark_to - 0.6, along);
	ALBEDO = vec3(0.045, 0.010, 0.006) + color * energy * on * (1.0 - gutter * (0.45 + 0.4 * sin(TIME * 41.0 + along * 5.0)));
}
