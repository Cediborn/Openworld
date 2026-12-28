// The Weaver's thread: a line of light a few millimetres thick that turns its flat side to whoever looks,
// never thinner than a dot of the screen (it grows fainter instead). Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: no texture reads.
// The mesh (GoldenThread) lies along the thread: NORMAL = the way it runs, UV.x = which side (0 or 1), UV.y = metres along it.
shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never, blend_add;

uniform vec3 gold : source_color = vec3(1.0, 0.76, 0.34);
uniform float thick = 0.006;           // metres, half of it
uniform float glow = 0.55;             // how bright it is by itself
uniform float day = 1.0;               // 1 by day, 0 at night: then it shines more
uniform float shown = 1.0;             // 0..1: how far along it has been spun, or can be seen
uniform float along = 1.0;             // the length `shown` counts by, metres (UV2.x: this strand's share)

varying float faint;
varying float run;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 look = CAMERA_POSITION_WORLD - at;
	float d = length(look);
	vec3 side = normalize(cross(way, look / max(d, 0.01)) + vec3(1e-5));
	float px = d * 0.0011;
	float w = clamp(thick, px, d * 0.0042);      // (right before your eye it isn't a rope)
	faint = min(thick / w, 1.0) * smoothstep(0.2, 0.9, d);
	at += side * (UV.x - 0.5) * 2.0 * w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	run = UV.y;
}

void fragment() {
	// Light runs along it when the air moves it.
	float glint = pow(0.5 + 0.5 * sin(run * 2.3 - TIME * 1.1 + UV2.x * 40.0), 14.0);
	float rib = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.0);
	float there = step(UV2.y, shown);
	ALBEDO = gold * (glow * mix(1.9, 1.0, day) + glint * 2.2);
	ALPHA = clamp(rib * (0.30 + 0.70 * sqrt(faint)) * faint * 1.6 * there, 0.0, 1.0);
}
