extends StaticBody3D
## Keeps the Rooftop Arena shut until the player reaches the tier that opens it.

func _ready() -> void:
	Events.tier_reached.connect(func(_tier: int) -> void: update())
	update()


func update() -> void:
	var open := Progress.tier() >= Places.ROOFTOP_TIER
	visible = not open
	collision_layer = 0 if open else 1
