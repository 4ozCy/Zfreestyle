shader_type spatial;
// Building walls. UV counts bays and floors, UV2 = (bay width in metres, style + a random fraction).

global uniform float night;
uniform float floor_height = 3.2;

varying flat vec2 info;

void vertex() {
	info = UV2;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return max(d.x, d.y);
}

void fragment() {
	float style = floor(info.y + 0.001);
	float seed = fract(info.y) * 97.0;
	vec2 cell = floor(UV);
	vec2 size = vec2(info.x, floor_height);
	vec2 p = (fract(UV) - 0.5) * size;
	float aa = max(fwidth(UV.x) * size.x, fwidth(UV.y) * size.y) * 0.8 + 0.001;
	float r = hash(cell + seed);
	vec2 half_size = vec2(0.58, 0.86);
	vec2 at = p - vec2(0.0, 0.02);
	float frame_width = 0.07;
	vec3 frame = vec3(0.86, 0.83, 0.77);
	if (style == 1.0) {
		half_size = vec2(size.x * 0.5 - 0.24, 0.82);
		frame = vec3(0.05, 0.06, 0.08);
		frame_width = 0.05;
	} else if (style == 3.0) {
		half_size = vec2(size.x * 0.5 - 0.45, 0.72);
		frame = vec3(0.06, 0.07, 0.08);
		frame_width = 0.045;
	}
	float d = box(at, half_size);
	if (style == 2.0) { // round arch
		half_size.x = 0.50;
		d = box(at + vec2(0.0, 0.20), vec2(0.50, 0.66));
		d = min(d, max(length(at - vec2(0.0, 0.46)) - 0.50, -(at.y - 0.46)));
	}
	vec3 wall = COLOR.rgb;
	float line = 1.0 - smoothstep(0.0, aa, abs(d - frame_width * 0.5) - frame_width * 0.5);
	float glass = 1.0 - smoothstep(-aa, aa, d);
	// glazing bars
	float bars = 0.0;
	if (style == 1.0) {
		bars = 1.0 - smoothstep(0.02, 0.02 + aa, abs(abs(at.x) - half_size.x * 0.34));
	} else if (style == 3.0) {
		vec2 g = abs(fract(at / vec2(0.42, 0.48) + 0.5) - 0.5) * vec2(0.42, 0.48);
		bars = 1.0 - smoothstep(0.02, 0.02 + aa, min(g.x, g.y));
	} else {
		bars = 1.0 - smoothstep(0.022, 0.022 + aa, min(abs(at.x), abs(at.y - 0.22)));
	}
	// shutters and sill
	float shutter = 0.0;
	if (style == 0.0 && size.x > 2.2) {
		shutter = 1.0 - smoothstep(-aa, aa, box(vec2(abs(at.x) - 0.58 - 0.07 - 0.23, at.y), vec2(0.21, 0.90)));
		vec3 paint = mix(vec3(0.10, 0.27, 0.27), vec3(0.30, 0.12, 0.06), step(0.5, fract(seed * 0.37)));
		paint = mix(paint, vec3(0.16, 0.24, 0.33), step(0.72, fract(seed * 0.71)));
		float slat = 0.85 + 0.15 * sin(at.y * 62.0) * clamp(0.03 / aa, 0.0, 1.0);
		wall = mix(wall, paint * slat * (0.5 + 0.5 * COLOR.g / 0.6), shutter);
	}
	float under = at.y + half_size.y;
	if (style != 1.0) {
		float sill = 1.0 - smoothstep(-aa, aa, box(vec2(at.x, under + 0.10), vec2(half_size.x + 0.14, 0.055)));
		wall = mix(wall * (1.0 - 0.16 * smoothstep(-0.55, -0.15, under) * step(under, -0.12) * step(abs(at.x), half_size.x + 0.14)), frame * (0.4 + 0.6 * COLOR.g), sill);
	}
	vec3 c = mix(wall, frame * (0.35 + 0.65 * COLOR.g), line);
	// room behind the glass: blinds, a shade under the lintel, a light at night
	float blind = step(0.55, r) * smoothstep(half_size.y - 2.0 * fract(r * 7.3), half_size.y - 2.0 * fract(r * 7.3) + aa, at.y);
	vec3 pane = mix(vec3(0.035, 0.055, 0.075), vec3(0.34, 0.31, 0.27), blind * 0.7);
	pane *= 0.55 + 0.45 * smoothstep(half_size.y, half_size.y - 0.4, at.y);
	pane = mix(pane, frame * 0.8, bars);
	c = mix(c, pane, glass);
	float lit = step(0.58, fract(r * 13.7 + seed)) * glass * (1.0 - bars);
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.07, glass * (1.0 - bars) * (1.0 - 0.7 * blind));
	SPECULAR = mix(0.25, 0.75, glass);
	EMISSION = vec3(1.0, 0.62, 0.28) * lit * night * (0.7 + 0.7 * fract(r * 5.1)) * (1.0 - 0.55 * blind);
}
