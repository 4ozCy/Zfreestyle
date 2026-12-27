extends Screen
## The controls over a replay. A drag turns the camera, a tap takes everything away for a clean picture.

const SPEED_NAMES: Array[String] = ["Auto speed", "Full speed", "Half speed", "Quarter speed"]
const TURN := 0.006  ## radians per pixel

var _line: HSlider
var _play: Button
var _clock: Label
var _speed: Button
var _view: Button
var _moved := 0.0  ## pixels since the finger came down

@onready var _controls: Control = $Controls


func setup(_args: Dictionary) -> void:
	var replay := interface.world.replay
	replay.begin()
	var safe := Interface.safe_margins(self)
	for side: String in safe:
		_controls.set("offset_" + side, safe[side] * (1 if side in ["left", "top"] else -1))
	var head: HBoxContainer = $Controls/Head
	var close := Ui.button(head, "", interface.back, "Icon")
	close.icon = Ui.icon("back")
	close.expand_icon = true
	close.custom_minimum_size = Vector2(56, 56)
	close.tooltip_text = "Back"
	Ui.label(head, "Replay", "Heading")
	Ui.label(head, "Drag to look around, tap to hide the buttons", "Overlay").size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var row: HBoxContainer = $Controls/Bar/Row
	_play = Ui.button(row, "", func() -> void: replay.playing = not replay.playing, "Icon")
	_play.expand_icon = true
	_play.custom_minimum_size = Vector2(56, 56)
	_line = HSlider.new()
	_line.max_value = replay.length()
	_line.step = 0.01
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.size_flags_vertical = Control.SIZE_FILL
	_line.value_changed.connect(func(at: float) -> void:
		replay.playing = false
		replay.time = at)
	_line.draw.connect(func() -> void:
		for m in replay.marks:
			_line.draw_circle(Vector2(m / replay.length() * _line.size.x, _line.size.y / 2.0), 5.0, Ui.GOLD, true, -1.0, true))
	row.add_child(_line)
	_clock = Ui.label(row, "", "Strong")
	_clock.custom_minimum_size.x = 56
	_speed = Ui.button(row, "", func() -> void: replay.speed = (replay.speed + 1) % Replay.SPEEDS.size())
	_speed.custom_minimum_size = Vector2(170, 56)
	_view = Ui.button(row, "", func() -> void: replay.view = (replay.view + 1) % Replay.VIEWS.size())
	_view.custom_minimum_size = Vector2(210, 56)


func _process(delta: float) -> void:
	super(delta)
	var replay := interface.world.replay
	_line.set_value_no_signal(replay.time)
	_clock.text = "%.1f s" % replay.time
	_play.icon = Ui.icon("pause" if replay.playing else "play")
	_play.tooltip_text = "Pause" if replay.playing else "Play"
	_speed.text = SPEED_NAMES[replay.speed]
	_view.text = "Camera: %s" % Replay.VIEWS[replay.view].title
	replay.turn(Input.get_vector("look_left", "look_right", "look_up", "look_down") * 2.4 * delta)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_moved = 0.0
		elif _moved < 12.0:
			_controls.visible = not _controls.visible
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_moved += event.relative.length()
		interface.world.replay.turn(event.relative * TURN)


func leave() -> void:
	interface.world.replay.end()
	super()


func first_focus() -> Control:
	return _play
