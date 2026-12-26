class_name BallFeedback
extends AudioStreamPlayer3D
## How contacts of the ball sound and look: touches by body part, bounces by surface, rolling.

signal sounded(sound: StringName, volume: float)

const TOUCHES := {&"thigh": &"kick_thigh", &"chest": &"kick_chest", &"neck": &"kick_chest", &"head": &"kick_head", &"sole": &"kick_sole", &"strike": &"strike"}
const GROUND := {
	Surface.Step.FLOOR: &"bounce_floor", Surface.Step.BOARD: &"bounce_board", Surface.Step.NET: &"bounce_net",
}

@onready var _ball: Football = get_parent()
@onready var _roll: AudioStreamPlayer3D = $Roll


func _ready() -> void:
	_ball.kicked.connect(_on_kicked)
	_ball.bounced.connect(_on_bounced)
	_roll.stream = Sound.stream(&"roll")


func _on_kicked(strength: float, part: StringName) -> void:
	var volume := clampf(strength / 7.0, 0.10, 1.0)
	Sound.emit(self, TOUCHES.get(part, &"kick_foot"), volume, lerpf(0.94, 1.08, clampf(strength / 12.0, 0.0, 1.0)), 0.07)
	sounded.emit(TOUCHES.get(part, &"kick_foot"), volume)


func _on_bounced(speed: float, surface: Surface) -> void:
	var volume := clampf((speed - 0.4) / 6.5, 0.06, 1.0) ** 0.8
	Sound.emit(self, GROUND[surface.step], volume, lerpf(0.95, 1.08, clampf(speed / 14.0, 0.0, 1.0)))
	sounded.emit(GROUND[surface.step], volume)


func _physics_process(delta: float) -> void:
	var speed := _ball.linear_velocity.slide(Vector3.UP).length() if _ball.on_ground else 0.0
	_roll.volume_linear = move_toward(_roll.volume_linear, clampf((speed - 0.4) / 9.0, 0.0, 0.75), delta * 5.0)
	if _roll.volume_linear < 0.005:
		if _roll.playing:
			_roll.stop()
		return
	if not _roll.playing:
		_roll.play()
	_roll.pitch_scale = 0.65 + minf(speed, 14.0) * 0.07
