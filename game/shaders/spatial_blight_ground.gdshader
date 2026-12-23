// Ground the Breach has got into: black soil with violet light running in its cracks, laid
// over the meadow (BlightScar). Author: Claude (NAMAROTH). Targets Forward+, Mobile and
// Compatibility. Budget: 2 texture reads.
// sick: red = grain, green = how far the soil has gone, blue = the veins.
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
	float vein = s.b * soil;
	vec3 dark = mix(vec3(0.030, 0.025, 0.034), vec3(0.105, 0.088, 0.100), g.r * 0.7 + s.r * 0.3);
	ALBEDO = mix(dark, vec3(0.10, 0.04, 0.16), vein);
	ALPHA = clamp(soil * 1.15, 0.0, 0.97);
	ROUGHNESS = mix(0.95, 0.35, vein);
	SPECULAR = 0.35;
	// The light runs outward along the veins, wave after wave.
	float run = 0.55 + 0.45 * sin(TIME * 1.7 - r * 11.0 + g.r * 2.0);
	EMISSION = light_color * vein * vein * amount * (0.7 + 1.5 * run + 2.6 * beat);
}
