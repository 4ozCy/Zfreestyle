shader_type spatial;
// The shadow of a person or the ball: the same mesh once more, pressed flat onto the ground away from the sun.
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
stencil_mode read, write, compare_not_equal, 1; // limbs lie over each other, every pixel gets dark once

#include "shade.gdshaderinc"

global uniform vec3 sun_way;
global uniform vec3 shade_tint; // what is left of the light where the sun does not reach
instance uniform vec4 ground : instance_index(1) = vec4(0.0, 1.0, 0.0, 0.0); // a plane: normal and distance
instance uniform float studio : instance_index(0) = 0.0; // the same place in all materials of a mesh

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 way = studio > 0.5 ? vec3(-0.35, -0.8, -0.5) : sun_way;
	at += way * max(dot(ground.xyz, at) - ground.w, 0.0) / max(-dot(ground.xyz, way), 0.05);
	sun = studio > 0.5 ? 1.0 : sunlight(at + ground.xyz * 0.03, vec3(0.0));
	VERTEX = (VIEW_MATRIX * vec4(at + ground.xyz * 0.02, 1.0)).xyz;
}

// OpenGL bends every colour for the screen (filmic, white at 5) before it mixes them: this comes out of that as c.
vec3 through_film(vec3 c) {
	const float WHITE = 0.8566;
	vec3 y = c * WHITE + 0.033333;
	vec3 a = 0.88 * (y - 1.0);
	vec3 b = 0.6 * (y - 0.1);
	return (-b - sqrt(max(b * b - 4.0 * a * (0.06 * y - 0.002), 0.0))) / (2.0 * a);
}

void fragment() {
	vec3 left = mix(vec3(1.0), shade_tint, sun);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = paint(through_film(amount(left)));
#else
	ALBEDO = left * 2.0; // Mobile keeps the picture at half brightness, also what it is multiplied with
#endif
}
