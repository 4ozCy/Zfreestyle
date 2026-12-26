shader_type spatial;
// Lines on the floor. Far away they stay one pixel wide and pale instead of breaking into dots. NORMAL is the way across.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "shown.gdshaderinc"

const vec3 FLOOR = vec3(0.19, 0.47, 0.55); // colour of the floor as a part of the colour of the line

void vertex() {
	vec3 gap = VERTEX - CAMERA_POSITION_WORLD;
	float far = length(gap);
	vec2 ahead = normalize(gap.xz + vec2(0.0001));
	vec2 way = vec2(dot(NORMAL.xz, ahead) * gap.y / far, dot(NORMAL.xz, vec2(ahead.y, -ahead.x)));
	float pixel = 3.0 * far / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(length(way), 0.02);
	float grow = max(pixel / UV.x, 1.0);
	VERTEX += NORMAL * UV.x * UV.y * (grow - 1.0) * 0.5;
	COLOR.rgb *= mix(FLOOR, vec3(1.0), pow(grow, -0.6));
	COLOR.rgb = shown(COLOR.rgb);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
