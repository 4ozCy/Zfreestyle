class_name Spring
extends RefCounted
## Follows a target like a mass on a spring, so poses accelerate, overshoot and settle instead of sliding into place.

var value := Vector3.ZERO
var speed := Vector3.ZERO


## damping 1 = no overshoot, below that it swings. Implicit Euler: stable at any frame rate.
func step(target: Vector3, frequency: float, damping: float, delta: float) -> Vector3:
	var w := TAU * frequency
	var f := 1.0 + 2.0 * delta * damping * w
	var pull := delta * w * w
	var det := 1.0 / (f + delta * pull)
	var from := value
	value = (from * f + speed * delta + target * delta * pull) * det
	speed = (speed + (target - from) * pull) * det
	return value
