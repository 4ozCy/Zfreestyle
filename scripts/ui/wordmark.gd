class_name Wordmark
extends Control
## The name of the game, with the "Z" cut the way it is painted on the plaza.

const FONT := preload("res://assets/fonts/barlow-condensed-bold.ttf")


func _draw() -> void:
	var h := size.y * 0.72
	var y := size.y * 0.10
	var w := h * 0.86
	var bar := h * 0.23
	var top := PackedVector2Array([Vector2(h * 0.10, y), Vector2(w, y), Vector2(w, y + bar), Vector2(0, y + bar)])
	var slash := PackedVector2Array([Vector2(w * 0.60, y + bar * 1.25), Vector2(w, y + bar * 1.25), Vector2(w * 0.40, y + h - bar * 1.25), Vector2(0, y + h - bar * 1.25)])
	var low := PackedVector2Array([Vector2(0, y + h - bar), Vector2(w, y + h - bar), Vector2(w - h * 0.10, y + h), Vector2(0, y + h)])
	draw_colored_polygon(top, Ui.TEXT)
	draw_colored_polygon(slash, Ui.ACCENT)
	draw_colored_polygon(low, Ui.TEXT)
	var font_size := int(h * 1.385)
	draw_string(FONT, Vector2(w + h * 0.10, y + h - 1), "FREESTYLE", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Ui.TEXT)
