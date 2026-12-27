class_name TouchControls
extends Control
## On-screen stick, buttons and camera swipe. They press ordinary input actions, so nothing else knows about touch;
## only what is drawn on the ball buttons goes to the player directly.

signal edit_finished

## name -> action, label, radius, corner it hangs on, offset from that corner. All of them can be moved in the settings.
const BUTTONS := {
	"stick": [&"", "", 100.0, Vector2(0, 1), Vector2(212, -196)], "sprint": [&"sprint", "Run", 44.0, Vector2(0, 1), Vector2(394, -100)],
	"touch": [&"touch", "Touch", 60.0, Vector2(1, 1), Vector2(-112, -118)], "trick": [&"trick", "Trick", 54.0, Vector2(1, 1), Vector2(-256, -92)],
	"shoot": [&"shoot", "Shoot", 54.0, Vector2(1, 1), Vector2(-226, -226)],
	"jump": [&"jump", "Flick", 50.0, Vector2(1, 1), Vector2(-88, -262)], "control": [&"control", "Mod", 46.0, Vector2(1, 1), Vector2(-384, -96)],
	"recall": [&"recall_ball", "Ball", 38.0, Vector2(1, 1), Vector2(-66, -388)], "interact": [&"interact", "Use", 48.0, Vector2(1, 1), Vector2(-366, -214)],
	"pause": [&"pause", "Pause", 38.0, Vector2(1, 0), Vector2(-66, 62)], "book": [&"trickbook", "Tricks", 38.0, Vector2(1, 0), Vector2(-160, 62)],
	"challenges": [&"challenges", "Challenges", 38.0, Vector2(1, 0), Vector2(-254, 62)], "replay": [&"replay", "Replay", 38.0, Vector2(1, 0), Vector2(-348, 62)],
}
const REACH := 1.25  ## a finger this many radii from the middle still means the button
const ICONS := {
	"recall": preload("res://assets/ui/ball.svg"), "pause": preload("res://assets/ui/pause.svg"), "book": preload("res://assets/ui/book.svg"), "challenges": preload("res://assets/ui/challenge.svg"),
	"replay": preload("res://assets/ui/replay.svg"),
}
const FONT := preload("res://assets/fonts/barlow-semibold.ttf")
const NAMES := preload("res://assets/fonts/barlow-condensed-bold.ttf")
const TONES := {"touch": Ui.ACCENT, "trick": Ui.GOOD, "jump": Ui.GOLD, "shoot": Ui.BAD, "interact": Ui.GOLD, "replay": Ui.GOLD}
const SWIPE := 0.0052
const DRAWN: Array[String] = ["touch", "trick", "jump"]  ## buttons that can be drawn on
const TRAIL := 0.45  ## seconds a drawn line stays to be seen

var world: World
var editing := false
var _fingers := {}  ## finger index -> button name, or "" for the camera
var _on := {}  ## Run and Mod: one thumb cannot hold them and press something else, so a tap switches them
var _mod_used := false
var _tilt := Vector2.ZERO  ## of the stick
var _done: Button
var _stale := 0.0  ## seconds until the captions are looked up again
var _give := {}  ## button name -> 0..1, how far it is pushed in
var _faces := {}  ## button name -> its picture: drawn once, then only moved and scaled, as new shapes in every frame are slow on phones
var _knob: Control
var _strokes := {}  ## finger index -> Stroke, for fingers on one of DRAWN
var _trail: Array[Vector3] = []  ## what was drawn last: x, y, and seconds it has been there
var _ink: Control


func _ready() -> void:
	visibility_changed.connect(_release_all)
	Input.use_accumulated_input = false  # one point per frame would cut the corners off what is drawn, or all of it when a phone stutters
	for name: String in BUTTONS:
		_faces[name] = _face(self, _paint.bind(name))
	_ink = _face(self, _paint_trail)
	_knob = _face(_faces.stick, func() -> void:
		_knob.draw_circle(Vector2.ZERO, radius("stick") * 0.44, Color(Ui.ACCENT, 0.72) if _faces.stick.get_meta("on", false) else Color(Ui.TEXT, 0.38), true, -1.0, true))


