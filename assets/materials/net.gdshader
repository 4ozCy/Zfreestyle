shader_type spatial;
// Chain-link and goal nets: UV in metres.
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform float mesh_size = 0.11;
uniform float wire = 0.010;

void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) / mesh_size;
	vec2 aa = fwidth(q) + 0.001;
	vec2 d = 0.5 - abs(fract(q) - 0.5);
	float half_wire = wire / mesh_size * 0.7;
	vec2 l = 1.0 - smoothstep(vec2(half_wire), vec2(half_wire) + aa, d);
	float cover = max(l.x, l.y);
	float mean = min(half_wire * 4.0, 1.0);
	ALPHA = mix(cover, mean, smoothstep(0.35, 1.1, max(aa.x, aa.y))) * 0.9;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
}
