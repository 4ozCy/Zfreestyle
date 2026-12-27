class_name BodyRig
extends SkeletonModifier3D
## Procedural layer over the AnimationTree: pelvis, torso, arms, head look, planted feet and leg IK.
##
## Everything is expressed in "root space": the avatar's floor-level frame, +Z forward, +X left.
## Index 0 is the left limb, 1 the right one; SIDE mirrors authored poses.

const SIDE: Array[float] = [1.0, -1.0]
const THIGH := 0.43
const SHIN := 0.415
const UPPER_ARM := 0.28
const FOREARM := 0.255
const ANKLE := 0.085
const LEG := (THIGH + SHIN) * 0.985  ## a standing leg is never locked straight
const SLACK := 0.26  ## metres the clip may get ahead of a pinned foot before it takes another step
const TOUCH := 0.145  ## ball radius and half a shoe, minus a little squeeze
const FASTEST := 18.0  ## metres per second a foot can do, about a hard kick
const KNEE_TOP := 0.13  ## metres a knee gets above the hip, a little more on the way up
const FALL := 3.2  ## per second: a body with its weight a metre up tips over this fast, sqrt(g / height)
const PUSH := Vector2(11.0, 26.0)  ## metres per second², the most the legs do to the weight of the body: along the floor, up
const LATE := 0.22  ## metres they are off before the legs push as hard as it takes
const PULL := 9.0  ## how soon it is back where the pose wants it, per second
const ROLL := 0.56  ## sine of how far an ankle tips to a side
const TOE_UP := 0.52  ## sine of how far the toes come up to the shin
const TOE_DOWN := 0.86  ## and of how far they stretch away from it
const SWING := 26.0  ## radians per second, the fastest an arm turns
const SOFT := 0.03  ## the last centimetres of reach are eased, a knee that snaps straight looks broken
## Points on the shoe relative to the ankle, for the left foot (x mirrors for the right).
const PATCH := {
	&"ankle": Vector3(0, -ANKLE, 0), &"instep": Vector3(0, -0.010, 0.105), &"sole": Vector3(0, -ANKLE, 0.115), &"toe": Vector3(0, -0.050, 0.200),
	&"inside": Vector3(-0.046, -0.040, 0.075), &"outside": Vector3(0.047, -0.045, 0.090), &"heel": Vector3(0, -0.040, -0.078),
}

## Centre of a ball resting on a body part: bone and offset in the rest pose. "thigh" is mirrored per leg.
const REST_SPOT := {
	&"chest": [&"UpperChest", Vector3(0, 0.09, 0.225)], &"head": [&"Head", Vector3(0, 0.286, 0.113)],
	&"neck": [&"UpperChest", Vector3(0, 0.19, -0.21)], &"thigh": [&"UpperLeg", Vector3(0, -0.28, 0.195)],
}


## Everything the rig needs for one frame. Weights blend from the animation clips (0) to the values here (1).
class Pose:
	var body := 0.0  ## pelvis and torso weight
	var pelvis := Vector3.ZERO  ## offset from the standing pelvis
	var pelvis_rot := Vector3.ZERO  ## pitch forward, yaw left, roll right, radians
	var chest_rot := Vector3.ZERO
	var arms := 0.0
	var hands: Array[Vector3] = [Vector3(0.36, -0.36, 0.08), Vector3(0.36, -0.36, 0.08)]  ## out, up, forward from the shoulder
	var elbow := Vector3(0.35, -0.55, -0.75)  ## which way the elbows point: out, up, forward
	var look := 0.0
	var look_at := Vector3.ZERO  ## world position
	var home: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]  ## metres each foot likes to stand off its usual place: out, forward
	var light := false  ## on light feet: a small step for every few centimetres
	var stance := 0.0  ## 1 = procedurally planted feet instead of the clip's feet
	var foot_weight: Array[float] = [0.0, 0.0]  ## 1 = foot_xf drives the leg
	var foot_xf: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]  ## ankle in root space, identity basis = flat
	var knee_out: Array[float] = [0.0, 0.0]
	var heel: Array[float] = [0.0, 0.0]  ## 1 = the planted foot stands on its toes
	var sway := Vector3.ZERO  ## added to the pelvis on top of everything, clips included
	var sway_rot := Vector3.ZERO
	var sway_chest := Vector3.ZERO
	var lean := 1.0  ## 1 = the body leans the way physics asks for, 0 = the pose already does


var pose := Pose.new()
var gesture := Pose.new()  ## arms only, on top of everything
var ground: Array[float] = [0.0, 0.0]  ## floor height under each foot relative to the root, fed by the avatar
var grounded := true
var contact: Array[bool] = [true, true]  ## the clip has this foot on the floor
var spread := 0.0  ## metres each foot stands further out than usual
var velocity := Vector3.ZERO  ## world velocity of the root, used to lead steps
var recorded := Vector3.ZERO  ## acceleration of the person in the recording, in root space
var carry := {}  ## body part -> centre of a ball resting on it, root space, last frame
var carry_side := 0  ## whose thigh "thigh" means
var ball := Vector3.DOWN * 9.0  ## centre of the ball in root space; feet do not pass through it
var carried := Vector3.INF  ## where the feet have carried the weight lately, in the world: the longer ago, the less it counts
var foot_world: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## ankle positions of the last frame
var foot_out: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]  ## the same in root space, with rotation