func _face(parent: Control, paint: Callable) -> Control:
	var f := Control.new()
	f.mouse_filter = MOUSE_FILTER_IGNORE
	f.draw.connect(paint)
	parent.add_child(f)
	return f


func edit(on: bool) -> void:
	editing = on
	_fingers.clear()
	if on:
		_done = Ui.button(self, "Done", edit_finished.emit, "Primary")
		_done.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_done.offset_top = 40
	elif _done:
		_done.queue_free()


func center(name: String) -> Vector2:
	var b: Array = BUTTONS[name]
	var saved: Variant = Settings.values.touch_layout.get(name)
	var offset: Vector2 = b[4] * float(Settings.values.touch_scale)
	if saved is Array and saved.size() == 2 and saved[0] is float and saved[1] is float:
		offset = Vector2(saved[0], saved[1])
	return (size * b[3] + offset).clamp(Vector2(30, 30), size - Vector2(30, 30))


func radius(name: String) -> float:
	return BUTTONS[name][2] * float(Settings.values.touch_scale)


func _shown(name: String) -> bool:
	if editing:
		return true
	if name == "replay":
		return world.replay.offer > 0.0
	if name in ["book", "challenges"] and world.runner.active():  # both are in the pause menu
		return false
	if world.control.benched:  # what would do nothing now is out of the way
		return name in ["touch", "pause"]
	if name == "recall":
		return world.player.play.foe == null
	return name != "interact" or not world.near.is_empty()


func _at(point: Vector2) -> String:
	var best := ""
	var closest := REACH
	for name: String in BUTTONS:
		var d := point.distance_to(center(name)) / radius(name)
		if d < closest and _shown(name) and not name in _fingers.values():
			best = name
			closest = d
	return best


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var finger: int = event.index
	event = make_input_local(event)  # a camera cutout moves this control, and the fingers do not know
	if event is InputEventScreenDrag:
		if not _fingers.has(finger):
			return
		_drag(_fingers[finger], event.position, event.relative)
		_read(finger, event.position)
	elif event.pressed:
		_lift(finger)  # in case its last release got lost
		var name := _at(event.position)
		if editing and name == "":
			return
		_fingers[finger] = name
		if not editing:
			var control := _on.has("control")
			_press(name, event.position)
			if name in DRAWN:
				_strokes[finger] = Stroke.new()
				_strokes[finger].control = control
				_read(finger, event.position)
	elif not _lift(finger):
		return
	get_viewport().set_input_as_handled()


## Follows a finger that may be drawing.
func _read(finger: int, at: Vector2) -> void:
	var stroke: Stroke = _strokes.get(finger)
	if stroke == null:
		return
	var before := stroke.drawing
	var found := stroke.feed(at)
	if not stroke.drawing:
		return
	var name: String = _fingers[finger]
	if not before:
		world.control.sketch(name, stroke.control)
	_trail.append(Vector3(at.x, at.y, 0.0))
	world.control.draw(name, found, stroke.control)
	Progress.data.stats.drawn += found.size()


func _drag(name: String, at: Vector2, by: Vector2) -> void:
	if editing:
		var offset: Vector2 = center(name) + by - size * (BUTTONS[name][3] as Vector2)
		Settings.values.touch_layout[name] = [offset.x, offset.y]
	elif name == "stick":
		_steer((at - center(name)) / radius(name))
	elif name == "":
		world.camera.turn(by * SWIPE * float(Settings.values.swipe_sensitivity))


