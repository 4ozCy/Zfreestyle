shader_type spatial;
// City surfaces: vertex colour (with baked sky visibility) times a paving pattern picked by UV2.x, laid out in world space.
render_mode specular_disabled;

#include "matte.gdshaderinc"

uniform sampler2DArray patterns : repeat_enable, filter_linear_mipmap; // tools/build_surfaces.py: red = brightness, green = mortar
uniform sampler2D noise : repeat_enable, filter_linear, hint_default_white;

const vec2 TILE[12] = { // metres
	vec2(1.0), vec2(4.0), vec2(4.0), vec2(4.8, 2.56), vec2(2.56, 4.8), vec2(5.585),
	vec2(3.0), vec2(3.68, 2.72), vec2(3.2), vec2(5.0), vec2(2.8), vec2(9.0)
};

varying vec3 wpos;
varying vec3 wnormal;
varying flat vec3 layer; // tiles per metre, layer

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
	int pattern = int(UV2.x + 0.5);
	layer = vec3(1.0 / TILE[pattern], float(pattern));
	COLOR.rgb *= 0.90 + 0.20 * textureLod(noise, (wpos.xz + wpos.y) * 0.021, 0.0).r;
}

void fragment() {
	vec3 a = abs(wnormal);
	vec2 p = a.y > max(a.x, a.z) ? wpos.xz : vec2(a.x > a.z ? wpos.z : wpos.x, wpos.y);
	vec2 m = texture(patterns, vec3(p * layer.xy, layer.z)).rg;
	vec3 mortar = vec3(0.52, 0.46, 0.40) * (0.4 + 0.6 * COLOR.g);
	ALBEDO = paint(mix(COLOR.rgb * m.r * 1.4, mortar, m.g));
	sun = sunlight(wpos, wnormal);
}
