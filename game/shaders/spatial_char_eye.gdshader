shader_type spatial;
// An eye: the iris lies a little behind the clear front of it, it turns to what it looks at, and it is wet.
// Targets Forward+, Mobile and Compatibility. Budget: 1 texture read. Author: Claude (NAMAROTH).
uniform sampler2D look : source_color, filter_linear_mipmap, repeat_disable;     // white and iris, the iris in the middle
uniform vec2 gaze = vec2(0.0);       // where it looks: to its own left and up, in parts of the sheet
uniform float iris = 0.088;          // how wide the iris is on the sheet
uniform vec3 head_right = vec3(1.0, 0.0, 0.0);      // which way the head is turned (its mesh is bent by its bones: it can't tell itself)
uniform vec3 head_up = vec3(0.0, 1.0, 0.0);
uniform float blind = 0.0;           // 1: the eye that is marked in the vertex colours sees nothing any more, and is white
global uniform float daylight;

varying vec3 right_way;
varying vec3 up_way;
varying flat float dead;

void vertex() {
	right_way = (MODELVIEW_MATRIX * vec4(head_right, 0.0)).xyz;
	dead = blind * step(0.5, COLOR.r);
	up_way = (MODELVIEW_MATRIX * vec4(head_up, 0.0)).xyz;
}

void fragment() {
	vec2 uv = UV - gaze;
	vec2 c = uv - vec2(0.496, 0.501);
	float in_iris = 1.0 - smoothstep(iris * 0.80, iris * 1.05, length(c));
	// Seen from the side the iris shifts under the clear front of the eye.
	vec2 v = vec2(dot(VIEW, normalize(right_way)), -dot(VIEW, normalize(up_way)));
	vec3 col = texture(look, uv - v * 0.016 * in_iris).rgb;
	// A blind one: milk over everything, and only a breath left of where the iris was.
	float ring = in_iris * smoothstep(iris * 0.45, iris * 0.95, length(c));
	col = mix(col, vec3(0.47, 0.50, 0.50) - vec3(0.20, 0.17, 0.14) * ring - vec3(0.06, 0.045, 0.035) * in_iris, dead * 0.96);
	// The opening of the lids is nearly as wide as the ball, so without help the white would run out to the side and end
	// in a straight edge. Here it narrows to a point at both corners, as an eye does: there the lids lie on it.
	vec2 o = UV - vec2(0.496, 0.501);
	float across = clamp(abs(o.x) / 0.228, 0.0, 1.0);
	float taper = 1.0 - across * across;
	float room = o.y < 0.0 ? 0.090 * taper : 0.125 * taper;
	float inside = clamp((room - abs(o.y)) / 0.045, 0.0, 1.0);
	// The lids and lashes keep the light out of the corners and from under the upper lid.
	float shade = mix(0.42, 1.0, smoothstep(0.0, 1.0, inside)) * (1.0 - 0.42 * smoothstep(0.55, 1.0, across));
	vec3 flesh = vec3(0.175, 0.085, 0.064);
	col *= mix(vec3(1.0), vec3(1.0, 0.86, 0.80), smoothstep(0.40, 0.90, across));      // (redder towards the corners)
	ALBEDO = mix(flesh, col * 0.90 * shade, smoothstep(0.0, 0.34, inside));
	ROUGHNESS = mix(0.6, 0.09, smoothstep(0.0, 0.4, inside));
	SPECULAR = 0.62 * inside;
	// The sky in it: a soft pane of light high on one side, and a thin wet line along the lower lid.
	vec3 r = reflect(-VIEW, NORMAL);
	float pane = smoothstep(0.945, 0.985, dot(r, normalize(vec3(-0.34, 0.62, 0.71))));
	EMISSION = vec3(0.86, 0.93, 1.0) * pane * 0.42 * daylight * inside;
}
