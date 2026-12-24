// A wave of the old stones' light on its way over the grass (ActOne's lesson): a low curved wall,
// brightest at the foot, that thins out at its ends. UV.x runs along it, UV.y from the ground up.
// Author: Claude (NAMAROTH). Forward+, Mobile and Compatibility. No textures.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.72, 0.3);
uniform float fade = 1.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float wob(float x) { float i = floor(x); float f = fract(x); return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f)); }

void fragment() {
	float ends = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float tongue = 0.35 + 0.65 * wob(UV.x * 34.0 + TIME * 7.0) * wob(UV.x * 13.0 - TIME * 4.0 + 5.0) * 1.7;
	float up = 1.0 - smoothstep(0.0, clamp(tongue, 0.12, 1.0), UV.y);
	float foot = exp(-UV.y * 9.0) * 1.3;
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.84), foot * 0.45) * (up * 0.9 + foot) * ends * fade * 1.5;
}
