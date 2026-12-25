shader_type spatial;
// Challenge markers and the golden balls: flat, tinted per instance, softly pulsing.
render_mode unshaded, cull_disabled, shadows_disabled;

instance uniform vec3 tint : source_color = vec3(1.0, 0.48, 0.32);

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tint * (0.92 + 0.08 * sin(TIME * 2.4)) + rim * 0.25;
}
