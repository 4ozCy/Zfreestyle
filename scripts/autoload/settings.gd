extends Node
## Player preferences: stored in user://settings.json, applied to the window, renderer, audio buses and input map.

signal changed(key: String)
signal device_changed

const PATH := "user://settings.json"
const VERSION := 1
const DEFAULTS := {
	"version": VERSION,
	"assist": 1, "hints": true,
	"mouse_sensitivity": 1.0, "stick_sensitivity": 1.0, "invert_y": false, "camera_distance": 4.2, "camera_motion": 1.0, "ball_camera": true, "recenter": true,
	"master": 0.9, "music": 0.55, "effects": 0.9, "environment": 0.7,
	"ui_size": 1, "window_mode": 0, "resolution": 2, "vsync": true, "shadows": 2, "effects_quality": 2, "render_scale": 1.0, "show_fps": false,
	"touch_controls": 0, "touch_scale": 1.0, "touch_layout": {},
	"shortcuts": ["around_the_world", "crossover", "elastico", "foot_stall"],
	"bindings": {},
}
const MOBILE := {"ui_size": 2, "shadows": 0, "effects_quality": 1, "render_scale": 0.8}
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const UI_SIZES: Array[float] = [0.85, 1.0, 1.2]
const BUSES := {"master": "Master", "music": "Music", "effects": "Effects", "environment": "Environment"}
## Actions the player may rebind, with their names on screen.
const ACTIONS := {
	"move_forward": "Move forward", "move_back": "Move back", "move_left": "Move left", "move_right": "Move right",
	"sprint": "Sprint", "jump": "Jump / flick", "touch": "Touch / strike", "trick": "Trick", "control": "Control modifier",
	"interact": "Interact", "recall_ball": "Recall ball", "recenter_camera": "Recentre camera", "trickbook": "Trickbook",
	"world_map": "World map", "pause": "Pause", "shortcut_1": "Shortcut 1", "shortcut_2": "Shortcut 2", "shortcut_3": "Shortcut 3", "shortcut_4": "Shortcut 4",
}
const JOY_BUTTONS: Array[String] = ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB", "D-pad up", "D-pad down", "D-pad left", "D-pad right"]

enum Device { KEYBOARD, GAMEPAD, TOUCH }

var values := {}
var device := Device.KEYBOARD
var path := PATH

var _default_events := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in ACTIONS:
		_default_events[a] = InputMap.action_get_events(a)
	if touch_available():
		device = Device.TOUCH
	reload()


func reload() -> void:
	var defaults := DEFAULTS.duplicate(true)
	if OS.has_feature("mobile"):  # phones start light and may be turned up
		defaults.merge(MOBILE, true)
	values = SaveFile.read(path, defaults)
	for key: String in ["assist", "ui_size", "window_mode", "shadows", "effects_quality", "touch_controls"]:
		values[key] = clampi(values[key], 0, 2)
	values.resolution = clampi(values.resolution, 0, RESOLUTIONS.size() - 1)
	for key: String in ["master", "music", "effects", "environment", "camera_motion"]:
		values[key] = clampf(values[key], 0.0, 1.0)
	if values.shortcuts.size() != 4:
		values.shortcuts = DEFAULTS.shortcuts.duplicate()
	values.render_scale = clampf(values.render_scale, 0.5, 1.0)
	_apply_bindings()
	for key: String in values:
		_apply(key)


func get_value(key: String) -> Variant:
	return values[key]


func set_value(key: String, value: Variant) -> void:
	values[key] = value
	_apply(key)
	changed.emit(key)


func save() -> void:
	SaveFile.write(path, values)


func touch_available() -> bool:
	return DisplayServer.is_touchscreen_available()


func use_touch() -> bool:
	return values.touch_controls == 1 or values.touch_controls == 0 and device == Device.TOUCH


