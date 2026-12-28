// Ground for the whole island. Author: Claude (Openworld).
// Targets Forward+ (PC) and Mobile (phone). Heights come from the baked height
// texture, so the CPU never builds terrain meshes.
// Layers (texture array order): 0 meadow, 1 snow, 2 lava rock, 3 glow floor,
// 4 village grass, 5 dirt trail, 6 cobblestone, 7 cliff rock, 8 sand.
// Budget: 2 zone layers + trail + road + snow cap = 5 albedo reads, plus 3
// for triplanar cliff rock only on steep ground (+ the same normal
// reads on PC). Zone selection uses the two strongest weights.
// PC adds a second, rotated and larger sample of each zone texture, blended in
// by noise, so the ground doesn't show a repeating tile pattern (+2 reads).
// Weather: global wetness darkens the ground, makes it shine and fills dips
// with puddles; global snow_cover lays snow on flat and gentle ground.
// Meadow: near the camera the ground is the dark foot of the grass; past the
// last blades it takes the grass's own colour and waves (grass_common).
shader_type spatial;

#include "res://shaders/grass_common.gdshaderinc"
#include "res://shaders/rock_common.gdshaderinc"

group_uniforms world;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D biome_map : filter_linear, repeat_disable;
uniform sampler2D path_map : filter_linear, repeat_disable;
uniform float world_size = 1024.0;
uniform float texel = 2.0;                 // metres per height sample
group_uniforms surface;
uniform bool use_textures = false;
uniform bool use_normal_maps = true;       // off on phones
uniform sampler2DArray albedo_layers : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_layers : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 fallback_colors[9];           // used when photo textures are missing
uniform float layer_scale[9];              // texture repeats per metre, per layer
uniform vec3 layer_tint[9];                // colour grade per layer to set each zone's mood
uniform float snow_line = 120.0;           // peaks above this get snow everywhere
uniform bool anti_tile = true;             // off on phones
uniform float grass_reach = 0.0;           // metres from the camera to the last blades (0: no grass drawn)
uniform sampler2D floor_mask : filter_linear, repeat_disable;
group_uniforms;

global uniform float wind;
global uniform float wetness;
global uniform float snow_cover;

const float TILE_ROT = 0.83;               // radians between the two samples
const float TILE_SCALE = 0.41;             // the second sample is this much bigger

varying vec3 world_pos;
varying vec3 world_nrm;

vec2 map_uv(vec2 xz) {
	// Centre of the first texel sits at -world_size/2.
	float res = world_size / texel + 1.0;
	return (xz + world_size * 0.5) / texel / res + 0.5 / res;
}

float h_at(vec2 xz) {
	return texture(height_map, map_uv(xz)).r;
}

const float SKIRT = 14.0;      // metres the edge of a tile hangs down (Terrain._tile_mesh)

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = h_at(wp.xz) + VERTEX.y * SKIRT;     // (the grid is flat; only the skirt's points lie at -1)
	VERTEX.y = h;
	world_pos = vec3(wp.x, h, wp.z);
	// Central differences for the normal.
	float hx = h_at(wp.xz + vec2(texel, 0.0)) - h_at(wp.xz - vec2(texel, 0.0));
	float hz = h_at(wp.xz + vec2(0.0, texel)) - h_at(wp.xz - vec2(0.0, texel));
	world_nrm = normalize(vec3(-hx, 2.0 * texel, -hz));
	NORMAL = (MODEL_MATRIX * vec4(world_nrm, 0.0)).xyz;
}

vec3 layer_albedo(int i, vec2 xz) {
	vec3 tex = texture(albedo_layers, vec3(xz * layer_scale[i], float(i))).rgb * layer_tint[i];
	return use_textures ? tex : fallback_colors[i];
}

// The same layer, mixed with a rotated, enlarged copy where mix_amount says.
vec3 zone_albedo(int i, vec2 xz, float mix_amount) {
	vec2 r = mat2(vec2(cos(TILE_ROT), sin(TILE_ROT)), vec2(-sin(TILE_ROT), cos(TILE_ROT))) * xz * TILE_SCALE;
	vec3 second = texture(albedo_layers, vec3(r * layer_scale[i], float(i))).rgb * layer_tint[i];
	return mix(layer_albedo(i, xz), use_textures ? second : fallback_colors[i], mix_amount);
}

vec3 layer_normal(int i, vec2 xz) {
	return texture(normal_layers, vec3(xz * layer_scale[i], float(i))).rgb;
}

// Cliff rock projected from the side as well as from above, so steep mountain
// walls show rock instead of the top-down texture smeared into vertical streaks.
vec3 tri_weights(vec3 n) {
	vec3 bw = pow(abs(n), vec3(4.0));
	return bw / (bw.x + bw.y + bw.z);
}

