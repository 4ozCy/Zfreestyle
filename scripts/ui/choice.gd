class_name Choice
extends Button
## A setting with a few named values: tap an arrow or press left/right to change it.

signal chosen(index: int)

var options: Array[String] = []
var index := 0


static func add(parent: Node, names: Array, at: int, changed: Callable) -> Choice:
	var c := Choice.new()
	c.options.assign(names)
	c.index = clampi(at, 0, names.size() - 1)
	c.custom_minimum_size = Vector2(300, 44)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.chosen.connect(changed)
	c.pressed.connect(func() -> void: c.step(-1 if Settings.use_touch() and c.get_local_mouse_position().x < c.size.x / 3.0 else 1))
	parent.add_child(c)
	c.text = "‹   %s   ›" % c.options[c.index]
	return c


func step(by: int) -> void:
	index = wrapi(index + by, 0, options.size())
	text = "‹   %s   ›" % options[index]
	chosen.emit(index)


func _gui_input(event: InputEvent) -> void:
	for dir: Array in [["ui_left", -1], ["ui_right", 1]]:
		if event.is_action_pressed(dir[0]):
			step(dir[1])
			accept_event()
