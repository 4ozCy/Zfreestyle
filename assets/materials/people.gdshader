shader_type spatial;
// People: one mesh per person, the red of the vertex colour is the number of the material (Wardrobe.PALETTE).
render_mode specular_disabled;

#include "matte.gdshaderinc"

global uniform vec4 sky_color : source_color;
uniform vec4 palette[16] : source_color; // alpha = roughness
instance uniform float studio : instance_index(0) = 0.0; // 1 in the previews, which know no city

varying flat vec4 look;

void vertex() {
	look = palette[int(COLOR.r * 255.0 + 0.5)];
	sun = max(sunlight((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0)), studio);
}

void fragment() {
	ALBEDO = look.rgb;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = paint(amount(sky_color.rgb) * rim * rim * (0.13 - 0.08 * look.a)); // the sky on the edges, more on what shines
}
