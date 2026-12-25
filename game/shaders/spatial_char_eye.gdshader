shader_type spatial;
// An eye: the iris lies a little behind the clear front of it, it turns to what it looks at, and it is wet.
// Targets Forward+, Mobile and Compatibility. Budget: 1 texture read. Author: Claude (NAMAROTH).
uniform sampler2D look : source_color, filter_linear_mipmap, repeat_disable;     // white and iris, the iris in the middle
uniform vec2 gaze = vec2(0.0);       // where it looks: to its own left and up, in parts of the sheet
uniform float iris = 0.088;          // how wide the iris is on the sheet
global uniform float daylight;

varying vec3 right_way;
varying vec3 up_way;

void vertex() {
	right_way = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	up_way = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec2 uv = UV - gaze;
	vec2 c = uv - vec2(0.496, 0.501);
	float in_iris = 1.0 - smoothstep(iris * 0.80, iris * 1.05, length(c));
	// Seen from the side the iris shifts under the clear front of the eye.
	vec2 v = vec2(dot(VIEW, normalize(right_way)), -dot(VIEW, normalize(up_way)));
	vec3 col = texture(look, uv - v * 0.016 * in_iris).rgb;
	// The lids and lashes keep the light out of the corners and from under the upper lid.
	vec2 o = (UV - vec2(0.496, 0.512)) * vec2(1.0, 1.9);
	ALBEDO = col * (1.0 - 0.50 * smoothstep(0.105, 0.235, length(o)));
	ROUGHNESS = 0.09;
	SPECULAR = 0.62;
	// The sky in it: a soft pane of light high on one side, and a thin wet line along the lower lid.
	vec3 r = reflect(-VIEW, NORMAL);
	float pane = smoothstep(0.945, 0.985, dot(r, normalize(vec3(-0.34, 0.62, 0.71))));
	EMISSION = vec3(0.86, 0.93, 1.0) * pane * 0.42 * daylight;
}
