shader_type spatial;
// Leaves, awnings and umbrellas: two-sided, lit through, moving with the wind.
render_mode cull_disabled;

uniform float sway = 1.0;
uniform float through = 0.45;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float reach = smoothstep(0.1, 5.0, VERTEX.y) * 0.10 * sway;
	float gust = 0.65 + 0.35 * sin(TIME * 0.37 + at.x * 0.03);
	VERTEX.x += (sin(TIME * 1.3 + at.x * 0.45 + at.z * 0.3) + 0.35 * sin(TIME * 4.1 + at.y * 2.0 + at.x)) * reach * gust;
	VERTEX.y += sin(TIME * 1.9 + at.z * 0.6) * reach * 0.5 * gust;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = COLOR.rgb * through;
}
