shader_type spatial;
// Painted signs, murals and posters from one atlas.

global uniform float night;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	EMISSION = t.rgb * night * 0.35 * UV2.y;
}
