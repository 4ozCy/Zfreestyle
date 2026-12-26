shader_type spatial;
// The hall: plain colours with the light already in them. Nothing to compute for the phone.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

void vertex() {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
#endif
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
