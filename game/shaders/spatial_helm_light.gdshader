// The light in an empty helm, seen from across a field (scripts/roll_call.gd): a soft disc that
// always faces you. INSTANCE_CUSTOM.x = how bright, .y = 0 violet .. 1 gold (his name has been read).
// Author: Claude (NAMAROTH). Forward+, Mobile and Compatibility. No textures.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 violet : source_color = vec3(0.46, 0.20, 1.0);
uniform vec3 gold : source_color = vec3(1.0, 0.70, 0.30);
varying vec2 v_how;

void vertex() {
	v_how = INSTANCE_CUSTOM.xy;
	float size = v_how.x > 0.01 ? 1.0 : 0.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size * (1.0 + 0.5 * v_how.y);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, 0.35, 0.0));      // a hand in front of the visor
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float soft = pow(max(0.0, 1.0 - r), 2.4);
	float eye = exp(-pow((UV.y - 0.5) * 34.0, 2.0)) * exp(-pow((UV.x - 0.5) * 9.0, 2.0));
	ALBEDO = mix(violet, gold, v_how.y) * (soft * 0.55 + eye * 1.5) * v_how.x;
}
