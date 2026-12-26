class_name Poster
extends Button
## A rival as on the poster of a match: strokes in their colour, their picture, their name.

const SHEET := Vector2(420, 540)  ## size of the pictures, see tools/build_portraits.gd

var color := Ui.ACCENT
var closed := false
var _picture: Texture2D


static func add(parent: Node, c: Challenge, go: Callable, big := false) -> Poster:
	var p := Poster.new()
	p.theme_type_variation = "Poster"
	p.color = tint(c.rival)
	p.closed = not Progress.open(c)
	p._picture = picture(c.rival)
	var who: String = Rivals.TABLE[c.rival].name
	p.tooltip_text = who
	p.accessibility_name = who
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.pressed.connect(go)
	Ui.springy(p)
	var v := Ui.column(p, -4 if big else -2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 26 if big else 10
	v.offset_right = -10
	v.offset_bottom = -14 if big else -8
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if big:
		Ui.label(v, "Rematch" if Progress.passed(c.id) else "Next rival", "Strong", Color(Ui.TEXT, 0.85))
	var l := Ui.label(v, who, "Title" if big else "Subheading")
	l.uppercase = true
	if big:
		Ui.label(v, Challenge.KIND_NAMES[c.kind] if not p.closed else ChallengeCard.needs(c), "Strong", Color(Ui.TEXT, 0.85))
	elif p.closed or Progress.passed(c.id):
		var mark := Ui.picture(p, "lock" if p.closed else "check", 20, Ui.MUTED if p.closed else Ui.GOOD)
		mark.position = Vector2(10, 10)
	parent.add_child(p)
	return p


static func picture(rival: StringName) -> Texture2D:
	return load("res://assets/portraits/%s.png" % rival)


## The colour somebody plays in.
static func tint(rival: StringName) -> Color:
	var look: Dictionary = Rivals.TABLE[rival].look
	return look.top_trim if look.top_color.get_luminance() < 0.12 else look.top_color


## Strokes in a colour with somebody in front of them, for posters and everything else that shows two sides.
static func paint(on: Control, box: Rect2, who: Texture2D, tone: Color, at := 0.5, shade := 1.0, flip := false) -> void:
	on.draw_rect(box, tone.lerp(Ui.INK, 0.80))
	var wide := maxf(box.size.y * 0.86, box.size.x if box.size.y > box.size.x * 0.8 else 0.0)
	var middle := box.position.x + box.size.x * at
	for i in 3:
		Ui.stroke(on, Vector2(middle + (i - 1) * wide * 0.42 - wide * 0.14, box.position.y), wide * 0.27, box.size.y, Color(tone.lerp(Ui.INK, 0.25 + 0.18 * i), 0.9))
	var cut := Rect2(0, 24, SHEET.x, minf(SHEET.x * box.size.y / wide, SHEET.y - 24))
	var to := Rect2(middle - wide / 2.0, box.end.y - cut.size.y * wide / SHEET.x, wide, cut.size.y * wide / SHEET.x)
	if flip:
		to = Rect2(to.position.x + to.size.x, to.position.y, -to.size.x, to.size.y)
	on.draw_texture_rect_region(who, to, cut, Color(shade, shade, shade))
	Ui.sink(on, Rect2(box.position.x, box.position.y + box.size.y * 0.45, box.size.x, box.size.y * 0.55), Color(Ui.INK, 0.86))


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), _picture, color if not closed else Ui.MUTED, 0.5 if size.y > size.x else 0.72, 0.4 if closed else 1.0)
	if has_focus() or button_pressed or is_hovered():
		draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Ui.ACCENT, false, 4.0)
