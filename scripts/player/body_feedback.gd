class_name BodyFeedback
extends AudioStreamPlayer3D
## How the body sounds and what it stirs up: steps by surface, landings, clothes on quick movements.

const STEPS := {
	Surface.Step.CONCRETE: &"step_concrete", Surface.Step.SAND: &"step_sand", Surface.Step.GRASS: &"step_grass",
	Surface.Step.WOOD: &"step_wood", Surface.Step.METAL: &"step_metal", Surface.Step.WATER: &"splash",
}

@onready var _body: Freestyler = get_parent()
@onready var _puffs: Puffs = $Puffs


func _ready() -> void:
	_body.stepped.connect(_on_stepped)
	_body.landed.connect(_on_landed)
	_body.get_node("Freestyle").trick_started.connect(func(t: Trick) -> void:
		if not t.is_basic():
			Sound.emit(self, &"cloth", 0.5 + 0.1 * t.difficulty, 1.0, 0.12))


func _on_stepped(surface: Surface, speed: float) -> void:
	var effort := clampf(speed / _body.sprint_speed, 0.0, 1.0)
	Sound.emit(self, STEPS[surface.step], 0.10 + 0.42 * effort, lerpf(0.94, 1.06, effort), 0.12)
	if effort > 0.85:
		Sound.emit(self, &"cloth", 0.4, 0.85, 0.3)
	if surface.step == Surface.Step.SAND and effort > 0.3:
		_puffs.burst(_body.global_position, surface.dust, effort * 0.5, 5.0)


func _on_landed(strength: float) -> void:
	if strength < 0.12:
		return
	Sound.emit(self, STEPS[_body.surface.step], 0.4 + 0.5 * strength)
	Sound.emit(self, &"land", strength * 1.3)
	if strength > 0.3:
		_puffs.burst(_body.global_position, _body.surface.dust, strength)
