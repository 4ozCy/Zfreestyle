extends Node
## Player preferences: stored in user://settings.json, applied to the renderer, audio buses and input map.

signal changed(key: String)
signal device_changed

const PATH := "user://settings.json"
const VERSION := 3
const DEFAULTS := {
	"version": VERSION,
	"assist": 1, "hints": true,
	"swipe_sensitivity": 1.0, "stick_sensitivity": 1.0, "invert_y": false, "camera_distance": 4.2, "camera_motion": 1.0, "ball_camera": true, "recenter": true,
	"master": 0.9, "music": 0.55, "effects": 0.9, "environment": 0.7,
	"ui_size": 2, "effects_quality": 1, "auto_quality": true, "auto_level": 3, "render_scale": 0.7, "show_fps": false, "show_physics": false,
	"unlock_all": false, "vibration": true, "touch_scale": 1.0, "touch_layout": {},
	"shortcuts": ["around_the_world", "crossover", "elastico"],
	"bindings": {},
}
const LINES: Array[int] = [1080, 960, 850, 720, 640, 570, 510]  ## height of the picture on each automatic level, see AutoQuality
const FEWEST := 480  ## lines the interface can still be read in
const UI_SIZES: Array[float] = [0.85, 1.0, 1.2]
const BUSES := {"master": "Master", "music": "Music", "effects": "Effects", "environment": "Environment"}
## Gamepad actions the player may rebind, with their names on screen.
const ACTIONS := {
	"move_forward": "Move forward", "move_back": "Move back", "move_left": "Move left", "move_right": "Move right",
	"sprint": "Sprint", "jump": "Jump / flick", "touch": "Touch / strike", "trick": "Trick", "control": "Control modifier",
	"interact": "Interact", "recall_ball": "Recall ball", "recenter_camera": "Recentre camera", "trickbook": "Trickbook",
	"world_map": "World map", "pause": "Pause", "shortcut_1": "Shortcut 1", "shortcut_2": "Shortcut 2", "shortcut_3": "Shortcut 3",
}
const JOY_BUTTONS: Array[String] = ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB", "D-pad up", "D-pad down", "D-pad left", "D-pad right"]

enum Device { TOUCH, GAMEPAD }

var values := {}
var device := Device.TOUCH
var path := PATH
var held_lines := 0:  ## a height that goes before the settings, for the speed test
	set(value):
		held_lines = value
		_resolution()

var _default_events := {}
var _look := 0.0  ## seconds until the size of the screen is looked at again


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().window_input.connect(Phone.fit)
	for a: String in ACTIONS:
		_default_events[a] = InputMap.action_get_events(a)
	reload()


func reload() -> void:
	values = SaveFile.read(path, DEFAULTS)
	if values.version < 3:  # these were too much for most phones, and the resolution means the whole picture now
		for key: String in ["effects_quality", "render_scale", "auto_quality", "auto_level"]:
			values[key] = DEFAULTS[key]
		values.version = VERSION
	values.auto_level = clampi(values.auto_level, 0, LINES.size() - 1)
	for key: String in ["assist", "ui_size", "effects_quality"]:
		values[key] = clampi(values[key], 0, 2)
	for key: String in ["master", "music", "effects", "environment", "camera_motion"]:
		values[key] = clampf(values[key], 0.0, 1.0)
	if values.shortcuts.size() != DEFAULTS.shortcuts.size():
		values.shortcuts = DEFAULTS.shortcuts.duplicate()
	values.render_scale = clampf(values.render_scale, 0.45, 1.0)
	values.touch_scale = clampf(values.touch_scale, 0.7, 1.5)
	_apply_bindings()
	for key: String in values:
		_apply(key)


func get_value(key: String) -> Variant:
	return values[key]


func set_value(key: String, value: Variant) -> void:
	values[key] = value
	_apply(key)
	changed.emit(key)


## Height of the picture in pixels.
func lines() -> int:
	var full := Phone.screen().y
	var want: int = held_lines if held_lines else LINES[values.auto_level] if values.auto_quality else roundi(values.render_scale * full)
	return mini(maxi(want, FEWEST), full)


