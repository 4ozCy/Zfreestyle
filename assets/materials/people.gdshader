shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;

#include "people.gdshaderinc"

void fragment() {
	vec4 sheet;
	vec3 color;
	float rough;
	paint(UV, sheet, color, rough);
	ALBEDO = color;
	ROUGHNESS = rough;
	NORMAL_MAP = slot > 1 ? texture(folds, UV).xyz : vec3(0.5, 0.5, 1.0);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = (AIR + color * 0.10) * rim * rim * rim * 1.6;
	AO = 0.78 + 0.22 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
}
