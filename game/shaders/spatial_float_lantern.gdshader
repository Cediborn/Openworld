// The paper lanterns people set on Tsukimi's lake: they rock and wander a little, and glow at night.
// Vertex colour red: 0 the wooden float, 1 paper. INSTANCE_CUSTOM.x: each lantern's own time.
// Targets Forward+, Mobile and Compatibility. Budget: no textures. Author: Claude (NAMAROTH).
shader_type spatial;
render_mode cull_back;

uniform float night = 0.0;
varying float paper;
varying float flicker;
varying vec3 at;

void vertex() {
	float t = TIME * 0.55 + INSTANCE_CUSTOM.x * 40.0;
	float rock = sin(t * 2.1) * 0.045;
	paper = COLOR.r;
	at = VERTEX;
	VERTEX.x += VERTEX.y * rock;
	VERTEX.y += sin(t * 1.7) * 0.018 - VERTEX.x * rock;
	VERTEX.xz += vec2(sin(t * 0.31), cos(t * 0.23)) * 0.35;
	flicker = 0.88 + 0.12 * sin(TIME * (5.0 + INSTANCE_CUSTOM.x * 3.0) + INSTANCE_CUSTOM.x * 60.0);
}

void fragment() {
	// The frame's four posts and two rails are drawn, the paper glows brightest where the flame is.
	float edge = max(smoothstep(0.106, 0.116, abs(at.x)) * smoothstep(0.106, 0.116, abs(at.z)), max(smoothstep(0.378, 0.390, at.y), 1.0 - smoothstep(0.058, 0.070, at.y)));
	float p = paper * (1.0 - edge);
	ALBEDO = mix(vec3(0.085, 0.055, 0.035), vec3(0.72, 0.62, 0.46), p);
	ROUGHNESS = 0.9;
	EMISSION = vec3(1.0, 0.50, 0.17) * p * night * flicker * (0.55 + 2.4 * exp(-pow((at.y - 0.16) * 6.5, 2.0)));
}
