shader_type canvas_item;
// NAMAROTH's letters appearing from left to right (scripts/opening.gd moves
// `edge`): each is lit by the ember edge that cuts it out, then cools to stone.

uniform float edge = 0.147;
uniform vec3 ember : source_color = vec3(1.0, 0.6, 0.14);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float behind = edge - UV.x;
	float hot = exp(-max(behind, 0.0) * 14.0) * step(0.1475, UV.x);
	c.rgb = mix(c.rgb, ember * (0.6 + c.r), hot * 0.85) + ember * hot * 0.35;
	c.a *= smoothstep(-0.001, 0.02, behind);
	COLOR = c * COLOR.a;
	COLOR.rgb = c.rgb;
}
