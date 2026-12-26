shader_type spatial;
// An edge of wind (scripts/wind_blade.gd). UV.x runs along the crescent, UV.y from its hollow side (0) to its edge (1).
// Targets Forward+, Mobile and Compatibility. No texture reads.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 color = vec3(0.55, 0.82, 1.0);      // (as light)
uniform float fade = 1.0;

void fragment() {
	float ends = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	float edge = pow(UV.y, 3.0);
	float line = smoothstep(0.90, 0.98, UV.y) * smoothstep(1.0, 0.985, UV.y);
	float strands = 0.55 + 0.45 * sin(UV.x * 70.0 + UV.y * 9.0) * sin(UV.x * 31.0 - TIME * 24.0);
	float a = ends * (edge * 0.55 * strands + line * 1.4 + 0.10 * UV.y);
	ALBEDO = color * a * fade * 1.8;
}
