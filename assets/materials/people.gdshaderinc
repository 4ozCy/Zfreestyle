// People: one mesh per person. The red of the vertex colour is the number of the slot (tools/build_character.py, SLOTS),
// blue how loose the cloth hangs. The first two slots are painted from the skin sheet, the others from the kit sheet,
// where red is the shade, green mixes in the next slot, blue is the stripes and alpha the outline of hair.
uniform vec4 palette[16] : source_color; // alpha = roughness
uniform sampler2DArray sheets : filter_linear_mipmap;
uniform sampler2D folds : hint_normal, filter_linear_mipmap;
uniform float stripes = 0.0;
uniform ivec2 digits = ivec2(-1); // of the number on the back, tens first
instance uniform vec3 swing : instance_index(1) = vec3(0.0); // how far loose cloth trails behind, model space

const int TOP = 4;
const vec3 AIR = vec3(0.05, 0.07, 0.10); // of the hall, on the edges
const vec3 BACKLIGHT_COLOR = vec3(0.62, 0.70, 0.80); // of the lamps behind whoever is looked at
const vec4 BACK = vec4(0.28483, 0.14771, 32.544, 15.198); // middle of the back and digits per sheet, printed by the builder
const vec2 DIGIT = vec2(64.0, 96.0) / 2048.0;

varying flat int slot;
varying flat vec4 tone;
varying flat vec4 second;
varying vec3 strand; // which way the hair runs, longer where it is bright

void vertex() {
	slot = int(COLOR.r * 255.0 + 0.5);
	tone = palette[slot];
	second = palette[slot | 1];
	VERTEX += swing * COLOR.b;
}

float on_back(vec2 uv) {
	vec2 at = (uv - BACK.xy) * BACK.zw; // one digit is 1 x 1
	int places = digits.x < 0 ? 1 : 2;
	float x = at.x + float(places) * 0.5;
	if (digits.y < 0 || x < 0.0 || x >= float(places) || abs(at.y) > 0.5) {
		return 0.0;
	}
	int digit = places == 1 || x >= 1.0 ? digits.y : digits.x;
	vec2 cell = vec2(float(digit) + fract(x), at.y + 0.5) * DIGIT;
	return textureGrad(sheets, vec3(cell, 1.0), dFdx(uv) * BACK.zw * DIGIT, dFdy(uv) * BACK.zw * DIGIT).g;
}

// The sheets hold the root of half the shade. OpenGL counts in finished colours, where that already is the shade.
vec3 shaded(vec3 s) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return s * 2.0;
#else
	return s * s * 4.0;
#endif
}

void paint(vec2 uv, out vec4 sheet, out vec3 color, out float rough) {
	bool kit = slot > 1;
	sheet = texture(sheets, vec3(uv, kit ? 1.0 : 0.0));
	if (kit) {
		float other = sheet.g;
		if (slot == TOP) {
			other = max(max(other, sheet.b * stripes), on_back(uv));
		}
		color = mix(tone.rgb, second.rgb, other) * shaded(sheet.rrr);
		rough = mix(tone.a, second.a, other);
	} else {
		color = tone.rgb * shaded(sheet.rgb);
		rough = tone.a;
	}
}

void light() {
	float n = dot(NORMAL, LIGHT);
	bool skin = slot == 0;
	// light goes a little way around skin and comes out red
	vec3 lit = skin ? clamp((n + vec3(0.32, 0.14, 0.08)) / vec3(1.32, 1.14, 1.08), 0.0, 1.0) : vec3(clamp((n + 0.06) / 1.06, 0.0, 1.0));
	float gloss = 1.0 - ROUGHNESS;
	float shine = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), mix(8.0, 90.0, gloss * gloss)) * gloss * gloss * 0.9;
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
	if (slot == 2) {
		float across = dot(normalize(strand), normalize(VIEW + LIGHT));
		shine = pow(max(1.0 - across * across, 0.0), 40.0) * length(strand) * smoothstep(-0.2, 0.6, n);
	}
	SPECULAR_LIGHT += (slot == 2 ? tone.rgb * 0.16 + 0.02 : vec3(1.0)) * shine * clamp(n * 4.0, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}
