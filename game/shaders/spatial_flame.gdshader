// A small fire on a quad that turns about its own upright to face you: hearths, braziers,
// torches. Author: Claude (NAMAROTH). Targets Forward+, Mobile and Compatibility.
// Budget: 2 texture reads. UV: x across, y down (0 the tip, 1 the foot).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 core : source_color = vec3(1.0, 0.86, 0.52);
uniform vec3 edge : source_color = vec3(1.0, 0.30, 0.05);
uniform float energy = 2.0;
uniform float burn = 1.0;         // 0 out .. 1 burning

varying float own;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	own = fract(o.x * 3.17 + o.z * 1.71);
	vec3 to = INV_VIEW_MATRIX[3].xyz - o;
	vec3 f = normalize(vec3(to.x, 0.0, to.z) + vec3(0.0001, 0.0, 0.0));
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r * s.x, 0.0), vec4(0.0, s.y, 0.0, 0.0), vec4(f * s.z, 0.0), vec4(o, 1.0));
}

void fragment() {
	float y = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME * 0.9 + own * 31.0;
	float a = texture(grain, vec2(x * 0.10 + own, y * 0.22 - t * 0.42)).r - 0.5;
	float b = texture(grain, vec2(x * 0.24 - own, y * 0.50 - t * 0.95)).r - 0.5;
	// The higher, the more the air has its way with it.
	x += (a * 1.7 + b * 0.8) * y * 0.9;
	float w = 0.60 * pow(y + 0.02, 0.35) * pow(max(1.0 - y, 0.0), 0.75) * (1.0 + 0.10 * sin(t * 7.0));
	float d = 1.0 - abs(x) / max(w, 0.001);
	float f = smoothstep(0.0, 0.55, d + b * 0.7);
	float tongues = smoothstep(0.02, 0.30, d + a * 1.6 * y + b * y);
	f *= mix(1.0, tongues, smoothstep(0.25, 0.8, y));
	vec3 c = mix(edge, core, smoothstep(0.35, 1.0, d - y * 0.55 + 0.25));
	ALBEDO = c * energy;
	ALPHA = clamp(f * smoothstep(1.0, 0.72, y) * smoothstep(0.0, 0.07, y) * burn, 0.0, 1.0);
}
