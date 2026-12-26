shader_type spatial;
// Painted signs, murals and posters from one atlas.
render_mode specular_disabled;

#include "matte.gdshaderinc"

global uniform float night;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	sun = sunlight((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = paint(amount(t.rgb) * COLOR.rgb);
	EMISSION = paint(amount(t.rgb) * night * 0.35 * UV2.y);
}
