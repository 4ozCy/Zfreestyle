shader_type spatial;
// People: one mesh per person, the red of the vertex colour is the number of the material (Wardrobe.PALETTE).
render_mode specular_disabled, diffuse_lambert, shadows_disabled, fog_disabled;

const vec3 AIR = vec3(0.05, 0.07, 0.10); // of the hall, on the edges, more on what shines
uniform vec4 palette[16] : source_color; // alpha = roughness

varying flat vec4 look;

void vertex() {
	look = palette[int(COLOR.r * 255.0 + 0.5)];
}

void fragment() {
	ALBEDO = look.rgb;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = AIR * rim * rim * (1.6 - look.a);
}
