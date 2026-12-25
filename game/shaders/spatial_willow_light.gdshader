// The lights at the ends of Tsukimi's willow strands (tools/blender/east_trees.py): a drop of
// light each, that only shows after dark. Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: no textures, added on top.
// COLOR.b = which light it is, from 0 to 1: those below `lit` burn. Each is modelled as two squares
// through each other; one of them is turned to you and never gets smaller than you can see.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float lit = 0.0;               // share of them that burn
uniform float night = 0.0;             // 0 by day, 1 in the dark
uniform vec3 colour : source_color = vec3(1.0, 0.56, 0.20);
uniform float strength = 2.6;
uniform float size = 0.17;             // metres from the middle of the glow to its edge
uniform float least = 0.0045;          // and how big it stays, as a share of its distance

varying float on;

void vertex() {
	on = step(COLOR.b, lit) * night * (0.80 + 0.20 * sin(TIME * (0.9 + COLOR.b * 1.3) + COLOR.b * 40.0));
	vec2 corner = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec3 middle = VERTEX - cross(NORMAL, vec3(0.0, 1.0, 0.0)) * corner.x * 0.055 - vec3(0.0, corner.y * 0.0715, 0.0);
	vec3 root = MODEL_MATRIX[3].xyz;
	middle.x += sin(TIME * 1.4 + dot(root.xz, vec2(0.25, 0.18)) + COLOR.b * 9.0) * 0.10;
	vec3 at = (MODEL_MATRIX * vec4(middle, 1.0)).xyz;
	float far = distance(at, INV_VIEW_MATRIX[3].xyz);
	float r = max(size, far * least);
	at += (INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y) * r;
	at += normalize(INV_VIEW_MATRIX[3].xyz - at) * 0.25;                // (in front of its own leaves)
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	if (on < 0.01 || abs(NORMAL.x) > 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float core = smoothstep(0.34, 0.10, d);
	float halo = pow(max(0.0, 1.0 - d), 2.4);
	ALBEDO = (mix(colour, vec3(1.0, 0.90, 0.66), 0.7) * core * 1.5 + colour * halo * 0.55) * strength * on;
}
