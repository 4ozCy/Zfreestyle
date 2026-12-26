// What the LED boards round the pitch show, for the boards themselves and for the floor that mirrors them.
uniform sampler2DArray ads : filter_linear_mipmap, repeat_enable; // tools/build_hall.py
uniform int announced = -1; // a layer everybody shall see now; otherwise the first five take turns

const float LONG = 16.0; // metres of board on one layer
const float TURN = 11.0; // seconds a layer stays
const float WIPE = 0.7; // seconds the next one takes to come

varying flat vec4 show; // layer, the one after it, how far that has come in, how far they have moved

vec4 take_turns(float time) {
	if (announced >= 0) {
		return vec4(float(announced), float(announced), 0.0, time * 1.6);
	}
	float turn = time / TURN;
	return vec4(mod(floor(turn), 5.0), mod(floor(turn) + 1.0, 5.0), max((fract(turn) - 1.0) * TURN / WIPE + 1.0, 0.0), time * 0.35);
}

// along = metres to the right as seen from the pitch, height = 0..1
vec3 on_board(float along, float height) {
	float panel = fract(along / 4.0 + height * 0.06);
	return vec3((along + show.w) / LONG, 1.0 - clamp(height, 0.03, 0.97), panel < show.z ? show.y : show.x);
}
