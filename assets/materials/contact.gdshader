shader_type spatial;
// Where a person keeps the light off the floor: soft and dark under each foot, faint under the whole body.
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

instance uniform vec4 feet : instance_index(0) = vec4(0.0); // x, z of the left and of the right one, in the world
instance uniform vec3 near : instance_index(1) = vec3(0.0); // how close each is to the floor, 0..1, and how high the floor is

varying vec2 at;
varying vec2 middle;

void vertex() {
	middle = (feet.xy + feet.zw) * 0.5;
	at = middle + VERTEX.xz * (0.75 + distance(feet.xy, feet.zw)); // the mesh is 1 by 1
	VERTEX = (VIEW_MATRIX * vec4(at.x, near.z + 0.016, at.y, 1.0)).xyz;
}

float under(vec2 off, float size) {
	return 1.0 / pow(1.0 + dot(off, off) * size, 2.0) * smoothstep(0.4, 0.2, length(off));
}

void fragment() {
	float left = (1.0 - 0.62 * near.x * under(at - feet.xy, 70.0)) * (1.0 - 0.62 * near.y * under(at - feet.zw, 70.0)) * (1.0 - 0.25 * under(at - middle, 9.0));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = vec3(left); // see flat_shadow.gdshader
#else
	ALBEDO = vec3(left * left * 2.0);
#endif
}
