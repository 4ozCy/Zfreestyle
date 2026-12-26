class_name Life
extends SkeletonModifier3D
## What never stands still on a living person: eyes, lids, breath, fingers, and the cloth that trails behind.
## Works on top of the finished pose, so it comes after BodyRig.

const FINGERS := {"Fingers": 1.3, "Fingertips": 1.7, "Thumb": 0.4, "Thumbtip": 0.7}  ## how far each part bends for a fist, radians
const GRIPS := {&"cheer": 0.9, &"hands_hips": 0.25, &"talk": 0.3}  ## of the captured scenes
const SHUT := 0.52  ## radians the lids turn to close
const BLINK := 0.17  ## seconds
const TRAIL := 0.045  ## metres loose cloth gets behind at most

var effort := 0.0  ## 0 rested, 1 out of breath

var _b := {}
var _wink := 0.0  ## time left of this blink
var _next_wink := randf_range(0.5, 4.0)
var _glance := Vector3.ZERO  ## where the eyes wander with nothing to look at: yaw, pitch
var _next_glance := 0.0
var _eyes := Vector3.ZERO
var _breath := randf() * TAU
var _grip := Spring.new()
var _cloth := Spring.new()

@onready var avatar: Avatar = owner


func _ready() -> void:
	var sk := get_skeleton()
	for i in sk.get_bone_count():
		_b[sk.get_bone_name(i)] = i
	_grip.value.x = 0.4


func _process_modification_with_delta(delta: float) -> void:
	if not avatar.is_node_ready():
		return
	delta = clampf(delta, 0.0001, 0.1)
	var sk := get_skeleton()
	var speed := avatar.motion.speed
	effort = move_toward(effort, clampf(speed / 6.0, 0.0, 1.0), delta * (0.10 if speed > 3.0 else 0.05))
	_breathe(sk, delta)
	_face(sk, delta)
	_hold(sk, delta)
	if avatar.outfit():
		_hang(sk, delta)
	_touch_down(sk)


func _turn(sk: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
	sk.set_bone_pose_rotation(_b[bone], sk.get_bone_pose_rotation(_b[bone]) * Quaternion(axis, angle))


func _breathe(sk: Skeleton3D, delta: float) -> void:
	_breath = fmod(_breath + delta * TAU * lerpf(0.24, 0.75, effort), TAU)
	var air := sin(_breath) * lerpf(0.008, 0.030, effort)
	_turn(sk, "UpperChest", Vector3.RIGHT, -air)
	_turn(sk, "Neck", Vector3.RIGHT, air)
	for i in 2:
		_turn(sk, ["Left", "Right"][i] + "Shoulder", Vector3.BACK, BodyRig.SIDE[i] * air * 1.4)


func _face(sk: Skeleton3D, delta: float) -> void:
	_next_glance -= delta
	if _next_glance < 0.0:  # eyes jump, they do not glide
		_next_glance = randf_range(0.5, 2.6)
		_glance = Vector3(randf_range(-0.22, 0.22), randf_range(-0.05, 0.12), 0)
	var want := _glance
	var pose := avatar.rig.pose
	if avatar.rig.active and pose.look > 0.2:
		var head := sk.global_transform * sk.get_bone_global_pose(_b.Head)
		var to := head.affine_inverse() * pose.look_at - Vector3(0, 0.1, 0.07)
		want = Vector3(clampf(atan2(to.x, to.z), -0.55, 0.55), clampf(atan2(-to.y, Vector2(to.x, to.z).length()), -0.35, 0.5), 0) + _glance * 0.15
	_eyes = _eyes.lerp(want, 1.0 - exp(-45.0 * delta))
	var turn := Quaternion(Vector3.UP, _eyes.x) * Quaternion(Vector3.RIGHT, _eyes.y)
	sk.set_bone_pose_rotation(_b.LeftEye, turn)
	sk.set_bone_pose_rotation(_b.RightEye, turn)
	_next_wink -= delta
	if _next_wink < 0.0:
		_next_wink = randf_range(1.6, 5.5)
		_wink = BLINK
	_wink = maxf(_wink - delta, 0.0)
	var shut := 1.0 - absf(_wink / BLINK * 2.0 - 1.2) if _wink > 0.0 else 0.0
	sk.set_bone_pose_rotation(_b.Lids, Quaternion(Vector3.RIGHT, maxf(clampf(shut * 1.3, 0.0, 1.0) * SHUT, _eyes.y * 0.55)))  # the lids go down with the look
	var mouth := effort * (0.04 + 0.02 * sin(_breath))
	if avatar.motion.clip == &"talk":
		mouth = 0.035 + 0.035 * sin(_breath * 9.0) * sin(_breath * 5.0 + 1.0)
	elif avatar.motion.clip == &"cheer":
		mouth = 0.08
	sk.set_bone_pose_rotation(_b.Jaw, Quaternion(Vector3.RIGHT, mouth))


func _hold(sk: Skeleton3D, delta: float) -> void:
	var want: float = GRIPS.get(avatar.motion.clip, lerpf(0.38, 0.75, clampf(avatar.motion.speed / 6.0, 0.0, 1.0)))
	if not avatar.rig.grounded:
		want = 0.12  # hands open in the air, for balance
	elif avatar.rig.pose.arms > 0.5:
		want = 0.28
	var grip := _grip.step(Vector3(want, 0, 0), 1.6, 0.8, delta).x
	for i in 2:
		for part: String in FINGERS:
			sk.set_bone_pose_rotation(_b[["Left", "Right"][i] + part], sk.get_bone_rest(_b[["Left", "Right"][i] + part]).basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, -BodyRig.SIDE[i] * FINGERS[part] * grip))


## Loose cloth follows the chest like a weight on a spring.
func _hang(sk: Skeleton3D, delta: float) -> void:
	var root := sk.get_global_transform_interpolated()
	var chest := root * sk.get_bone_global_pose(_b.Chest).origin
	if _cloth.value.distance_to(chest) > 1.5:  # put somewhere else
		_cloth.value = chest
		_cloth.speed = Vector3.ZERO
	var behind := _cloth.step(chest, 5.5, 0.32, delta) - chest
	avatar.outfit().set_instance_shader_parameter(&"swing", (root.basis.inverse() * behind * 0.55).limit_length(TRAIL))


## The dark under the feet.
func _touch_down(sk: Skeleton3D) -> void:
	var root := sk.get_global_transform_interpolated()
	var l := root * sk.get_bone_global_pose(_b.LeftFoot) * Vector3(0, 0, 0.06)
	var r := root * sk.get_bone_global_pose(_b.RightFoot) * Vector3(0, 0, 0.06)
	avatar.contact.set_instance_shader_parameter(&"feet", Vector4(l.x, l.z, r.x, r.z))
	avatar.contact.set_instance_shader_parameter(&"near", Vector3(_close(l), _close(r), avatar.floor_y))


func _close(foot: Vector3) -> float:
	return smoothstep(0.45, 0.10, foot.y - avatar.floor_y)
