class_name Bystander
extends AnimatableBody3D
## One person of the crowd: stands, talks, watches or walks a loop, and cheers when the player does something good nearby.

const CHEER_RANGE := 16.0
const SHADOW_RANGE := 15.0
const SMALL: Array[String] = ["Boots", "Socks", "Hands", "Face"]  ## parts whose shadow nobody misses

var _person := {}
var _along := 0.0
var _speed := 0.0
var _heading := 0.0
var _home_yaw := 0.0
var _gesture_in := 0.0
var _watching := 0.0
var _rng := RandomNumberGenerator.new()
var _shadow := false
var _pause := 1  ## physics steps between two poses, more for people far away
var _steps := randi() % 8
var _floor := 0.0
var _ray := PhysicsRayQueryParameters3D.new()

@onready var avatar: Avatar = $Avatar
@onready var _player: Node3D = get_tree().get_first_node_in_group("player")


func _ready() -> void:
	avatar.rig.active = false  # no balancing or foot work needed at a distance
	avatar.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_ray.collision_mask = 1
	_cast_shadow(false)
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if clean and points >= 400:
			_cheer())
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		if passed:
			_cheer())


func enter(person: Dictionary) -> void:
	_person = person
	_rng.seed = 100 + int(person.index)
	avatar.wear(Wardrobe.random_look(_rng))
	avatar.scale = Vector3.ONE * _rng.randf_range(0.93, 1.05)
	_watching = 0.0
	_gesture_in = _rng.randf_range(0.5, 4.0)
	if person.has("curve"):
		_along = person.curve.get_closest_offset(person.at)
		var ahead: Vector3 = person.curve.sample_baked(fposmod(_along + 0.5, person.curve.get_baked_length()))
		_heading = atan2(ahead.x - person.at.x, ahead.z - person.at.z)
	else:
		_heading = person.yaw
		_home_yaw = person.yaw
	global_transform = Transform3D(Basis(Vector3.UP, _heading), _on_ground(person.at) if person.has("curve") else person.at)
	reset_physics_interpolation()
	show()
	process_mode = Node.PROCESS_MODE_INHERIT
	collision_layer = 8


## Only people close to the camera cast shadows and move at the full rate.
func set_distance(far: float) -> void:
	_pause = 1 if far < 9.0 else 2 if far < 22.0 else 4
	if (far < SHADOW_RANGE) != _shadow:
		_cast_shadow(not _shadow)


func _cast_shadow(on: bool) -> void:
	_shadow = on
	for m: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		var small := SMALL.any(func(part: String) -> bool: return m.name.begins_with(part))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and not small else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func leave() -> void:
	hide()
	collision_layer = 0
	process_mode = Node.PROCESS_MODE_DISABLED
	avatar.stop_gesture()


func _physics_process(delta: float) -> void:
	_steps += 1
	_watching -= delta
	_gesture_in -= delta
	var to_player := (_player.global_position - global_position) if _player else Vector3.INF
	to_player.y = 0.0
	if _person.has("curve"):
		var ahead: Vector3 = _person.curve.sample_baked(fposmod(_along + 0.9, _person.curve.get_baked_length()))
		var way := ahead - global_position
		way.y = 0.0
		var blocked := to_player.length() < 1.3 and to_player.dot(way) > 0.0
		_speed = move_toward(_speed, 0.0 if blocked or _watching > 0.0 else Crowd.PACE, delta * 2.5)
		_along = fposmod(_along + _speed * delta, _person.curve.get_baked_length())
		var at: Vector3 = _person.curve.sample_baked(_along)
		_heading = lerp_angle(_heading, atan2(to_player.x, to_player.z) if _watching > 0.0 else atan2(way.x, way.z), 1.0 - exp(-5.0 * delta))
		global_transform = Transform3D(Basis(Vector3.UP, _heading), _on_ground(at, _steps % 8 == 0))
	else:
		_heading = lerp_angle(_heading, atan2(to_player.x, to_player.z) if _watching > 0.0 else _home_yaw, 1.0 - exp(-4.0 * delta))
		global_transform = Transform3D(Basis(Vector3.UP, _heading), _person.at)
		if _gesture_in < 0.0:
			_gesture_in = _rng.randf_range(5.0, 11.0)
			match _person.act:
				"talk":
					avatar.gesture([&"talk", &"listen"][_rng.randi() % 2])
				"cheer", "clap":
					avatar.gesture([&"cheer", &"hands_hips"][_rng.randi() % 2])
				_:
					avatar.gesture([&"hands_hips", &"listen", &"stretch"][_rng.randi() % 3])
	if _steps % _pause == 0:
		avatar.set_motion(Vector3(0, 0, _speed), false, true, delta * _pause)
		avatar.tree.advance(delta * _pause)


## Routes are drawn flat; the beach and the lanes are not.
func _on_ground(at: Vector3, fresh := true) -> Vector3:
	if fresh:
		_ray.from = at + Vector3.UP * 1.2
		_ray.to = at + Vector3.DOWN * 4.0
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		_floor = hit.position.y if hit else at.y
	return Vector3(at.x, _floor, at.z)


func _cheer() -> void:
	if visible and _player and global_position.distance_to(_player.global_position) < CHEER_RANGE:
		_watching = 4.0
		_gesture_in = 6.0
		get_tree().create_timer(_rng.randf_range(0.0, 0.6), false).timeout.connect(avatar.gesture.bind(&"cheer"))
