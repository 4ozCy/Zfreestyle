class_name Backdrop
extends Control
## What full pages stand on: dark, with the strokes of the Z across it.


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ui.INK)
	var w := size.y * 0.34
	for i in 3:
		Ui.stroke(self, Vector2(size.x - w * (2.9 - i * 1.25), 0), w, size.y, Color(1, 1, 1, 0.018 + 0.010 * i))
	Ui.stroke(self, Vector2(size.x - w * 0.12, 0), 6.0, size.y, Color(Ui.ACCENT, 0.55))
