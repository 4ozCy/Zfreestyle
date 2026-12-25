shader_type spatial;
// People: one mesh per person, the red of the vertex colour is the number of the material (Wardrobe.PALETTE).

uniform vec4 palette[16] : source_color; // alpha = roughness

varying flat vec4 paint;

void vertex() {
	paint = palette[int(COLOR.r * 255.0 + 0.5)];
}

void fragment() {
	ALBEDO = paint.rgb;
	ROUGHNESS = paint.a;
}
