class_name BallFeedback
extends AudioStreamPlayer3D
## How contacts of the ball sound and look: touches by body part, bounces and rolling by surface, dust.

const TOUCHES := {&"thigh": &"kick_thigh", &"chest": &"kick_chest", &"neck": &"kick_chest", &"head": &"kick_head", &"sole": &"kick_sole", &"strike": &"strike"}
const GROUND := {
	Surface.Step.CONCRETE: &"bounce_concrete", Surface.Step.SAND: &"bounce_sand", Surface.Step.GRASS: &"bounce_grass",
	Surface.Step.WOOD: &"bounce_wood", Surface.Step.METAL: &"bounce_metal", Surface.Step.WATER: &"splash",
}
const LOOSE: Array[Surface.Step] = [Surface.Step.SAND, Surface.Step.GRASS]

var _rolling: AudioStream

@onready var _ball: Football = get_parent()
@onready var _roll: AudioStreamPlayer3D = $Roll
@onready var _puffs: Puffs = $Puffs


func _ready() -> void:
	_ball.kicked.connect(_on_kicked)
	_ball.bounced.connect(_on_bounced)
	_ball.lost.connect(func() -> void: Sound.emit(self, &"splash", 0.8, 1.0, 1.0))


func _on_kicked(strength: float, part: StringName) -> void:
	Sound.emit(self, TOUCHES.get(part, &"kick_foot"), clampf(strength / 7.0, 0.10, 1.0), lerpf(0.94, 1.08, clampf(strength / 12.0, 0.0, 1.0)), 0.07)
	if part == &"strike" and strength > 9.0:
		_puffs.burst(_ball.global_position + Vector3.DOWN * 0.09, _ball.surface.dust, 0.7)


func _on_bounced(speed: float, surface: Surface) -> void:
	Sound.emit(self, GROUND[surface.step], clampf((speed - 0.4) / 6.5, 0.06, 1.0) ** 0.8, lerpf(0.95, 1.08, clampf(speed / 14.0, 0.0, 1.0)))
	var loose := surface.step in LOOSE
	if speed > (1.6 if loose else 3.6) and _ball.on_ground:
		_puffs.burst(_ball.global_position + Vector3.DOWN * 0.09, surface.dust, clampf(speed / 9.0, 0.1, 1.0), 6.0 if surface.step == Surface.Step.SAND else 1.0)


func _physics_process(delta: float) -> void:
	var speed := _ball.linear_velocity.slide(Vector3.UP).length() if _ball.on_ground else 0.0
	_roll.volume_linear = move_toward(_roll.volume_linear, clampf((speed - 0.4) / 9.0, 0.0, 0.75), delta * 5.0)
	if _roll.volume_linear < 0.005:
		if _roll.playing:
			_roll.stop()
		return
	var stream := Sound.stream(&"roll_soft" if _ball.surface.step in LOOSE else &"roll_hard")
	if _rolling != stream:
		_rolling = stream
		_roll.stream = stream
	if not _roll.playing:
		_roll.play()
	_roll.pitch_scale = 0.65 + minf(speed, 14.0) * 0.07