func _press(name: String, at: Vector2) -> void:
	match name:
		"":
			pass
		"stick":
			_steer((at - center(name)) / radius(name))
		"sprint", "control":
			_mod_used = false
			_switch(name, not _on.has(name))
		_:
			_send(name, true)
			if name in ["touch", "trick", "jump", "shoot"] and _on.has("control"):  # like Shift on a phone keyboard: good for one trick, or as long as it is held
				_mod_used = true
				if not "control" in _fingers.values():
					_switch("control", false)


func _lift(finger: int) -> bool:
	if not _fingers.has(finger):
		return false
	var name: String = _fingers[finger]
	_fingers.erase(finger)
	if editing or name == "":
		return true
	if name == "stick":
		_steer(Vector2.ZERO)
		_switch("sprint", false)
	elif name == "control":
		if _mod_used:
			_switch(name, false)
	elif name != "sprint":
		var stroke: Stroke = _strokes.get(finger)
		_strokes.erase(finger)
		if stroke and stroke.drawing:
			world.control.draw(name, stroke.finish(), stroke.control)
			world.player.play.lift(name)
			_trail.append(Vector3.INF)
		_send(name, false)
	return true


func _steer(tilt: Vector2) -> void:
	_tilt = tilt.limit_length()
	for way: Array in [[&"move_left", -_tilt.x], [&"move_right", _tilt.x], [&"move_forward", -_tilt.y], [&"move_back", _tilt.y]]:
		if way[1] > 0.0:
			Input.action_press(way[0], way[1])
		else:
			Input.action_release(way[0])


func _switch(name: String, on: bool) -> void:
	if on == _on.has(name):
		return
	if on:
		_on[name] = true
	else:
		_on.erase(name)
	_send(name, on)


