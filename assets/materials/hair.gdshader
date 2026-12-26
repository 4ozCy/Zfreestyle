shader_type spatial;
// Hair, brows and lashes: as people.gdshader, with holes.
render_mode cull_disabled, shadows_disabled, fog_disabled, alpha_to_coverage;

#include "people.gdshaderinc"

void fragment() {
	vec4 sheet;
	vec3 color;
	float rough;
	paint(UV, sheet, color, rough);
	ALBEDO = mix(color, tone.rgb, 0.35); // light hair with deep shades looks like metal
	ROUGHNESS = rough;
	ALPHA = sheet.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(sheets, 0).xy);
	strand = normalize(BINORMAL + NORMAL * (sheet.r - 0.5) * 0.8) * clamp(sheet.r * sheet.r * 2.0, 0.02, 1.0);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = AIR * rim * rim * 0.8 * sheet.r;
}
