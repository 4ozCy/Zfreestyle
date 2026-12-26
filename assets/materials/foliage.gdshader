shader_type spatial;
// Leaves, awnings and umbrellas: two-sided, lit through, moving with the wind. UV2.x = height above the foot of the plant.
render_mode cull_disabled, specular_disabled;

#include "shade.gdshaderinc"

uniform float sway = 1.0;
uniform float through = 0.45;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sun = sunlight(at + vec3(0.0, 0.5, 0.0), vec3(0.0)); // a crown is not dark right below its top
	float reach = smoothstep(0.1, 5.0, UV2.x) * 0.10 * sway;
	float gust = 0.65 + 0.35 * sin(TIME * 0.37 + at.x * 0.03);
	VERTEX.x += (sin(TIME * 1.3 + at.x * 0.45 + at.z * 0.3) + 0.35 * sin(TIME * 4.1 + at.y * 2.0 + at.x)) * reach * gust;
	VERTEX.y += sin(TIME * 1.9 + at.z * 0.6) * reach * 0.5 * gust;
}

void fragment() {
	ALBEDO = paint(COLOR.rgb);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = COLOR.rgb * through;
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += (facing + (1.0 - facing) * BACKLIGHT) * (LIGHT_IS_DIRECTIONAL ? sun : ATTENUATION) * LIGHT_COLOR / PI;
}
