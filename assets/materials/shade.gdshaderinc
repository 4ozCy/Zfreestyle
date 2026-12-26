// Sun and shade without shadow maps. The shadows of the city are baked as "in shadow up to this height",
// see tools/build_shade.py; those of people and the ball are flat, see flat_shadow.gdshader.

global uniform sampler2D shade_map : filter_linear, repeat_disable;
global uniform vec4 shade_mix; // share of each baked sun, driven by scripts/world/daylight.gd

// OpenGL takes ALBEDO, EMISSION and colour uniforms as they look on the screen, Vulkan as amounts of light.
// These shaders count in light: `amount` turns a colour uniform into it, `paint` turns the result into what the driver wants.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 amount(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}
vec3 paint(vec3 c) {
	return 1.055 * pow(max(c, vec3(0.0)), vec3(0.4166667)) - 0.055;
}
#else
vec3 amount(vec3 c) {
	return c;
}
vec3 paint(vec3 c) {
	return c;
}
#endif

varying float sun; // how much of it reaches the surface, set by the shader that includes this

float sunlight(vec3 at, vec3 normal) { // walls look a little ahead, or they would stand in the shadow of their own house
	float top = dot(textureLod(shade_map, (at.xz + normal.xz * 0.45 - vec2(0.0, 8.0)) / 264.0 + 0.5, 0.0), shade_mix);
	return smoothstep(-0.007, 0.007, sqrt(max(at.y + 2.0, 0.0) / 34.0) - top);
}
