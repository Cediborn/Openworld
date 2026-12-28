// Daylight falling through a door into a dusty room: a few sheets that add light, thickest near the door.
// Author: Claude (NAMAROTH). Targets Forward+, Mobile and Compatibility. Budget: 1 texture read.
// UV.x: 0 at the door, 1 where it meets the floor; UV2.x: which sheet, 0..1 across the beam.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D dust : filter_linear_mipmap, repeat_enable;
uniform vec3 colour : source_color = vec3(1.0, 0.86, 0.62);
uniform float bright = 1.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float motes = texture(dust, vec2(UV.x * 0.55 - TIME * 0.006 + UV2.x * 0.7, UV.y * 0.35 + TIME * 0.004)).r;
	float edge = smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.86, UV.y) * (1.0 - pow(abs(UV2.x - 0.5) * 2.0, 3.0) * 0.6);
	float fall = mix(1.0, 0.35, UV.x);
	float close = smoothstep(0.25, 1.1, distance(world, CAMERA_POSITION_WORLD));      // (not in your eyes)
	ALBEDO = colour;
	ALPHA = clamp(edge * fall * mix(0.45, 1.25, motes) * 0.062 * bright * close, 0.0, 1.0);
}
