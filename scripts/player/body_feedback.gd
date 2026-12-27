class_name BodyFeedback
extends AudioStreamPlayer3D
## How the body sounds: steps, soles that squeak when it turns or stops hard, landings, clothes on quick movements.

const GRIP := 6.0  ## m/s² from which the soles squeak

var _was := Vector3.ZERO
var _push := 0.0  ## how hard the feet work against the floor, m/s²

@onready var _body: Freestyler = get_parent()


func _ready() -> void:
	_body.stepped.connect(_on_stepped)
	_body.landed.connect(_on_landed)
	_body.get_node("Freestyle").trick_started.connect(func(t: Trick) -> void:
		if not t.is_basic():
			Sound.emit(self, &"cloth", 0.5 + 0.1 * t.difficulty, 1.0, 0.12))


func _physics_process(delta: float) -> void:
	var v := _body.velocity.slide(Vector3.UP)
	_push = lerpf(_push, (v - _was).length() / delta, 0.25)
	_was = v


func _on_stepped(_surface: Surface, speed: float) -> void:
	var effort := clampf(speed / _body.sprint_speed, 0.0, 1.0)
	Sound.emit(self, &"step", 0.10 + 0.42 * effort, lerpf(0.94, 1.06, effort), 0.12)
	if effort > 0.85:
		Sound.emit(self, &"cloth", 0.4, 0.85, 0.3)
	if _push > GRIP:
		Sound.emit(self, &"squeak", clampf(_push / 14.0, 0.3, 1.0), randf_range(0.85, 1.15), 0.35)


func _on_landed(strength: float) -> void:
	if strength < 0.12:
		return
	Sound.emit(self, &"step", 0.4 + 0.5 * strength)
	Sound.emit(self, &"land", strength * 1.3)
