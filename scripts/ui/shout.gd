class_name Shout
extends Control
## One word across the whole picture: GOAL.

const FONT := preload("res://assets/fonts/barlow-condensed-bold.ttf")
const HIGH := 0.24  ## of the picture

var at := 0.0:  ## 0 not there yet, 1 there, 2 gone
	set(value):
		at = value
		visible = at > 0.0 and at < 2.0
		queue_redraw()
var _text := ""
var _color := Ui.ACCENT
var _run: Tween


func say(text: String, color: Color) -> void:
	_text = text.to_upper()
	_color = color
	at = 0.0
	if _run:
		_run.kill()
	_run = create_tween()
	_run.tween_property(self, "at", 1.0, 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_run.tween_interval(0.62)
	_run.tween_property(self, "at", 2.0, 0.24).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)


func _draw() -> void:
	var h := size.y * HIGH
	var top := size.y * 0.34
	var lean := h * Ui.LEAN
	var room := size.x + lean
	var from := maxf(at - 1.0, 0.0) * room - lean
	var wide := minf(at, 1.0) * room - lean - from
	Ui.stroke(self, Vector2(from, top - 10.0), wide + 40.0, h + 20.0, Color(Ui.INK, 0.9))
	Ui.stroke(self, Vector2(from, top), wide, h, _color)
	for i in 3:
		Ui.stroke(self, Vector2(from + wide - h * (2.4 - i * 0.7), top), h * 0.34, h, Color(1, 1, 1, 0.10 + 0.06 * i))
	var font_size := int(h * 0.98)
	var long := FONT.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(FONT, Vector2((size.x - long) / 2.0 + (at - 1.0) * size.x * 0.55, top + h * 0.86), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Ui.INK)
