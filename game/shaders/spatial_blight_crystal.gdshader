// Violet crystal: the corruption's growths, on beasts and in the ground.
// Author: Claude (NAMAROTH). Targets Forward+, Mobile and Compatibility; no texture reads.
// COLOR: the crystal's painted colour. UV.x: height along it (0 root, 1 point), UV.y: its
// own number, so they don't all beat together.
shader_type spatial;
render_mode cull_back;

uniform vec3 light_color : source_color = vec3(0.52, 0.2, 1.0);
uniform float energy = 1.6;
uniform float fade = 1.0;         // 0 = burnt out, grey
uniform float hit_flash = 0.0;
uniform float pulse_speed = 1.9;

void fragment() {
	float up = UV.x;
	float beat = 0.7 + 0.3 * sin(TIME * pulse_speed + UV.y * 40.0 - up * 2.5);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 c = COLOR.rgb;
	float grey = dot(c, vec3(0.33));
	ALBEDO = mix(vec3(grey * 0.55), c, fade);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.7, 0.16, fade);
	SPECULAR = 0.65;
	RIM = 0.5 * fade;
	RIM_TINT = 0.4;
	EMISSION = light_color * energy * fade * (0.12 + 0.5 * up * up + 0.6 * edge) * beat + vec3(1.0, 0.8, 1.0) * hit_flash;
}
