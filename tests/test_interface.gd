extends "res://tests/test_case.gd"
## Every screen opens from the menu and from the pause menu, every button does something, back always leads back.

var world: World
var ui: Interface


func _open() -> void:
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	ui = world.get_node("Interface")
	await seconds(0.3)


func _buttons(s: Node) -> Array[Button]:
	var out: Array[Button] = []
	out.assign(s.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree()))
	return out


func _press(text: String) -> bool:
	for b in _buttons(ui.stack[-1]):
		if b.text == text:
			b.pressed.emit()
			await seconds(0.6)
			return true
	return false


func _key(action: String) -> void:
	for on: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = on
		Input.parse_input_event(e)
		await get_tree().process_frame
	await seconds(0.2)


func test_no_dead_buttons() -> void:
	Progress.reset()
	await _open()
	for mode in 2:
		if mode == 1:
			world.enter()
			ui.close_all()
		for name: String in ["menu", "pause", "trickbook", "challenges", "card", "wardrobe", "map", "stats", "settings"]:
			if name == "pause" and mode == 0 or name == "menu" and mode == 1:
				continue
			var s := ui.open(name, {"challenge": ChallengeLibrary.find(&"first_touches")} if name == "card" else {})
			await seconds(0.2)
			var buttons := _buttons(s)
			check(not buttons.is_empty(), "%s has buttons" % name)
			for b in buttons:
				check(not b.pressed.get_connections().is_empty() or not b.toggled.get_connections().is_empty() or not b.gui_input.get_connections().is_empty(), "%s: '%s' does something" % [name, b.text if b.text else b.tooltip_text])
			check(get_tree().paused == (mode == 1), "%s %s the game" % [name, "pauses" if mode == 1 else "does not pause"])
			if name != "menu":
				ui.back()
			await seconds(0.3)
		check(ui.stack.size() == 1 - mode, "back leads to %s" % ["the menu", "the game"][mode])
	check(not get_tree().paused, "the game runs again")


func test_from_menu_to_lesson_and_back() -> void:
	Progress.reset()
	await _open()
	check(ui.stack[-1].name == "menu" and world.mode == World.Mode.MENU, "starts in the menu")
	check(await _press("Play"), "the menu offers Play")
	await seconds(0.6)
	check(ui.playing() and ui.stack[-1].name == "confirm", "the first game asks about the lesson")
	check(await _press("Learn the basics"), "and offers it")
	await seconds(2.2)
	check(world.runner.running() and world.runner.challenge.id == &"basics" and ui.stack.is_empty(), "the lesson runs")
	await _key("pause")
	check(ui.stack.size() == 1 and ui.stack[0].name == "pause" and get_tree().paused, "Esc pauses")
	var before := world.runner.clock
	await seconds(0.5)
	check(world.runner.clock == before, "the clock stands still")
	check(await _press("Restart challenge"), "a running challenge can be restarted")
	await seconds(0.4)
	check(world.runner.state == ChallengeRunner.State.READY, "and starts over")
	await _key("pause")
	check(await _press("Main menu"), "the way back to the menu")
	check(ui.stack[-1].name == "confirm", "asks before a running challenge is thrown away")
	ui.back()
	await _key("pause")
	check(ui.stack.is_empty() and world.runner.active(), "cancelling keeps it")


func test_result_and_reward() -> void:
	Progress.reset()
	await _open()
	world.enter()
	ui.close_all()
	world.runner.start(ChallengeLibrary.find(&"first_touches"))
	await seconds(1.6)
	world.runner.objective.progress = 10.0
	world.player.play.touched.emit(&"foot", 0, 3)
	await seconds(1.8)
	check(not ui.stack.is_empty() and ui.stack[-1].name == "result", "the result opens")
	check(Progress.passed(&"first_touches") and Progress.data.coins == 100, "the reward is booked")
	check(await _press("Continue"), "and can be closed")
	check(ui.stack.is_empty() and not world.runner.active(), "back to free play")


