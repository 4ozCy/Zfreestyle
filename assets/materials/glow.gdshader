shader_type spatial;
// Lamps and lit signs: pale by day, bright after sunset.

render_mode specular_disabled;

#include "shade.gdshaderinc"

global uniform float night;
uniform float strength = 4.0;

void fragment() {
	ALBEDO = paint(COLOR.rgb * 0.8);
	EMISSION = paint(COLOR.rgb * vec3(1.0, 0.80, 0.55) * mix(0.12, strength, night));
}
