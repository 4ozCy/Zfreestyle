shader_type spatial;
// Shop windows: dark inside, with a hint of sky that grows towards flat angles instead of a real reflection.
render_mode specular_disabled, diffuse_lambert;

global uniform vec4 sky_color : source_color;

void fragment() {
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = COLOR.rgb * 0.8 + sky_color.rgb * (0.05 + 0.35 * edge * edge * edge);
}
