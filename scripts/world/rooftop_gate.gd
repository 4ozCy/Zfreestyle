extends StaticBody3D
## Keeps the Rooftop Arena shut until the player reaches the tier that opens it.

func _ready() -> void:
	Events.progress_changed.connect(update)
	update()


func update() -> void:
	var open := Progress.open_tier() >= Places.ROOFTOP_TIER
	visible = not open
	collision_layer = 0 if open else 1
