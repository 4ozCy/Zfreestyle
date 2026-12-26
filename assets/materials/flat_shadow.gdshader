shader_type spatial;
// The shadow of a person or the ball: the same mesh once more, pressed flat onto the ground away from the lamps.
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
stencil_mode read, write, compare_not_equal, 1; // limbs lie over each other, every pixel gets dark once

const vec3 WAY = vec3(-0.176, -0.927, -0.331); // of the light in scenes/world/world.tscn and Stage
const vec3 LEFT = vec3(0.50, 0.53, 0.58); // what is left of the light there
instance uniform vec4 ground : instance_index(0) = vec4(0.0, 1.0, 0.0, 0.0); // a plane: normal and distance

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at += WAY * max(dot(ground.xyz, at) - ground.w, 0.0) / max(-dot(ground.xyz, WAY), 0.05);
	VERTEX = (VIEW_MATRIX * vec4(at + ground.xyz * 0.02, 1.0)).xyz;
}

void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = pow(LEFT, vec3(0.4545)); // mixes finished colours, Vulkan amounts of light
#else
	ALBEDO = LEFT * 2.0; // Mobile keeps the picture at half brightness, also what it is multiplied with
#endif
}
