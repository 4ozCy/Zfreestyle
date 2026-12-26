shader_type canvas_item;
// Lets the edges of a preview run out instead of cutting them off.

void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= smoothstep(0.0, 0.10, edge.x) * smoothstep(0.0, 0.10, edge.y);
}
