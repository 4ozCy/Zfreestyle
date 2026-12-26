shader_type canvas_item;
// The city plan as a round picture, turned with the camera. One quad for the graphics chip instead of a new shape in every frame.

uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec2 middle;  // of what is shown, on the picture
uniform float reach;  // from there to the rim, as a part of the picture
uniform float turn;
uniform vec4 rim : source_color;
uniform float rim_width = 0.06;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float far = length(p);
	float soft = fwidth(far);
	vec2 at = middle + reach * vec2(p.x * cos(turn) + p.y * sin(turn), p.y * cos(turn) - p.x * sin(turn));
	COLOR.rgb = mix(texture(picture, at).rgb * vec3(0.80, 0.82, 0.86), rim.rgb, rim.a * smoothstep(1.0 - rim_width - soft, 1.0 - rim_width, far));
	COLOR.a = 1.0 - smoothstep(1.0 - soft, 1.0, far);
}