func _apply(key: String) -> void:
	var headless := DisplayServer.get_name() == "headless"
	match key:
		"master", "music", "effects", "environment":
			var bus := AudioServer.get_bus_index(BUSES[key])
			if bus >= 0:
				AudioServer.set_bus_volume_linear(bus, values[key])
				AudioServer.set_bus_mute(bus, values[key] <= 0.001)
		"window_mode", "resolution":
			if headless or OS.has_feature("mobile") or OS.has_feature("web"):
				return
			var w := get_window()
			w.mode = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN][values.window_mode]
			if values.window_mode == 0:
				var fit := DisplayServer.screen_get_usable_rect(w.current_screen).size
				var size := RESOLUTIONS[values.resolution]
				if size.x > fit.x or size.y > fit.y:
					size = Vector2i(Vector2(size) * minf(float(fit.x) / size.x, float(fit.y) / size.y) * 0.95)
				w.size = size
				w.move_to_center()
		"vsync":
			if not headless:
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
		"ui_size":
			get_window().content_scale_factor = UI_SIZES[values.ui_size]
		"render_scale":
			get_viewport().scaling_3d_scale = values.render_scale
		"shadows":
			RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][values.shadows], true)
			RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][values.shadows])
		"effects_quality":
			get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][values.effects_quality]


# --- bindings -----------------------------------------------------------------------------
func _apply_bindings() -> void:
	for action: String in ACTIONS:
		var events: Array = _default_events[action]
		if values.bindings.get(action) is Array:
			events = values.bindings[action].map(_decode).filter(func(e: InputEvent) -> bool: return e != null)
		InputMap.action_erase_events(action)
		for e: InputEvent in events:
			InputMap.action_add_event(action, e)


## Rebinds the keyboard/mouse or the gamepad side of an action. Returns the action that lost this input, if any.
func rebind(action: String, event: InputEvent) -> String:
	var stolen := ""
	for other: String in ACTIONS:
		for e in InputMap.action_get_events(other):
			if other != action and e.is_match(event):
				InputMap.action_erase_event(other, e)
				stolen = other
				_store(other)
	for e in InputMap.action_get_events(action):
		if _is_pad(e) == _is_pad(event):
			InputMap.action_erase_event(action, e)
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


static func _is_pad(e: InputEvent) -> bool:
	return e is InputEventJoypadButton or e is InputEventJoypadMotion


static func _encode(e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		return {"key": e.physical_keycode if e.physical_keycode else e.keycode}
	if e is InputEventMouseButton:
		return {"mouse": e.button_index}
	if e is InputEventJoypadButton:
		return {"pad": e.button_index}
	if e is InputEventJoypadMotion:
		return {"axis": e.axis, "sign": signf(e.axis_value)}
	return {}


static func _decode(d: Variant) -> InputEvent:
	if not d is Dictionary:
		return null
	if d.has("key"):
		var k := InputEventKey.new()
		k.physical_keycode = int(d.key) as Key
		return k
	if d.has("mouse"):
		var m := InputEventMouseButton.new()
		m.button_index = int(d.mouse) as MouseButton
		return m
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
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		now = Device.TOUCH
	elif event is InputEventKey or event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		now = Device.KEYBOARD
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		now = Device.GAMEPAD
	if now != device:
		device = now
		device_changed.emit()


func key_name(action: String, pad := device == Device.GAMEPAD) -> String:
	for e in InputMap.action_get_events(action):
		if _is_pad(e) == pad:
			return event_name(e)
	return "—"


static func event_name(e: InputEvent) -> String:
	if e is InputEventKey:
		var code: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if e.physical_keycode and DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		return OS.get_keycode_string(code)
	if e is InputEventMouseButton:
		return {1: "LMB", 2: "RMB", 3: "MMB", 4: "Wheel up", 5: "Wheel down"}.get(e.button_index, "Mouse %d" % e.button_index)
	if e is InputEventJoypadButton:
		return JOY_BUTTONS[e.button_index] if e.button_index < JOY_BUTTONS.size() else "Button %d" % e.button_index
	if e is InputEventJoypadMotion:
		return {0: "Left stick", 1: "Left stick", 2: "Right stick", 3: "Right stick", 4: "LT", 5: "RT"}.get(e.axis, "Axis %d" % e.axis)
	return ""
