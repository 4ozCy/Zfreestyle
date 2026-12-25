class_name TouchControls
extends Control
## On-screen stick, buttons and camera swipe. Buttons press ordinary input actions, so nothing else knows about touch.

## name -> action, label, radius, corner it hangs on, offset from that corner
const BUTTONS := {
	"touch": [&"touch", "Touch", 64.0, Vector2(1, 1), Vector2(-124, -122)], "trick": [&"trick", "Trick", 54.0, Vector2(1, 1), Vector2(-272, -96)],
	"jump": [&"jump", "Flick", 50.0, Vector2(1, 1), Vector2(-108, -270)], "control": [&"control", "Mod", 46.0, Vector2(1, 1), Vector2(-246, -232)],
	"sprint": [&"sprint", "Run", 42.0, Vector2(0, 1), Vector2(390, -96)], "recall": [&"recall_ball", "Ball", 34.0, Vector2(1, 1), Vector2(-62, -384)],
	"interact": [&"interact", "Use", 48.0, Vector2(1, 1), Vector2(-398, -190)], "pause": [&"pause", "Pause", 34.0, Vector2(1, 0), Vector2(-62, 62)],
	"book": [&"trickbook", "Tricks", 34.0, Vector2(1, 0), Vector2(-146, 62)], "map": [&"world_map", "Map", 34.0, Vector2(1, 0), Vector2(-230, 62)],
}
const FONT := preload("res://assets/fonts/barlow-semibold.ttf")
const SWIPE := 0.0052

var world: World
var editing := false
var _fingers := {}  ## finger index -> button name, or "" for the camera
var _stick := VirtualJoystick.new()
var _done: Button


func _ready() -> void:
	_stick.action_left = &"move_left"
	_stick.action_right = &"move_right"
	_stick.action_up = &"move_forward"
	_stick.action_down = &"move_back"
	_stick.joystick_mode = VirtualJoystick.JOYSTICK_DYNAMIC
	_stick.anchor_top = 0.42
	_stick.anchor_right = 0.36
	_stick.anchor_bottom = 1.0
	_stick.initial_offset_ratio = Vector2(0.36, 0.66)
	add_child(_stick)
	visibility_changed.connect(_release_all)
	Settings.changed.connect(func(_key: String) -> void: _resize())
	_resize()


func _resize() -> void:
	_stick.joystick_size = 190.0 * float(Settings.values.touch_scale)
	_stick.tip_size = 84.0 * float(Settings.values.touch_scale)
	queue_redraw()


func edit(on: bool) -> void:
	editing = on
	if on:
		_done = Ui.button(self, "Done", func() -> void: get_parent().finish_touch_edit(), "Primary")
		_done.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_done.offset_top = 40
	elif _done:
		_done.queue_free()
	queue_redraw()


func center(name: String) -> Vector2:
	var b: Array = BUTTONS[name]
	var saved: Variant = Settings.values.touch_layout.get(name)
	var offset: Vector2 = Vector2(saved[0], saved[1]) if saved is Array and saved.size() == 2 else b[4]
	return (size * b[3] + offset).clamp(Vector2(30, 30), size - Vector2(30, 30))


func radius(name: String) -> float:
	return BUTTONS[name][2] * float(Settings.values.touch_scale)


func _shown(name: String) -> bool:
	return name != "interact" or editing or not world.near.is_empty()


func _at(point: Vector2) -> String:
	for name: String in BUTTONS:
		if _shown(name) and point.distance_to(center(name)) < radius(name) + 10.0:
			return name
	return ""


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var name: String = _fingers.get(event.index, "")
		if event.pressed:
			name = _at(event.position)
			if name == "" and (editing or _stick.get_global_rect().has_point(event.position)):
				return
			_fingers[event.index] = name
			if name and not editing:
				_send(name, true)
		elif _fingers.has(event.index):
			_fingers.erase(event.index)
			if name and not editing:
				_send(name, false)
		else:
			return
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var name: String = _fingers[event.index]
		if name == "":
			world.camera.turn(event.relative * SWIPE * float(Settings.values.stick_sensitivity))
		elif editing:
			var at: Vector2 = center(name) + event.relative - size * (BUTTONS[name][3] as Vector2)
			Settings.values.touch_layout[name] = [at.x, at.y]
			queue_redraw()
		get_viewport().set_input_as_handled()


func _send(name: String, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = BUTTONS[name][0]
	e.pressed = pressed
	e.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(e)


func _release_all() -> void:
	for finger: int in _fingers:
		if _fingers[finger] and not editing:
			_send(_fingers[finger], false)
	_fingers.clear()


func _process(_delta: float) -> void:
	if world and is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if world == null:
		return
	var held := _fingers.values()
	for name: String in BUTTONS:
		if not _shown(name):
			continue
		var c := center(name)
		var r := radius(name)
		var on := name in held
		draw_circle(c, r, Color(Ui.ACCENT, 0.72) if on else Color(Ui.INK, 0.42), true, -1.0, true)
		draw_arc(c, r, 0, TAU, 48, Color(Ui.GOLD if name == "interact" else Ui.TEXT, 0.9 if on or editing else 0.5), 2.5, true)
		var font_size := int(clampf(r * 0.40, 13.0, 26.0))
		var text: String = BUTTONS[name][1]
		var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(FONT, c + Vector2(-width / 2.0, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Ui.TEXT)
