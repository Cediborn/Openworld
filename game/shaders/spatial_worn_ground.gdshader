// Trodden earth that runs out into the turf: the farm yard, lanes and paths worn by feet.
// Author: Claude (NAMAROTH). Targets Forward+, Mobile and Compatibility.
// Budget: 4 texture reads (the material it replaces, mapped from three sides, had 6).
// COLOR.a says how worn the ground is, 1 in the middle to 0 at the edge; the ragged line
// between earth and grass is drawn from the picture of the earth itself, stones last.
shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float size = 0.4;                 // repeats of the picture in a metre

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	NORMAL = normalize(NORMAL);
}

void fragment() {
	vec3 near = texture(earth, at * size).rgb;
	// The same picture seven times as big, turned, then thirty: damp hollows and pale, dry
	// crowns some metres across, so that a whole yard is never one flat brown.
	const vec3 LUMA = vec3(0.35, 0.45, 0.2);
	vec2 on = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * at * size;
	float lie = dot(texture(earth, on * 0.14 + 0.37).rgb, LUMA);
	float land = dot(texture(earth, on.yx * 0.031 + 0.11).rgb, LUMA);
	float grain = dot(near, LUMA);
	float dry = smoothstep(0.13, 0.33, lie * 0.45 + land * 0.55);
	vec3 c = near * tint * mix(vec3(0.56, 0.54, 0.53), vec3(1.16, 1.13, 1.08), dry);
	// Pale grit where it is driest.
	ALBEDO = mix(c, vec3(dot(c, LUMA)) * vec3(1.12, 1.03, 0.90), 0.35);
	ROUGHNESS = mix(0.78, 0.97, dry);
	SPECULAR = 0.25;
	NORMAL_MAP = texture(earth_normal, at * size).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	float worn = COLOR.a + (lie - 0.235) * 1.6 + (grain - 0.235) * 0.9;
	ALPHA = smoothstep(0.34, 0.62, worn) * smoothstep(0.0, 0.12, COLOR.a);
}
