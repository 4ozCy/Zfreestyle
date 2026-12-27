class_name Coins
extends MultiMeshInstance3D
## Coins that are thrown to the player's feet, lie there for a moment and are gone. The money is already booked by then.

const MOST := 48
const FLIGHT := 0.75  ## seconds
const LIE := 5.0

var _coins: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	set_process(false)


func throw(from: Vector3, to: Vector3, count: int) -> void:
	for i in mini(count, MOST - _coins.size()):
		var spread := Vector3.BACK.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.7, 1.7)
		_coins.append({"from": from, "to": to + spread + Vector3.UP * 0.02, "age": -_rng.randf_range(0.2, 1.1), "turn": _rng.randf() * TAU, "down": false})
	set_process(true)


func _process(delta: float) -> void:
	var shown := 0
	var eye := get_viewport().get_camera_3d().global_position
	for c in _coins:
		c.age += delta
		var t: float = clampf(c.age / FLIGHT, 0.0, 1.0)
		if c.age < 0.0:
			continue
		if t == 1.0 and not c.down:
			c.down = true
			Sound.play(&"coin", _rng.randf_range(0.6, 1.0), _rng.randf_range(0.92, 1.12))
		var at: Vector3 = (c.from as Vector3).lerp(c.to, t) + Vector3.UP * (1.1 * 4.0 * t * (1.0 - t))
		if at.distance_to(eye) < 1.8:  # a coin in front of the lens is only a yellow blob
			continue
		var spin := Basis(Vector3.UP, c.turn) * Basis(Vector3.RIGHT, (1.0 - t) * 17.0)
		multimesh.set_instance_transform(shown, Transform3D(spin.scaled(Vector3.ONE * clampf((LIE - c.age) * 4.0, 0.0, 1.0)), at))
		shown += 1
	multimesh.visible_instance_count = shown
	_coins = _coins.filter(func(c: Dictionary) -> bool: return c.age < LIE)
	set_process(not _coins.is_empty())
