class_name Tile
extends Button
## The way into one part of the game: its name, how things stand there and a sign for it.

var sign_: Texture2D
var bright := false  ## the one to press first


static func add(parent: Node, title: String, line: String, picture: String, go: Callable, big := false) -> Tile:
	var t := Tile.new()
	t.theme_type_variation = "Tile"
	t.sign_ = Ui.icon(picture) if not big else load(picture)
	t.bright = big
	t.tooltip_text = title
	t.accessibility_name = title
	t.clip_contents = true
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.pressed.connect(go)
	Ui.springy(t)
	var v := Ui.column(t, -4 if big else 0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 26 if big else 18
	v.offset_right = -14
	v.offset_bottom = -16 if big else -10
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_ := Ui.label(v, title, "Display" if big else "Subheading", Ui.INK if big else Ui.TEXT)
	name_.uppercase = true
	var l := Ui.label(v, line, "Strong" if big else "Small", Color(Ui.INK, 0.8) if big else Ui.MUTED)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(t)
	return t


func _draw() -> void:
	var lit := button_pressed or is_hovered() or has_focus()
	var r := size.y * (0.84 if bright else 0.42)
	if bright:
		draw_rect(Rect2(Vector2.ZERO, size), Ui.ACCENT.lightened(0.12) if lit else Ui.ACCENT)
		for i in 3:
			Ui.stroke(self, Vector2(size.x - r * (1.45 - i * 0.44), 0), r * 0.24, size.y, Color(1, 1, 1, 0.10 + i * 0.06))
	elif lit:
		Ui.stroke(self, Vector2(size.x - r, 0), r * 0.9, size.y, Color(Ui.ACCENT, 0.9))
	var wide := r * sign_.get_width() / sign_.get_height()
	var at := Vector2(size.x - wide - 6.0, (size.y - r) / 2.0) if bright else Vector2(size.x - r - 10.0, 10.0)
	draw_texture_rect(sign_, Rect2(at, Vector2(wide, r)), false, Color.WHITE if bright else Color(Ui.TEXT, 0.9) if lit else Color(Ui.ACCENT, 0.95))
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), Ui.TEXT if bright else Ui.ACCENT, false, 3.0)
