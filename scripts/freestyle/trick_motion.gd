class_name TrickMotion
extends RefCounted
## Samples authored limb keyframes.
##
## Foot keys: [time, space, position, rotation(toes up, toes out, sole in), shoe point]
##   "s" the foot's current footprint    "h" the relaxed standing spot (feet end here)
##   "r" root space, y = 0 on the floor  "c" around the contact point    "b" around the live ball
## Body keys: [time, position, rotation(pitch, yaw, roll)] for "pelvis", [time, rotation] for "chest",
## [time, position(out, up, forward)] for "hand" (working side) and "hand2".


## What the keys are relative to in this frame, everything in root space.
class Frame:
	var side := 1.0  ## +1 when this is the left foot
	var ball := Vector3.ZERO
	var contact := Vector3.ZERO
	var stance := Transform3D.IDENTITY


static func active(keys: Array, t: float) -> bool:
	return not keys.is_empty() and t >= keys[0][0] and t <= keys[-1][0]


static func foot(keys: Array, t: float, f: Frame) -> Transform3D:
	var i := _segment(keys, t)
	var a := _foot_key(keys[i], f)
	var b := _foot_key(keys[i + 1], f)
	var ta: float = keys[i][0]
	var tb: float = keys[i + 1][0]
	if tb - ta > 5.0:  # an endless last key holds the pose
		return a
	var pre := _foot_key(keys[maxi(i - 1, 0)], f).origin
	var post := _foot_key(keys[mini(i + 2, keys.size() - 1)], f).origin
	var tp: float = keys[maxi(i - 1, 0)][0] - ta
	var tn: float = keys[mini(i + 2, keys.size() - 1)][0] - ta
	var k := (t - ta) / (tb - ta)
	var pos := a.origin.cubic_interpolate_in_time(b.origin, pre, post, k, tb - ta, tp if tp < 0.0 else ta - tb, tn if tn > tb - ta else (tb - ta) * 2.0)
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, k))), pos)


## column 1 or 2 of a body track; zero outside its time range.
static func value(keys: Array, t: float, column := 1) -> Vector3:
	if not active(keys, t):
		return Vector3.ZERO
	var i := _segment(keys, t)
	var k := smoothstep(0.0, 1.0, (t - keys[i][0]) / (keys[i + 1][0] - keys[i][0]))
	return (keys[i][column] as Vector3).lerp(keys[i + 1][column], k)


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
		"r":
			return BodyRig.foot_at(pos, rot, &"ankle", f.side)
		"h":
			return Transform3D(BodyRig.foot_basis(Vector3(0, 0.14, 0), f.side), Vector3(f.side * 0.125, BodyRig.ANKLE, 0.0) + pos)
	return Transform3D(f.stance.basis * BodyRig.foot_basis(rot, f.side), f.stance.origin + pos)
