shader_type spatial;
// The people in the stands: pictures that turn to the camera (tools/build_crowd.gd). VERTEX is where the feet are,
// UV the corner; red = who, green = a number of their own, blue = light.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D people : filter_linear_mipmap;
uniform float cheer = 0.0; // share of them on their feet

#include "shown.gdshaderinc"

varying flat float light;

void vertex() {
	float own = COLOR.g;
	float who = floor(COLOR.r * 15.0 + 0.5);
	bool up = own < cheer && who < 14.5;
	float beat = fract(TIME * (1.6 + own) + own * 13.0);
	float row = up ? 2.0 + step(0.5, beat) : step(fract(TIME * 0.06 + own * 7.0), 0.16) * step(0.5, beat);
	vec2 part = up ? vec2(1.0) : vec2(0.76, 0.64); // of the picture, there is only air round people who sit
	vec2 corner = vec2(0.5 + (UV.x - 0.5) * part.x, UV.y * part.y);
	vec3 to_eye = CAMERA_POSITION_WORLD - VERTEX;
	VERTEX += normalize(vec3(to_eye.z, 0.0, -to_eye.x)) * (corner.x - 0.5);
	VERTEX.y += corner.y * 2.0 + (up ? abs(sin(TIME * 7.0 + own * 20.0)) * 0.07 : 0.0);
	light = COLOR.b;
	UV = (vec2(who, row) + vec2(mix(0.01, 0.99, corner.x), mix(0.995, 0.005, corner.y))) / vec2(16.0, 4.0);
}

void fragment() {
	vec4 c = texture(people, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = shown(c.rgb * light);
}
