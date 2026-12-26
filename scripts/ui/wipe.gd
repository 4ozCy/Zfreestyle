class_name Wipe
extends Control
## Sweeps across the picture between two scenes: at 1 nothing else is to be seen, at 0 and 2 it is gone.

var at := 1.0:
	set(value):
		at = value
		visible = at > 0.0 and at < 2.0
		queue_redraw()
var waiting := Callable()  ## what is to happen when nothing can be seen
var _run: Tween


func to(value: float, seconds: float) -> Tween:
	if _run:
		_run.kill()
	_run = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN if value < 2.0 else Tween.EASE_OUT)
	_run.tween_property(self, "at", value, seconds)
	return _run


func _draw() -> void:
	var lean := size.y * Ui.LEAN
	var room := size.x + lean + 220.0
	var from := maxf(at - 1.0, 0.0) * room - lean
	var until := minf(at, 1.0) * room
	Ui.stroke(self, Vector2(from, 0), until - from, size.y, Ui.INK)
	if at < 1.0:
		Ui.stroke(self, Vector2(until, 0), 26.0, size.y, Ui.TEXT)
		Ui.stroke(self, Vector2(until + 40.0, 0), 120.0, size.y, Ui.ACCENT)
	elif at > 1.0:
		Ui.stroke(self, Vector2(from - 66.0, 0), 26.0, size.y, Ui.TEXT)
		Ui.stroke(self, Vector2(from - 200.0, 0), 120.0, size.y, Ui.ACCENT)
