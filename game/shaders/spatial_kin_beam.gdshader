// The light over a stool that may be laid down (act 4): soft at its edges, gone before it is as high as a man can reach.
// Author: Claude (NAMAROTH). Targets Forward+, Mobile and Compatibility. No texture reads.
// Laid over an open cylinder; UV.y: 0 at the top.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;

uniform vec3 colour : source_color = vec3(0.42, 1.0, 0.60);
uniform float bright = 0.55;

void fragment() {
	float edge = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float up = pow(clamp(UV.y * 2.0, 0.0, 1.0), 2.4);
	float beat = 0.82 + 0.18 * sin(TIME * 3.2);
	ALBEDO = colour;
	ALPHA = edge * up * beat * bright;
}