func test_shortcuts_toggle_screens() -> void:
	Progress.reset()
	await _open()
	world.enter()
	ui.close_all()
	await seconds(0.3)
	for pair: Array in [["trickbook", "trickbook"], ["world_map", "map"]]:
		await _key(pair[0])
		check(ui.stack.size() == 1 and ui.stack[0].name == pair[1], "%s opens" % pair[1])
		await _key(pair[0])
		check(ui.stack.is_empty(), "%s closes again" % pair[1])


func test_wardrobe_changes_the_player() -> void:
	Progress.reset()
	await _open()
	Progress.data.coins = 1000
	var s := ui.open("wardrobe")
	await seconds(0.2)
	var before := str(Progress.data.look, Progress.data.ball, Progress.data.items)
	var changed := 0
	for tab: Button in s._tabs.get_children():
		tab.pressed.emit()
		await get_tree().process_frame
		for b in _buttons(s):
			if b.get_parent() == s._tabs or b.disabled or not is_instance_valid(b) or b.tooltip_text == "Back":
				continue
			b.pressed.emit()
			await get_tree().process_frame
			var now := str(Progress.data.look, Progress.data.ball, Progress.data.items)
			changed += 1 if now != before else 0
			before = now
			break
	check(changed >= 5, "choices in the wardrobe are worn (%d changes)" % changed)


func test_touch_controls() -> void:
	Progress.reset()
	await _open()
	Settings.set_value("touch_controls", 1)
	world.enter()
	ui.close_all()
	await seconds(0.3)
	var touch: TouchControls = ui.get_node("Touch")
	check(touch.visible, "buttons appear on touch screens")
	var tap := func(point: Vector2, on: bool, finger: int) -> void:
		var e := InputEventScreenTouch.new()
		e.index = finger
		e.position = point
		e.pressed = on
		get_viewport().push_input(e, true)
	tap.call(touch.center("jump"), true, 0)
	await seconds(0.1)
	check(Input.is_action_pressed("jump"), "a finger on Flick holds the action")
	tap.call(touch.center("jump"), false, 0)
	await seconds(0.7)
	check(not Input.is_action_pressed("jump") and world.player.play.mode == Freestyle.Mode.AIR, "and flicks the ball up")
	var yaw := world.camera.yaw
	tap.call(Vector2(touch.size.x * 0.6, touch.size.y * 0.35), true, 1)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(touch.size.x * 0.7, touch.size.y * 0.35)
	drag.relative = Vector2(80, 0)
	get_viewport().push_input(drag, true)
	await seconds(0.1)
	tap.call(drag.position, false, 1)
	check(absf(world.camera.yaw - yaw) > 0.2, "a swipe turns the camera")
	Settings.set_value("touch_controls", 0)


## Presses a button the way a gamepad does and expects the focus to stay where it was.
func _press_focused(b: Button, what: String) -> void:
	b.grab_focus()
	await seconds(0.2)
	var at := b.get_global_rect().get_center()
	b.pressed.emit()
	await seconds(0.4)
	var now := get_viewport().gui_get_focus_owner()
	check(now != null and ui.stack[-1].is_ancestor_of(now) and now.get_global_rect().get_center().distance_to(at) < 60.0, "%s keeps the focus" % what)


