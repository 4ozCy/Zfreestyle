shader_type spatial;
// A stitched 32-panel ball computed from the panel planes, so every design is just colours.
render_mode specular_disabled;

#include "res://assets/materials/shade.gdshaderinc"

instance uniform float studio : instance_index(0) = 0.0; // 1 in the previews, which know no city
uniform vec3 base_color : source_color = vec3(0.94, 0.94, 0.91);
uniform vec3 panel_color : source_color = vec3(0.09, 0.10, 0.12);
uniform vec3 accent_color : source_color = vec3(0.89, 0.34, 0.17);
// 0 classic, 1 alternating hexagons, 2 swirl bands, 3 solid with accent ring round the pentagons
uniform int design : hint_range(0, 3) = 0;

varying vec3 dir;

const float PHI = 1.618034;

void vertex() {
	dir = VERTEX;
	sun = max(sunlight(NODE_POSITION_WORLD, vec3(0.0)), studio);
}

void fragment() {
	vec3 p = normalize(dir);
	vec3 a = abs(p);
	float n5 = 0.525731; // unit icosahedron vertices: (0, 1, phi) * n5
	// largest of the 12 pentagon planes (symmetry folds them to three)
	float penta = max(max(a.y + PHI * a.z, a.x + PHI * a.y), a.z + PHI * a.x) * n5 / 2.32744;
	// 20 hexagon planes: 8 cube corners and 12 of the form (0, 1/phi, phi)
	float s3 = 0.577350;
	float h0 = (a.x + a.y + a.z) * s3;
	float h1 = (a.y * PHI + a.z / PHI) * s3;
	float h2 = (a.x / PHI + a.y * 0.0 + a.z * PHI) * s3;
	float h3 = (a.x * PHI + a.y / PHI) * s3;
	float best = max(max(h0, h1), max(h2, h3));
	float second = max(min(h0, max(h1, max(h2, h3))), max(min(max(h0, h1), max(h2, h3)), min(max(h0, h2), max(h1, h3))));
	float hexa = best / 2.26728;
	float edge_ph = abs(penta - hexa);
	float edge_hh = penta > hexa ? 1.0 : (best - second) / 2.26728;
	float seam = min(edge_ph, edge_hh * 0.75);
	float w = fwidth(seam);
	float stitch = 1.0 - smoothstep(0.0028, 0.0062 + w, seam);
	bool is_penta = penta > hexa;
	vec3 color = is_penta ? panel_color : base_color;
	if (design == 1) {
		color = is_penta ? panel_color : (best == h0 ? base_color : accent_color);
	} else if (design == 2) {
		float band = sin(atan(p.z, p.x) * 3.0 + p.y * 7.0);
		color = mix(base_color, mix(panel_color, accent_color, step(0.0, p.y)), smoothstep(0.55, 0.62, band));
	} else if (design == 3) {
		color = is_penta ? accent_color : mix(panel_color, base_color, smoothstep(0.022, 0.026, edge_ph));
	}
	ALBEDO = mix(color, color * 0.35, stitch * 0.8);
}

void light() {
	float shine = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 40.0) * 0.25;
	DIFFUSE_LIGHT += (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) + shine) * (LIGHT_IS_DIRECTIONAL ? sun : ATTENUATION) * LIGHT_COLOR / PI;
}
