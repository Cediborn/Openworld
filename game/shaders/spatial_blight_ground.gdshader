// Ground the Breach has got into: black soil split open, violet light deep in its cracks,
// laid over the meadow (BlightScar). Author: Claude (NAMAROTH). Targets Forward+, Mobile and
// Compatibility. Budget: 3 texture reads.
// sick: red = the cracks, green = how far the soil has gone, blue = the glow round the cracks.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform sampler2D sick : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float amount : hint_range(0.0, 1.0) = 1.0;    // 0 healed .. 1 as bad as it gets
uniform float beat = 0.0;                              // the heart of it, just now
uniform vec3 light_color : source_color = vec3(0.52, 0.2, 1.0);

void fragment() {
	vec4 s = texture(sick, UV);
	vec4 g = texture(grain, UV * 17.0);
	float r = length(UV - 0.5) * 2.0;
	// It draws back from the edge inwards as it heals.
	float soil = s.g * smoothstep(0.0, 0.22, amount * 1.25 - r * 0.95 - 0.10 + (g.r - 0.5) * 0.16 + step(0.999, amount) * 0.4);
	float crack = s.r * soil;
	float near = s.b * soil;
	// Ash-black crust, paler where it is driest, burnt darkest along the cracks.
	vec4 fine = texture(grain, UV * 61.0);
	vec3 dark = mix(vec3(0.050, 0.043, 0.052), vec3(0.165, 0.145, 0.150), g.r * 0.6 + fine.r * 0.4);
	ALBEDO = mix(dark * (1.0 - 0.5 * near), vec3(0.05, 0.02, 0.09), crack);
	ALPHA = clamp(soil * 1.15, 0.0, 0.97);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	// The light runs outward along the cracks, wave after wave.
	float run = 0.5 + 0.5 * sin(TIME * 1.7 - r * 11.0 + g.r * 1.5);
	EMISSION = light_color * amount * (crack * crack * (0.8 + 1.4 * run + 2.6 * beat) + near * near * (0.05 + 0.05 * run + 0.22 * beat));
}
