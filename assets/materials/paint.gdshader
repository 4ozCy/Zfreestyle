shader_type spatial;
// The hall: plain colours with the light already in them. Nothing to compute for the phone.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "shown.gdshaderinc"

void vertex() {
	COLOR.rgb = shown(COLOR.rgb);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
