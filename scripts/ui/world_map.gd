extends Screen
## The city plan: places found, open challenges, benches. Found places can be travelled to.

var _view: MapView
var _side: VBoxContainer
var _pins: Array[Button] = []


func setup(_args: Dictionary) -> void:
	var body := page("World Map", "%d of %d places found" % [Progress.data.places.size(), Places.SPOTS.size()])
	var frame := Control.new()
	frame.clip_contents = true
	frame.resized.connect(func() -> void: frame.custom_minimum_size.x = minf(frame.size.y * 1.14, size.x - 540.0))  # leaves room for the details
	body.add_child(frame)
	_view = MapView.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.zoom = 1.14
	_view.origin = Vector2(0, 14)
	frame.add_child(_view)
	_view.gui_input.connect(_tap)
	_side = Ui.panel(body)
	_side.get_parent().custom_minimum_size.x = 420
	_side.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.get_parent().size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for c in ChallengeLibrary.all():
		if Progress.open(c):
			_pin(c.at, "challenge", Ui.GOOD if Progress.passed(c.id) else Ui.ACCENT, 22, _show_challenge.bind(c), c.title)
	for id: String in Places.RESTS:
		_pin(Places.RESTS[id], "bench", Ui.TEXT, 20, _tell.bind("Bench", "Sitting down here moves the day on to the next light."), "Bench")
	for id: String in Places.SPOTS:
		var found: bool = Progress.knows(id)
		_pin(Places.SPOTS[id][1], "pin", Ui.TEXT if found else Color(1, 1, 1, 0.35), 32 if found else 22, _show_place.bind(id), Places.SPOTS[id][0] if found else "Not found yet")
	if interface.playing():
		var me := Ui.picture(_view, "player", 30, Ui.GOLD)
		me.pivot_offset = Vector2(15, 15)
		me.rotation = PI - interface.world.player.heading
		_view.resized.connect(func() -> void: me.position = _view.place(interface.world.player.global_position) - Vector2(15, 15))
	_legend()


func _pin(at: Vector3, icon: String, color: Color, size_px: float, pressed: Callable, tip: String) -> void:
	var b := Button.new()
	b.theme_type_variation = "Row"
	b.icon = Ui.icon(icon)
	b.expand_icon = true
	for s: String in ["icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color"]:
		b.add_theme_color_override(s, color if s == "icon_normal_color" else color.lightened(0.3))
	for s: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(Ui.INK, 0.0 if s == "normal" else 0.75)
		box.set_corner_radius_all(8)
		box.set_content_margin_all(3)
		b.add_theme_stylebox_override(s, box)
	b.custom_minimum_size = Vector2(size_px + 8, size_px + 8)
	b.size = b.custom_minimum_size
	b.tooltip_text = tip
	b.pressed.connect(pressed)
	b.focus_entered.connect(pressed)
	_view.add_child(b)
	_pins.append(b)
	var lift := Vector2(0.5, 0.92 if icon == "pin" else 0.5)
	_view.resized.connect(func() -> void: b.position = _view.place(at) - b.size * lift)


## Pins are smaller than a fingertip: a tap beside one means the nearest.
func _tap(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var far := func(b: Button) -> float: return (b.position + b.size / 2.0).distance_to(event.position)
	var pin: Button = _pins.reduce(func(a: Button, b: Button) -> Button: return a if far.call(a) <= far.call(b) else b)
	if far.call(pin) < 60.0:
		pin.pressed.emit()


func _legend() -> void:
	_tell("Port Solana", "Pick a pin for details. Places you have found are open for travel; the faint pins are still waiting.")
	for l: Array in [["pin", Ui.TEXT, "Place"], ["challenge", Ui.ACCENT, "Challenge"], ["challenge", Ui.GOOD, "Passed"], ["bench", Ui.TEXT, "Bench"], ["player", Ui.GOLD, "You"]]:
		var r := Ui.row(_side, 12)
		Ui.picture(r, l[0], 22, l[1])
		Ui.label(r, l[2], "Muted")
	Ui.label(_side, "Golden balls: %d of %d" % [Progress.data.pickups.size(), Places.PICKUPS.size()], "Muted")


func _tell(title: String, text: String) -> void:
	Ui.clear(_side)
	Ui.label(_side, title, "Heading")
	Ui.paragraph(_side, text, "", 370)


func _show_place(id: String) -> void:
	if not Progress.knows(id):
		_tell("Not found yet", "Somewhere in %s. Go and look." % Places.DISTRICTS[Places.district(Places.SPOTS[id][1])].title)
		return
	_tell(Places.SPOTS[id][0], Places.SPOTS[id][3])
	if id in ["rooftop"] and Progress.open_tier() < Places.ROOFTOP_TIER:
		return
	Ui.button(_side, "Travel here", _travel.bind(id), "Primary")


func _travel(id: String) -> void:
	if interface.playing() and interface.world.runner.active():
		interface.ask("Leave the challenge?", "Travelling ends the running challenge.", "Travel", interface.travel.bind(id))
	else:
		interface.travel(id)


func _show_challenge(c: Challenge) -> void:
	Ui.clear(_side)
	Ui.label(_side, Challenge.KIND_NAMES[c.kind], "Accent")
	Ui.label(_side, c.title, "Heading")
	Ui.paragraph(_side, c.brief, "", 370)
	Ui.label(_side, c.reward_text(), "Muted")
	Ui.button(_side, "Go there and start", interface.start.bind(c), "Primary")


func first_focus() -> Control:
	return _pins[-Places.SPOTS.size()]
