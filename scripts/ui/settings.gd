extends Screen
## Settings as tables: [key, title, kind, ...]. Changes apply at once and are saved when the screen closes.

const PAGES := {
	"Gameplay": [
		["assist", "Timing help", "choice", ["Relaxed", "Standard", "Pro"], "Relaxed widens every timing window and steadies stalls."],
		["hints", "Button hints and timing ring", "toggle"],
		["camera_distance", "Camera distance", "range", 2.4, 7.0, 0.1],
		["ball_camera", "Frame the ball while juggling", "toggle"],
		["recenter", "Turn the camera behind you while running", "toggle"],
		["camera_motion", "Camera motion", "range", 0.0, 1.0, 0.05],
		["show_fps", "Show frame rate", "toggle"],
	],
	"Controls": [
		["mouse_sensitivity", "Mouse sensitivity", "range", 0.2, 3.0, 0.05],
		["stick_sensitivity", "Stick sensitivity", "range", 0.2, 3.0, 0.05],
		["invert_y", "Invert vertical look", "toggle"],
	],
	"Sound": [
		["master", "Master volume", "range", 0.0, 1.0, 0.05],
		["music", "Music", "range", 0.0, 1.0, 0.05],
		["effects", "Effects", "range", 0.0, 1.0, 0.05],
		["environment", "City, sea and crowd", "range", 0.0, 1.0, 0.05],
	],
	"Graphics": [
		["ui_size", "Interface size", "choice", ["Small", "Normal", "Large"]],
		["window_mode", "Window", "choice", ["Windowed", "Borderless", "Fullscreen"]],
		["resolution", "Window size", "choice", []],
		["vsync", "VSync", "toggle"],
		["render_scale", "3D resolution", "range", 0.5, 1.0, 0.05],
		["shadows", "Shadows", "choice", ["Low", "Medium", "High"]],
		["effects_quality", "Effects", "choice", ["Low", "Medium", "High"], "Edge smoothing, particles and how many people are about."],
	],
	"Touch": [
		["touch_controls", "On-screen controls", "choice", ["Automatic", "Always", "Never"]],
		["touch_scale", "Button size", "range", 0.7, 1.5, 0.05],
	],
}

var _content: VBoxContainer
var _tabs: HBoxContainer
var _listening := ""
var _cap: Button


func setup(_args: Dictionary) -> void:
	var body := page("Settings")
	var column := Ui.column(body, 18)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs = Ui.row(column, 0)
	var group := ButtonGroup.new()
	for name: String in PAGES:
		var b := Ui.button(_tabs, name, _show.bind(name), "Tab")
		b.toggle_mode = true
		b.button_group = group
	_tabs.get_child(0).button_pressed = true
	_content = Ui.scroll(column, 6)
	_show("Gameplay")


func _show(name: String) -> void:
	_listening = ""
	Ui.clear(_content)
	for r: Array in PAGES[name]:
		if r[0] in ["window_mode", "resolution"] and (OS.has_feature("mobile") or OS.has_feature("web")):
			continue
		_setting(r)
	match name:
		"Gameplay":
			var line := _row("Saved progress")
			Ui.button(line, "Reset progress", _reset)
		"Controls":
			_bindings()
		"Touch":
			var line := _row("Button positions")
			Ui.button(line, "Move buttons", interface.edit_touch)
			Ui.button(line, "Default positions", func() -> void:
				Settings.set_value("touch_layout", {})
				Events.notice.emit("Button positions are back to default"))


func _row(title: String, note := "") -> HBoxContainer:
	var r := Ui.row(_content, 14)
	r.custom_minimum_size.y = 50
	var v := Ui.column(r, 0)
	v.custom_minimum_size.x = 520
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	Ui.label(v, title)
	if note:
		Ui.label(v, note, "Small")
	return r


func _setting(r: Array) -> void:
	var key: String = r[0]
	var line := _row(r[1], r[4] if r[2] == "choice" and r.size() > 4 else "")
	match r[2]:
		"toggle":
			Choice.add(line, ["Off", "On"], int(Settings.values[key]), func(i: int) -> void: Settings.set_value(key, i == 1))
		"choice":
			var names: Array = r[3] if key != "resolution" else Settings.RESOLUTIONS.map(func(v: Vector2i) -> String: return "%d × %d" % [v.x, v.y])
			Choice.add(line, names, Settings.values[key], func(i: int) -> void: Settings.set_value(key, i))
		"range":
			var s := HSlider.new()
			s.min_value = r[3]
			s.max_value = r[4]
			s.step = r[5]
			s.value = Settings.values[key]
			s.custom_minimum_size = Vector2(300, 32)
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(s)
			var l := Ui.label(line, "", "Muted")
			l.custom_minimum_size.x = 60
			var show_value := func(v: float) -> void: l.text = "%d%%" % roundi(v * 100) if r[4] <= 1.0 else "%.1f" % v
			show_value.call(s.value)
			s.value_changed.connect(func(v: float) -> void:
				Settings.set_value(key, v)
				show_value.call(v))


# --- bindings ----------------------------------------------------------------------------------------
func _bindings() -> void:
	var head := _row("")
	Ui.label(head, "Keyboard and mouse", "Accent").custom_minimum_size.x = 220
	Ui.label(head, "Gamepad", "Accent")
	for action: String in Settings.ACTIONS:
		var line := _row(Settings.ACTIONS[action])
		for pad in [false, true]:
			var b := Button.new()
			b.text = Settings.key_name(action, pad)
			b.custom_minimum_size = Vector2(220, 42)
			b.pressed.connect(_listen.bind(action, b))
			line.add_child(b)
	var line := _row("")
	Ui.button(line, "Default controls", func() -> void:
		Settings.reset_bindings()
		_show("Controls"))


func _listen(action: String, cap: Button) -> void:
	_listening = action
	_cap = cap
	cap.text = "Press a key or button…"


func _input(event: InputEvent) -> void:
	if _listening == "" or not event.is_pressed() or event.is_echo():
		return
	var motion := event as InputEventJoypadMotion
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or motion and absf(motion.axis_value) > 0.6):
		return
	get_viewport().set_input_as_handled()
	var action := _listening
	_listening = ""
	if event is InputEventKey and event.keycode == KEY_ESCAPE and action != "pause":
		_show("Controls")
		return
	var stolen := Settings.rebind(action, event)
	if stolen:
		Events.notice.emit("%s no longer has this input" % Settings.ACTIONS[stolen])
	var at := (_content.get_parent() as ScrollContainer).scroll_vertical
	_show("Controls")
	await get_tree().process_frame
	(_content.get_parent() as ScrollContainer).scroll_vertical = at


func _reset() -> void:
	interface.ask("Reset all progress?", "Tier, coins, tricks, challenges, places and clothes go back to the start. Settings stay. This cannot be undone.", "Reset", func() -> void:
		Progress.reset()
		if interface.playing():
			interface.to_menu()
		Events.notice.emit("Progress has been reset"))


func first_focus() -> Control:
	return _tabs.get_child(0)
