shader_type spatial;
// A pool of dark on the ground (scripts/shadow_pool.gd): somebody's shadow with nobody standing in it.
// Targets Forward+, Mobile and Compatibility. No texture reads.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform float grow = 1.0;     // how far it has spread (0 to 1)
uniform float dark = 0.93;
uniform float seed = 0.0;
uniform vec3 rim = vec3(0.10, 0.13, 0.24);      // (as light)

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME * 0.9 + seed * 17.0;
	// Its edge runs out in tongues that keep moving.
	float edge = 0.76 + 0.09 * sin(a * 3.0 + t) + 0.06 * sin(a * 7.0 - t * 1.7 + seed) + 0.05 * sin(a * 13.0 + t * 2.3);
	edge *= grow;
	float m = smoothstep(edge, edge * 0.72, r) * step(0.001, grow);
	float line = smoothstep(edge * 0.70, edge * 0.92, r) * smoothstep(edge * 1.03, edge * 0.94, r);
	ALBEDO = rim * line * 0.8;
	ALPHA = clamp(m * dark + line * 0.12, 0.0, 1.0);
}
