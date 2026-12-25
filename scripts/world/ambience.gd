class_name Ambience
extends Node
## What the city sounds like from where the camera is: traffic, sea, birds, crickets, people, gulls. Also picks the song for the light.

const FADE := 0.6  ## per second

@export var world: World

var _next_look := 0.0
var _next_gull := 6.0
var _want := {}

@onready var _loops: Array[Node] = $Loops.get_children()


func _process(delta: float) -> void:
	_next_look -= delta
	if _next_look < 0.0:
		_next_look = 0.3
		_listen()
	for loop: AudioStreamPlayer in _loops:
		var target: float = _want.get(loop.name, 0.0)
		loop.volume_linear = move_toward(loop.volume_linear, target, FADE * delta)
		if loop.volume_linear > 0.001 and not loop.playing:
			loop.play(randf() * loop.stream.get_length())
		elif loop.volume_linear <= 0.001 and loop.playing:
			loop.stop()
	_next_gull -= delta
	if _next_gull < 0.0:
		_next_gull = randf_range(9.0, 26.0)
		var near_sea: float = _want.get(&"Sea", 0.0)
		if near_sea > 0.25 and world.daylight.night < 0.5:
			$Gull.volume_linear = near_sea * randf_range(0.10, 0.30)
			$Gull.play()


func _listen() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_want = levels(camera.global_position, world.daylight.night)
		var alone := 0.45 if world.mode == World.Mode.MENU else 1.0
		for k: StringName in _want:
			_want[k] *= alone
	Sound.song("golden_hour" if world.mode == World.Mode.MENU else "harbour_lights" if world.daylight.night > 0.3 else "boardwalk")
	Sound.energy = _energy()


## How loud each loop is at a point of the map, 0..1.
static func levels(at: Vector3, night: float) -> Dictionary:
	var sea := smoothstep(14.0, 66.0, at.z)
	var west := smoothstep(-52.0, -70.0, at.x) * smoothstep(-40.0, -58.0, at.z)  # the training grounds are quiet and green
	var green := maxf(west, 1.0 - smoothstep(10.0, 24.0, Vector2(at.x - 1.0, at.z + 56.0).length()))
	var plaza := 1.0 - smoothstep(12.0, 42.0, Vector2(at.x, at.z - 8.0).length())
	var front := (1.0 - smoothstep(4.0, 16.0, absf(at.z - 55.0))) * 0.6
	return {
		&"City": (1.0 - 0.8 * sea) * (1.0 - 0.5 * green) * (0.62 - 0.22 * night),
		&"Sea": 0.05 + 0.80 * sea,
		&"Birds": (0.16 + 0.55 * green) * (1.0 - 0.8 * sea) * (1.0 - smoothstep(0.2, 0.7, night)),
		&"Night": (0.05 + 0.35 * maxf(green, 0.4 * sea)) * smoothstep(0.4, 0.9, night),
		&"Crowd": maxf(plaza, front) * (0.34 - 0.14 * night),
	}


func _energy() -> float:
	if world.mode == World.Mode.MENU:
		return 0.7
	if get_tree().paused:
		return 0.0
	var play := world.player.play
	var heat := 0.0 if play.combo.is_empty() else 0.3 + (play.combo.multiplier - 1.0) * 0.45
	return clampf(maxf(heat, 0.65 if world.runner.active() else 0.25), 0.0, 1.0)
