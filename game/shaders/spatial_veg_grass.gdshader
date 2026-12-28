// The meadow: single blades that stand where the world's maps let grass grow,
// lean together and roll in waves. Author: Claude (NAMAROTH). Forward+ and Mobile.
// GrassField lays square pieces of it round the camera in three rings, each with
// fewer and broader blades than the one before, so that they cover the ground
// equally at every distance. A blade finds its height, zone and colour from its
// own spot in the world, so it never moves when the pieces do.
// The mesh holds only where each blade stands (VERTEX.xz), UV (side, height up the
// blade), UV2 (random, random) and CUSTOM0 (a flower head's petal offset, kind).
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/grass_common.gdshaderinc"

group_uniforms world;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D biome_map : filter_linear, repeat_disable;
uniform sampler2D path_map : filter_linear, repeat_disable;
uniform sampler2D floor_mask : filter_linear, repeat_disable;   // 1 m cells under building floors
uniform float world_size = 1024.0;
uniform float texel = 2.0;
uniform sampler2D raised : filter_linear, repeat_disable;       // a mound built on the land: metres above it
uniform vec4 raised_at = vec4(0.0);                              // its corner (x, z) and its size (0: none)
group_uniforms ring;
uniform vec4 reach = vec4(0.0, 0.0, 14.0, 18.0);  // grows in between x and y metres, out between z and w
uniform float blade_width = 0.01;        // half of it
uniform float blade_height = 0.5;
uniform float facing = 0.3;            // how far blades turn their flat side to the camera (1 in the far ring)
group_uniforms look;
uniform sampler2D variation : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;             // 0 day .. 1 night, makes Glow Hollow grass shine
uniform vec3 eye;                      // the camera GrassField laid the rings round
uniform vec3 walker;                   // grass parts round the hero
uniform vec4 scars[3];                 // sick ground (BlightScar): x, z, radius, how bad 0..1
group_uniforms;

global uniform float wind;
global uniform float wetness;
global uniform float snow_cover;

varying float up;
varying vec3 tint;
varying vec3 sheen;      // x: crest of a gust, y: Glow Hollow, z: 1 on a petal

vec2 map_uv(vec2 xz) {
	float res = world_size / texel + 1.0;
	return (xz + world_size * 0.5) / texel / res + 0.5 / res;
}

float lift(vec2 xz) {
	vec2 q = (xz - raised_at.xy) / max(raised_at.zw, vec2(0.01));
	return raised_at.z > 0.0 && q == clamp(q, 0.0, 1.0) ? textureLod(raised, q, 0.0).r : 0.0;
}