var _b := {}
var _rest := {}
var _plant: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _plant_yaw: Array[float] = [0.0, 0.0]
var _step_t: Array[float] = [1.0, 1.0]
var _step_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _step_yaw: Array[float] = [0.0, 0.0]
var _lock: Array[Vector3] = [Vector3.INF, Vector3.INF]  ## where the ball of a standing foot is held, in the world
var _lock_yaw: Array[float] = [0.0, 0.0]
var _lost: Array[bool] = [false, false]  ## the body went too far from this foot: it steps after it before it stands again
var _drop := 0.0
var _motion := Spring.new()  ## follows the velocity; its speed is the acceleration without the noise
var _lean := Spring.new()
var _clear: Array[float] = [0.0, 0.0]  ## metres a foot on its way is held above the floor
var _hips := Vector3.INF  ## in the world
var _hips_speed := Vector3.ZERO
var _wish := Vector3.INF  ## where the pose wanted them
var _wish_speed := Vector3.ZERO
var _joints: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  ## left hip and knee, right hip and knee
var _apart: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## how far each foot goes around the other leg
var _bent: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## what each ankle takes off its pose, axis times angle
var _round: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## how far each hand goes around a leg or the trunk
var _swung: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]  ## upper and lower arm, left and right, seen from the chest
var _last_run := -9  ## the frame this ran in last
var _give := 0.0  ## pelvis lowered for a wide stance
var _gaze := Spring.new()  ## x = yaw, y = pitch of the head
var _jump: Array[bool] = [false, false]  ## the target of this foot changes abruptly in the next frame
var _jumped: Array[bool] = [false, false]  ## it did in the last one
var _target: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _slip: Array[Spring] = [Spring.new(), Spring.new()]  ## what is left of the previous motion after such a change
var _twist: Array[Spring] = [Spring.new(), Spring.new()]
var _recorded: Array[float] = [1.0, 1.0]  ## how much of each leg is the captured one: its own hinge then says where the knee points, also upside down
var _knee: Array[float] = [0.0, 0.0]  ## eased knee_out
var _open: Array[float] = [0.0, 0.0]  ## radians each knee is turned out to stay below the chest
var _foot_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _foot_spin: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _ready() -> void:
	var sk := get_skeleton()
	for i in sk.get_bone_count():
		_b[StringName(sk.get_bone_name(i))] = i
		_rest[StringName(sk.get_bone_name(i))] = sk.get_bone_global_rest(i)


## Euler convention shared by all authored poses. s mirrors left/right.
static func lean(r: Vector3, s := 1.0) -> Basis:
	return Basis(Vector3.UP, r.y * s) * Basis(Vector3.RIGHT, r.x) * Basis(Vector3.BACK, -r.z * s)


## Foot frame from (toes up, toes out, sole turned in) in radians.
static func foot_basis(r: Vector3, s: float) -> Basis:
	return Basis(Vector3.UP, r.y * s) * Basis(Vector3.RIGHT, -r.x) * Basis(Vector3.BACK, -r.z * s)


## Ankle transform that puts a point of the shoe at `point`.
static func foot_at(point: Vector3, rot: Vector3, patch: StringName, s: float) -> Transform3D:
	var b := foot_basis(rot, s)
	return Transform3D(b, point - b * (PATCH[patch] * Vector3(s, 1, 1)))


## Where a foot currently stands, as an ankle transform in root space.
func stance_foot(i: int, root: Transform3D) -> Transform3D:
	var inv := root.affine_inverse()
	var t := _step_t[i]
	var k := smoothstep(0.0, 1.0, t)
	var p := _step_from[i].lerp(_plant[i], k)
	var yaw := lerp_angle(_step_yaw[i], _plant_yaw[i], k)
	var local := inv * p
	local.y = ground[i] + ANKLE + sin(clampf(t, 0, 1) * PI) * clampf(_step_from[i].distance_to(_plant[i]) * 0.35, 0.02, 0.09)
	var pitch := sin(clampf(t, 0, 1) * PI) * 0.35
	var facing := Basis(Vector3.UP, yaw - root.basis.get_euler().y)
	if pose.heel[i] > 0.0:  # roll over the ball of the foot
		var up := pose.heel[i] * 0.55
		var ahead: float = PATCH[&"sole"].z
		local += Vector3.UP * (sin(up) * ahead - (1.0 - cos(up)) * ANKLE) + facing.z * ((1.0 - cos(up)) * ahead + sin(up) * ANKLE)
		pitch += up
	return Transform3D(facing * Basis(Vector3.RIGHT, pitch), local)


## Tells the rig that this foot gets a new target: the old motion then fades out instead of being cut off.
func release_foot(i: int) -> void:
	_jump[i] = true
	_lock[i] = Vector3.INF


