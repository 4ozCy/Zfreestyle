extends Node
## Player preferences: stored in user://settings.json, applied to the renderer, audio buses and input map.

signal changed(key: String)
signal device_changed

const PATH := "user://settings.json"
const VERSION := 2
const DEFAULTS := {
	"version": VERSION,
	"assist": 1, "hints": true,
	"swipe_sensitivity": 1.0, "stick_sensitivity": 1.0, "invert_y": false, "camera_distance": 4.2, "camera_motion": 1.0, "ball_camera": true, "recenter": true,
	"master": 0.9, "music": 0.55, "effects": 0.9, "environment": 0.7,
	"ui_size": 2, "shadows": 0, "effects_quality": 1, "auto_quality": true, "auto_level": 3, "render_scale": 0.6, "show_fps": false, "show_physics": false,
	"unlock_all": false, "vibration": true, "touch_scale": 1.0, "touch_layout": {},
	"shortcuts": ["around_the_world", "crossover", "elastico"],
	"bindings": {},
}
const LINES: Array[int] = [1000, 880, 780, 690, 610, 540, 470, 400]  ## height of the 3D picture on each automatic level, see AutoQuality
const COARSE := 620.0  ## 3D pictures this small belong to slow phones: they get the interface in 900 lines too, whatever the screen has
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

var _default_events := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in ACTIONS:
		_default_events[a] = InputMap.action_get_events(a)
	reload()


func reload() -> void:
	values = SaveFile.read(path, DEFAULTS)
	if values.version < 2:  # these were too much for most phones
		for key: String in ["shadows", "effects_quality", "render_scale"]:
			values[key] = DEFAULTS[key]
		values.version = VERSION
	values.auto_level = clampi(values.auto_level, 0, LINES.size() - 1)
	for key: String in ["assist", "ui_size", "shadows", "effects_quality"]:
		values[key] = clampi(values[key], 0, 2)
	for key: String in ["master", "music", "effects", "environment", "camera_motion"]:
		values[key] = clampf(values[key], 0.0, 1.0)
	if values.shortcuts.size() != DEFAULTS.shortcuts.size():
		values.shortcuts = DEFAULTS.shortcuts.duplicate()
	values.render_scale = clampf(values.render_scale, 0.35, 1.0)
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


## Height of the 3D picture in pixels.
func lines() -> float:
	return minf(LINES[values.auto_level], get_window().size.y) if values.auto_quality else values.render_scale * get_window().size.y


func _resolution() -> void:
	var window := get_window()
	var fine := lines() > COARSE or window.size.y <= window.content_scale_size.y
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if fine else Window.CONTENT_SCALE_MODE_VIEWPORT
	window.scaling_3d_scale = clampf(lines() / maxf(window.size.y if fine else window.get_visible_rect().size.y, 1.0), 0.3, 1.0)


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
			_resolution()
		"render_scale", "auto_quality", "auto_level":
			_resolution()
		"shadows":
			RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][values.shadows], true)
			RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][values.shadows])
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
