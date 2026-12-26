shader_type spatial;
// Shop windows: dark inside, with a hint of sky that grows towards flat angles instead of a real reflection.
render_mode specular_disabled;

#include "matte.gdshaderinc"

global uniform vec4 sky_color : source_color;

void vertex() {
	sun = sunlight((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = paint(COLOR.rgb * 0.8 + amount(sky_color.rgb) * (0.05 + 0.35 * edge * edge * edge));
}
