class_name Feel
extends Node
## What hits feel like to the person playing: vibration, a kick of the camera and a beat of slow motion.

const AT_STAKE := 8  ## touches and tricks that make a save a moment
const FINISH := 1500  ## points of a clean combo that earn a shot round the player

@onready var _player: Freestyler = get_parent().get_node("Player")
@onready var _ball: Football = get_parent().get_node("Football")
@onready var _camera: FollowCamera = _player.get_node("Camera")


func _ready() -> void:
	Events.touched.connect(_on_touched)
	Events.trick_failed.connect(func(_t: Trick, _why: String) -> void: buzz(35, 0.25))
	Events.saved.connect(func() -> void:
		buzz(45, 0.7)
		if at_stake(_player.play.combo):
			slow(get_tree(), 0.12))
	Events.combo_milestone.connect(func(_points: int) -> void: buzz(45, 0.6))
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void: buzz(90 if passed else 40, 0.6 if passed else 0.25))
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if clean and points >= FINISH and not get_parent().runner.active() and Settings.values.camera_motion > 0.0:
			_camera.cinematic(2.6))
	_player.landed.connect(func(strength: float) -> void:
		if strength > 0.3:
			_kick(strength * 0.5, int(30 * strength), 0.4))
	_ball.kicked.connect(func(strength: float, part: StringName) -> void:
		if part == &"strike":
			_kick(strength * 0.022, 15 + int(strength), clampf(strength / 22.0, 0.3, 1.0)))


func _on_touched(_part: StringName, _side: int, quality: int) -> void:
	buzz([8, 10, 14, 20][quality], [0.15, 0.2, 0.35, 0.6][quality])
	var trick := _player.play.cur
	if trick and trick.difficulty >= 3 and (quality == 3 or trick.is_kick()):
		_camera.fov -= (2.0 + trick.difficulty) * float(Settings.values.camera_motion)
		slow(get_tree(), 0.04 * (trick.difficulty - 1))


static func at_stake(combo: Combo) -> bool:
	return combo.touches + combo.sequence.size() >= AT_STAKE


static func slow(tree: SceneTree, seconds: float) -> void:
	if Settings.values.camera_motion > 0.0:
		Engine.time_scale = 0.3
		# bound to the engine, so it also comes back when the world is left in the middle of it
		tree.create_timer(seconds, true, false, true).timeout.connect(Engine.set_time_scale.bind(1.0))


func _kick(trauma: float, ms: int, strength: float) -> void:
	if get_parent().mode == World.Mode.PLAY:
		_camera.add_trauma(trauma)
		buzz(ms, strength)


static func buzz(ms: int, strength: float) -> void:
	if Settings.values.vibration:
		Input.vibrate_handheld(ms, strength)
