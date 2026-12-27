class_name MotionPlayer
extends RefCounted
## Moves a skeleton with captured motion. Several times a second, and at once when the body changes its mind, it looks for
## the recorded moment whose feet are where these feet are and which goes where this body goes, and flows over into it.

const LIBRARY: MotionLibrary = preload("res://assets/characters/motion.res")
const EVERY := 0.12  ## seconds between two looks
const WORTH := 0.5  ## how much better another moment has to be
const WARP := Vector2(0.75, 1.3)  ## a take is slowed down or sped up this much to match the speed of the body
const TRAVELS: Array[StringName] = [&"backflip", &"toprock", &"cossack", &"jump_spin", &"high_backflip", &"side_flip", &"butterfly", &"tornado_kick", &"l_kick",
	&"pirouette", &"handspring", &"cartwheel", &"b_twist", &"split_leap", &"roll", &"bicycle_kick", &"volley", &"half_volley", &"side_volley"]  ## gestures that move the body as it was recorded
const SOFT := 14.0  ## how fast what is left of the old motion dies away, per second

var frame := 0.0
var mirrored := false
var clip: StringName = &""  ## a gesture that plays instead
var loops := false
var want: PackedFloat32Array = []  ## path and facing at LIBRARY.horizon, x and z each; not scaled
var kind := 1
var speed := 0.0  ## of the body, metres per second

var phase := 0.0  ## 0 = left foot furthest in front, 0.5 = right foot
var cadence := 0.0  ## strides per second
var contact: Array[bool] = [true, true]
var hips := Vector3.ZERO

var _turns: Array[Quaternion] = []
var _rest: PackedVector3Array = []  ## what is left of the old motion, per bone: axis times angle
var _rest_speed: PackedVector3Array = []
var _hip_rest := Vector3.ZERO
var _hip_speed := Vector3.ZERO
var _wait := 0.0
var _last: PackedFloat32Array = []
var _rate := 1.0
var _task := -1
var _legs: PackedFloat32Array = []  ## see go_on_from
var _found := -1


func _init() -> void:
	want.resize(12)
	for i in 3:
		want[7 + i * 2] = 1.0
	_last = want.duplicate()
	frame = LIBRARY.clips[&"idle"][0]
	var n := LIBRARY.bones.size()
	_rest.resize(n)
	_rest_speed.resize(n)
	_turns.resize(n)
	_sample()


## In the take of somebody who just stands there.
func resting() -> bool:
	var idle: PackedInt32Array = LIBRARY.clips[&"idle"]
	return clip == &"" and frame >= idle[0] and frame < idle[0] + idle[1]


## The speed of the recorded body, x = left and y = forward, and how fast it turned; zero unless it is one of TRAVELS.
func travel() -> Vector3:
	return LIBRARY.speeds[int(frame)] * (Vector3(-1, 1, -1) if mirrored else Vector3.ONE) if clip in TRAVELS else Vector3.ZERO


## How the recorded body speeds up, brakes and is drawn into a curve at this moment; x = left, z = forward.
func push() -> Vector3:
	var i := int(frame)
	var a := i
	var b := i + mini(LIBRARY.left[i], 4)
	while a > 0 and i - a < 4 and LIBRARY.left[a - 1] == LIBRARY.left[a] + 1:
		a -= 1
	var v: Vector3 = LIBRARY.speeds[i]
	var gain: Vector3 = (LIBRARY.speeds[b] - LIBRARY.speeds[a]) * MotionLibrary.FPS / maxi(b - a, 1)
	return Vector3(gain.x + v.z * v.y, 0, gain.y - v.z * v.x) * Vector3(-1 if mirrored else 1, 1, 1)


## `from` = seconds into the recording.
func gesture(id: StringName, loop: bool, flip := false, from := 0.0) -> void:
	clip = id
	loops = loop
	_switch(LIBRARY.clips[id][0] + from * MotionLibrary.FPS, flip)


## Looks for the recorded moment that goes on from these legs, see BodyRig.legs, instead of from the last recorded pose.
func go_on_from(legs: PackedFloat32Array) -> void:
	_legs = legs
	_wait = 0.0


func stop_gesture() -> void:
	if clip != &"":
		clip = &""
		_wait = 0.0


func advance(delta: float) -> void:
	if _task >= 0:
		_take_found()
	var lib := LIBRARY
	var i := int(frame)
	_wait -= delta
	if clip != &"":
		if lib.left[i] == 0:
			if loops:
				_switch(lib.clips[clip][0], mirrored)
			else:
				stop_gesture()
	if clip == &"" and (_wait <= 0.0 or lib.left[i] < 3 or _changed()):
		_look()
	i = int(frame)
	var own := Vector2(lib.speeds[i].x, lib.speeds[i].y).length()
	_rate = clampf(speed / own, WARP.x, WARP.y) if clip == &"" and own > 0.4 and speed > 0.3 else 1.0
	frame = minf(frame + _rate * MotionLibrary.FPS * delta, i + lib.left[i])
	_fade(delta)
	_sample()


