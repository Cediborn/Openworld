shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Crops: grown in code with vertex colours (COLOR.rgb = young, COLOR.a = how
// much of the ripe colour this part takes on). ripe 0..1 turns green to gold;
// the top half sways with the wind.
uniform float ripe : hint_range(0.0, 1.0) = 0.5;
uniform vec4 ripe_color : source_color = vec4(0.8, 0.62, 0.28, 1.0);
uniform float sway = 0.09;
varying float shade;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	shade = 0.82 + 0.3 * fract(sin(dot(floor(w.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
	float gust = sin(TIME * 1.3 + w.x * 0.22 + w.z * 0.17) + 0.5 * sin(TIME * 2.9 + w.x * 0.7);
	VERTEX.x += sway * gust * VERTEX.y * VERTEX.y;
	VERTEX.z += sway * 0.6 * cos(TIME * 1.1 + w.z * 0.3) * VERTEX.y * VERTEX.y;
}

void fragment() {
	vec3 c = mix(COLOR.rgb, ripe_color.rgb, COLOR.a * ripe);
	c *= shade;
	ALBEDO = c;
	ROUGHNESS = 0.9;
	BACKLIGHT = c * 0.35;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.55));
}
