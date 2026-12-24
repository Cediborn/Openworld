// The boles and boughs of the woods (tools/blender/trees.py). Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: 2 texture reads.
// COLOR: red = how much sky gets through the crown to it, green = where moss likes to grow.
shader_type spatial;

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 moss : source_color = vec3(0.22, 0.27, 0.09);
uniform vec3 eye = vec3(0.0);
uniform float swap = 1e9;

varying float snow;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float mine = fract(dot(root.xz, vec2(0.371, 0.713)));
	snow = INSTANCE_CUSTOM.r * INSTANCE_CUSTOM.a;
	if (distance(root.xz, eye.xz) > swap + (mine - 0.5) * 14.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 c = texture(bark, UV).rgb * tint;
	float rough = dot(c, vec3(0.35, 0.45, 0.2));
	c = mix(c, moss * (0.45 + rough * 2.2), COLOR.g * smoothstep(0.02, 0.12, rough) * 0.55 * (1.0 - snow));
	ALBEDO = c * mix(0.25, 1.0, COLOR.r);
	NORMAL_MAP = texture(bark_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = 0.93;
	SPECULAR = 0.2;
	AO = mix(0.4, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.3;
}
