shader_type spatial;
// Hair in strands, and lashes: thin see-through strips over a head's painted hair (tools/creatures/refmodel/heads/strands.py).
// The strips need no sorting: what lies behind the head is hidden by the head, and under them is hair of the same colour.
// Targets Forward+, Mobile and Compatibility. Budget: 1 texture read. Author: Claude (NAMAROTH).
//   COLOR.rgb  the hair's colour there, as light     COLOR.a  1 lies on the head, 0 stands off it (or is a lash)
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;    // r how light a strand is, a its cover
uniform vec3 tint = vec3(1.0);
uniform float gone_at = 13.0;      // metres: from half of this on they thin out, here the painted hair is all there is

varying vec3 along;
varying vec3 out_way;
varying float shine;

void vertex() {
	along = (MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz;
	out_way = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec4 s = texture(sheet, UV);
	vec3 n = normalize(out_way);
	NORMAL = n;
	ALBEDO = COLOR.rgb * tint * (0.45 + 1.02 * s.r);
	float faces = smoothstep(-0.05, 0.38, dot(n, VIEW));
	float near = 1.0 - smoothstep(gone_at * 0.5, gone_at, -VERTEX.z);
	ALPHA = clamp(s.a * 1.35, 0.0, 1.0) * mix(1.0, faces, COLOR.a) * near;
	ROUGHNESS = 1.0;      // (the sky's sheen would lie on the strips, not on the hair)
	SPECULAR = 0.08;
	shine = s.r * s.r * 2.6;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += clamp((nl + 0.28) / 1.64, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	// Light runs along a hair in two bands: a pale one, and a broader one in the hair's own colour.
	vec3 h = normalize(VIEW + LIGHT);
	vec3 t = normalize(along);
	float a = dot(normalize(t + NORMAL * 0.10), h);
	float b = dot(normalize(t - NORMAL * 0.12), h);
	float pale = pow(max(1.0 - a * a, 0.0), 42.0);
	float broad = pow(max(1.0 - b * b, 0.0), 9.0);
	SPECULAR_LIGHT += (pale * 0.016 + broad * 0.30 * ALBEDO) * shine * clamp(nl * 1.6 + 0.25, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR;
}