## Middle of both soles and how fast they and the body move, in root space, as MotionLibrary.moments has them after the path.
func legs() -> PackedFloat32Array:
	var go := get_skeleton().global_basis.inverse() * velocity
	var out: PackedFloat32Array = []
	for f in foot_out:
		var at := f * Vector3(0, -ANKLE, 0.07)
		out.append_array([at.x, at.y, at.z])
	for v in _foot_speed + [Vector3.ZERO]:
		out.append_array([v.x + go.x, v.z + go.z, v.y])
	return out


func _carry_over(i: int, f: Transform3D, root: Transform3D, delta: float) -> Transform3D:
	var target := f
	if _jump[i]:  # one frame straight on, then it is known how fast the new target moves
		_slip[i].value = foot_out[i].origin + _foot_speed[i] * delta - f.origin
		_twist[i].value = turn_between(f.basis, foot_out[i].basis)
	else:
		if _jumped[i]:
			_slip[i].speed = _foot_speed[i] - (f.origin - _target[i].origin) / delta
			_twist[i].speed = _foot_spin[i] - turn_between(_target[i].basis, f.basis) / delta
		_slip[i].step(Vector3.ZERO, 6.0, 1.0, delta)
		_twist[i].step(Vector3.ZERO, 6.0, 1.0, delta)
	_jumped[i] = _jump[i]
	_jump[i] = false
	_target[i] = target
	f.origin += _slip[i].value
	var left := _twist[i].value
	if left.length() > 0.001:
		f.basis = Basis(left.normalized(), left.length()) * f.basis
	f.origin = _beside_ball(f, ground[i]) + _apart[i]
	var travel := (root * f.origin - foot_world[i]).slide(Vector3.UP).length() / delta  # what moves along the floor is off it
	_clear[i] = lerpf(_clear[i], smoothstep(0.4, 1.8, travel) * 0.045 if _lock[i] == Vector3.INF else 0.0, 1.0 - exp(-25.0 * delta))
	var low := minf((f * Vector3(0, -ANKLE, 0.115)).y, (f * Vector3(0, -ANKLE, -0.05)).y)
	f.origin.y += maxf(ground[i] + _clear[i] - low, 0.0)
	f.origin = foot_out[i].origin.move_toward(f.origin, FASTEST * delta)
	_foot_speed[i] = ((f.origin - foot_out[i].origin) / delta).limit_length(9.0)
	_foot_spin[i] = (turn_between(foot_out[i].basis, f.basis) / delta).limit_length(20.0)
	foot_out[i] = f
	return f


## The ankle position moved the shortest way that takes the shoe out of the ball, along the floor when it stands there.
func _beside_ball(f: Transform3D, floor_y: float) -> Vector3:
	var heel := f * Vector3(0, -0.045, -0.055)
	var toe := f * Vector3(0, -0.052, 0.165)
	var gap := Geometry3D.get_closest_point_to_segment(ball, heel, toe) - ball
	if gap.length() >= TOUCH or gap.length() < 0.001:
		return f.origin
	var out := f.origin + gap.normalized() * (TOUCH - gap.length())
	if out.y < ANKLE + floor_y and f.origin.y < out.y + 0.1:
		var flat := gap.slide(Vector3.UP)
		out = f.origin + flat.normalized() * maxf(sqrt(maxf(TOUCH * TOUCH - gap.y * gap.y, 0.0)) - flat.length(), 0.0)
	return out


## Rotation from a to b as axis times angle.
static func turn_between(a: Basis, b: Basis) -> Vector3:
	var q := b.get_rotation_quaternion() * a.get_rotation_quaternion().inverse()
	q = -q if q.w < 0.0 else q
	return q.get_axis() * q.get_angle() if q.get_angle() > 0.0001 else Vector3.ZERO


