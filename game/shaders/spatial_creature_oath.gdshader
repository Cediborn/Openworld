// Beasts touched by the Oath or its breaking: the Stone Hart and everything the
// corruption has got into. Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: 4 texture reads (5 with detail).
// The model's own photo-painted texture, a baked normal map, and a light mask:
//   red    gold light (the Oath, in the joints of the stone)
//   green  violet light (the corruption: veins, crystal)
//   blue   the order in which the gold wakes: a joint shines once `gold` passes it
// COLOR.rgb says which of three wounds a patch of violet belongs to; `wounds` puts them
// out one by one (models without wounds are white: any one of them lights all).
shader_type spatial;
render_mode cull_back;

group_uniforms surface;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D fur_noise : filter_linear_mipmap, repeat_enable;
uniform float normal_depth = 1.0;
uniform float base_roughness = 0.85;
uniform float tint = 1.0;
uniform float detail_scale = 0.0;       // repeats of fine grain across the texture (0 = none)
uniform float detail_strength = 0.35;
group_uniforms light;
uniform sampler2D glow_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 gold_color : source_color = vec3(1.0, 0.68, 0.26);
uniform vec3 violet_color : source_color = vec3(0.52, 0.2, 1.0);
uniform float gold = 0.3;               // how many of the joints are awake, 0..1
uniform float gold_energy = 3.0;
uniform float violet_energy = 2.4;
uniform vec3 wounds = vec3(1.0);
uniform float pulse_speed = 1.6;
uniform float pulse_offset = 0.0;
uniform float hit_flash = 0.0;
group_uniforms;

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb * tint;
	vec3 mask = texture(glow_tex, UV).rgb;
	float grain = 0.5;
	if (detail_scale > 0.0) {
		grain = texture(fur_noise, UV * detail_scale).r;
		base *= 1.0 + (grain - 0.5) * detail_strength;
	}
	float awake = smoothstep(mask.b - 0.06, mask.b + 0.06, gold);
	float beat = 0.72 + 0.28 * sin(TIME * pulse_speed + pulse_offset - obj_pos.y * 1.4);
	float shake = 0.8 + 0.2 * sin(TIME * 7.3 + obj_pos.z * 5.0 + pulse_offset);
	vec3 w = COLOR.rgb / max(COLOR.r + COLOR.g + COLOR.b, 0.001);
	float sick = mask.g * dot(w, wounds);
	ALBEDO = base * (1.0 - 0.5 * mask.r * awake);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(base_roughness + 0.14 * (grain - 0.5) - 0.45 * sick, 0.08, 1.0);
	SPECULAR = mix(0.35, 0.6, sick);
	EMISSION = gold_color * mask.r * awake * gold_energy * beat
			+ violet_color * sick * violet_energy * shake
			+ vec3(1.0, 0.35, 0.25) * hit_flash * 0.6;
}
