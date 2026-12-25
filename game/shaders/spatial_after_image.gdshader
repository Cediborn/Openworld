shader_type spatial;
// What stays of somebody for a moment after they have gone (scripts/after_image.gd): their edges, in pale light.
// Targets Forward+, Mobile and Compatibility. No texture reads.
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 color = vec3(0.72, 0.86, 1.0);
uniform float fade = 1.0;

void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float run = 0.75 + 0.25 * sin(VERTEX.y * 34.0 - TIME * 7.0);
	ALBEDO = color * (0.10 + 0.95 * pow(f, 2.2)) * run * fade * fade * 0.8;
}
