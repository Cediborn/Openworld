// The Bearer: carved red sandstone that walks. Its own picture and carving (tools/creatures/bearer), the grain of
// the stone close up, and light in its eyes. Author: Claude (NAMAROTH). Forward+, Mobile and Compatibility. 5 reads.
shader_type spatial;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D carving : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D eyes : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float fine = 17.0;             // how often the grain goes over the sheet
uniform float awake = 1.0;
uniform float gold = 0.0;              // 0..1: Golden Touch, when it is given back what was taken
uniform vec3 light : source_color = vec3(1.0, 0.70, 0.30);

void fragment() {
	vec3 c = texture(skin, UV).rgb;
	vec3 g = texture(grain, UV * fine).rgb;
	float near = clamp(1.0 - (-VERTEX.z - 8.0) / 40.0, 0.0, 1.0);
	c *= mix(vec3(1.0), 0.40 + 1.75 * g, near * 0.75);
	vec3 n = texture(carving, UV).rgb * 2.0 - 1.0;
	vec2 d = (texture(grain_normal, UV * fine).rg * 2.0 - 1.0) * near;
	ALBEDO = mix(vec3(dot(c, vec3(0.30, 0.59, 0.11))), c, 0.72) * vec3(1.02, 1.03, 1.06);
	NORMAL_MAP = normalize(vec3(n.xy + d * 0.55, max(n.z, 0.1))) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	float eye = texture(eyes, UV).r;
	EMISSION = light * eye * awake * 5.0;
}
