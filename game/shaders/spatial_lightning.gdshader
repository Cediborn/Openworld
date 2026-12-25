shader_type spatial;
// A stroke of lightning (scripts/lightning.gd). UV.x runs across the ribbon. Targets Forward+, Mobile and Compatibility.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 color = vec3(0.72, 0.86, 1.0);
uniform float fade = 1.0;

void fragment() {
	float d = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.22, 0.05, d);
	float glow = pow(max(1.0 - d, 0.0), 2.6) * 0.42;
	ALBEDO = (vec3(1.0) * core * 2.2 + color * glow) * fade;
}
