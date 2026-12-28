shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A circle of light laid on the ground (OathPowers, the healer's mercy, Lord Odran's order):
// a drawn seal that runs out from the middle, turns slowly, and goes out.
uniform sampler2D seal : filter_linear_mipmap, repeat_disable;
uniform vec3 color : source_color = vec3(1.0, 0.72, 0.3);
uniform float light = 1.5;
uniform float grow = 1.0;   // how far the light has run out (1 = the rim)
uniform float fade = 1.0;
uniform float turn = 0.0;   // radians
uniform float field = 0.0;  // how much the ground inside it glows

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float c = cos(turn);
	float s = sin(turn);
	vec2 q = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	float m = texture(seal, q * 0.5 + 0.5).r;
	float reached = smoothstep(grow + 0.01, grow - 0.05, r);
	float front = exp(-pow((r - grow) * 16.0, 2.0)) * smoothstep(1.02, 0.96, grow);
	float inside = field * (0.3 + 0.7 * r * r) * (0.85 + 0.15 * sin(TIME * 2.2 - r * 9.0)) * smoothstep(1.0, 0.93, r);
	ALBEDO = color * light;
	ALPHA = clamp((m * reached + inside * reached + front * 0.8) * fade, 0.0, 1.0);
}
