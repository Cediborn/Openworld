// Creature skin/fur/rock material. Author: Claude (Openworld).
// Targets Forward+, Mobile and Compatibility. Budget: 3 noise reads
// (triplanar), no branching.
// Base colour comes from the model's vertex colours (painted by
// tools/creatures/); vertex alpha stores 1 - glow, which drives emission for
// lava cracks, ice crystals and glowing spots. Noise adds fine streaks so the
// coat doesn't look like plastic up close. UV.x stores gloss (0 = the
// creature's base roughness, 1 = wet eyes, noses, polished shell and horn).
shader_type spatial;
render_mode cull_back;

group_uniforms surface;
uniform sampler2D fur_noise : filter_linear_mipmap, repeat_enable;
uniform float streak_scale = 14.0;   // fur streaks per metre (stretched along the body)
uniform float streak_strength = 0.34;
uniform float base_roughness = 0.85; // 0.35 for a beetle's shiny shell
uniform float sheen = 0.35;          // soft light around the silhouette, like backlit fur
uniform float tint = 1.0;            // per-creature brightness variation
// Photo-textured models (tools/creatures/refmodel): base colour from the
// texture; UV2.x then holds gloss and the streak noise is kept faint.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform bool use_normal = false;
group_uniforms glow;
uniform vec3 glow_color : source_color = vec3(1.0, 0.5, 0.1);
uniform float glow_energy = 0.0;     // 0 = no emission (ordinary animals)
uniform float pulse_speed = 1.6;     // radians per second of the slow throb
uniform float pulse_offset = 0.0;    // per-creature phase so herds don't throb in sync
uniform float hit_flash = 0.0;       // 1 when struck, fades to 0
group_uniforms;

const float GAMMA_DECODE = 1.6;
const float WET_ROUGHNESS = 0.12;    // eyes and noses
const float WET_SPECULAR = 0.7;      // 1.6 not 2.2: keeps dark coats readable in shade

varying vec3 obj_pos;
varying vec3 obj_nrm;

void vertex() {
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
}

void fragment() {
	vec3 w = abs(obj_nrm);
	w /= (w.x + w.y + w.z);
	// Streaks run front-to-back (along z) and down the legs (along y).
	float nx = texture(fur_noise, vec2(obj_pos.z * 1.5, obj_pos.y * 4.0) * streak_scale * 0.25).r;
	float ny = texture(fur_noise, vec2(obj_pos.x * 4.0, obj_pos.z * 1.5) * streak_scale * 0.25).r;
	float nz = texture(fur_noise, vec2(obj_pos.x * 4.0, obj_pos.y * 2.0) * streak_scale * 0.25).r;
	float n = nx * w.x + ny * w.y + nz * w.z;
	float glow = 1.0 - COLOR.a;
	if (use_tex && glow_energy > 0.0) {
		// Photo-textured monsters: the bright, coloured parts of the photo glow
		// (magma seams, ice crystals, glowing mushrooms).
		vec3 c = texture(albedo_tex, UV).rgb;
		float hi = max(c.r, max(c.g, c.b));
		float sat = hi - min(c.r, min(c.g, c.b));
		glow = max(glow, smoothstep(0.45, 0.8, hi) * smoothstep(0.18, 0.45, sat));
	}
	float gloss = clamp(use_tex ? UV2.x : UV.x, 0.0, 1.0);
	vec3 base = use_tex ? texture(albedo_tex, UV).rgb * tint : pow(COLOR.rgb, vec3(GAMMA_DECODE)) * tint;
	float streaks = use_tex ? streak_strength * 0.35 : streak_strength;
	// Glossy parts (eyes, noses, shell) get no fur streaks.
	ALBEDO = base * mix(1.0 - streaks * 0.5 + streaks * n, 1.0, gloss);
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	}
	ROUGHNESS = mix(base_roughness + 0.12 * n, WET_ROUGHNESS, gloss);
	SPECULAR = mix(mix(0.28, 0.5, step(base_roughness, 0.5)), WET_SPECULAR, gloss);
	CLEARCOAT = gloss;
	CLEARCOAT_ROUGHNESS = 0.08;
	RIM = sheen * (1.0 - gloss);
	RIM_TINT = 0.6;
	float pulse = 0.75 + 0.25 * sin(TIME * pulse_speed + pulse_offset + obj_pos.y * 3.0);
	EMISSION = glow_color * glow * glow_energy * pulse * (0.7 + 0.6 * n) + vec3(1.0, 0.35, 0.25) * hit_flash * 0.8;
}