void vertex() {
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xz;
	float r1 = fract(UV2.x + dot(floor(xz * 0.25), vec2(0.37, 0.71)));
	float r2 = fract(UV2.y + dot(floor(xz * 0.25), vec2(0.59, 0.23)));
	float d = distance(xz, eye.xz);
	float grown = smoothstep(reach.x, reach.y, d) * (1.0 - smoothstep(reach.z, reach.w, d));
	grown = clamp((grown - r2) * 5.0 + grown, 0.0, 1.0);      // one blade after another, not all at once

	vec2 uv = map_uv(xz);
	vec4 b = texture(biome_map, uv);
	float h = texture(height_map, uv).r;
	vec2 grade = vec2(texture(height_map, map_uv(xz + vec2(texel, 0.0))).r, texture(height_map, map_uv(xz + vec2(0.0, texel))).r) - h;
	vec3 ground = normalize(vec3(-grade.x, texel, -grade.y));
	float slope = 1.0 - ground.y;
	float on = lift(xz);
	if (on > 0.05) {
		vec2 more = vec2(lift(xz + vec2(0.7, 0.0)), lift(xz + vec2(0.0, 0.7))) - on;
		ground = normalize(vec3(-grade.x / texel - more.x / 0.7, 1.0, -grade.y / texel - more.y / 0.7));
		slope = 0.0;
		h += on;
	}
	float cover = grass_cover(b, texture(path_map, uv).rg, slope, h);
	cover *= 1.0 - smoothstep(0.15, 0.6, texture(floor_mask, (xz + world_size * 0.5) / world_size).r) * (1.0 - step(0.3, on));
	float broad = texture(variation, xz * 0.017).r;
	float clump = texture(variation, xz * 0.085 + 0.31).r;
	vec4 desert = desert_at(xz);
	float dry = desert_ground(desert, broad);
	float golden = savanna_ground(desert, broad) * (1.0 - dry);
	cover *= mix(mix(1.0, savanna_cover(desert, broad, clump), golden), straw_cover(desert, broad, clump), dry);
	bool flower = CUSTOM0.w > 0.5 && dry < 0.5 && golden < 0.5;
	// Short at the edges of paths and floors, lower lawns round houses, taller drifts in the open.
	float tall = blade_height * mix(0.72, 1.22, r1) * mix(0.75, 1.3, smoothstep(0.3, 0.7, broad * 0.6 + clump * 0.4)) * mix(1.0, 0.62, b.a);
	tall *= mix(1.0, mix(1.55, 0.75, smoothstep(0.35, 0.75, desert.b)), golden);      // (as high as your knee on the savanna)
	tall *= grown * smoothstep(0.02, 0.75, cover - r2 * 0.12) * (1.0 - snow_cover * 0.55);
	// Where the Breach has got into the ground it stands short, black and brittle.
	float sick = 0.0;
	for (int i = 0; i < 3; i++) {
		sick = max(sick, scars[i].w * (1.0 - smoothstep(0.62, 0.98, distance(xz, scars[i].xy) / max(scars[i].z, 0.1) + (clump - 0.5) * 0.35)));
	}
	tall *= 1.0 - sick * mix(0.55, 0.95, smoothstep(0.25, 0.6, clump));
	flower = flower && sick < 0.1;
	// Flowers come in drifts.
	tall *= flower ? 1.12 * smoothstep(0.50, 0.60, texture(variation, xz * 0.013 + 0.57).r + r2 * 0.12) * (1.0 - b.b) : 1.0;

	float gust = grass_gust(variation, xz, TIME, wind);
	float turn = (clump * 2.2 + r1) * 6.2831;
	vec2 look = vec2(cos(turn), sin(turn));
	vec2 side = vec2(-look.y, look.x);
	vec2 to_eye = (eye.xz - xz) / max(d, 0.05);
	vec2 across = vec2(-to_eye.y, to_eye.x);
	side = normalize(mix(side * sign(dot(side, across) + 0.0001), across, facing));

	// Every blade droops its own way; the wind lays them all over together.
	float flutter = sin(TIME * (3.1 + r2 * 2.0) + r1 * 40.0) * 0.05 * (0.4 + gust) * wind;
	vec2 lean = look * mix(0.18, 0.62, r2 * r2) + WIND_DIR * (0.16 + gust * 0.62 * min(wind, 1.7) + flutter);
	vec2 away = xz - walker.xz;
	float near = 1.0 - smoothstep(0.15, 0.85, length(away));
	near *= 1.0 - smoothstep(0.8, 1.6, abs(walker.y - h));
	lean += away / max(length(away), 0.05) * near * 1.3;

	float t = UV.y;
	float bend = dot(lean, lean);
	vec3 p = vec3(0.0);
	p.xz = lean * t * t * tall * (1.0 - 0.18 * min(bend, 2.0));
	p.y = tall * t * (1.0 - 0.30 * min(bend, 2.2) * t);
	p.xz += side * UV.x * blade_width * (flower ? 0.35 : mix(0.75, 1.25, r2)) * step(0.02, tall) * (1.0 - t * t * 0.45);
	p += CUSTOM0.xyz * step(0.05, tall);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(vec3(xz.x, h - 0.03, xz.y) + p, 1.0)).xyz;

	// Lit like the ground it stands on, with just enough of its own roundness to read as blades.
	vec3 n = normalize(ground * 1.25 + vec3(look.x, 0.0, look.y) * 0.28 + vec3(side.x, 0.0, side.y) * UV.x * 0.35 - vec3(lean.x, 0.0, lean.y) * 0.25 * t);
	NORMAL = (inverse(MODEL_MATRIX) * vec4(n, 0.0)).xyz;

	up = t;
	tint = grass_colour(b, broad, clump * 0.6 + r1 * 0.4) * mix(0.80, 1.18, r2);
	tint = mix(tint, savanna_colour(desert, broad, clump * 0.45 + r1 * 0.55) * mix(0.78, 1.20, r2), golden);
	tint = mix(tint, straw_colour(broad, r1) * mix(0.75, 1.2, r2), dry);
	tint = mix(tint, vec3(0.050, 0.040, 0.052), sick * 0.93);
	sheen = vec3(gust * smoothstep(0.3, 1.0, t) * (1.0 - sick * 0.8), b.b, flower && length(CUSTOM0.xyz) > 0.001 ? 1.0 : 0.0);
	if (flower && t > 0.99) {
		float pick = fract(texture(variation, xz * 0.006 + 0.11).r * 3.1 + r1 * 0.25);
		tint = pick < 0.35 ? vec3(0.90, 0.88, 0.80) : (pick < 0.6 ? vec3(0.92, 0.66, 0.10) : (pick < 0.8 ? vec3(0.50, 0.32, 0.74) : vec3(0.80, 0.20, 0.16)));
	}
}

void fragment() {
	vec3 col = tint * mix(mix(0.26, 1.15, smoothstep(0.0, 0.8, up)), 1.0, sheen.z);
	col *= 0.88 + sheen.x * 0.72;                       // a gust shows the blades' pale backs: the waves you see
	col *= 1.0 - wetness * 0.3;
	ALBEDO = mix(col, vec3(0.86, 0.89, 0.94), snow_cover * smoothstep(0.35, 1.0, up) * 0.85);
	ROUGHNESS = mix(0.78, 0.36, wetness);
	SPECULAR = mix(0.18, 0.5, wetness);
	BACKLIGHT = tint * 0.30 * up;
	AO = mix(0.30, 1.0, smoothstep(0.0, 0.7, up));
	AO_LIGHT_AFFECT = 0.5;
	EMISSION = vec3(0.25, 0.65, 1.0) * sheen.y * up * up * (0.12 + night * 0.9);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;          // (both sides of a blade are lit alike)
}
