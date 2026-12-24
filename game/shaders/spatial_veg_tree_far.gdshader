// A tree far away: painted from eight sides (tools/blender/trees.py), standing up straight and
// turned to you, lit by the way every part of it faces. Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility. Budget: 3 texture reads, 2 triangles.
// INSTANCE_CUSTOM: red = snow, green = this tree's own tone, blue = which tree.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, shadows_disabled;

uniform sampler2D look : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face : filter_linear_mipmap, repeat_disable;
uniform sampler2D lumps : filter_linear_mipmap, repeat_enable;
uniform float rows = 6.0;                  // how many trees are painted, one row each
uniform vec3 tint[3] : source_color;       // three rows each: a kind's leaves
uniform vec3 holds = vec3(1.0);            // and how well it holds snow
uniform vec2 frames[9];                    // side of the square each tree is painted in, and where its foot is
uniform vec3 eye = vec3(0.0);
uniform float swap = 0.0;                  // nearer than this the real tree stands here

varying flat vec2 cell;
varying flat vec3 yaw;                     // cos, sin of the way it is turned; how much snow
varying flat vec3 shade;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float mine = fract(dot(root.xz, vec2(0.371, 0.713)));
	int which = int(INSTANCE_CUSTOM.b + 0.5);
	vec2 to_eye = eye.xz - root.xz;
	float turn = atan(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z);
	float from = atan(to_eye.x, to_eye.y) - turn;              // where you stand, seen from the tree
	cell = vec2(mod(floor(from / (TAU / 8.0) + 0.5), 8.0), float(which));
	float x = VERTEX.x * frames[which].x;
	VERTEX = vec3(x * cos(from), VERTEX.y * frames[which].x + frames[which].y, -x * sin(from));
	yaw = vec3(cos(turn), sin(turn), INSTANCE_CUSTOM.r * holds[which / 3]);
	shade = tint[which / 3] * (1.0 + (INSTANCE_CUSTOM.g - 0.5) * vec3(0.34, 0.16, 0.10));
	NORMAL = vec3(0.0, 1.0, 0.0);
	if (distance(root.xz, eye.xz) <= swap + (mine - 0.5) * 14.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 at = (cell + clamp(UV, 0.01, 0.99)) * vec2(1.0 / 8.0, 1.0 / rows);
	vec4 t = texture(look, at);
	vec2 px = UV * 256.0;
	float far = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = t.a * (1.0 + far * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 n = texture(face, at).rgb * 2.0 - 1.0;
	n = normalize(vec3(n.x * yaw.x + n.z * yaw.y, n.y, -n.x * yaw.y + n.z * yaw.x));
	// (Which boughs the snow lies on: the painting has no number for each, so lumps of it do.)
	float lump = (texture(lumps, UV * vec2(0.55, 0.9) + cell * 0.37).r - 0.5) * 1.1;
	float s = smoothstep(1.10 - 0.44 * yaw.z, 1.36 - 0.44 * yaw.z, n.y + (t.g - 0.2) * 0.8 + lump) * step(0.01, yaw.z);
	vec3 c = t.rgb * shade;
	ALBEDO = mix(c, vec3(0.60, 0.64, 0.70), s * 0.92);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}

// As the leaves near you are lit (spatial_veg_tree.gdshader), with the shadows they would
// throw on one another taken on the whole.
void light() {
	float front = clamp(dot(NORMAL, LIGHT) * 0.72 + 0.28, 0.0, 1.0);
	float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 4.0) * 0.30;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * (front * 0.90 + through);
}
