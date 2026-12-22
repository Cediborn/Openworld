shader_type spatial;
// Far forms of streamed places (tools/make_far_site.gd): one plain colour per
// surface, shaded flat per face from screen-space derivatives, so the simplified
// mesh shows the same lit and shaded sides as the full model without extra vertices.
render_mode cull_back;

uniform vec4 albedo : source_color = vec4(0.6, 0.6, 0.6, 1.0);

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
}