func bone_turn(bone: int) -> Quaternion:
	return _turns[bone]


## The thumb went somewhere else: no waiting for the next look.
func _changed() -> bool:
	var off := 0.0
	for k in [2, 3, 8, 9]:
		off += absf(want[k] - _last[k])
	return off > 0.45 and _wait < EVERY - 0.05


func _look() -> void:
	var lib := LIBRARY
	_wait = EVERY
	_last = want.duplicate()
	var i := int(frame)
	var now := i + (lib.count if mirrored else 0)
	var ask := lib.moments.slice(now * lib.width, (now + 1) * lib.width)
	for k in want.size():
		ask[k] = want[k] * lib.scale[k]
	for k in _legs.size():
		ask[want.size() + k] = _legs[k] * lib.scale[want.size() + k]
	var fits: bool = lib.use[i] & kind != 0 and lib.left[i] >= 3
	var enough := lib.distance(now, ask) - WORTH if fits and _legs.is_empty() else INF
	_legs = []
	var what := kind
	_task = WorkerThreadPool.add_task(func() -> void: _found = lib.search(ask, what, enough), true)


func finish_search() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## What the search on the other thread came up with, one frame later.
func _take_found() -> void:
	finish_search()
	var now := int(frame) + (LIBRARY.count if mirrored else 0)
	if _found >= 0 and clip == &"" and absi(_found - now) >= 9:
		_switch(_found % LIBRARY.count, _found >= LIBRARY.count)


func _bone(at: float, bone: int, flip: bool) -> Quaternion:
	var lib := LIBRARY
	var i := int(at)
	var b := lib.flip[bone] if flip else bone
	var n := lib.bones.size()
	var a := lib.turns[i * n + b]
	var c := lib.turns[(i + mini(lib.left[i], 1)) * n + b]
	var v := a.lerp(c, at - i).normalized()
	return Quaternion(v.x, -v.y, -v.z, v.w) if flip else Quaternion(v.x, v.y, v.z, v.w)


func _hips(at: float, flip: bool) -> Vector3:
	var i := int(at)
	var v: Vector3 = LIBRARY.hips[i].lerp(LIBRARY.hips[i + mini(LIBRARY.left[i], 1)], at - i)
	return v * Vector3(-1, 1, 1) if flip else v


## Goes on at another moment. The body keeps its pose and its swing; what differs fades in the next third of a second.
func _switch(to: float, flip: bool) -> void:
	var step := 1.0 / MotionLibrary.FPS
	var before := minf(frame + 0.99, int(frame) + LIBRARY.left[int(frame)])
	var after := minf(to + 0.99, int(to) + LIBRARY.left[int(to)])
	for b in _turns.size():
		var moved := _angle(_bone(before, b, mirrored) * _bone(frame, b, mirrored).inverse()) / step
		var next := _bone(to, b, flip)
		var moves := _angle(_bone(after, b, flip) * next.inverse()) / step
		_rest[b] = _angle(_turns[b] * next.inverse())
		_rest_speed[b] += moved - moves
	_hip_speed += (_hips(before, mirrored) - _hips(frame, mirrored) - _hips(after, flip) + _hips(to, flip)) / step
	_hip_rest = hips - _hips(to, flip)
	frame = to
	mirrored = flip


static func _angle(q: Quaternion) -> Vector3:
	q = -q if q.w < 0.0 else q
	var v := Vector3(q.x, q.y, q.z)
	var s := v.length()
	return v * (2.0 * atan2(s, q.w) / s) if s > 0.00001 else Vector3.ZERO


func _fade(delta: float) -> void:
	var keep := exp(-SOFT * delta)
	for b in _rest.size():
		var x := _rest[b]
		var j := _rest_speed[b] + x * SOFT
		_rest[b] = (x + j * delta) * keep
		_rest_speed[b] = (_rest_speed[b] - j * SOFT * delta) * keep
	var j := _hip_speed + _hip_rest * SOFT
	_hip_rest = (_hip_rest + j * delta) * keep
	_hip_speed = (_hip_speed - j * SOFT * delta) * keep


func _sample() -> void:
	var lib := LIBRARY
	var i := int(frame)
	for b in _turns.size():
		var q := _bone(frame, b, mirrored)
		var x := _rest[b]
		var angle := x.length()
		_turns[b] = Quaternion(x / angle, angle) * q if angle > 0.002 else q
	hips = _hips(frame, mirrored) + _hip_rest
	phase = fposmod(lerp_angle(lib.phases[i] * TAU, lib.phases[i + mini(lib.left[i], 1)] * TAU, frame - i) / TAU + (0.5 if mirrored else 0.0), 1.0)
	cadence = lib.rates[i] * _rate
	for foot in 2:
		contact[foot] = lib.contacts[i] >> (1 - foot if mirrored else foot) & 1 == 1
