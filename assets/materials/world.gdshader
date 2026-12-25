shader_type spatial;
// City surfaces: vertex colour (with baked sky visibility) and a paving pattern picked by UV2.x, drawn in world space.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;

varying vec3 wpos;
varying vec3 wnormal;
varying flat int pattern;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	pattern = int(UV2.x + 0.5);
}

float joint(float x, float width, float aa) { // 1 in the gap between two units
	float d = 0.5 - abs(fract(x) - 0.5);
	return (1.0 - smoothstep(width, width + aa, d)) * clamp(width * 4.0 / aa, 0.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float courses(vec2 p, vec2 size, float gap, out float tint) { // running bond
	vec2 q = p / size;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 aa = fwidth(p / size) * 1.2 + 0.001;
	tint = hash(floor(q));
	return max(joint(q.x, gap / size.x, aa.x), joint(q.y, gap / size.y, aa.y));
}

void fragment() {
	bool up = abs(wnormal.y) > 0.5;
	vec2 p = up ? wpos.xz : vec2(abs(wnormal.x) > abs(wnormal.z) ? wpos.z : wpos.x, wpos.y);
	float broad = texture(noise, p * 0.021).r;
	float fine = texture(noise, p * 0.37).r;
	vec3 c = COLOR.rgb * (0.90 + 0.20 * broad);
	float rough = 0.92;
	float gap = 0.0;
	float tint = 0.5;
	vec2 bump = vec2(0.0);
	if (pattern == 1) { // square tiles
		vec2 q = p / 1.0;
		vec2 aa = fwidth(q) * 1.2 + 0.001;
		gap = max(joint(q.x, 0.012, aa.x), joint(q.y, 0.012, aa.y));
		tint = hash(floor(q));
		c *= 0.95 + 0.10 * tint;
		c *= 1.0 - 0.30 * gap;
	} else if (pattern == 2) { // asphalt
		float grit = texture(noise, p * 2.3).r;
		c *= 0.80 + 0.40 * grit;
		c *= 1.0 - 0.10 * smoothstep(0.55, 0.75, fine);
	} else if (pattern == 3 || pattern == 4) { // planks
		vec2 q = pattern == 3 ? p : p.yx;
		gap = courses(q, vec2(2.4, 0.16), 0.008, tint);
		c *= 0.84 + 0.32 * tint;
		c *= 0.92 + 0.16 * texture(noise, q * vec2(0.15, 2.4)).r;
		c *= 1.0 - 0.55 * gap;
	} else if (pattern == 5) { // sand
		float ripple = sin((p.x * 0.35 + p.y + fine * 1.6 + broad * 5.0) * 9.0);
		c *= 0.95 + 0.05 * ripple * smoothstep(0.35, 0.6, broad) + 0.10 * (texture(noise, p * 1.7).r - 0.5);
		rough = 1.0;
	} else if (pattern == 6) { // grass
		float blades = texture(noise, p * 1.9).r;
		c *= 0.70 + 0.45 * blades + 0.30 * (fine - 0.3);
		rough = 1.0;
	} else if (pattern == 7) { // brick
		gap = courses(p, vec2(0.46, 0.17), 0.010, tint);
		c *= 0.86 + 0.28 * tint;
		c = mix(c, vec3(0.52, 0.46, 0.40) * (0.4 + 0.6 * COLOR.g / max(COLOR.r, 0.05)), gap * 0.55);
	} else if (pattern == 8) { // small pavers
		gap = courses(p, vec2(0.40, 0.20), 0.008, tint);
		c *= 0.88 + 0.24 * tint;
		c *= 1.0 - 0.32 * gap;
	} else if (pattern == 9) { // mown turf
		float stripe = smoothstep(-0.1, 0.1, sin(p.x * 3.14159 / 2.5));
		c *= 0.88 + 0.16 * stripe + 0.24 * (texture(noise, p * 2.4).r - 0.5);
		rough = 1.0;
	} else if (pattern == 10) { // corrugated sheet
		float a = p.x * 6.28318 / 0.28;
		float keep = clamp(0.08 / fwidth(p.x) * 0.5, 0.0, 1.0);
		c *= 1.0 + 0.16 * sin(a) * keep;
		rough = 0.55;
	} else if (pattern == 11) { // cast concrete
		c *= 0.93 + 0.14 * texture(noise, p * 0.11).r + 0.10 * (texture(noise, p * 1.4).r - 0.5);
		rough = 0.8;
	}
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.22, UV2.y);
	SPECULAR = 0.25 + 0.35 * UV2.y;
}
