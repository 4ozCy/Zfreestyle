shader_type spatial;
render_mode unshaded, shadows_disabled;
// Polished metal: the hall it would reflect (dark roof, rows of lamps, the blue floor) is worked out from the direction.

void fragment() {
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float up = r.y * 0.5 + 0.5;
	float round = atan(r.x, r.z);
	float lamps = smoothstep(0.80, 0.86, up) * smoothstep(0.35, 0.65, sin(round * 5.0) * 0.5 + 0.5);
	float stands = smoothstep(0.38, 0.60, up) * smoothstep(0.90, 0.66, up) * (0.30 + 0.70 * smoothstep(-0.5, 0.9, sin(round * 2.0 + 0.9)));
	float door = smoothstep(0.93, 0.985, sin(round * 2.0 + 2.6)) * smoothstep(0.34, 0.46, up); // a bright gate in the dark wall
	vec3 seen = mix(vec3(0.20, 0.30, 0.34), vec3(0.09, 0.08, 0.08), smoothstep(0.30, 0.48, up));
	seen += vec3(0.86, 0.80, 0.74) * stands + vec3(1.9) * lamps + vec3(1.1) * door;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 gold = seen * mix(vec3(1.0, 0.68, 0.24), vec3(1.0, 0.93, 0.80), edge) + vec3(0.20, 0.10, 0.015);
	vec3 plinth = vec3(0.012, 0.014, 0.018) + seen * 0.05;
	ALBEDO = mix(plinth, gold, COLOR.r);
}
