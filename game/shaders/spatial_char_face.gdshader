shader_type spatial;
// People's heads made from photographs (heads.py): skin lets light through, so its edge of shadow is
// soft and warm; hair shines in its own colour.
uniform sampler2D look : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float hair : hint_range(0.0, 1.0) = 0.0;
uniform float rough : hint_range(0.0, 1.0) = 0.6;
uniform float bump : hint_range(0.0, 2.0) = 1.0;
uniform vec3 tint = vec3(1.0);      // (as light)
uniform vec3 dye = vec3(1.0);       // for what is hair
uniform float aged = 0.0;           // 1: COLOR.g says where this hair has gone white (ExplorerBody._aged)
uniform float wan = 0.0;            // somebody who has died and come back: less colour, and a little light of his own

varying float white;
varying float hairy;     // the edge of the painted hair is skin yet: COLOR.r says how much of it is hair

void vertex() {
	hairy = hair * COLOR.r;
	white = aged * hair * COLOR.r * (1.0 - COLOR.g);
}

void fragment() {
	vec3 c = texture(look, UV).rgb * tint * mix(vec3(1.0), dye, smoothstep(0.45, 0.85, hairy));
	float l = dot(c, vec3(0.30, 0.55, 0.15));
	c = mix(c, vec3(0.30, 0.295, 0.285) + l * 1.5, white);
	c = mix(c, vec3(l * 0.86 + 0.012) * vec3(0.95, 1.0, 1.06), wan * 0.62);
	ALBEDO = c;
	EMISSION = vec3(0.20, 0.26, 0.30) * wan * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.35;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = mix(0.62, rough, hairy);
	SPECULAR = 0.35;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 w = mix(vec3(0.42, 0.20, 0.13), vec3(0.12), hairy);
	DIFFUSE_LIGHT += clamp((nl + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	if (nl > 0.0) {
		vec3 h = normalize(VIEW + LIGHT);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float vh = clamp(dot(VIEW, h), 0.0, 1.0);
		float a = ROUGHNESS * ROUGHNESS;
		float d = nh * nh * (a * a - 1.0) + 1.0;
		float D = a * a / (PI * d * d);
		float F = 0.030 + 0.97 * pow(1.0 - vh, 5.0);
		float V = 0.25 / max(mix(nl, 1.0, a * 0.5) * mix(max(dot(NORMAL, VIEW), 0.0), 1.0, a * 0.5), 0.05);
		vec3 s = mix(vec3(1.0), ALBEDO * 3.0 + 0.15, hairy);
		SPECULAR_LIGHT += min(D * F * V, 3.0) * nl * s * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
