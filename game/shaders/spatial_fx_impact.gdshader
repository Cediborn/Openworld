shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A blow landing: a thin ring that races outwards (mode 0, lies on the ground
// or faces the camera) or a short star-shaped glint (mode 1, parries).
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float t : hint_range(0.0, 1.0) = 0.0;
uniform int mode = 0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a;
	if (mode == 0) {
		float edge = mix(0.15, 0.96, 1.0 - pow(1.0 - t, 2.5));
		float w = mix(0.22, 0.04, t);
		a = smoothstep(edge + 0.03, edge, r) * smoothstep(edge - w, edge, r) * (1.0 - t);
	} else {
		float ang = atan(p.y, p.x);
		float spikes = pow(abs(cos(ang * 2.0)), 24.0) + 0.45 * pow(abs(cos(ang * 2.0 + 0.785)), 40.0);
		float reach = mix(0.25, 1.0, spikes) * (1.0 - 0.6 * t);
		a = smoothstep(reach, 0.0, r) * (1.0 - t) * 1.6 + smoothstep(0.35, 0.0, r) * (1.0 - t);
	}
	ALBEDO = color.rgb * (1.0 + 1.5 * (1.0 - t));
	ALPHA = clamp(a, 0.0, 1.0) * color.a;
}
