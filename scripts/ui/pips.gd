class_name Pips
extends Control
## Difficulty as five small marks.

var value := 1


static func add(parent: Node, count: int) -> Pips:
	var p := Pips.new()
	p.value = count
	p.custom_minimum_size = Vector2(62, 16)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.tooltip_text = "Difficulty %d of 5" % count
	parent.add_child(p)
	return p


func _draw() -> void:
	for i in 5:
		var at := Vector2(6 + i * 12, size.y / 2)
		var tall := 4.0 + i * 1.2
		draw_line(at + Vector2(-2, tall), at + Vector2(2, -tall), Ui.ACCENT if i < value else Color(1, 1, 1, 0.16), 4.0, true)
