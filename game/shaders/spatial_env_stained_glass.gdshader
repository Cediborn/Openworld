// Stained glass: each pane's colour is the model's vertex colour, lit from behind.
// Author: Claude (NAMAROTH). One material for the side you see outside, one for inside
// (Church.set_night: daylight shines in by day, candlelight shines out by night).
shader_type spatial;

uniform float glow = 1.0;

void fragment() {
	ALBEDO = COLOR.rgb * 0.3;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	EMISSION = COLOR.rgb * glow;
}
