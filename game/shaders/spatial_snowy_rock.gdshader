// A scanned rock with snow lying on it. Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: 2 texture reads.
shader_type spatial;

uniform sampler2D photo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.62);
uniform float deep = 1.0;              // how much of it the snow covers
uniform float reach = 60.0;            // metres: gone beyond this

varying vec3 up;

void vertex() {
	up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 stone = texture(photo, UV).rgb;
	stone = mix(vec3(dot(stone, vec3(0.3, 0.59, 0.11))), stone, 0.18) * vec3(0.98, 0.97, 1.0) * tint;
	vec3 n = texture(relief, UV).rgb;
	float bed = normalize(up).y + (dot(stone, vec3(0.33)) - 0.18) * 0.9 + (n.y - 0.5) * 0.35;
	float lies = smoothstep(1.08 - 0.62 * deep, 1.22 - 0.62 * deep, bed);
	ALBEDO = mix(stone, vec3(0.68, 0.715, 0.78), lies);
	NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), lies * 0.8);
	ROUGHNESS = mix(0.92, 0.8, lies);
	SPECULAR = 0.25;
}
