// The leaves and needles of the woods (tools/blender/trees.py): sheets of real leaves, each
// lit as part of its dome and darkened by the crown over it. Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: 1 texture read, alpha scissor.
// COLOR: red = how much sky gets through to it, green = how far out it sways, blue = its own number.
// INSTANCE_CUSTOM: red = snow lying on it, green = this tree's own tone, alpha = 1 if the others are set.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wind = 0.05;             // metres at the end of a bough, for every metre of height
uniform vec3 eye = vec3(0.0);          // where the player looks from (also while shadows are drawn)
uniform float swap = 1e9;              // beyond this many metres the painted tree stands here instead
uniform float snowed = 0.0;            // snow on a tree that stands by itself
uniform float holds = 1.0;             // how well this kind holds snow (bare twigs hardly do)

varying float open_sky;
varying float snow;
varying float tone;
varying vec3 facing;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float mine = fract(dot(root.xz, vec2(0.371, 0.713)));
	open_sky = COLOR.r;
	snow = max(INSTANCE_CUSTOM.r * INSTANCE_CUSTOM.a, snowed) * holds;
	tone = (INSTANCE_CUSTOM.g - 0.5) * INSTANCE_CUSTOM.a + (COLOR.b - 0.5) * 0.5;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = dot(wp.xz, vec2(0.25, 0.18)) + mine * 6.0;
	// Gusts roll across the island, boughs answer slowly and leaves flutter.
	float gust = 0.55 + 0.45 * sin(TIME * 0.35 + wp.x * 0.015 + wp.z * 0.01) * sin(TIME * 0.21 + wp.z * 0.02);
	float give = wind * gust * COLOR.g * VERTEX.y * 0.14;
	VERTEX.x += sin(TIME * 1.4 + phase) * give;
	VERTEX.z += cos(TIME * 1.1 + phase) * give * 0.6;
	VERTEX += NORMAL * sin(TIME * 6.0 + phase * 9.0 + COLOR.b * 20.0) * 0.014 * gust * COLOR.g;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (distance(root.xz, eye.xz) > swap + (mine - 0.5) * 14.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	// Small and far off, the picture's holes would eat the leaves: they fill in instead.
	vec2 px = UV * vec2(textureSize(leaf_tex, 0));
	float far = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	// A sheet seen from its edge is only a streak across the sky.
	float seen = smoothstep(0.06, 0.24, abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), normalize(VERTEX))));
	ALPHA = t.a * (1.0 + far * 0.30) * seen;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 c = t.rgb * tint * (1.0 + tone * vec3(0.34, 0.16, 0.10)) * mix(0.28, 1.0, open_sky);
	// Snow lies on what faces up, more on some boughs than on others; the rest stays green.
	float bed = facing.y + (t.g - 0.2) * 0.8 + (COLOR.b - 0.5) * 0.50;
	float s = smoothstep(1.10 - 0.44 * snow, 1.36 - 0.44 * snow, bed) * step(0.01, snow) * smoothstep(0.2, 0.6, open_sky);
	ALBEDO = mix(c, vec3(0.60, 0.64, 0.70), s * 0.92);
	// (Both sides of a sheet are lit the way its dome faces.)
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	AO = mix(0.45, 1.0, open_sky);
	AO_LIGHT_AFFECT = 0.25;
}

// Leaves scatter light among themselves: the shade inside a crown is never as hard as the
// shadow map has it, the edge of the light is soft, and against the sun they glow.
void light() {
	float sun = LIGHT_IS_DIRECTIONAL ? mix(0.40, 1.0, ATTENUATION) : ATTENUATION;
	float front = clamp(dot(NORMAL, LIGHT) * 0.72 + 0.28, 0.0, 1.0);
	float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 4.0) * 0.55 * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (sun * front + through);
}
