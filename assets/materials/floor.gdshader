shader_type spatial;
// The sports floor: painted light in the vertex colours, and on top what a polished floor mirrors, the lamps under the
// roof and the LED boards round the pitch. Both are worked out, nothing is drawn twice.
render_mode unshaded, shadows_disabled, fog_disabled;

#include "shown.gdshaderinc"
#include "led.gdshaderinc"

const float LAMP_HEIGHT = 8.2; // these as in scripts/world/pitch.gd
const vec2 LAMPS = vec2(5.0, 8.0); // two rows, one every eight metres
const float LAST = 16.0;
const vec2 RING = vec2(12.95, 22.95); // the boards

uniform sampler2D wear : filter_linear_mipmap, repeat_enable; // red = polish gone, green = grain

varying vec3 at;
varying vec3 gap; // from the eye
varying vec2 above; // where the mirrored line of sight goes through the plane of the lamps

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gap = at - CAMERA_POSITION_WORLD;
	above = at.xz + gap.xz * LAMP_HEIGHT / max(-gap.y, 0.05);
	show = take_turns(TIME);
}

void fragment() {
	vec2 worn = texture(wear, at.xz * 0.23).rg;
	float down = -gap.y / length(gap);
	float graze = 1.0 - down;
	float polish = (0.07 + 0.75 * graze * graze * graze * graze) * (1.05 - 0.6 * worn.r); // mirrors more the flatter one looks

	vec2 lamp = vec2(abs(above.x) - LAMPS.x, above.y - clamp(floor(above.y / LAMPS.y + 0.5) * LAMPS.y, -LAST, LAST));
	vec2 off = max(abs(lamp) - vec2(0.8, 1.0), 0.0) * vec2(0.8, 0.5);
	float glow = 1.0 / (1.0 + dot(off, off) * 3.0);

	// how many times the way from the eye the mirrored line of sight still goes until it meets a board, and how high up
	vec2 reach = (RING - at.xz * sign(gap.xz)) / max(abs(gap.xz), vec2(0.001));
	bool side = reach.x < reach.y;
	float more = max(min(reach.x, reach.y), 0.0);
	float height = more * -gap.y;
	vec3 board = vec3(0.0);
	if (height < 1.5) {
		vec2 hit = at.xz + gap.xz * more;
		board = textureLod(ads, on_board(side ? hit.y * sign(gap.x) : -hit.x * sign(gap.z), height), 3.0).rgb;
	}

	ALBEDO = shown(COLOR.rgb * (0.94 + 0.12 * worn.g)
			+ vec3(1.0, 0.97, 0.90) * (glow * glow * polish)
			+ board * (polish * 0.7 * (1.0 - smoothstep(0.1, 1.5, height))));
}
