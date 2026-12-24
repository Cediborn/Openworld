// The light a floating lantern lays on the water round it. Goes with spatial_float_lantern.gdshader (the same
// wandering). Targets Forward+, Mobile and Compatibility. Budget: no textures, additive. Author: Claude (NAMAROTH).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform float night = 0.0;
varying float flicker;

void vertex() {
	float t = TIME * 0.55 + INSTANCE_CUSTOM.x * 40.0;
	VERTEX.xz += vec2(sin(t * 0.31), cos(t * 0.23)) * 0.35;
	flicker = 0.88 + 0.12 * sin(TIME * (5.0 + INSTANCE_CUSTOM.x * 3.0) + INSTANCE_CUSTOM.x * 60.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float waves = 0.82 + 0.18 * sin(UV.y * 46.0 + TIME * 1.6 + sin(UV.x * 9.0));
	ALBEDO = vec3(1.0, 0.46, 0.14) * pow(max(0.0, 1.0 - d), 2.2) * 1.15 * night * flicker * waves;
}
