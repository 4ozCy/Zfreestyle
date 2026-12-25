shader_type spatial;
// Lamps and lit signs: pale by day, bright after sunset.

global uniform float night;
uniform float strength = 4.0;

void fragment() {
	ALBEDO = COLOR.rgb * 0.8;
	EMISSION = COLOR.rgb * vec3(1.0, 0.80, 0.55) * mix(0.12, strength, night);
	ROUGHNESS = 0.4;
}
