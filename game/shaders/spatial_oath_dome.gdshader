shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Oathguard: a dome of gold light. Bright at its rim, thin where you look straight through it,
// with leads like a window's running up it; what strikes it leaves a ring that spreads.
uniform vec3 color : source_color = vec3(1.0, 0.74, 0.34);
uniform float light = 1.5;
uniform float up = 1.0;       // how far it has risen
uniform float fade = 1.0;
uniform vec3 hit_dir = vec3(0.0, 0.0, 1.0);
uniform float hit_t = 1.0;    // 0 as it is struck, 1 when the ring has gone
varying vec3 way;

void vertex() {
	way = normalize(VERTEX);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.2);
	float h = clamp(way.y, 0.0, 1.0);
	float a = atan(way.x, way.z);
	float up_lines = smoothstep(0.988, 1.0, cos(a * 10.0 + sin(h * 7.0) * 0.5)) * smoothstep(0.97, 0.7, h);
	float round_lines = smoothstep(0.94, 1.0, cos(h * 25.0));
	float climb = exp(-pow((h - fract(TIME * 0.4) * 1.2) * 8.0, 2.0)) * 0.16;
	float d = acos(clamp(dot(way, normalize(hit_dir)), -1.0, 1.0));
	float ring = exp(-pow((d - hit_t * 1.5) * 8.0, 2.0)) * (1.0 - hit_t) + exp(-d * d * 9.0) * max(0.0, 1.0 - hit_t * 3.0);
	float risen = smoothstep(up + 0.02, up - 0.06, h);
	float foot = exp(-h * 14.0) * 0.5;
	ALBEDO = color * light * (1.0 + ring);
	ALPHA = clamp((rim * 0.62 + (up_lines + round_lines * 0.5) * (0.10 + rim * 0.5) + climb + foot + ring * 0.9 + 0.025) * risen * fade, 0.0, 1.0);
}