vec3 cliff_albedo(vec3 p, vec3 bw, float far) {
	if (!use_textures) {
		return fallback_colors[7];
	}
	float s = layer_scale[7] * mix(1.0, 0.23, step(0.5, far));   // bigger stones far off: no tile pattern
	vec3 c = texture(albedo_layers, vec3(p.zy * s, 7.0)).rgb * bw.x
		+ texture(albedo_layers, vec3(p.xz * s, 7.0)).rgb * bw.y
		+ texture(albedo_layers, vec3(p.xy * s, 7.0)).rgb * bw.z;
	return c * layer_tint[7];
}

vec3 cliff_normal(vec3 p, vec3 bw) {
	float s = layer_scale[7];
	return texture(normal_layers, vec3(p.zy * s, 7.0)).rgb * bw.x
		+ texture(normal_layers, vec3(p.xz * s, 7.0)).rgb * bw.y
		+ texture(normal_layers, vec3(p.xy * s, 7.0)).rgb * bw.z;
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec4 b = texture(biome_map, map_uv(xz));
	vec2 pm = texture(path_map, map_uv(xz)).rg;
	float macro = texture(macro_noise, xz * 0.006).r;
	float micro = texture(macro_noise, xz * 0.11).r;

	// Five zone weights; meadow is whatever the four outer zones leave.
	float w[5] = float[5](max(0.0, 1.0 - b.r - b.g - b.b - b.a), b.r, b.g, b.b, b.a);
	// Pick the two strongest zones (layers 0, 1, 2, 3, 4 match zones 0..4).
	int a_i = 0;
	for (int i = 1; i < 5; i++) { a_i = w[i] > w[a_i] ? i : a_i; }
	int b_i = a_i == 0 ? 1 : 0;
	for (int i = 0; i < 5; i++) { b_i = (i != a_i && w[i] > w[b_i]) ? i : b_i; }
	float blend = w[b_i] / max(w[a_i] + w[b_i], 0.001);
	// Break up the zone border with noise so it doesn't look like a gradient.
	blend = smoothstep(0.25, 0.75, blend + (macro - 0.5) * 0.5);

	float tile_mix = anti_tile ? smoothstep(0.3, 0.7, texture(macro_noise, xz * 0.031 + 0.37).r) : 0.0;
	vec3 col = mix(zone_albedo(a_i, xz, tile_mix), zone_albedo(b_i, xz, tile_mix), blend);
	vec3 nrm = use_normal_maps ? mix(layer_normal(a_i, xz), layer_normal(b_i, xz), blend) : vec3(0.5, 0.5, 1.0);
	col *= mix(0.82, 1.12, macro);   // large-scale colour variation

	float slope = 1.0 - world_nrm.y;
	vec4 desert = desert_at(xz);
	float sweep = texture(macro_noise, xz * 0.017).r;
	float dry_land = desert_ground(desert, sweep);
	float golden = savanna_ground(desert, sweep) * (1.0 - dry_land);      // (the savanna and its forest)
	float woods = smoothstep(0.35, 0.75, desert.b) * golden;
	// (sand does not lie on anything steeper than thirty-odd degrees)
	float bare = smoothstep(0.2, 0.7, desert.g) * 0.12;
	float cliff = smoothstep(0.30 - bare, 0.45 - bare, slope + (micro - 0.5) * 0.1);
	float trail = smoothstep(0.3, 0.7, pm.r + (micro - 0.5) * 0.4);
	float road = smoothstep(0.4, 0.6, pm.g);
	float line = mix(snow_line, 52.0, smoothstep(0.75, 1.0, w[1]));      // (it comes further down in the snow country)
	float snow_cap = smoothstep(line - 15.0, line + 15.0, world_pos.y + macro * 30.0) * (1.0 - smoothstep(0.35, 0.55, slope + (micro - 0.5) * 0.15));   // snow lies on ledges, sheer faces show rock
	snow_cap *= 1.0 - trail * smoothstep(0.75, 1.0, w[1]);      // (feet keep the ways open)

	vec3 red_earth = vec3(0.0);
	if (golden > 0.01) {
		// Red earth, and under the forest the brown of what has fallen from it.
		vec3 clay = layer_albedo(5, xz * 0.8);
		float grey = dot(clay, vec3(0.3, 0.59, 0.11));
		red_earth = vec3(0.80, 0.350, 0.180) * grey * 1.75 * mix(0.82, 1.12, macro);
		vec3 litter = mix(vec3(0.255, 0.168, 0.090), vec3(0.130, 0.135, 0.058), smoothstep(0.35, 0.65, micro)) * (0.55 + grey * 2.1);
		vec3 floor_c = mix(mix(red_earth, vec3(0.50, 0.36, 0.17) * (0.5 + grey * 1.6), 0.35 * smoothstep(0.4, 0.7, micro)), litter, woods);
		col = mix(col, floor_c, golden);
		nrm = use_normal_maps ? mix(nrm, layer_normal(5, xz * 0.8), golden) : nrm;
	}

	if (grass_reach > 0.0) {
		float turf = clamp(1.0 - b.r * 2.6 - b.g * 3.0, 0.0, 1.0);
		if (turf > 0.01) {
			float cover = grass_cover(b, pm, slope, world_pos.y) * (1.0 - texture(floor_mask, (xz + world_size * 0.5) / world_size).r);
			float broad = sweep;
			float clump = texture(macro_noise, xz * 0.085 + 0.31).r;
			vec3 blades = grass_colour(b, broad, clump);
			if (golden > 0.01) {
				blades = mix(blades, savanna_colour(desert, broad, clump), golden);
				cover *= mix(1.0, savanna_cover(desert, broad, clump), golden);
			}
			// Where the blades thin out, at paths and walls: trodden turf of the same green.
			col = mix(col, blades * mix(0.42, 0.72, micro), turf * 0.8 * (1.0 - golden * 0.92));
			float away = smoothstep(grass_reach * 0.42, grass_reach * 0.95, distance(world_pos, CAMERA_POSITION_WORLD));
			float crest = grass_gust(macro_noise, xz, TIME, wind);
			vec3 meadow = blades * (0.70 + 0.46 * crest) * mix(0.82, 1.12, micro);
			vec3 foot = mix(col * 0.42, blades * 0.34, 0.6);
			col = mix(col, mix(foot, meadow, away), cover * 0.94);
		}
	}

	// The desert: gravel and hard sand on the plain, rippled sand in the dunes and the dry river.
	if (dry_land > 0.01) {
		vec3 loose = zone_albedo(8, xz, tile_mix);
		vec3 hard = layer_albedo(5, xz * 0.8);
		hard = mix(vec3(dot(hard, vec3(0.3, 0.59, 0.11))), hard, 0.6) * vec3(1.36, 1.02, 0.74);
		float stony = smoothstep(0.42, 0.66, texture(macro_noise, xz * 0.023 + 0.61).r * 0.65 + micro * 0.35) * (1.0 - smoothstep(0.15, 0.6, desert.b));
		vec3 sand = mix(loose, hard, stony * 0.75) * mix(0.74, 0.98, macro);
		// Red rubble under the red walls.
		float foot = smoothstep(0.02, 0.13, slope) * smoothstep(0.2, 0.7, desert.g) * (1.0 - desert.b);
		sand = mix(sand, hard * vec3(1.12, 0.78, 0.62), foot * mix(0.55, 1.0, stony));
		sand = mix(sand, sand * vec3(0.98, 0.84, 0.72), smoothstep(0.45, 0.8, texture(macro_noise, xz * 0.0043 + 0.2).r) * 0.6);
		if (grass_reach > 0.0) {      // straw, as far as its blades are not drawn
			float broad = sweep;
			float clump = texture(macro_noise, xz * 0.085 + 0.31).r;
			float tufts = straw_cover(desert, broad, clump) * grass_cover(b, pm, slope, world_pos.y);
			float away = smoothstep(grass_reach * 0.42, grass_reach * 0.95, distance(world_pos, CAMERA_POSITION_WORLD));
			sand = mix(sand, mix(sand * 0.62, straw_colour(broad, micro) * 0.95, away), clamp(tufts * 1.5, 0.0, 0.85));
		}
		col = mix(col, sand, dry_land);
		nrm = use_normal_maps ? mix(nrm, mix(layer_normal(8, xz), layer_normal(5, xz * 0.8), stony), dry_land) : nrm;
	}

	// Trails through snow are trampled snow, with the mud coming up through it.
	vec3 dirt = layer_albedo(5, xz);
	vec3 mud = mix(vec3(dot(dirt, vec3(0.3, 0.59, 0.11))), dirt, 0.45) * vec3(0.60, 0.55, 0.51);
	vec3 slush = mix(mud, layer_albedo(1, xz) * 0.80, smoothstep(0.38, 0.60, micro * 0.7 + macro * 0.3));
	vec3 trail_c = mix(dirt, slush, smoothstep(0.3, 0.7, w[1]));
	trail_c = mix(trail_c, layer_albedo(8, xz * 0.7) * mix(vec3(0.92, 0.84, 0.77), vec3(1.10, 1.05, 0.98), micro), dry_land);
	trail_c = mix(trail_c, mix(red_earth, vec3(0.42, 0.250, 0.150) * dot(red_earth, vec3(1.1)), woods) * mix(1.02, 0.80, micro), golden);
	col = mix(col, trail_c, trail);
	col = mix(col, layer_albedo(6, xz), road);
	vec3 bw = tri_weights(world_nrm);
	if (cliff > 0.001) {
		vec3 stone = crag(macro_noise, world_pos, bw, 1.0);
		float far = smoothstep(90.0, 150.0, distance(world_pos, CAMERA_POSITION_WORLD) + (micro - 0.5) * 50.0);
		stone = max(stone, vec3(0.46) * w[1]);      // (against snow the creases would be holes)
		vec3 rock = cliff_albedo(world_pos, bw, far) * stone * mix(vec3(1.12), vec3(1.45, 1.54, 1.70), w[1]);      // (and lit by all that white)
		// Moss and turf hold on to the gentler ledges, snow to the high ones.
		rock = mix(rock, grass_colour(b, macro, micro) * 0.55, smoothstep(0.62, 0.40, slope) * smoothstep(0.45, 0.65, micro * 0.5 + macro * 0.5) * (1.0 - smoothstep(60.0, 110.0, world_pos.y)) * (1.0 - clamp(b.r + b.g + desert.g * 2.0, 0.0, 1.0)) * 0.7);
		if (desert.g > 0.01) {
			// Red sandstone, bed upon bed: some hard and dark, some soft and pale, all a little out of level.
			float bed = world_pos.y + (macro - 0.5) * 5.0 + dot(xz, vec2(0.012, -0.018));
			float thick = texture(macro_noise, vec2(bed * 0.021, 0.37)).r;
			float thin = texture(macro_noise, vec2(bed * 0.092, 0.71)).r;
			vec3 red = mix(vec3(0.355, 0.155, 0.090), vec3(0.545, 0.300, 0.180), smoothstep(0.30, 0.72, thick * 0.62 + thin * 0.38));
			red = mix(red, vec3(0.62, 0.42, 0.27), smoothstep(0.66, 0.82, thin) * 0.55);
			float grey = dot(rock, vec3(0.3, 0.59, 0.11));
			rock = mix(rock, red * (0.36 + 3.1 * grey), smoothstep(0.15, 0.6, desert.g));
		}
		col = mix(col, rock * mix(vec3(1.0), vec3(0.55, 0.5, 0.52), w[2]), cliff);
		vec3 cut = crag_normal(macro_noise, world_pos, world_nrm, bw, 1.0, micro);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(cut, 0.0)).xyz, cliff * (1.0 - snow_cap * 0.7)));
	}
	col = mix(col, layer_albedo(1, xz), snow_cap);
	// Wind has heaped the snow of the snow country: long low drifts, with a light and a dark side.
	float deep = clamp(w[1] * 1.4 - 0.2, 0.0, 1.0) * (1.0 - cliff) * (1.0 - trail * 0.7);
	if (deep > 0.01) {
		vec2 along = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * xz * vec2(0.016, 0.042);
		const float APART = 0.012;
		float here = texture(macro_noise, along).r;
		vec2 rise = vec2(texture(macro_noise, along + vec2(APART, 0.0)).r, texture(macro_noise, along + vec2(0.0, APART)).r) - here;
		vec2 lean = transpose(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8))) * rise;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(lean.x, 0.0, lean.y, 0.0)).xyz * 2.6 * deep);
		col *= mix(1.0, 0.86 + 0.28 * here, deep);
	}
	if (use_normal_maps) {
		nrm = mix(nrm, layer_normal(5, xz), trail);
		nrm = mix(nrm, layer_normal(6, xz), road);
		if (cliff > 0.001) {
			nrm = mix(nrm, cliff_normal(world_pos, bw), cliff);
		}
	}
	// Weather. Snow settles on gentle slopes (not on lava ground); rain darkens
	// the ground and collects in puddles in the low spots of flat ground.
	float flat_ground = 1.0 - smoothstep(0.12, 0.35, slope);
	float settled = snow_cover * flat_ground * (1.0 - w[2]) * smoothstep(0.0, 0.35, snow_cover + (micro - 0.5) * 0.4);
	col = mix(col, layer_albedo(1, xz), settled);
	float dry = 1.0 - max(snow_cap, settled);
	float puddle = wetness * flat_ground * smoothstep(0.62, 0.72, 1.0 - micro * 0.6 - macro * 0.4) * (1.0 - road * 0.5) * dry;
	col *= 1.0 - wetness * 0.35 * dry;
	col = mix(col, col * 0.55, puddle);
	if (use_normal_maps) {
		NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), puddle);
	}
	// Ground near lava glows faintly orange.
	float heat = w[2] * (1.0 - smoothstep(1.0, 3.5, world_pos.y));
	EMISSION = vec3(1.0, 0.35, 0.05) * heat * 2.0;

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.92, 0.75, cliff) - snow_cap * 0.25 - settled * 0.25 - road * 0.1, 0.32, wetness * dry * 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.04, puddle);
	SPECULAR = 0.3 + max(snow_cap, settled) * 0.2 + wetness * dry * 0.2;
}
