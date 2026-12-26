class_name Avatar
extends Node3D
## The visible freestyler: captured motion on the skeleton, handed on to the procedural rig.

signal footstep(foot: int)
signal posed  ## the captured pose of this frame is on the skeleton, the rig comes after it

const FINGERS := {"Fingers": 1.3, "Fingertips": 1.7, "Thumb": 0.4, "Thumbtip": 0.7}  ## how far each part bends for a fist, radians
const LOOPS: Array[StringName] = [&"hands_hips", &"talk", &"listen", &"cheer", &"sit"]

@onready var model: Node3D = $Freestyler
@onready var rig: BodyRig = $Freestyler/Freestyler/Skeleton3D/BodyRig

var motion := MotionPlayer.new()
var _bones: PackedInt32Array = []
var _on_floor := true
var _stood: Array[bool] = [true, true]
var _since_step := 0.0
var _outfit: MeshInstance3D  ## the one mesh of a dressed person


func _ready() -> void:
	var sk := rig.get_skeleton()
	for name in MotionPlayer.LIBRARY.bones:
		_bones.append(sk.find_bone(name))
	curl(0.4)


## Closes the hands: 0 flat, 1 a fist.
func curl(amount: float) -> void:
	var sk := rig.get_skeleton()
	for i in 2:
		for part: String in FINGERS:
			var bone := sk.find_bone(["Left", "Right"][i] + part)
			sk.set_bone_pose_rotation(bone, sk.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, -BodyRig.SIDE[i] * FINGERS[part] * amount))


func wear(look: Dictionary) -> void:
	Wardrobe.apply(model, look)
	_outfit = rig.get_skeleton().get_node("Outfit")


func outfit() -> MeshInstance3D:
	return _outfit


## Where the flat shadow falls.
func stand_on(point: Vector3, normal := Vector3.UP) -> void:
	if _outfit:
		_outfit.set_instance_shader_parameter(&"ground", Vector4(normal.x, normal.y, normal.z, normal.dot(point)))


## What the body does: its own velocity (x = left, z = forward), and where it will be and face at MotionLibrary.horizon.
## Without a path it goes on as it is.
func set_motion(velocity: Vector3, on_floor: bool, guarding := false, path := PackedFloat32Array()) -> void:
	motion.speed = Vector2(velocity.x, velocity.z).length()
	motion.kind = MotionLibrary.TAKES[&"guard" if guarding else &"any"]
	_on_floor = on_floor
	if motion.speed > 0.8 and gesturing():
		stop_gesture()
	if path.is_empty():
		for i in 3:
			var t: float = MotionPlayer.LIBRARY.horizon[i]
			motion.want[i * 2] = velocity.x * t
			motion.want[i * 2 + 1] = velocity.z * t
			motion.want[6 + i * 2] = 0.0
			motion.want[7 + i * 2] = 1.0
	else:
		motion.want = path.duplicate()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	motion.advance(delta)
	var sk := rig.get_skeleton()
	for i in _bones.size():
		sk.set_bone_pose_rotation(_bones[i], motion.bone_turn(i))
	sk.set_bone_pose_position(_bones[0], motion.hips)
	rig.grounded = _on_floor
	_since_step += delta
	for foot in 2:
		rig.contact[foot] = motion.contact[foot]
		if motion.contact[foot] and not _stood[foot] and _on_floor and motion.speed > 0.5 and _since_step > 0.16:
			_since_step = 0.0
			footstep.emit(foot)
		_stood[foot] = motion.contact[foot]
	posed.emit()


## Plays a captured scene once, or over and over until stop_gesture, instead of the movement.
func gesture(clip: StringName) -> void:
	motion.gesture(clip, clip in LOOPS)


func stop_gesture() -> void:
	motion.stop_gesture()


func gesturing() -> bool:
	return motion.clip != &""
