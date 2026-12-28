// The boles and boughs of the woods (tools/blender/trees.py). Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: 2 texture reads.
// COLOR: red = how much sky gets through the crown to it, green = where moss likes to grow,
// blue = where the bark has turned to its second colour (the red of a pine's upper bole).
shader_type spatial;

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 moss : source_color = vec3(0.22, 0.27, 0.09);
uniform vec3 eye = vec3(0.0);
uniform float swap = 1e9;
uniform vec3 higher = vec3(1.0);       // what the bark is multiplied by where it has turned
uniform float shine = 0.0;             // bamboo has a polish
uniform float snowed = 0.0;            // snow on a tree that stands by itself

varying float snow;
varying float up;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float mine = fract(dot(root.xz, vec2(0.371, 0.713)));
	snow = max(INSTANCE_CUSTOM.r * INSTANCE_CUSTOM.a, snowed);
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	if (distance(root.xz, eye.xz) > swap + (mine - 0.5) * 14.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 c = texture(bark, UV).rgb * tint * mix(vec3(1.0), higher, COLOR.b);
	float rough = dot(c, vec3(0.35, 0.45, 0.2));
	c = mix(c, moss * (0.45 + rough * 2.2), COLOR.g * smoothstep(0.02, 0.12, rough) * 0.55 * (1.0 - snow));
	// Snow lies along the top of every bough that is not too steep for it.
	float lies = snow * smoothstep(0.62, 0.86, up + (rough - 0.12) * 0.8);
	ALBEDO = mix(c * mix(0.25, 1.0, COLOR.r), vec3(0.60, 0.64, 0.70), lies);
	NORMAL_MAP = texture(bark_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = 0.93 - shine * (1.0 - lies);
	SPECULAR = 0.2 + shine * 0.5;
	AO = mix(0.4, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.3;
}
