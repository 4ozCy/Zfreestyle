class_name Avatar
extends Node3D
## The visible freestyler: drives the AnimationTree from motion data and feeds the procedural rig.

signal footstep(foot: int)

## Metres covered by one full stride of each gait clip.
const STRIDE := {1.23: 1.38, 3.06: 2.37, 4.02: 2.78, 4.90: 2.98}

@onready var tree: AnimationTree = $AnimationTree
@onready var model: Node3D = $Freestyler
@onready var rig: BodyRig = $Freestyler/Freestyler/Skeleton3D/BodyRig

var phase := 0.0  ## stride cycle, 0 = left foot leading, 0.5 = right foot leading
var cadence := 0.0  ## strides per second
var _airborne := false
var _moving := 0.0
var _strafe := 0.0


func _ready() -> void:
	model.get_node("AnimationPlayer").active = false
	tree.active = true
	tree["parameters/state/transition_request"] = "ground"  # starts without a state otherwise
	for n in ["idle", "walk", "jog", "run", "sprint", "back", "side_left", "side_right", "hands_hips", "talk", "listen", "cheer", "sit"]:
		tree.get_node(tree.anim_player).get_animation(n).loop_mode = Animation.LOOP_LINEAR


func wear(look: Dictionary) -> void:
	Wardrobe.apply(model, look)


## local_velocity: x = left, z = forward, metres per second. strafing keeps the body facing its heading.
func set_motion(local_velocity: Vector3, strafing: bool, on_floor: bool, delta: float) -> void:
	var v := Vector2(local_velocity.x, local_velocity.z)
	var speed := v.length()
	if speed > 0.8 and gesturing():
		stop_gesture()
	_moving = move_toward(_moving, clampf(speed / 0.7, 0.0, 1.0), delta * 7.0)
	_strafe = move_toward(_strafe, 1.0 if strafing else 0.0, delta * 6.0)
	var stride := _stride(speed)
	if _strafe > 0.01 and speed > 0.05:
		var d := v / speed
		var s := absf(d.x) * 0.62 + maxf(-d.y, 0.0) * 0.86 + maxf(d.y, 0.0) * 1.38
		stride = lerpf(stride, s, _strafe)
		tree["parameters/strafe/blend_position"] = d.normalized()
	cadence = speed / stride if speed > 0.05 else 0.0
	tree["parameters/move/blend_position"] = clampf(speed, 1.23, 4.9)
	tree["parameters/style/blend_amount"] = _strafe
	tree["parameters/cadence/scale"] = cadence
	tree["parameters/moving/blend_amount"] = _moving
	var before := phase
	phase = fposmod(phase + cadence * delta, 1.0)
	if on_floor and _moving > 0.4:
		if before < 0.12 and phase >= 0.12:
			footstep.emit(0)
		elif before < 0.62 and phase >= 0.62:
			footstep.emit(1)
	rig.grounded = on_floor
	if on_floor == _airborne:
		_airborne = not on_floor
		tree["parameters/state/transition_request"] = "air" if _airborne else "ground"


func _stride(speed: float) -> float:
	var keys := STRIDE.keys()
	if speed <= keys[0]:
		return STRIDE[keys[0]] * lerpf(0.55, 1.0, speed / keys[0])
	for i in range(1, keys.size()):
		if speed <= keys[i]:
			return remap(speed, keys[i - 1], keys[i], STRIDE[keys[i - 1]], STRIDE[keys[i]])
	return STRIDE[keys[-1]] * speed / keys[-1]


func land(strength: float) -> void:
	if strength > 0.2:
		tree["parameters/land/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


## Plays a full-body clip once (or until stop_gesture for loops) over the current motion.
func gesture(clip: StringName) -> void:
	(tree.tree_root as AnimationNodeBlendTree).get_node(&"gesture_clip").animation = clip
	tree["parameters/gesture/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


func stop_gesture() -> void:
	tree["parameters/gesture/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT


func gesturing() -> bool:
	return tree["parameters/gesture/active"]