func test_focus_survives() -> void:
	Progress.reset()
	await _open()
	var entry: Button = _buttons(ui.stack[-1]).filter(func(b: Button) -> bool: return b.text == "Statistics")[0]
	entry.grab_focus()
	await seconds(0.2)
	entry.pressed.emit()
	await seconds(0.4)
	ui.back()
	await seconds(0.4)
	check(get_viewport().gui_get_focus_owner() == entry, "back in the menu the focus is on the entry that was used")
	var s := ui.open("wardrobe")
	await seconds(0.3)
	await _press_focused(_buttons(s).filter(func(b: Button) -> bool: return b.tooltip_text.begins_with("#"))[4], "choosing a colour")
	ui.back()
	await seconds(0.3)
	s = ui.open("trickbook")
	await seconds(0.3)
	await _press_focused(_buttons(s).filter(func(b: Button) -> bool: return b.text == "Favourite")[0], "starring a trick")
	ui.back()
	await seconds(0.3)
	s = ui.open("settings")
	await seconds(0.3)
	check(await _press("Controls"), "controls page")
	var cap: Button = _buttons(s).filter(func(b: Button) -> bool: return b.text == Settings.key_name("sprint", false))[0]
	cap.grab_focus()
	await seconds(0.2)
	var at := cap.get_global_rect().get_center()
	cap.pressed.emit()
	var k := InputEventKey.new()
	k.physical_keycode = KEY_K
	k.pressed = true
	get_viewport().push_input(k, true)
	await seconds(0.4)
	var now := get_viewport().gui_get_focus_owner() as Button
	check(now != null and now.text == Settings.key_name("sprint", false) and now.get_global_rect().get_center().distance_to(at) < 60.0, "rebinding keeps the focus on the key")
	Settings.reset_bindings()


## Phones are wider than 16:9, old monitors and tablets are not as wide.
func test_android_back_button() -> void:
	await _open()
	check(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "the engine leaves the back button to us")
	ui.open("settings")
	ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(ui.stack.size() == 1 and ui.stack[0].name == "menu", "it closes a screen")
	world.enter()
	ui.close_all()
	ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(ui.stack.size() == 1 and ui.stack[0].name == "pause", "pauses the game")
	ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(ui.stack.is_empty(), "and resumes it")


func test_touch_names_the_touch_buttons() -> void:
	await _open()
	Settings.set_value("touch_controls", 1)
	check(Tricks.get_trick(&"foot_stall").input_text() == "Mod + Touch", "a stall is Mod + Touch, got %s" % Tricks.get_trick(&"foot_stall").input_text())
	var combo: Control = ui.hud.get_node("Combo")
	var touch: TouchControls = ui.get_node("Touch")
	for size_index in [1, 2]:
		Settings.set_value("ui_size", size_index)
		await seconds(0.1)
		var here := combo.get_global_rect()
		for name: String in TouchControls.BUTTONS:
			var r := touch.radius(name)
			check(not here.has_point(touch.center(name)) and not Rect2(here.end.x - 200, here.position.y, 200, 220).intersects(Rect2(touch.center(name) - Vector2(r, r), Vector2(r, r) * 2)), "the combo stays clear of %s" % name)
	Settings.set_value("ui_size", 1)
	Settings.set_value("touch_controls", 0)


func test_screens_fit_every_shape() -> void:
	Progress.reset()
	await _open()
	Progress.data.started = true  # the longest menu
	ui.stack[-1].queue_free()
	ui.stack.clear()
	var window := get_window()
	var before := window.size
	for i in 8:
		var shape: Vector2i = [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1170, 540), Vector2i(2560, 1080)][i % 4]
		window.size = shape
		Settings.set_value("ui_size", 1 + i / 4)
		for name: String in ["menu", "pause", "trickbook", "challenges", "wardrobe", "map", "stats", "settings"]:
			if name == "pause" and not ui.playing():
				world.enter()
				ui.close_all()
			var s := ui.open(name)
			await seconds(0.5)
			var room := s.get_viewport_rect().grow(1.0)
			var out := s.find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
				if not c.is_visible_in_tree() or not (c is BaseButton or c is Label or c is Range):  # what people read or press
					return false
				var clipped := c.get_parent()
				while clipped != s:  # scrolled or cut on purpose
					if clipped is ScrollContainer or clipped is Control and clipped.clip_contents:
						return false
					clipped = clipped.get_parent()
				return not room.encloses(c.get_global_rect()))
			check(out.is_empty(), "%s fits %d × %d at size %d%s" % [name, shape.x, shape.y, Settings.values.ui_size, "" if out.is_empty() else ": %s at %s in %s" % [out[0].get_class(), out[0].get_global_rect(), room]])
			if name != "menu":
				ui.back()
				await seconds(0.2)
		world.runner.close()
		ui.close_all()
		get_tree().paused = false
		world.to_menu()
	window.size = before
	Settings.set_value("ui_size", 1)
