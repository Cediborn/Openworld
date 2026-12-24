// Old cloth with holes in it: tents, banners. Author: Claude (NAMAROTH). Targets Forward+,
// Mobile and Compatibility. Budget: 2 texture reads (1 without a picture).
// COLOR.rgb: stains and sun, COLOR.a: how whole the cloth is (0.5 = the edge of a tear, which
// frays along the threads of `weave`: red = threads, green = where they give way first).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D weave : filter_linear_mipmap, repeat_enable;
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_picture = false;
uniform vec4 colour : source_color = vec4(1.0);
uniform vec2 threads = vec2(6.0);        // repeats of the weave per unit of UV
uniform float sway = 0.0;                // metres the free end moves in the wind
global uniform float wind;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = has_picture ? UV.y * UV.y : smoothstep(0.95, 0.55, COLOR.a);
	VERTEX += NORMAL * sway * loose * (0.35 + 0.65 * wind) * (sin(TIME * 2.3 + w.x * 1.7 + w.y * 1.1) + 0.5 * sin(TIME * 4.1 + w.z * 2.9 - w.y * 2.0));
}

void fragment() {
	vec4 t = texture(weave, UV * threads);
	float whole = COLOR.a + (t.g - 0.5) * 0.34;
	if (whole < 0.5) {
		discard;
	}
	vec3 c = COLOR.rgb * colour.rgb * (has_picture ? texture(picture, UV).rgb : vec3(1.0));
	c *= mix(0.72, 1.12, t.r) * mix(0.55, 1.0, smoothstep(0.5, 0.62, whole));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	BACKLIGHT = c * 0.45;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
