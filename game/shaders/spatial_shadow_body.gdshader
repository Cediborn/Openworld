shader_type spatial;
// Somebody who is only a shadow: Kage's copies, and Kage himself while nobody has lit a lantern (scripts/kage.gd).
// Targets Forward+, Mobile and Compatibility. No texture reads.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform float solid = 0.0;    // (unused by the copies; kept so that one shader serves both)
uniform vec3 rim = vec3(0.17, 0.22, 0.42);

void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float wave = 0.75 + 0.25 * sin(VERTEX.y * 26.0 + TIME * 5.0);
	ALBEDO = vec3(0.004, 0.005, 0.009) + rim * pow(f, 2.3) * 1.15 * wave;
}
