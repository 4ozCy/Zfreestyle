shader_type spatial;
// Building walls. UV counts bays and floors, UV2 = (bay width in metres, style + a random fraction).
render_mode specular_disabled;

#include "matte.gdshaderinc"

global uniform float night;
global uniform vec4 sky_color : source_color;
uniform sampler2DArray windows : repeat_enable, filter_linear_mipmap; // tools/build_surfaces.py explains the channels

varying flat vec2 info; // style, seed
varying flat vec3 shutter;
varying vec3 wpos;
varying flat vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
	float seed = fract(UV2.y) * 97.0;
	info = vec2(floor(UV2.y + 0.001), seed);
	shutter = mix(vec3(0.10, 0.27, 0.27), vec3(0.30, 0.12, 0.06), step(0.5, fract(seed * 0.37)));
	shutter = mix(shutter, vec3(0.16, 0.24, 0.33), step(0.72, fract(seed * 0.71)));
}

void fragment() {
	vec2 cell = floor(UV) + info.y;
	float r = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	vec4 t = texture(windows, vec3(UV, info.x * 4.0 + floor(r * 4.0)));
	bool dark = info.x == 1.0 || info.x == 3.0;
	vec3 frame = dark ? vec3(0.055, 0.065, 0.08) : vec3(0.86, 0.83, 0.77);
	vec3 pane = mix(vec3(0.03, 0.045, 0.06) + amount(sky_color.rgb) * 0.05, vec3(0.34, 0.31, 0.27), t.r);
	float light = 0.4 + 0.6 * COLOR.g;
	ALBEDO = paint((COLOR.rgb * (1.0 - t.g - t.b - t.a) + shutter * light * t.a) * t.r + frame * light * t.g + pane * t.b);
	float lit = step(0.58, fract(r * 13.7)) * t.b * night;
	sun = sunlight(wpos, wnormal);
	EMISSION = paint(vec3(1.0, 0.62, 0.28) * lit * (0.7 + 0.7 * fract(r * 5.1)) * (1.0 - 0.75 * t.r));
}
