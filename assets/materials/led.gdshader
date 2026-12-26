shader_type spatial;
// The LED boards. UV is metres. Up close one sees the diodes.
render_mode unshaded, shadows_disabled, fog_disabled;

#include "shown.gdshaderinc"
#include "led.gdshaderinc"

void vertex() {
	show = take_turns(TIME);
}

void fragment() {
	vec3 color = texture(ads, on_board(UV.x, UV.y)).rgb;
	vec2 diode = UV * 56.0;
	vec2 size = fwidth(diode);
	float close = clamp(1.4 - max(size.x, size.y) * 2.2, 0.0, 1.0);
	vec2 off = fract(diode) - 0.5;
	ALBEDO = shown(COLOR.rgb * color * mix(1.0, 1.45 - dot(off, off) * 4.2, close));
}
