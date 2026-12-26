shader_type spatial;
// Sea. The beach is a plane of known slope, so depth, colour and foam come from the position alone.
render_mode depth_draw_opaque, cull_disabled, specular_disabled;

#include "shade.gdshaderinc"

global uniform vec4 sky_color : source_color;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.36, 0.76, 0.74);
uniform vec3 deep : source_color = vec3(0.05, 0.27, 0.42);
uniform vec3 foam_color : source_color = vec3(1.0, 0.99, 0.96);
uniform float shore = 91.0; // z of the waterline
uniform float slope = 0.045; // metres of depth per metre

varying vec3 at;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float open = smoothstep(shore, shore + 30.0, w.z);
	VERTEX.y += (sin(w.z * 0.22 + TIME * 0.9 + w.x * 0.05) * 0.10 + sin(w.x * 0.13 + TIME * 0.6) * 0.07) * open + sin(TIME * 0.55) * 0.03;
	at = vec3(w.x, w.y, w.z);
}

void fragment() {
	float n = texture(noise, at.xz * 0.045 + vec2(TIME * 0.008, TIME * 0.012)).r;
	float n2 = texture(noise, at.xz * 0.13 - vec2(TIME * 0.02, TIME * 0.006)).r;
	float wave = sin(TIME * 0.55) * 1.6;
	float run = at.z - shore + wave + (n - 0.5) * 5.0;
	float depth = max(run, 0.0) * slope;
	vec3 c = mix(shallow, deep, 1.0 - exp(-depth * 1.1));
	vec3 bump = normalize(vec3((n2 - 0.5) * 0.35 + (n - 0.5) * 0.25, 1.0, (texture(noise, at.zx * 0.11 + TIME * 0.015).r - 0.5) * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	float edge = smoothstep(0.0, 0.25, run) * (1.0 - smoothstep(0.25, 1.5 + n2 * 1.4, run));
	float line = fract(run * 0.075 - TIME * 0.045);
	float roll = smoothstep(0.90, 0.97, line) * (1.0 - smoothstep(0.97, 1.0, line)) * smoothstep(0.38, 0.62, n2) * (1.0 - smoothstep(4.0, 26.0, run));
	float foam = clamp(edge + roll, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	c = mix(c, sky_color.rgb, 0.08 + 0.30 * fres); // no real reflections, phones pay too much for them
	ALBEDO = mix(c, foam_color, foam);
	ROUGHNESS = foam;
	sun = sunlight(at, vec3(0.0));
	ALPHA = clamp(smoothstep(-0.1, 0.15, run) * mix(0.62 + depth * 0.55, 1.0, max(fres, foam)), 0.0, 1.0);
}

void light() {
	float glitter = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 220.0) * 2.0 * (1.0 - ROUGHNESS);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * (LIGHT_IS_DIRECTIONAL ? sun : ATTENUATION) * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += glitter * (LIGHT_IS_DIRECTIONAL ? sun : ATTENUATION) * LIGHT_COLOR;
}
