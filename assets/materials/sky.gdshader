shader_type spatial;
// Painted sky on a dome: gradient, sun glow, soft clouds, stars after dark. Driven by scripts/world/daylight.gd.
// Not a Sky resource: that one repaints its light map every frame, which phones cannot afford.
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled; // without depth writes it would count as transparent and cover the sea

global uniform float night;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 top : source_color = vec3(0.20, 0.47, 0.78);
uniform vec3 horizon : source_color = vec3(0.86, 0.88, 0.86);
uniform vec3 ground : source_color = vec3(0.55, 0.55, 0.52);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.72, 0.76, 0.83);
uniform float cover = 0.52;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_disc : source_color = vec3(1.0);

varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * (CLIP_SPACE_FAR + 1e-6); // behind everything, exactly the far end would fail the depth test
}

void fragment() {
	vec3 d = normalize(dir);
	float h = max(d.y, 0.0);
	vec3 c = mix(horizon, top, 1.0 - exp(-h * 4.2));
	c = mix(c, ground, 1.0 - smoothstep(-0.12, 0.0, d.y));
	float to_sun = max(dot(d, sun_direction), 0.0);
	c += sun_tint * (pow(to_sun, 6.0) * 0.18 + pow(to_sun, 48.0) * 0.30) * (1.0 - night * 0.8);
	c += sun_disc * smoothstep(0.99955, 0.99975, to_sun) * 6.0 * step(0.0, d.y);
	if (d.y > 0.015) {
		vec2 uv = d.xz / (d.y + 0.22);
		float a = texture(noise, uv * 0.10 + vec2(TIME * 0.0009, 0.0)).r;
		float b = texture(noise, uv * 0.31 + vec2(TIME * 0.0014, 0.3)).r;
		float shape = a * 0.72 + b * 0.28;
		float cloud = smoothstep(cover, cover + 0.17, shape) * smoothstep(0.015, 0.16, d.y);
		float body = smoothstep(cover + 0.04, cover + 0.30, shape);
		vec3 cc = mix(cloud_light, cloud_shade, body * 0.75) + sun_tint * pow(to_sun, 8.0) * 0.30;
		c = mix(c, cc, cloud * 0.88);
		if (night > 0.3) {
			vec2 s = d.xz / (d.y + 0.4) * 60.0;
			float star = step(0.985, fract(sin(dot(floor(s), vec2(12.9898, 78.233))) * 43758.5453)) * (1.0 - smoothstep(0.0, 0.32, length(fract(s) - 0.5)));
			c += vec3(0.8, 0.85, 1.0) * star * (night - 0.3) * (1.0 - cloud) * smoothstep(0.05, 0.4, d.y);
		}
	}
	ALBEDO = c;
}
