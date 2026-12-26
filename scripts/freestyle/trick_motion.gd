class_name TrickMotion
extends RefCounted
## Samples authored limb keyframes.
##
## Foot keys: [time, space, position, rotation(toes up, toes out, sole in), shoe point]
##   "s" the foot's current footprint    "h" the relaxed standing spot (feet end here)
##   "r" root space, y = 0 on the floor  "c" around the contact point    "b" around the live ball
##   "f" a spot on the floor, seen from where the trick starts           "m" left to the recording
## Body keys: [time, position, rotation(pitch, yaw, roll)] for "pelvis", [time, rotation] for "chest",
## [time, position(out, up, forward)] for "hand" (working side) and "hand2".


## What the keys are relative to in this frame, everything in root space.
class Frame:
	var side := 1.0  ## +1 when this is the left foot
	var ball := Vector3.ZERO
	var contact := Vector3.ZERO
	var stance := Transform3D.IDENTITY
	var start := Transform3D.IDENTITY


static func active(keys: Array, t: float) -> bool:
	return not keys.is_empty() and t >= keys[0][0] and t <= keys[-1][0]


## How much the keys and not the recording lead the foot.
static func grip(keys: Array, t: float) -> float:
	var i := _segment(keys, t)
	var k := smoothstep(keys[i][0], keys[i + 1][0], t)
	return lerpf(0.0 if keys[i][1] == "m" else 1.0, 0.0 if keys[i + 1][1] == "m" else 1.0, k)


static func foot(keys: Array, t: float, f: Frame) -> Transform3D:
	var i := _segment(keys, t)
	var a := _foot_key(keys[i if keys[i][1] != "m" else i + 1], f)
	var b := _foot_key(keys[i + 1 if keys[i + 1][1] != "m" else i], f)
	var ta: float = keys[i][0]
	var tb: float = keys[i + 1][0]
	if tb - ta > 5.0:  # an endless last key holds the pose
		return a
	var first: Array = keys[maxi(i - 1, 0)]
	var last: Array = keys[mini(i + 2, keys.size() - 1)]
	var before := _foot_key(first, f) if first[1] != "m" else a
	var after := _foot_key(last, f) if last[1] != "m" else b
	var w := _times(keys, i)
	var pos := _curve(before.origin, a.origin, b.origin, after.origin, w, t - ta)
	var turn := _curve(BodyRig.turn_between(a.basis, before.basis), Vector3.ZERO, BodyRig.turn_between(a.basis, b.basis), BodyRig.turn_between(a.basis, after.basis), w, t - ta)
	return Transform3D(Basis(Quaternion(turn.normalized(), turn.length())) * a.basis if turn.length() > 0.0001 else a.basis, pos)


## Smooth curve from b to c that never overshoots a key, so a foot that rests on the ball stays there.
static func _curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, w: Vector3, t: float) -> Vector3:
	var before := (b - a) / -w.y
	var here := (c - b) / w.x
	var after := (d - c) / (w.z - w.x)
	var u := t / w.x
	var out := Vector3.ZERO
	for i in 3:
		var from := 2.0 * before[i] * here[i] / (before[i] + here[i]) if before[i] * here[i] > 0.0 else 0.0
		var to := 2.0 * here[i] * after[i] / (here[i] + after[i]) if here[i] * after[i] > 0.0 else 0.0
		out[i] = b[i] + w.x * u * (from + u * (3.0 * here[i] - 2.0 * from - to + u * (from + to - 2.0 * here[i])))
	return out


## Length of segment i and the times of the keys before and after it, relative to its start.
static func _times(keys: Array, i: int) -> Vector3:
	var start: float = keys[i][0]
	var length: float = keys[i + 1][0] - start
	var before: float = keys[maxi(i - 1, 0)][0] - start
	var after: float = keys[mini(i + 2, keys.size() - 1)][0] - start
	return Vector3(length, before if before < 0.0 else -length, after if after > length and after < 5.0 else length * 2.0)


## column 1 or 2 of a body track; zero outside its time range.
static func value(keys: Array, t: float, column := 1) -> Vector3:
	if not active(keys, t):
		return Vector3.ZERO
	var i := _segment(keys, t)
	if keys[i + 1][0] - keys[i][0] > 5.0:
		return keys[i][column]
	var w := _times(keys, i)
	return _curve(keys[maxi(i - 1, 0)][column], keys[i][column], keys[i + 1][column], keys[mini(i + 2, keys.size() - 1)][column], w, t - keys[i][0])


static func _segment(keys: Array, t: float) -> int:
	for i in range(keys.size() - 2, 0, -1):
		if t >= keys[i][0]:
			return i
	return 0


static func _foot_key(k: Array, f: Frame) -> Transform3D:
	var m := Vector3(f.side, 1, 1)
	var pos: Vector3 = (k[2] if k.size() > 2 else Vector3.ZERO) * m
	var rot: Vector3 = k[3] if k.size() > 3 else Vector3.ZERO
	var patch: StringName = k[4] if k.size() > 4 else &"instep"
	match k[1]:
		"c":
			return BodyRig.foot_at(f.contact + pos, rot, patch, f.side)
		"b":
			return BodyRig.foot_at(f.ball + pos, rot, patch, f.side)
		"f":
			var at := BodyRig.foot_at(pos, rot, &"ankle", f.side)
			return f.start * at
		"r":
			return BodyRig.foot_at(pos, rot, &"ankle", f.side)
		"h":
			return Transform3D(BodyRig.foot_basis(Vector3(0, 0.14, 0), f.side), Vector3(f.side * 0.125, BodyRig.ANKLE, 0.0) + pos)
	return Transform3D(f.stance.basis * BodyRig.foot_basis(rot, f.side), f.stance.origin + pos)