func _send(name: String, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = BUTTONS[name][0]
	e.pressed = pressed
	e.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(e)


func _release_all() -> void:
	for finger: int in _fingers.keys():
		_lift(finger)
	for name: String in _on.keys():
		_switch(name, false)


func _process(delta: float) -> void:
	if world == null or not is_visible_in_tree():
		return
	_stale -= delta
	var look_up := _stale < 0.0
	if look_up:
		_stale = 0.1
	for name: String in BUTTONS:
		var f: Control = _faces[name]
		var down := name in _fingers.values()
		_give[name] = move_toward(_give.get(name, 0.0), 1.0 if down else 0.0, delta / (0.04 if down else 0.16))
		f.visible = _shown(name)
		f.position = center(name)
		f.scale = Vector2.ONE * (1.0 - 0.09 * ease(_give[name], 0.5))
		var above: String = caption(name) if look_up else f.get_meta("above", "")
		var on: bool = down or _on.has(name)
		if on != f.get_meta("on", false) or above != f.get_meta("above", "") or radius(name) != f.get_meta("radius", 0.0) or editing != f.get_meta("editing", false):
			f.set_meta("on", on)
			f.set_meta("above", above)
			f.set_meta("radius", radius(name))
			f.set_meta("editing", editing)
			f.queue_redraw()
			_knob.queue_redraw()
	_knob.position = _tilt * radius("stick") * 0.62
	if not _trail.is_empty():
		for i in _trail.size():
			_trail[i].z += delta
		while not _trail.is_empty() and _trail[0].z > TRAIL:
			_trail.pop_front()
		_ink.queue_redraw()


## The line under the thumb, thin and gone at its old end.
func _paint_trail() -> void:
	for i in range(1, _trail.size()):
		var a := _trail[i - 1]
		var b := _trail[i]
		if a == Vector3.INF or b == Vector3.INF:
			continue
		var fresh := 1.0 - a.z / TRAIL
		_ink.draw_line(Vector2(a.x, a.y), Vector2(b.x, b.y), Color(Ui.ACCENT, fresh), 3.0 + 7.0 * fresh, true)


## What a button does right now, written above it.
func caption(name: String) -> String:
	var play := world.player.play
	if not Settings.values.hints or editing or not name in ["touch", "trick", "jump", "shoot"]:
		return ""
	if world.control.benched:
		return "Faster" if name == "touch" else ""
	if play.foe and play.hands_off:
		return "Tackle" if name in ["touch", "shoot"] else ""
	if name == "jump" and (play.mode == Freestyle.Mode.FREE or play.mode == Freestyle.Mode.GROUND and world.player.velocity.length() > 3.8):
		return "Jump"
	if name == "touch" and play.fresh_drop():
		return "Again"
	if play.mode == Freestyle.Mode.FREE:
		return ""
	if name == "shoot" and (play.mode == Freestyle.Mode.GROUND or play.mode == Freestyle.Mode.STALL and play.stall_part == &"sole") and not _on.has("control"):
		return "Through the legs" if play.foe and world.runner.objective.panna_on(0) else "Tap pass, hold shot"
	if name == "touch":
		if play.mode == Freestyle.Mode.GROUND:
			return "Knock it on" if world.player.wish.length() > 0.1 and not _on.has("control") else "Foot on it"
		if play.mate and play.mode == Freestyle.Mode.AIR and not _on.has("control"):
			return "Pass over"
		if play.mode == Freestyle.Mode.STALL:
			return "Set down" if _on.has("control") and play.stall_part == &"foot" else "Pop up"
	if name == "trick" and play.sketched():
		return play.sketched()
	if name == "trick" and play.mode == Freestyle.Mode.AIR and Progress.data.stats.drawn < 3:  # until it is known
		return "Draw a circle"
	var trick := play.preview(name, _on.has("control"), PlayerInput.direction())
	return trick.title if trick else ""


func _paint(name: String) -> void:
	var f: Control = _faces[name]
	var r := radius(name)
	var on: bool = f.get_meta("on", false)
	if name == "stick":
		f.draw_circle(Vector2.ZERO, r, Color(Ui.INK, 0.34), true, -1.0, true)
		f.draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(Ui.TEXT, 0.9 if on or editing else 0.45), 2.5, true)
		for i in 4:  # it goes everywhere, but this says what it is
			var way := Vector2.from_angle(TAU * i / 4.0)
			f.draw_polyline(PackedVector2Array([way * r * 0.80 + way.orthogonal() * r * 0.09, way * r * 0.89, way * r * 0.80 - way.orthogonal() * r * 0.09]), Color(Ui.TEXT, 0.7), 3.0, true)
		return
	var main := name == "touch"
	var tone: Color = TONES.get(name, Ui.TEXT)
	f.draw_circle(Vector2.ZERO, r, Color(Ui.TEXT if main else tone, 0.95) if on else Color(Ui.ACCENT, 0.9) if main else Color(Ui.INK, 0.58), true, -1.0, true)
	f.draw_arc(Vector2.ZERO, r - 1.5, 0, TAU, 48, Color(tone, 1.0 if on or editing else 0.75), 3.0, true)
	if main:
		f.draw_arc(Vector2.ZERO, r + 5.0, 0, TAU, 56, Color(Ui.ACCENT, 0.45), 2.0, true)
	if ICONS.has(name):
		f.draw_texture_rect(ICONS[name], Rect2(-Vector2(r, r) * 0.46, Vector2(r, r) * 0.92), false, Ui.INK if on else Color(Ui.TEXT, 0.95))
		return
	var above: String = f.get_meta("above", "")
	if above:
		var at := Vector2(-FONT.get_string_size(above, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 2.0, -r - 9.0)
		f.draw_string_outline(FONT, at, above, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(Ui.INK, 0.7))
		f.draw_string(FONT, at, above, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ui.TEXT)
	var font_size := int(clampf(r * 0.54, 16.0, 34.0))
	var text := String(BUTTONS[name][1]).to_upper()
	var width := NAMES.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	f.draw_string(NAMES, Vector2(-width / 2.0, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Ui.INK if on or main else Ui.TEXT)
