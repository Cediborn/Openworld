shader_type spatial;
render_mode cull_disabled;
// The giant fungi of Glow Hollow: COLOR.rgb is the flesh, COLOR.a how brightly
// it glows from inside (gills, spore threads and their drops). It breathes slowly;
// threads sway (they hang: the lower, the more).
uniform float energy = 1.5;
varying float glow;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	glow = COLOR.a * (0.85 + 0.15 * sin(TIME * 0.7 + w.x * 0.3 + w.z * 0.2));
	// UV2.x: how freely this point hangs.
	VERTEX.x += UV2.x * 0.09 * sin(TIME * 0.9 + w.x + VERTEX.z * 1.7);
	VERTEX.z += UV2.x * 0.07 * cos(TIME * 0.75 + w.z + VERTEX.x * 1.3);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.72, 0.5, clamp(COLOR.a, 0.0, 1.0));
	SPECULAR = 0.3;
	EMISSION = COLOR.rgb * glow * energy;
}
