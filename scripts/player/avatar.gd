class_name Avatar
extends Node3D
## The visible freestyler: captured motion on the skeleton, handed on to the procedural rig.

signal footstep(foot: int)
signal posed  ## the captured pose of this frame is on the skeleton, the rig comes after it

const LOOPS: Array[StringName] = [&"hands_hips", &"talk", &"listen", &"cheer", &"sit", &"toprock", &"cossack", &"trophy", &"balance"]

@onready var model: Node3D = $Freestyler
@onready var rig: BodyRig = $Freestyler/Freestyler/Skeleton3D/BodyRig
@onready var life: Life = $Freestyler/Freestyler/Skeleton3D/Life
@onready var contact: MeshInstance3D = $Contact
@onready var hair: SpringBoneSimulator3D = $Freestyler/Freestyler/Skeleton3D/Hair

var led := false  ## a trick moves the whole body: a fidget or a celebration that runs out must not stop it
var motion := MotionPlayer.new()
var joy := &"cheer"  ## how this one celebrates
var floor_y := 0.0
var _bones: PackedInt32Array = []
var _on_floor := true
var _stood: Array[bool] = [true, true]
var _since_step := 0.0
var _arms := &""  ## the gesture the arms are placed for
var _raised := 0.0
var _held := 0.0  ## seconds they have been up
var _trophy: Trophy
var _outfit: MeshInstance3D  ## the one mesh of a dressed person


func _ready() -> void:
	var sk := rig.get_skeleton()
	for name in MotionPlayer.LIBRARY.bones:
		_bones.append(sk.find_bone(name))


## A search still on its way when the game closes takes the engine down with it.
func _exit_tree() -> void:
	motion.finish_search()


func wear(look: Dictionary) -> void:
	Wardrobe.apply(model, look)
	joy = look.get("celebration", &"cheer")
	_outfit = rig.get_skeleton().get_node("Outfit")
	hair.active = look.get("hair") == &"Ponytail"


func outfit() -> MeshInstance3D:
	return _outfit


## Where the flat shadow falls.
func stand_on(point: Vector3, normal := Vector3.UP) -> void:
	floor_y = point.y
	if _outfit:
		_outfit.set_instance_shader_parameter(&"ground", Vector4(normal.x, normal.y, normal.z, normal.dot(point)))


## What the body does: its own velocity (x = left, z = forward), and where it will be and face at MotionLibrary.horizon.
## Without a path it goes on as it is.
func set_motion(velocity: Vector3, on_floor: bool, guarding := false, path := PackedFloat32Array()) -> void:
	motion.speed = Vector2(velocity.x, velocity.z).length()
	motion.kind = MotionLibrary.TAKES[&"guard" if guarding else &"any"]
	_on_floor = on_floor
	if motion.speed > 0.8 and gesturing() and not motion.clip in MotionPlayer.TRAVELS:
		motion.stop_gesture()
	if path.is_empty():
		for i in 3:
			var t: float = MotionPlayer.LIBRARY.horizon[i]
			motion.want[i * 2] = velocity.x * t
			motion.want[i * 2 + 1] = velocity.z * t
			motion.want[6 + i * 2] = 0.0
			motion.want[7 + i * 2] = 1.0
	else:
		motion.want = path.duplicate()


## The recording goes on from how the legs are now, after they were led by a trick.
func take_over() -> void:
	motion.go_on_from(rig.legs())


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	motion.advance(delta)
	var sk := rig.get_skeleton()
	for i in _bones.size():
		sk.set_bone_pose_rotation(_bones[i], motion.bone_turn(i))
	sk.set_bone_pose_position(_bones[0], motion.hips)
	rig.grounded = _on_floor
	rig.recorded = motion.push()
	_since_step += delta
	for foot in 2:
		rig.contact[foot] = motion.contact[foot]
		if motion.contact[foot] and not _stood[foot] and _on_floor and motion.speed > 0.5 and _since_step > 0.16:
			_since_step = 0.0
			footstep.emit(foot)
		_stood[foot] = motion.contact[foot]
	_place_arms(delta)
	posed.emit()


## The captured scenes have no hands on the hips and no arms in the air, so the rig puts them there.
func _place_arms(delta: float) -> void:
	var up := gesturing() and _arms in [&"hands_hips", &"cheer", &"trophy"]
	_raised = move_toward(_raised, 1.0 if up else 0.0, delta / 0.35)
	var g := rig.gesture
	_held = _held + delta if up else 0.0
	g.arms = smoothstep(0.0, 1.0, _raised)
	if _trophy:
		_trophy.visible = up and _arms == &"trophy"
	if not up:
		return
	if _arms == &"trophy":  # up over the head, again and again
		var high := 0.36 + 0.12 * pow(0.5 - 0.5 * cos(_held * 3.4), 0.6)
		for i in 2:
			g.hands[i] = Vector3(-0.115, high, 0.20)
		g.elbow = Vector3(0.9, -0.2, 0.5)
		return
	var cheer := _arms == &"cheer"
	var jump := smoothstep(0.72, 1.12, motion.hips.y)  # the arms go up with the jump and come down with the knees
	for i in 2:
		g.hands[i] = Vector3(0.20, lerpf(0.12, 0.47, jump), lerpf(0.22, 0.06, jump)) if cheer else Vector3(0.10, -0.40, 0.02)
	g.elbow = Vector3(0.8, -0.5, 0.1) if cheer else Vector3(1.0, 0.0, -0.45)


## Plays a captured scene once, or over and over until stop_gesture, instead of the movement.
func gesture(clip: StringName, mirrored := false, from := 0.0) -> void:
	_arms = clip
	motion.gesture(&"idle" if clip in [&"hands_hips", &"trophy"] else clip, clip in LOOPS, mirrored, from)
	if clip == &"trophy" and _trophy == null:
		_trophy = Trophy.new()
		rig.get_skeleton().add_child(_trophy)
		rig.modification_processed.connect(_carry)


## The trophy stands on the hands.
func _carry() -> void:
	var sk := rig.get_skeleton()
	var hands: Array[Vector3] = []
	for bone: String in ["LeftHand", "RightHand"]:
		hands.append(sk.get_bone_global_pose(sk.find_bone(bone)).origin)
	_trophy.position = (hands[0] + hands[1]) / 2.0 + Vector3(0, 0.05, 0.02)


func celebrate(trophy := false) -> void:
	gesture(&"trophy" if trophy else joy)


func stop_gesture() -> void:
	if not led:
		motion.stop_gesture()


func gesturing() -> bool:
	return motion.clip != &""
