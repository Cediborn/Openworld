// Frost spirit: see-through, glowing at the edges, with drifting mist.
// Author: Claude (Openworld). Targets Forward+, Mobile and Compatibility.
// Budget: 2 noise reads, alpha blended (only a few spirits are ever awake).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

group_uniforms mist;
uniform sampler2D fur_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 glow_color : source_color = vec3(0.75, 0.9, 1.0);
uniform float glow_energy = 1.0;
uniform float edge_power = 2.0;      // higher = thinner bright rim
uniform float body_alpha = 0.85;     // how solid the centre of the body looks
uniform float drift_speed = 0.12;    // how fast the mist pattern rises (UV per second)
uniform float tint = 1.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_tex = false;
uniform float base_roughness = 1.0;  // unused; keeps one parameter set for all creatures
uniform float pulse_offset = 0.0;
uniform float hit_flash = 0.0;       // 1 when struck, fades to 0
group_uniforms;

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), edge_power);
	vec2 uv = vec2(obj_pos.x + obj_pos.z, obj_pos.y - TIME * drift_speed) * 2.5;
	float m1 = texture(fur_noise, uv).r;
	float m2 = texture(fur_noise, uv * 2.3 + vec2(0.0, TIME * drift_speed * 1.7)).r;
	float mist = m1 * 0.6 + m2 * 0.4;
	// The trailing tail (low in the model) fades out entirely.
	float fade = smoothstep(0.1, 0.9, obj_pos.y);
	// (The photo is pale ice: squared, its face, ribs and hands still read through the glow.)
	vec3 col = (use_tex ? pow(texture(albedo_tex, UV).rgb, vec3(2.0)) * 1.3 : COLOR.rgb) * tint;
	ALBEDO = mix(mix(col, glow_color, rim) * glow_energy * (0.8 + 0.4 * mist), vec3(1.0, 0.5, 0.5), hit_flash);
	ALPHA = clamp((body_alpha + rim * 0.8) * (0.55 + 0.6 * mist) * fade + 0.1 * sin(TIME + pulse_offset), 0.0, 1.0);
}
