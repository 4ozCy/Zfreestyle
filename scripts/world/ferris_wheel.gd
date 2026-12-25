extends Node3D
## Turns slowly; the cabins stay upright.

@export var seconds_per_turn := 80.0


func _process(delta: float) -> void:
	var step := TAU * delta / seconds_per_turn
	rotation.z = fposmod(rotation.z + step, TAU)
	for i in range(1, get_child_count()):
		get_child(i).rotation.z = -rotation.z