## The first automatic level that is not finer than the screen.
func finest() -> int:
	var i := 0
	while i < LINES.size() - 1 and LINES[i + 1] >= Phone.screen().y:
		i += 1
	return i


func _resolution() -> void:
	if Phone.here():
		Phone.draw_in(lines())
	else:  # without a phone only the 3D part gets coarser
		get_window().scaling_3d_scale = clampf(lines() / maxf(get_window().size.y, 1.0), 0.3, 1.0)


func _process(delta: float) -> void:
	_look -= delta
	if _look < 0.0:  # system bars come and go, and the view changes with them
		_look = 1.0
		_resolution()


func save() -> void:
	SaveFile.write(path, values)


func use_touch() -> bool:
	return device == Device.TOUCH


func _apply(key: String) -> void:
	match key:
		"master", "music", "effects", "environment":
			var bus := AudioServer.get_bus_index(BUSES[key])
			if bus >= 0:
				AudioServer.set_bus_volume_linear(bus, values[key])
				AudioServer.set_bus_mute(bus, values[key] <= 0.001)
		"ui_size":
			get_window().content_scale_factor = UI_SIZES[values.ui_size]
		"render_scale", "auto_quality", "auto_level":
			_resolution()
		"effects_quality":
			get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][values.effects_quality]


# --- bindings -----------------------------------------------------------------------------
func _apply_bindings() -> void:
	for action: String in ACTIONS:
		var events: Array = _default_events[action]
		if values.bindings.get(action) is Array:
			events = values.bindings[action].map(_decode).filter(func(e: InputEvent) -> bool: return e != null)
		InputMap.action_erase_events(action)
		for e: InputEvent in events:
			InputMap.action_add_event(action, e)


## Puts an action on another gamepad input. Returns the action that lost this input, if any.
func rebind(action: String, event: InputEvent) -> String:
	var stolen := ""
	for other: String in ACTIONS:
		for e in InputMap.action_get_events(other):
			if other != action and e.is_match(event):
				InputMap.action_erase_event(other, e)
				stolen = other
				_store(other)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	_store(action)
	changed.emit("bindings")
	return stolen


func reset_bindings() -> void:
	values.bindings = {}
	_apply_bindings()
	changed.emit("bindings")


func _store(action: String) -> void:
	values.bindings[action] = InputMap.action_get_events(action).map(_encode)


static func _encode(e: InputEvent) -> Dictionary:
	if e is InputEventJoypadButton:
		return {"pad": e.button_index}
	if e is InputEventJoypadMotion:
		return {"axis": e.axis, "sign": signf(e.axis_value)}
	return {}


static func _decode(d: Variant) -> InputEvent:
	if not d is Dictionary:
		return null
	if d.has("pad"):
		var b := InputEventJoypadButton.new()
		b.button_index = int(d.pad) as JoyButton
		return b
	if d.has("axis"):
		var a := InputEventJoypadMotion.new()
		a.axis = int(d.axis) as JoyAxis
		a.axis_value = float(d.get("sign", 1.0))
		return a
	return null


# --- names of inputs, for hints and the rebinding screen --------------------------------------
func _input(event: InputEvent) -> void:
	var now := device
	if event is InputEventScreenTouch:
		now = Device.TOUCH
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.4 and Input.is_joy_known(event.device):  # some phones list a sensor as a gamepad
		now = Device.GAMEPAD
	if now != device:
		device = now
		device_changed.emit()


func key_name(action: String) -> String:
	var events := InputMap.action_get_events(action)
	return "—" if events.is_empty() else event_name(events[0])


static func event_name(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		return JOY_BUTTONS[e.button_index] if e.button_index < JOY_BUTTONS.size() else "Button %d" % e.button_index
	if e is InputEventJoypadMotion:
		return {0: "Left stick", 1: "Left stick", 2: "Right stick", 3: "Right stick", 4: "LT", 5: "RT"}.get(e.axis, "Axis %d" % e.axis)
	return ""
