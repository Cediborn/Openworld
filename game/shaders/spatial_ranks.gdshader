// The forty of the Last Muster (scripts/roll_call.gd): one suit of armour drawn many times.
// INSTANCE_CUSTOM.x takes it from standing over its sword (0) to down on one knee (1; where each
// point goes is in CUSTOM0, tools/bake_ranks.gd), .y is the light in its helm, .z hides it.
// Author: Claude (NAMAROTH). Forward+, Mobile and Compatibility. Budget: 3 texture reads.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D steel_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D blade_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 light_color : source_color = vec3(0.5, 0.2, 1.0);

varying float v_light;

void vertex() {
	float k = smoothstep(0.0, 1.0, INSTANCE_CUSTOM.x);
	v_light = INSTANCE_CUSTOM.y;
	VERTEX = mix(VERTEX, CUSTOM0.xyz, k);
	if (INSTANCE_CUSTOM.z > 0.5) {
		VERTEX = vec3(0.0, -50.0, 0.0);
	}
}

void fragment() {
	vec3 a;
	float metal = 1.0;
	float rough = 0.5;
	if (UV2.x > 0.5) {
		a = texture(blade_tex, UV).rgb * 0.72;
	} else {
		a = texture(steel_tex, UV).rgb;
		vec4 m = texture(mask_tex, UV);
		// As spatial_armour paints a suit that nobody has cleaned for two hundred years.
		float rust = smoothstep(0.50, 0.76, m.r);
		vec3 dirt = mix(a * vec3(0.16, 0.12, 0.09), vec3(0.082, 0.021, 0.007), m.b);
		a = mix(a, dirt, rust);
		metal = m.b * (1.0 - 0.92 * rust);
		rough = mix(0.92 - 0.6 * m.a, 0.93, rust);
	}
	ALBEDO = a;
	METALLIC = metal * 0.85;
	ROUGHNESS = rough;
	if (UV2.y > 0.5) {         // behind the visor's sight
		ALBEDO = vec3(0.0);
		METALLIC = 0.0;
		EMISSION = light_color * v_light * 4.0;
	}
}
