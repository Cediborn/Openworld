shader_type spatial;
// Somebody who isn't quite here any more and has come all the same (act 4): you see the shape of them, a little of the
// colour, and the world through it. Targets Forward+, Mobile and Compatibility. No texture reads. Author: Claude (NAMAROTH).
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled, unshaded;

uniform vec3 color = vec3(0.62, 0.95, 0.74);
uniform float fade = 1.0;
uniform float solid = 0.42;       // how much of the world behind them is hidden
uniform float painted = 0.0;      // 1: COLOR is what they wear (bake_statues.gd)
uniform float feet = 0.55;        // metres over the ground at which they begin

varying float up;

void vertex() {
	up = VERTEX.y;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float f = 1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	vec3 sky = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float lit = 0.35 + 0.65 * (0.5 + 0.5 * dot(n, sky));
	vec3 own = mix(vec3(0.34), COLOR.rgb * 1.5 + 0.08, painted);
	float run = 0.88 + 0.12 * sin(up * 21.0 - TIME * 2.4);
	float there = smoothstep(0.0, feet, up);
	ALBEDO = (own * color * lit * 0.9 + color * pow(f, 2.0) * 0.95) * run;
	ALPHA = clamp((solid + 0.5 * pow(f, 1.6)) * fade * mix(0.12, 1.0, there), 0.0, 1.0);
}