func _process_modification_with_delta(delta: float) -> void:
	delta = maxf(delta, 0.0001)  # zero when the skeleton is updated twice in one frame, and speeds are divided by it
	var sk := get_skeleton()
	var root := sk.get_global_transform_interpolated().orthonormalized()
	var p := pose
	var feet_anim: Array[Transform3D] = []
	for n: StringName in [&"LeftFoot", &"RightFoot"]:
		var g := sk.get_bone_global_pose(_b[n])
		feet_anim.append(Transform3D(g.basis * (_rest[n] as Transform3D).basis.inverse(), g.origin))
	if Engine.get_process_frames() - _last_run > 4:  # switched on again: nothing is left of what was
		_wish = Vector3.INF
		for i in 2:
			foot_out[i] = feet_anim[i]
			foot_world[i] = root * feet_anim[i].origin
			_lock[i] = Vector3.INF
			_foot_speed[i] = Vector3.ZERO
			_jump[i] = false
			_jumped[i] = false
			for s: Spring in [_slip[i], _twist[i]]:
				s.value = Vector3.ZERO
				s.speed = Vector3.ZERO
	_last_run = Engine.get_process_frames()
	_update_steps(delta, root)

	# feet: clip -> planted stance -> authored target
	var feet: Array[Transform3D] = []
	var need := 0.0
	for i in 2:
		var f := _locked(i, feet_anim[i], root)
		f.origin.x += SIDE[i] * spread
		f.origin.y += ground[i] if grounded else 0.0
		if p.stance > 0.0:
			f = f.interpolate_with(stance_foot(i, root), p.stance)
		if p.foot_weight[i] > 0.0:
			f = f.interpolate_with(p.foot_xf[i], p.foot_weight[i])
		else:
			need = minf(need, ground[i])
		feet.append(_carry_over(i, f, root, delta))
	_drop = lerpf(_drop, need if grounded else 0.0, 1.0 - exp(-14.0 * delta))

	# pelvis and torso
	var hips := sk.get_bone_global_pose(_b[&"Hips"])
	var hips_rest := _rest[&"Hips"] as Transform3D
	var target := Transform3D(lean(p.pelvis_rot) * hips_rest.basis, hips_rest.origin + p.pelvis)
	hips = hips.interpolate_with(target, p.body)
	var tilt := _tilt(root, delta)
	hips.origin += p.sway + Vector3.UP * _drop + tilt * 0.45
	hips.basis = lean(Vector3(tilt.z, 0, -tilt.x) * 0.55) * hips.basis
	hips.origin = root.affine_inverse() * _heavy(root * hips.origin, delta)
	hips.basis = lean(p.sway_rot) * hips.basis
	_give = lerpf(_give, minf(_overreach(hips, feet), 0.16) if grounded else 0.0, 1.0 - exp(-12.0 * delta))
	hips.origin.y -= _give
	sk.set_bone_global_pose(_b[&"Hips"], hips)
	if p.body < 1.0 and p.sway_chest != Vector3.ZERO:
		var part := lean(p.sway_chest * (1.0 - p.body) / 3.0)
		for n: StringName in [&"Spine", &"Chest", &"UpperChest"]:
			var g := sk.get_bone_global_pose(_b[n])
			g.basis = part * g.basis
			sk.set_bone_global_pose(_b[n], g)
	if p.body > 0.0:
		var third := lean((p.chest_rot + p.sway_chest) / 3.0)
		var pelvis_basis := hips.basis * hips_rest.basis.inverse()
		var b := pelvis_basis
		for n: StringName in [&"Spine", &"Chest", &"UpperChest"]:
			b = b * third
			var g := sk.get_bone_global_pose(_b[n])
			g.basis = Basis(g.basis.get_rotation_quaternion().slerp((b * (_rest[n] as Transform3D).basis).get_rotation_quaternion(), p.body))
			sk.set_bone_global_pose(_b[n], g)
	for q: Pose in [p, gesture]:
		if q.arms > 0.0:
			_arm(sk, 0, &"LeftShoulder", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand", q)
			_arm(sk, 1, &"RightShoulder", &"RightUpperArm", &"RightLowerArm", &"RightHand", q)
	if p.look > 0.0:
		_look(sk, root, p, delta)
	for i in 2:
		_recorded[i] = move_toward(_recorded[i], (1.0 - p.stance) * (1.0 - p.foot_weight[i]), delta / 0.15)
		_knee[i] = lerpf(_knee[i], p.knee_out[i] * p.foot_weight[i], 1.0 - exp(-18.0 * delta))
	feet[0] = _leg(sk, 0, &"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot", feet[0], delta)
	feet[1] = _leg(sk, 1, &"RightUpperLeg", &"RightLowerLeg", &"RightFoot", feet[1], delta)
	_legs_apart(feet, delta)
	_free_hand(sk, 0, &"LeftUpperArm", &"LeftLowerArm", &"LeftHand", delta)
	_free_hand(sk, 1, &"RightUpperArm", &"RightLowerArm", &"RightHand", delta)
	for i in 2:
		foot_world[i] = root * feet[i].origin
	var under := root * support(feet[0].origin, feet[1].origin)
	carried = under if carried.distance_squared_to(under) > 1.0 else carried.lerp(under, 1.0 - exp(-FALL * delta))
	if p.stance > 0.0:
		for part: StringName in REST_SPOT:
			var bone: StringName = REST_SPOT[part][0]
			if part == &"thigh":
				bone = &"LeftUpperLeg" if carry_side == 0 else &"RightUpperLeg"
			var g := sk.get_bone_global_pose(_b[bone])
			carry[part] = g.origin + g.basis * (_rest[bone] as Transform3D).basis.inverse() * (REST_SPOT[part][1] as Vector3)


## How much further the weight has to be over than the pose has it, along the floor in root space: ahead of the feet to speed up,
## behind them to brake, inwards in a curve. A recording brings its own lean, only what is missing comes on top.
func _tilt(root: Transform3D, delta: float) -> Vector3:
	_motion.step(velocity.slide(Vector3.UP), 2.6, 1.0, delta)
	var miss := Vector3.ZERO
	if grounded:
		miss = ((root.basis.inverse() * _motion.speed - recorded * (1.0 - pose.body)) / (FALL * FALL)).limit_length(0.42) * pose.lean
	return _lean.step(miss, 1.6, 0.9, delta)


## Acceleration of the body in the world, without the noise.
func push() -> Vector3:
	return _motion.speed


## The hips go where the pose wants them, but no faster than legs can push: weight does not jump.
func _heavy(to: Vector3, delta: float) -> Vector3:
	if _wish.distance_squared_to(to) > 0.36:  # put somewhere else, or the first time
		_hips = to
		_hips_speed = Vector3.ZERO
		_wish = to
		_wish_speed = Vector3.ZERO
	var speed := (to - _wish) / delta
	var push := (speed - _wish_speed) / delta + (_wish - _hips) * PULL * PULL + (_wish_speed - _hips_speed) * 2.0 * PULL
	_wish = to
	_wish_speed = speed
	var flat := push.slide(Vector3.UP).limit_length(PUSH.x * (1.0 + 3.0 * smoothstep(LATE * 0.4, LATE, _hips.distance_to(to))))
	_hips_speed += Vector3(flat.x, clampf(push.y, -PUSH.y, PUSH.y), flat.z) * delta
	_hips = to + (_hips + _hips_speed * delta - to).limit_length(LATE * 2.0)
	return _hips


## The point on the floor the weight rests on, for two ankles in root space.
func support(a: Vector3, b: Vector3) -> Vector3:
	var u := 0.02 + smoothstep(ANKLE + 0.12, ANKLE + 0.01, a.y - ground[0])
	var v := 0.02 + smoothstep(ANKLE + 0.12, ANKLE + 0.01, b.y - ground[1])
	return ((a * u + b * v) / (u + v)) * Vector3(1, 0, 1)


## How far the pelvis must come down so that both standing legs keep a bend in the knee.
func _overreach(hips: Transform3D, feet: Array[Transform3D]) -> float:
	var turn := hips.basis * (_rest[&"Hips"] as Transform3D).basis.inverse()
	var out := 0.0
	for i in 2:
		if pose.foot_weight[i] > 0.5 or feet[i].origin.y > ANKLE + 0.06 + ground[i]:
			continue
		var hip := hips.origin + turn * Vector3(SIDE[i] * 0.092, -0.04, 0)
		var flat := (feet[i].origin - hip).slide(Vector3.UP).length()
		out = maxf(out, hip.y - feet[i].origin.y - sqrt(maxf(LEG * LEG - flat * flat, 0.1)))
	return out


# --- planted feet -------------------------------------------------------------
func _update_steps(delta: float, root: Transform3D) -> void:
	if pose.stance <= 0.0:
		return
	var yaw := root.basis.get_euler().y
	var flat := Vector3(velocity.x, 0, velocity.z)
	for i in 2:
		if _step_t[i] < 1.0:
			_step_t[i] = minf(_step_t[i] + delta / 0.19, 1.0)
	for i in 2:
		var o := 1 - i
		var home := _home(i, root)
		var err := (_plant[i] - home).slide(Vector3.UP).length()
		var turn := absf(angle_difference(_plant_yaw[i], yaw + SIDE[i] * 0.14))
		var busy := _step_t[i] < 1.0 or pose.foot_weight[i] > 0.5
		var other_busy := _step_t[o] < 0.75 or pose.foot_weight[o] > 0.5
		if busy:
			continue
		# on one leg only a clear loss of balance forces a hop
		if (err > (0.045 if pose.light else 0.13) or turn > 0.5) and not other_busy or err > 0.24 or turn > 0.9:
			_step_from[i] = _plant[i]
			_step_yaw[i] = _plant_yaw[i]
			_plant[i] = home + flat * 0.17
			_plant_yaw[i] = yaw + SIDE[i] * 0.14
			_step_t[i] = 0.0
			break


func _home(i: int, root: Transform3D) -> Vector3:
	return root * Vector3(SIDE[i] * (0.125 + spread + pose.home[i].x), 0, 0.02 * SIDE[i] + pose.home[i].y)


## A foot that is up comes down where it stands well under the body as it is now.
func aim_foot(i: int, root: Transform3D) -> void:
	_plant[i] = _home(i, root)
	_plant_yaw[i] = root.basis.get_euler().y + SIDE[i] * 0.14
	_step_t[i] = 1.0


## From now on the foot stands below where it is at this moment.
func plant_foot(i: int, root: Transform3D) -> void:
	var world := root * foot_out[i].origin
	var yaw := root.basis.get_euler().y + foot_out[i].basis.get_euler().y
	_plant[i] = world
	_step_from[i] = world
	_plant_yaw[i] = yaw
	_step_yaw[i] = yaw
	_step_t[i] = 1.0


## Pins the ball of a standing foot to the floor: the heel may roll and lift, nothing slides.
func _locked(i: int, f: Transform3D, root: Transform3D) -> Transform3D:
	var at: Vector3 = PATCH[&"sole"]
	var w := root * f
	var ball_at := w * at
	var yaw := atan2(w.basis.z.x, w.basis.z.z)
	var down := contact[i] and grounded and pose.stance < 0.5
	_lost[i] = _lost[i] and down and _slip[i].value.length() > 0.05
	if down and _lock[i] == Vector3.INF and not _lost[i]:
		var here := root * (foot_out[i] * at + _foot_speed[i] * get_process_delta_time())
		var late := (here - ball_at).slide(Vector3.UP)  # still on its way to the clip's foot: it stands where it is, or nearly
		_jump[i] = _jump[i] or late.length() > 0.015
		_lock[i] = ball_at + late.limit_length(SLACK * 0.7)
		_lock_yaw[i] = yaw
	elif _lock[i] != Vector3.INF and (not down or (_lock[i] - ball_at).slide(Vector3.UP).length() > SLACK or absf(angle_difference(yaw, _lock_yaw[i])) > 0.7):
		_lock[i] = Vector3.INF
		_jump[i] = true  # let go softly
		_lost[i] = down
	if _lock[i] == Vector3.INF:
		return f
	w.basis = Basis(Vector3.UP, angle_difference(yaw, _lock_yaw[i])) * w.basis
	w.origin += (_lock[i] - w * at).slide(Vector3.UP)
	return root.affine_inverse() * w


# --- limbs ----------------------------------------------------------------------
## Orients a bone so its length follows `dir`, keeping `face` as its local Z.
static func _bone_basis(dir: Vector3, face: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(face).normalized()
	return Basis(x, y, x.cross(y))


## Joint position between a and c for the two segment lengths, bending toward `pole`.
static func _joint(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := c - a
	var len := clampf(d.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.002)
	var u := d.normalized()
	var along := (l1 * l1 - l2 * l2 + len * len) / (2.0 * len)
	var side := (pole - u * pole.dot(u)).normalized()
	return a + u * along + side * sqrt(maxf(l1 * l1 - along * along, 0.0))


## A thigh does not go far above level: when the foot is that high, the knee turns out instead.
func _below_chest(i: int, knee: Vector3, hip: Vector3, down: Vector3, pelvis: Basis, delta: float) -> Vector3:
	var along := (knee - hip).dot(down)
	var bow := knee - hip - down * along
	var r := bow.length()
	if r < 0.01:
		return knee
	var front := bow / r
	var out := down.cross(front)
	out *= signf(out.dot(pelvis.x) * SIDE[i])
	var turn := 0.0
	if (knee - hip).dot(pelvis.y) > KNEE_TOP:
		var tilt := Vector2(front.dot(pelvis.y), out.dot(pelvis.y))
		var level := (KNEE_TOP - along * down.dot(pelvis.y)) / r
		turn = clampf(tilt.angle() + acos(clampf(level / tilt.length(), -1.0, 1.0)), 0.0, 1.25)
	_open[i] = lerpf(_open[i], turn, 1.0 - exp(-60.0 * delta))
	return hip + down * along + (front * cos(_open[i]) + out * sin(_open[i])) * r


func _leg(sk: Skeleton3D, i: int, up: StringName, low: StringName, foot: StringName, f: Transform3D, delta: float) -> Transform3D:
	var recorded := _recorded[i]
	var thigh := sk.get_bone_global_pose(_b[up])
	var hip := thigh.origin
	var hinge := (thigh.basis * (_rest[up] as Transform3D).basis.inverse()).x
	var reach := f.origin - hip
	var easy := THIGH + SHIN - SOFT
	if reach.length() > easy:
		f.origin = hip + reach.normalized() * (easy + SOFT * (1.0 - exp((easy - reach.length()) / SOFT)))
	# the knee points where hip and foot agree; carried along with the leg, so it never flips however high the foot goes
	var pelvis := sk.get_bone_global_pose(_b[&"Hips"]).basis * (_rest[&"Hips"] as Transform3D).basis.inverse()
	var down := (f.origin - hip).normalized()
	var pole := (Quaternion(-pelvis.y.normalized(), down) * pelvis.z * lerpf(0.6, 0.3, recorded) + down.cross(f.basis.x.lerp(hinge, 0.5 * recorded)) * 0.6).normalized()
	pole = pole.rotated(down, -SIDE[i] * _knee[i])
	var knee := _joint(hip, f.origin, THIGH, SHIN, pole)
	knee = _below_chest(i, knee, hip, down, pelvis, delta).lerp(knee, recorded)
	var bent := _ankle(i, f, (knee - f.origin).normalized(), delta)
	if bent != f:
		f = bent
		knee = _joint(hip, f.origin, THIGH, SHIN, knee - hip)
	_joints[i * 2] = hip
	_joints[i * 2 + 1] = knee
	var a := (knee - hip)
	var c := (f.origin - knee)
	var face := a.normalized() - c.normalized() + pole * 0.05
	sk.set_bone_global_pose(_b[up], Transform3D(_bone_basis(a, face), hip))
	sk.set_bone_global_pose(_b[low], Transform3D(_bone_basis(c, face), knee))
	sk.set_bone_global_pose(_b[foot], Transform3D(f.basis.orthonormalized() * (_rest[foot] as Transform3D).basis, f.origin))
	# toes stay flat on the floor while the heel comes up
	var toes: StringName = &"LeftToes" if i == 0 else &"RightToes"
	var steep := asin(clampf(-f.basis.z.y, -1.0, 1.0))
	var tip := f.origin.y - ground[i] + (f.basis * PATCH[&"sole"]).y
	var bend := clampf(steep, 0.0, 0.8) * smoothstep(0.05, 0.01, tip)
	if bend > 0.0:
		var g := sk.get_bone_global_pose(_b[toes])
		g.basis = Basis(f.basis.x.normalized(), -bend) * g.basis
		sk.set_bone_global_pose(_b[toes], g)
	return f


## The foot turned back to what an ankle can do, around the ball it plays or the toes it stands on.
func _ankle(i: int, f: Transform3D, shin: Vector3, delta: float) -> Transform3D:
	var d := f.basis.inverse() * shin
	var can := Vector3(clampf(d.x, -ROLL, ROLL), 0, clampf(d.z, -TOE_DOWN, TOE_UP))
	can.y = sqrt(maxf(1.0 - can.length_squared(), 0.02))
	var over := turn_between(Basis.IDENTITY, Basis(Quaternion((f.basis * can).normalized(), shin))) if can.x != d.x or can.z != d.z else Vector3.ZERO
	_bent[i] = _bent[i].lerp(over, 1.0 - exp(-18.0 * delta))
	if _bent[i].length() < 0.002:
		return f
	var hold := f.origin
	var touch := Geometry3D.get_closest_point_to_segment(ball, f * Vector3(0, -0.045, -0.055), f * Vector3(0, -0.052, 0.165))
	if touch.distance_to(ball) < TOUCH + 0.05:
		hold = touch
	elif f.origin.y < ground[i] + ANKLE + 0.04:
		hold = f * (PATCH[&"sole"] as Vector3)
	var turn := Basis(_bent[i].normalized(), _bent[i].length())
	return Transform3D(turn * f.basis, hold + turn * (f.origin - hold))


## The way out of the second line for the first, when they are nearer than `room`.
static func _way_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, room: float) -> Vector3:
	var p := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	var gap := p[0] - p[1]
	var len := gap.length()
	return gap * (room / len - 1.0) if len < room and len > 0.001 else Vector3.ZERO


## The foot in the air goes around the leg that stands. It is seen in one frame and done in the next.
func _legs_apart(feet: Array[Transform3D], delta: float) -> void:
	var free := 0 if feet[0].origin.y - ground[0] > feet[1].origin.y - ground[1] else 1
	var a := feet[free]
	var b := feet[1 - free]
	var knee := _joints[free * 2 + 1]
	var other := _joints[(1 - free) * 2 + 1]
	var heel := a * Vector3(0, -0.04, -0.04)
	var toe := a * Vector3(0, -0.04, 0.15)
	var out := _way_out(heel, toe, other, b.origin, 0.09) + _way_out(knee, a.origin, other, b.origin, 0.10)
	out += _way_out(heel, toe, b * Vector3(0, -0.04, -0.04), b * Vector3(0, -0.04, 0.15), 0.085)
	for i in 2:
		_apart[i] = ((_apart[i] + (out * 0.4 if i == free else Vector3.ZERO)) * exp(-5.0 * delta)).limit_length(0.12)


## Hand and forearm pass the thighs and the trunk, not through them, and no arm snaps round.
func _free_hand(sk: Skeleton3D, i: int, up: StringName, low: StringName, hand: StringName, delta: float) -> void:
	var chest := sk.get_bone_global_pose(_b[&"UpperChest"])
	var upper := sk.get_bone_global_pose(_b[up])
	var lower := sk.get_bone_global_pose(_b[low])
	var back := chest.basis.inverse()
	var a := (back * upper.basis).get_rotation_quaternion()
	var b := (back * lower.basis).get_rotation_quaternion()
	var far := maxf(a.angle_to(_swung[i * 2]), b.angle_to(_swung[i * 2 + 1]))
	if far > SWING * delta:
		a = _swung[i * 2].slerp(a, SWING * delta / far)
		b = _swung[i * 2 + 1].slerp(b, SWING * delta / far)
		sk.set_bone_global_pose(_b[up], Transform3D(chest.basis * Basis(a), upper.origin))
		upper = sk.get_bone_global_pose(_b[up])
		sk.set_bone_global_pose(_b[low], Transform3D(chest.basis * Basis(b), sk.get_bone_global_pose(_b[low]).origin))
		lower = sk.get_bone_global_pose(_b[low])
	_swung[i * 2] = a
	_swung[i * 2 + 1] = b
	var palm := sk.get_bone_global_pose(_b[hand])
	var tip := palm.origin + (palm.origin - lower.origin).normalized() * 0.08
	var out := _way_out(palm.origin, tip, _joints[0], _joints[1], 0.11) + _way_out(palm.origin, tip, _joints[2], _joints[3], 0.11)
	out += _way_out(lower.origin.lerp(palm.origin, 0.4), tip, (_joints[0] + _joints[2]) * 0.5, chest.origin, 0.165)
	_round[i] = _round[i].lerp(out, 1.0 - exp(-30.0 * delta))
	if _round[i].length_squared() < 0.000004:
		return
	var goal := palm.origin + _round[i]
	var elbow := _joint(upper.origin, goal, UPPER_ARM, FOREARM, lower.origin - upper.origin)
	var turn := Basis(Quaternion((lower.origin - upper.origin).normalized(), (elbow - upper.origin).normalized()))
	sk.set_bone_global_pose(_b[up], Transform3D(turn * upper.basis, upper.origin))
	turn = Basis(Quaternion((palm.origin - lower.origin).normalized(), (goal - elbow).normalized()))
	sk.set_bone_global_pose(_b[low], Transform3D(turn * lower.basis, elbow))
	sk.set_bone_global_pose(_b[hand], Transform3D(turn * palm.basis, goal))


func _arm(sk: Skeleton3D, i: int, shoulder: StringName, up: StringName, low: StringName, hand: StringName, p: Pose) -> void:
	var chest := sk.get_bone_global_pose(_b[&"UpperChest"]).basis * (_rest[&"UpperChest"] as Transform3D).basis.inverse()
	var g_sh := sk.get_bone_global_pose(_b[shoulder])
	var raised := Basis(chest.z, SIDE[i] * 0.38 * smoothstep(-0.30, 0.25, p.hands[i].y)) * chest * (_rest[shoulder] as Transform3D).basis
	g_sh.basis = Basis(g_sh.basis.get_rotation_quaternion().slerp(raised.get_rotation_quaternion(), p.arms))
	sk.set_bone_global_pose(_b[shoulder], g_sh)
	var g_up := sk.get_bone_global_pose(_b[up])
	var g_low := sk.get_bone_global_pose(_b[low])
	var g_hand := sk.get_bone_global_pose(_b[hand])
	var h := p.hands[i]
	var target := g_up.origin + chest * Vector3(h.x * SIDE[i], h.y, h.z)
	var elbow := _joint(g_up.origin, target, UPPER_ARM, FOREARM, chest * (p.elbow * Vector3(SIDE[i], 1, 1)))
	var a := elbow - g_up.origin
	var c := target - elbow
	var flex := (c.normalized() - a.normalized()) + chest * Vector3(0, 0.02, 0.05)
	var q_up := _bone_basis(a, flex)
	var q_low := _bone_basis(c, flex)
	# the rest pose has the palms down: turn the forearm so palms face the body
	var g := Transform3D(Basis(g_up.basis.get_rotation_quaternion().slerp(q_up.get_rotation_quaternion(), p.arms)), g_up.origin)
	var low_local := g_up.basis.inverse() * g_low.basis
	var hand_local := g_low.basis.inverse() * g_hand.basis
	sk.set_bone_global_pose(_b[up], g)
	var g2 := sk.get_bone_global_pose(_b[low])
	g2.basis = Basis((g.basis * low_local).get_rotation_quaternion().slerp(q_low.get_rotation_quaternion(), p.arms))
	sk.set_bone_global_pose(_b[low], g2)
	var g3 := sk.get_bone_global_pose(_b[hand])
	g3.basis = Basis((g2.basis * hand_local).get_rotation_quaternion().slerp((g2.basis * Basis(Vector3.RIGHT, 0.12)).get_rotation_quaternion(), p.arms))
	sk.set_bone_global_pose(_b[hand], g3)


func _look(sk: Skeleton3D, root: Transform3D, p: Pose, delta: float) -> void:
	var chest := sk.get_bone_global_pose(_b[&"UpperChest"]).basis * (_rest[&"UpperChest"] as Transform3D).basis.inverse()
	var head := sk.get_bone_global_pose(_b[&"Head"])
	var d := chest.inverse() * (root.affine_inverse() * p.look_at - head.origin - Vector3(0, 0.1, 0))
	if d.length() < 0.05:
		return
	var yaw := clampf(atan2(d.x, d.z), -1.15, 1.15) * smoothstep(0.05, 0.3, Vector2(d.x, d.z).length())  # no spinning under a ball overhead
	var pitch := clampf(atan2(-d.y, Vector2(d.x, d.z).length()) * 0.85, -0.8, 0.72)  # the eyes do the rest
	var gaze := _gaze.step(Vector3(yaw, pitch, 0), 2.4, 1.0, delta)
	yaw = gaze.x
	pitch = gaze.y
	for n: StringName in [&"Neck", &"Head"]:
		var k := 0.4 if n == &"Neck" else 1.0
		var g := sk.get_bone_global_pose(_b[n])
		var want := chest * Basis(Vector3.UP, yaw * k) * Basis(Vector3.RIGHT, pitch * k) * (_rest[n] as Transform3D).basis
		g.basis = Basis(g.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), p.look))
		sk.set_bone_global_pose(_b[n], g)
