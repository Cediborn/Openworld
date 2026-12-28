// The sky over NAMAROTH: deep blue overhead and pale at the edge by day, fire and rose where
// the sun goes down, stars only once it is really dark. Author: Claude (NAMAROTH).
// Targets Forward+, Mobile and Compatibility, and looks the same in all three (the built-in
// physical sky was slate grey on phones, with stars at noon, and black at dusk).
// Budget: 1 texture read (the stars), no loops. It doesn't use TIME, so the light it casts
// on the world is only worked out again when SkyCycle changes something.
shader_type sky;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);     // towards the sun
uniform vec3 moon_dir = vec3(0.0, 1.0, 0.0);
uniform float day = 1.0;                         // 0 night .. 1 day
uniform float golden = 0.0;                      // how low and red the sun is
uniform float moon_left = 1.0;                   // the moon can be put out (scripts/nightfall.gd)
uniform float night = 0.0;                       // stars and moon
uniform float overcast = 0.0;
uniform float flash = 0.0;                       // lightning
uniform float winter = 0.0;                      // thin cold air: paler, and the sun with less fire in it
uniform float dust = 0.0;                        // the desert's: a pale, warm haze a long way up the sky
uniform float cast = 1.0;                        // how much of it lights the world
uniform sampler2D stars : source_color, filter_linear, repeat_enable;

const vec3 DAY_TOP = vec3(0.075, 0.205, 0.520);
const vec3 DAY_LOW = vec3(0.470, 0.660, 0.880);
const vec3 GOLD_TOP = vec3(0.105, 0.155, 0.360);
const vec3 GOLD_SUN = vec3(1.200, 0.560, 0.190);     // the edge of the sky under the sun
const vec3 GOLD_FAR = vec3(0.560, 0.360, 0.440);     // and across from it
const vec3 NIGHT_TOP = vec3(0.0060, 0.0100, 0.0280);
const vec3 NIGHT_LOW = vec3(0.0260, 0.0400, 0.0800);

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	float high = 1.0 - exp(-h * 3.4);
	vec2 flat_d = normalize(d.xz + vec2(1e-5));
	float side = dot(flat_d, normalize(sun_dir.xz + vec2(1e-5))) * 0.5 + 0.5;
	float near = max(dot(d, sun_dir), 0.0);

	vec3 blue = mix(mix(DAY_LOW, vec3(0.640, 0.725, 0.810), winter), mix(DAY_TOP, vec3(0.185, 0.310, 0.500), winter), high);
	blue = mix(blue, mix(vec3(0.800, 0.715, 0.590), vec3(0.255, 0.365, 0.500), high), dust * 0.85);
	// Low sun: fire close to it, rose all round the edge, dusk-blue overhead.
	vec3 low_c = mix(GOLD_FAR, mix(GOLD_SUN, vec3(1.050, 0.640, 0.360), winter), side * side * side);
	vec3 gold = mix(low_c, GOLD_TOP, 1.0 - exp(-h * mix(4.6, 2.6, side)));
	gold += vec3(0.95, 0.42, 0.16) * pow(near, 6.0) * 0.30;
	vec3 c = mix(blue, gold, golden);
	vec3 dark = mix(NIGHT_LOW, NIGHT_TOP, 1.0 - exp(-h * 2.6));
	c = mix(dark, c, day);

	// Cloud right across: one soft grey, a little lighter where the sun is behind it.
	vec3 grey = mix(vec3(0.012, 0.015, 0.024), vec3(0.340, 0.370, 0.410), day) * (0.82 + 0.35 * high + 0.35 * pow(near, 4.0) * day);
	c = mix(c, grey, overcast * 0.92);

	float clear = 1.0 - overcast;
	vec3 sun_c = mix(vec3(1.0, 0.95, 0.86), vec3(1.0, 0.60, 0.28), golden);
	c += sun_c * (pow(near, 28.0) * 0.16 + pow(near, 220.0) * 0.45) * day * clear;

	if (AT_CUBEMAP_PASS) {
		c *= cast;
	} else {
		c += sun_c * smoothstep(0.99955, 0.99985, near) * 9.0 * day * clear * clear;
		float m = dot(d, moon_dir);
		float in_disc = smoothstep(0.99962, 0.99972, m);
		vec3 across = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
		vec2 on = vec2(dot(d, across), dot(d, cross(across, moon_dir))) / 0.0275;     // -1..1 over the disc
		float seas = 1.0 - 0.38 * smoothstep(0.55, 0.05, length(on - vec2(-0.25, 0.22))) - 0.30 * smoothstep(0.42, 0.05, length(on - vec2(0.30, 0.02))) - 0.22 * smoothstep(0.35, 0.05, length(on - vec2(-0.05, -0.38)));
		vec3 sky_far = texture(stars, SKY_COORDS).rgb * smoothstep(0.02, 0.22, d.y);
		c += sky_far * night * night * clear * (1.0 - in_disc) * 1.4;
		c += vec3(0.86, 0.91, 1.0) * (in_disc * seas * 1.25 + pow(max(m, 0.0), 900.0) * 0.16 + pow(max(m, 0.0), 60.0) * 0.022) * night * clear * moon_left;
	}
	// Under the edge of the world the haze simply goes on down.
	if (d.y < 0.0) {
		vec3 edge = mix(mix(NIGHT_LOW, mix(DAY_LOW, low_c, golden), day), grey, overcast * 0.92);
		vec3 under = edge * vec3(0.34, 0.36, 0.33);
		if (AT_CUBEMAP_PASS) {
			// What the world is lit by from below: ground (or snow) that the sun lies on. It is what keeps faces under a
			// brim, and dark coats, from going black.
			vec3 lit = mix(vec3(0.285, 0.240, 0.165), vec3(0.440, 0.460, 0.500), winter) * mix(vec3(1.0), vec3(0.80, 0.52, 0.34), golden) * clamp(sun_dir.y * 1.7 + 0.15, 0.0, 1.0);
			c = mix(mix(edge, under, smoothstep(0.0, -0.35, d.y)) * cast, max(lit, under * cast), smoothstep(-0.02, -0.30, d.y) * day * clear);
		} else {
			c = mix(edge, under, smoothstep(0.0, -0.35, d.y));
		}
	}
	COLOR = c + vec3(0.55, 0.60, 0.75) * flash * (0.4 + overcast);
}
