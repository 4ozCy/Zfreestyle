class_name Ambience
extends Node
## The hall behind everything: people in the stand, and the song that fits what is going on.

const QUIET := 0.10
const LOUD := 0.32  ## with a rival on the pitch or a big combo running

@export var world: World

@onready var _crowd: AudioStreamPlayer = $Crowd


func _process(delta: float) -> void:
	var menu := world.mode == World.Mode.MENU
	var versus := world.runner.active() and world.runner.challenge.rival != &""
	Sound.song("golden_hour" if menu else "harbour_lights" if versus else "boardwalk")
	var play := world.player.play
	var heat := 0.0 if menu or play.combo.is_empty() else 0.3 + (play.combo.multiplier - 1.0) * 0.45
	Sound.energy = 0.7 if menu else 0.0 if get_tree().paused else clampf(maxf(heat, 0.65 if world.runner.active() else 0.25), 0.0, 1.0)
	_crowd.volume_linear = move_toward(_crowd.volume_linear, lerpf(QUIET, LOUD, 1.0 if versus else clampf(heat, 0.0, 1.0)), 0.2 * delta)
