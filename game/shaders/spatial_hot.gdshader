shader_type spatial;
// Heat laid over something: it glows where it curves away and in slow patches, and goes out from the edges.
// (Jagat Soneri's gold when he has pulled a fire onto himself: scripts/midas.gd.)
// Targets Forward+, Mobile and Compatibility. Budget: no texture reads.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform float heat = 0.0;     // 0 cold .. 1 it can be broken
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * 0.004;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float w = sin(at.x * 21.0 + 2.0 * sin(at.y * 9.0 - TIME * 1.3)) * sin(at.y * 17.0 + 2.0 * sin(at.z * 13.0 + TIME));
	float patches = smoothstep(0.9 - 1.1 * heat, 1.4 - 0.9 * heat, 0.5 + 0.5 * w + 0.35 * rim);
	vec3 c = mix(vec3(1.0, 0.16, 0.01), vec3(1.0, 0.62, 0.16), patches * heat);
	ALBEDO = c * heat * (0.25 * rim + 1.0 * patches) * 1.25;
}
