// Armour (tools/blender/armour.py): one painted sheet per set, and a mask that lets the
// same piece be rusty, honest, polished or gilded. Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: 4 texture reads.
//   mask red    where rust and dirt gather first      green  the trim that gets gilded
//        blue   metal                                 alpha  shine
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float wear = 0.18;        // 0 spotless .. 0.5 an empty knight's .. 1 a wreck
uniform float gild = 0.0;         // 0 plain trim .. 1 gold
uniform float polish = 0.0;       // 0 as forged .. 1 a mirror
uniform vec3 dye : source_color = vec3(1.0);      // tints cloth and leather
uniform vec3 metal_tint : source_color = vec3(1.0);
uniform float oath = 0.0;         // the trim shines with the Oath's own light
uniform vec3 oath_color : source_color = vec3(1.0, 0.68, 0.26);

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec4 m = texture(mask_tex, UV);
	float n = texture(grain, UV * 7.0).r;
	float rust = smoothstep(1.02 - wear, 1.28 - wear, m.r + (n - 0.5) * 0.12);
	float metal = m.b;
	a *= mix(dye, metal_tint, metal);
	float lum = dot(a, vec3(0.33));
	a = mix(a, vec3(0.86, 0.46, 0.09) * (0.55 + 1.3 * lum), m.g * gild);
	a = mix(a, a * 1.18, polish * metal);
	vec3 dirt = mix(a * vec3(0.16, 0.12, 0.09), mix(vec3(0.030, 0.0085, 0.0040), vec3(0.135, 0.033, 0.0095), n), metal);
	ALBEDO = mix(a, dirt, rust);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	METALLIC = metal * (1.0 - 0.92 * rust) * 0.92;
	ROUGHNESS = mix(clamp(0.92 - 0.66 * m.a - 0.16 * polish * metal + 0.10 * (n - 0.5), 0.12, 1.0), 0.93, rust);
	SPECULAR = 0.5;
	EMISSION = oath_color * m.g * oath * (0.8 + 0.2 * sin(TIME * 1.7));
}
