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
		if text in [b.text, b.tooltip_text]:
			b.pressed.emit()
			await seconds(0.6)
			return true
	return false


func _press_event(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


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
		for name: String in ["menu", "pause", "trickbook", "challenges", "card", "wardrobe", "stats", "settings"]:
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
	check(ui.stack.size() == 1 and ui.stack[0].name == "pause" and get_tree().paused, "the pause button pauses")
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
	for pair: Array in [["trickbook", "trickbook"], ["challenges", "challenges"]]:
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


## A real finger: goes through the engine like a touch from the phone, mouse emulation included.
func _finger(index: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = get_viewport().get_final_transform() * at
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _slide(index: int, to: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = get_viewport().get_final_transform() * to
	e.relative = get_viewport().get_final_transform().basis_xform(by)
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _play() -> TouchControls:
	Progress.reset()
	await _open()
	world.enter()
	ui.close_all()
	await seconds(1.0)
	return ui.get_node("Touch")


func test_touch_buttons() -> void:
	var touch := await _play()
	check(touch.visible, "the buttons are there from the start")
	touch.offset_left = 90.0  # a camera cutout
	touch.offset_right = -90.0
	await get_tree().process_frame
	for name: String in TouchControls.BUTTONS:
		if name in ["stick", "interact", "pause", "book", "challenges", "replay"]:
			continue
		var action: StringName = TouchControls.BUTTONS[name][0]
		var at := touch.get_global_transform() * touch.center(name)
		await _finger(0, at, true)
		check(Input.is_action_pressed(action), "%s answers where it is drawn" % name)
		await _finger(0, at, false)
		if name in ["sprint", "control"]:
			check(Input.is_action_pressed(action), "%s stays on after a tap" % name)
			await _finger(0, at, true)
			await _finger(0, at, false)
		check(not Input.is_action_pressed(action), "%s is off again" % name)
	world.player.recall_ball()
	await seconds(1.5)
	var flick := touch.get_global_transform() * touch.center("jump")
	await _finger(0, flick, true)
	await _finger(0, flick, false)
	await seconds(0.7)
	check(world.player.play.mode == Freestyle.Mode.AIR, "Flick flicks the ball up")
	var yaw := world.camera.yaw
	var free := touch.size * Vector2(0.6, 0.35)
	await _finger(1, free, true)
	await _slide(1, free + Vector2(80, 0), Vector2(80, 0))
	await _finger(1, free + Vector2(80, 0), false)
	check(absf(world.camera.yaw - yaw) > 0.2, "a swipe turns the camera")
	check(not touch._shown("replay"), "there is no button for a replay while nothing special has happened")
	world.replay.offer = 8.0
	for pair: Array in [["replay", "replay"], ["pause", "pause"], ["book", "trickbook"], ["challenges", "challenges"]]:
		await _finger(0, touch.get_global_transform() * touch.center(pair[0]), true)
		await _finger(0, touch.get_global_transform() * touch.center(pair[0]), false)
		await seconds(0.3)
		check(ui.stack.size() == 1 and ui.stack[0].name == pair[1], "%s opens" % pair[1])
		ui.close_all()
		await seconds(0.3)


## A thumb that draws on the Trick button: a circle in the air is a trip round the ball, on the ground a stepover.
func test_drawing_on_a_button() -> void:
	var touch := await _play()
	world.player.recall_ball()
	await seconds(1.5)
	var done: Array[StringName] = []
	var wrong: Array[String] = []
	Events.trick_landed.connect(func(t: Trick, _q: int) -> void: done.append(t.id))
	Events.trick_failed.connect(func(t: Trick, why: String) -> void: wrong.append(t.title + " " + why))
	await _circle(touch, "trick")
	await seconds(0.8)
	check(done.any(func(id: StringName) -> bool: return id in [&"quick_stepover", &"quick_scissors"]), "a circle on the ground: %s" % [done])
	world.player.play.perform(&"toe_flick")
	await seconds(0.7)
	await _circle(touch, "trick")
	var play := world.player.play
	await until(func() -> bool: return play.cur != null and play.cur.category == Trick.Category.AERIAL and play.t > 0.1, 2.0)
	play.perform(&"instep_juggle")  # it counts once the next touch has the ball again
	await seconds(1.0)
	check(done.any(func(id: StringName) -> bool: return id in [&"around_the_world", &"reverse_around_the_world"]), "a circle in the air: %s" % [done])
	check(wrong.is_empty(), "the press that begins a drawing is not judged: %s" % [wrong])


func _circle(touch: TouchControls, name: String) -> void:
	var from := touch.get_global_transform() * touch.center(name)
	await _finger(0, from, true)
	for i in 9:  # all in one frame, the way they come when a phone stutters
		_slide(0, from + Vector2(0, -50) + Vector2.from_angle(PI / 2.0 + TAU * i / 8.0) * 50.0, Vector2.ZERO)
	await get_tree().process_frame
	await _finger(0, from, false)


func test_touch_stick() -> void:
	var touch := await _play()
	var c := touch.center("stick")
	var r := touch.radius("stick")
	await _finger(0, c + Vector2(r * 0.5, 0), true)
	check(touch.center("stick") == c and is_equal_approx(Input.get_action_raw_strength("move_right"), 0.5), "the stick stays in place and measures from its middle: %s %s" % [touch.center("stick") - c, Input.get_action_raw_strength("move_right")])
	await _slide(0, c + Vector2(0, -r * 3.0), Vector2(0, -r * 3.0))
	check(is_equal_approx(Input.get_action_raw_strength("move_forward"), 1.0) and Input.get_action_raw_strength("move_right") == 0.0, "a thumb that leaves it still steers")
	var from := world.player.global_position
	await _finger(1, touch.center("touch"), true)
	check(Input.is_action_pressed("touch"), "a second finger presses buttons meanwhile")
	await _finger(1, touch.center("touch"), false)
	await seconds(1.0)
	check(world.player.global_position.distance_to(from) > 1.0, "the player walks")
	await _finger(1, touch.center("sprint"), true)
	await _finger(1, touch.center("sprint"), false)
	await seconds(0.1)
	check(world.player.sprinting, "Run stays on while the stick is held")
	await _finger(0, c, false)
	check(Input.get_vector("move_left", "move_right", "move_forward", "move_back") == Vector2.ZERO and not Input.is_action_pressed("sprint"), "letting go stops both: %s %s" % [Input.get_vector("move_left", "move_right", "move_forward", "move_back"), Input.is_action_pressed("sprint")])
	await _finger(0, c + Vector2(0, -r), true)
	ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not Input.is_action_pressed("move_forward"), "a pause lets go of the stick")
	await _finger(0, c + Vector2(0, -r), false)
	ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await seconds(0.3)
	check(ui.stack.is_empty() and Input.get_vector("move_left", "move_right", "move_forward", "move_back") == Vector2.ZERO, "and nobody runs off afterwards")


func test_touch_modifier() -> void:
	var touch := await _play()
	var seen: Array[bool] = []
	var spy := func(event: InputEvent) -> void:
		if event.is_action_pressed("trick"):
			seen.append(Input.is_action_pressed("control"))
	get_window().window_input.connect(spy)
	for name: String in ["control", "trick", "trick"]:  # one thumb: Mod, then twice the trick button
		await _finger(0, touch.center(name), true)
		await _finger(0, touch.center(name), false)
	check(seen == [true, false], "a tap on Mod counts for one trick: %s" % [seen])
	seen.clear()
	await _finger(1, touch.center("control"), true)
	for i in 2:
		await _finger(0, touch.center("trick"), true)
		await _finger(0, touch.center("trick"), false)
	await _finger(1, touch.center("control"), false)
	check(seen == [true, true] and not Input.is_action_pressed("control"), "held, it counts until it is let go: %s" % [seen])
	get_window().window_input.disconnect(spy)


func test_touch_stays_on_screen() -> void:
	var touch := await _play()
	var volume := InputEventKey.new()
	volume.keycode = KEY_VOLUMEUP
	volume.pressed = true
	Input.parse_input_event(volume)
	await get_tree().process_frame
	ui.open("pause")
	ui.back()
	check(touch.visible and Settings.use_touch(), "the volume keys leave the buttons alone")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_LEFT_STICK
	pad.pressed = true
	Input.parse_input_event(pad)
	await get_tree().process_frame
	check(not touch.visible, "a gamepad hides them")
	await _finger(0, touch.size / 2.0, true)
	await _finger(0, touch.size / 2.0, false)
	check(touch.visible, "the next touch brings them back")
	ui.open("settings")
	ui.edit_touch()
	check(touch.visible and not get_viewport().disable_3d, "the buttons are moved in front of the hall")
	await seconds(0.1)
	var c := touch.center("stick")
	await _finger(0, c, true)
	await _slide(0, c + Vector2(60, -40), Vector2(60, -40))
	await _finger(0, c + Vector2(60, -40), false)
	check(touch.center("stick").is_equal_approx(c + Vector2(60, -40)), "the stick can be moved like the buttons")
	ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not touch.editing and ui.stack.size() == 1 and ui.stack[0].visible, "back ends the moving, not the settings")
	Settings.set_value("touch_layout", {})


func test_every_button_answers_a_finger() -> void:
	await _play()
	for size_index in [1, 2]:
		Settings.set_value("ui_size", size_index)
		for name: String in ["pause", "trickbook", "challenges", "card", "wardrobe", "stats", "settings", "confirm"]:
			var args := {"challenge": ChallengeLibrary.find(&"first_touches")} if name == "card" else {"title": "?", "text": "", "yes": "Yes", "action": Callable(), "no": "No", "other": Callable()} if name == "confirm" else {}
			var s := ui.open(name, args)
			await seconds(0.5)
			var deaf: Array[String] = []
			for b: Variant in _buttons(s):
				if not is_instance_valid(b):  # touching a row fills the panel beside it anew
					continue
				var at: Vector2 = b.get_global_rect().get_center()
				var parent: Control = b.get_parent_control()
				while parent != s and not (parent is ScrollContainer):
					parent = parent.get_parent_control()
				if b.disabled or not parent.get_global_rect().has_point(at):  # scrolled away
					continue
				var heard := [false]
				var down := func() -> void: heard[0] = true
				b.button_down.connect(down)
				await _finger(0, at, true)
				await _slide(0, Vector2(-50, at.y), Vector2(-50 - at.x, 0))  # leave sideways: neither pressed nor scrolled
				await _finger(0, Vector2(-50, at.y), false)
				b.button_down.disconnect(down)
				if not heard[0]:
					deaf.append(b.text if b.text else b.tooltip_text)
			check(deaf.is_empty(), "%s at size %d: no answer from %s" % [name, size_index, deaf])
			ui.back()
			await seconds(0.3)


func _swipe(from: Vector2, by: Vector2) -> void:
	await _finger(0, from, true)
	for i in 8:
		await _slide(0, from + by * (i + 1) / 8.0, by / 8.0)
	await _finger(0, from + by, false)


func test_lists_scroll_under_a_finger() -> void:
	await _play()
	for name: String in ["trickbook", "challenges", "wardrobe", "stats", "settings", "pause"]:
		var s := ui.open(name)
		await seconds(0.4)
		if name == "settings":
			s._show("Gamepad")
			await seconds(0.1)
		for list: ScrollContainer in s.find_children("*", "ScrollContainer", true, false):
			var bar := list.get_v_scroll_bar()
			if bar.max_value <= bar.page:
				continue
			var room := list.get_global_rect()
			for spot: Vector2 in [Vector2(0.2, 0.3), Vector2(0.5, 0.5), Vector2(0.5, 0.8), Vector2(0.8, 0.6)]:
				list.scroll_vertical = 0
				await _swipe(room.position + room.size * spot, Vector2(0, -90))
				check(list.scroll_vertical > 0, "%s scrolls from %s" % [name, spot])
				await seconds(0.1)
		ui.back()
		await seconds(0.3)
	var settings := ui.open("settings")
	settings._show("Graphics")
	await seconds(0.4)
	var c: Choice = settings.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is Choice and b.is_visible_in_tree())[0]
	var at := c.get_global_rect().get_center() + Vector2(60, 0)
	var before := c.index
	await _swipe(at, Vector2(0, -90))
	check(c.index == before, "a swipe that starts on a setting leaves it alone")
	await _swipe(at, Vector2(3, 5))
	check(c.index == wrapi(before + 1, 0, 3), "a slightly shaky tap still counts")
	await seconds(0.1)
	at = c.get_global_rect().position + Vector2(20, 20)
	await _swipe(at, Vector2(1, 1))
	check(c.index == before, "the left arrow goes back")


func test_unlock_everything() -> void:
	Progress.reset()
	await _open()
	var hoodie := Closet.find("top", "Hoodie")
	var state := func() -> Array: return [ChallengeLibrary.all().all(Progress.open), Closet.ITEMS.all(Progress.owns), Tricks.all.all(world.player.play.allowed)]
	world.enter()
	check(state.call() == [false, false, false], "a new player has things to unlock: %s" % [state.call()])
	var s := ui.open("settings")
	check(await _press("Cheats"), "there is a cheat page")
	var row: Choice = s.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is Choice)[0]
	row.pressed.emit()
	check(state.call() == [true, true, true], "the cheat opens everything: %s" % [state.call()])
	check(Progress.TIERS[Progress.open_tier()] == "Legend" and Progress.tier_ratio() == 1.0, "and the level is Legend")
	Progress.wear("top", "Hoodie")
	Progress.wear("ball", "gold")
	check(Progress.look().top == &"Hoodie" and Progress.ball() == "gold", "and it can be worn")
	check(Progress.data.xp == 0 and Progress.data.items.is_empty(), "the player's own progress is untouched")
	row.pressed.emit()
	check(state.call() == [false, false, false] and not Progress.owns(hoodie), "off again, everything is as before: %s" % [state.call()])
	check(Progress.look().top == &"Jersey" and Progress.ball() == "classic", "borrowed clothes go back")
	check(Progress.open_tier() == 0, "and the level too")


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
	Settings.device = Settings.Device.GAMEPAD
	await _open()
	var entry: Button = _buttons(ui.stack[-1]).filter(func(b: Button) -> bool: return b.tooltip_text == "Statistics")[0]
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
	check(await _press("Gamepad"), "gamepad page")
	var cap: Button = _buttons(s).filter(func(b: Button) -> bool: return b.text == Settings.key_name("sprint"))[0]
	cap.grab_focus()
	await seconds(0.2)
	var at := cap.get_global_rect().get_center()
	cap.pressed.emit()
	var k := InputEventJoypadButton.new()
	k.button_index = JOY_BUTTON_LEFT_STICK
	k.pressed = true
	get_viewport().push_input(k, true)
	await seconds(0.4)
	var now := get_viewport().gui_get_focus_owner() as Button
	check(now != null and now.text == "L3" and now.get_global_rect().get_center().distance_to(at) < 60.0, "rebinding keeps the focus on the button")
	Settings.reset_bindings()
	Settings.device = Settings.Device.TOUCH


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
	check(Tricks.get_trick(&"foot_stall").input_text() == "Mod + Touch", "a stall is Mod + Touch, got %s" % Tricks.get_trick(&"foot_stall").input_text())
	world.enter()
	ui.close_all()  # nothing is laid out while hidden
	var combo: Control = ui.hud.get_node("Bottom/Combo")
	combo.show()
	var touch: TouchControls = ui.get_node("Touch")
	for size_index in [1, 2]:
		Settings.set_value("ui_size", size_index)
		await seconds(0.1)
		combo.get_node("Column/Sequence").custom_minimum_size.x = ui.hud._room
		await seconds(0.1)
		var here := combo.get_global_rect()
		check(here.size.x > 200.0, "the combo has room (%d)" % here.size.x)
		for name: String in TouchControls.BUTTONS:
			var r := touch.radius(name)
			check(not here.intersects(Rect2(touch.center(name) - Vector2(r, r), Vector2(r, r) * 2)), "the combo stays clear of %s" % name)
	Settings.set_value("ui_size", 2)


## Phones are wider than 16:9, tablets are not as wide.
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
		for name: String in ["menu", "pause", "trickbook", "challenges", "cup", "wardrobe", "stats", "settings"]:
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
	Settings.set_value("ui_size", 2)


## The hints moved from the bottom of the screen onto the buttons they describe.
func test_touch_buttons_say_what_they_do() -> void:
	await _open()
	world.enter()
	ui.close_all()
	await seconds(1.5)  # the ball has stopped bouncing
	var touch: TouchControls = ui.get_node("Touch")
	check(touch.caption("touch") == "Foot on it" and touch.caption("shoot") == "Tap pass, hold shot" and touch.caption("jump") == "Toe Flick-Up", "on the ground: %s, %s, %s" % [touch.caption("touch"), touch.caption("shoot"), touch.caption("jump")])
	world.player.play.perform(&"toe_flick")
	await until(func() -> bool: return world.player.play.mode == Freestyle.Mode.AIR, 3.0)
	check(touch.caption("touch") == "Keep-Up" and touch.caption("shoot") == "Volley", "in the air: %s, %s" % [touch.caption("touch"), touch.caption("shoot")])
	touch._switch("control", true)
	check(touch.caption("touch") == "Foot Stall", "with Mod: %s" % touch.caption("touch"))
	touch._switch("control", false)
	Settings.set_value("hints", false)
	check(touch.caption("touch") == "", "silent without hints")
	Settings.set_value("hints", true)


func test_slow_motion_ends() -> void:
	await _open()
	world.enter()
	ui.close_all()
	world.player.set_physics_process(false)  # the trick is only named, not played
	world.player.play.cur = Tricks.get_trick(&"touzani")
	Events.touched.emit(&"foot", 0, 3)
	check(Engine.time_scale < 1.0, "a perfect hard trick gets a beat of slow motion")
	world.queue_free()  # even when the player leaves right then
	await get_tree().create_timer(0.5, true, false, true).timeout
	check(Engine.time_scale == 1.0, "and time runs on")


## The count, the record to chase, and the way back in after a drop.
func test_a_streak_is_something() -> void:
	await _open()
	Progress.data.stats.best_juggle = 12
	world.enter()
	ui.close_all()
	Settings.set_value("hints", true)
	var touch: TouchControls = ui.get_node("Touch")
	var play := world.player.play
	var title: Label = ui.hud.get_node("Pop/Title")
	var line: Label = ui.hud.get_node("Pop/Line")
	for i in 9:
		Events.touched.emit(&"foot", 0, 3)
	check(ui.hud.get_node("BallGuide")._count == 9, "the ball carries the count")
	var clean := Combo.new()
	clean.rhythm = BallTrail.FLOW
	Events.combo_changed.emit(clean)
	check(world.ball.get_node("Trail")._shine > 0.7, "and draws a gold ribbon")
	play.mode = Freestyle.Mode.AIR
	check(ui.hud._state(play) == "9 in the air, best 12", ui.hud._state(play))
	Events.combo_banked.emit(Combo.new(), 0, false)
	check(title.text == "9 touches" and line.text == "4 more for your best", "%s, %s" % [title.text, line.text])
	for i in 13:
		Events.touched.emit(&"foot", 0, 3)
	check(title.text == "New best", "the moment it is beaten: " + title.text)
	Events.touched.emit(&"foot", 0, 3)
	Events.combo_banked.emit(Combo.new(), 0, false)
	check(title.text == "14 touches" and line.text == "Your best", "%s, %s" % [title.text, line.text])
	play._drop()
	check(touch.caption("touch") == "Again", "after a drop: " + touch.caption("touch"))
	play.press("touch")
	play.release("touch")
	check(await until(func() -> bool: return play.mode == Freestyle.Mode.AIR and world.ball.height() > 0.5, 1.5), "one touch and it is up again")


func test_waiting_pose_ends() -> void:
	await _open()
	world.enter()
	ui.close_all()
	await seconds(PlayerInput.FIDGET + 1.5)
	check(world.player.avatar.gesturing(), "someone who waits puts the hands on the hips")
	world.to_menu()
	await seconds(1.0)
	check(not world.player.avatar.gesturing(), "and drops them when the menu opens")


func test_screens_of_a_duel() -> void:
	Progress.reset()
	await _open()
	world.enter()
	ui.close_all()
	world.runner.start(ChallengeLibrary.find(&"tess"))
	await seconds(1.8)
	var o: Duel = world.runner.objective
	var touch: TouchControls = ui.get_node("Touch")
	var hud: Hud = ui.get_node("Hud")
	check(hud.get_node("Versus").is_visible_in_tree() and not hud.get_node("Challenge").visible, "the score stands at the top, not in the panel")
	o.brains[1] = null
	o._give(0)
	check(touch.caption("shoot") == "Tap pass, hold shot", "with the ball: %s" % touch.caption("shoot"))
	o._give(1)
	check(touch.caption("shoot") == "Tackle" and touch.caption("touch") == "Tackle" and touch.caption("trick") == "", "without it: %s, %s" % [touch.caption("touch"), touch.caption("trick")])
	o.points.assign([5, 3])
	o._finish()
	await seconds(3.0)
	var said := " ".join(ui.stack[-1].find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)) if ui.stack else ""
	check(said.contains("5 : 3") and said.contains("Tess's ball") and not said.contains("Score"), "the result names the goals and the prize: %s" % said)
	check(await _press("Continue"), "and closes")
	await seconds(1.0)
	check(ui.stack.is_empty() and not world.runner.active() and world.player.play.foe == null, "back to free play")
	check(touch.visible and world.control.enabled, "with the buttons back")
	check(Progress.owns(Closet.find("ball", "tess")), "the ball is the player's now")


## The two are introduced, the player's goals are shown once more, and then it goes on.
func test_a_duel_is_presented() -> void:
	Progress.reset()
	await _open()
	ui.start(ChallengeLibrary.find(&"tess"))
	await seconds(0.6)
	check(ui.stack.size() == 1 and ui.stack[0].name == "lineup" and not world.runner.active(), "first the two are shown")
	ui.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await seconds(0.6)
	check(ui.stack.is_empty() and world.runner.active() and ui.playing(), "the back button goes on to the duel")
	await seconds(1.5)
	var o: Duel = world.runner.objective
	o.brains[1] = null
	o._give(0)
	world.rival.body.recover(o.place * Transform3D(Basis.IDENTITY, Vector3(3, 0, 3)))
	world.ball.kick(o._shot(0.6, true, 0), &"strike")
	check(await until(func() -> bool: return o.points[0] == 1, 3.0), "a goal")
	Events.unlocked.emit("Something")
	var toasts: Toasts = ui.get_node("Corner/Toasts")
	check(toasts.get_child_count() == 0, "nothing small is told during a match")
	await seconds(1.6)
	check(o.bodies[0].avatar.motion.clip == &"cheer" and world.camera._star == o.bodies[0], "the scorer celebrates in front of the camera")
	check(await until(func() -> bool: return not ui.stack.is_empty(), 3.0) and ui.stack[0].name == "highlight" and world.replay.running and get_tree().paused, "is shown again while the game waits")
	check(await until(func() -> bool: return ui.stack.is_empty(), 8.0), "ends by itself")
	await seconds(0.3)
	check(not world.replay.running and not get_tree().paused and o.owner == 1 and world.runner.running(), "and the other one kicks off")
	check(get_viewport().get_camera_3d() == world.camera and world.camera._star == null, "seen by the player's camera")
	o._give(1)
	world.player.recover(o.place * Transform3D(Basis.IDENTITY, Vector3(3, 0, -3)))
	world.ball.kick(o._shot(0.6, true, 1), &"strike")
	check(await until(func() -> bool: return o.points[1] == 1, 3.0), "a goal for the other one")
	await seconds(1.5)
	ui._unhandled_input(_press_event("touch"))
	check(await until(func() -> bool: return not o.resting(), 0.3), "whose celebration ends at a tap")
	world.runner.give_up()
	world.runner.close()
	check(toasts.get_child_count() == 1, "and afterwards the news are told")


func test_the_cup() -> void:
	Progress.reset()
	await _open()
	check(_buttons(ui.stack[0]).filter(func(b: Button) -> bool: return b.accessibility_name == "Cup" and b.disabled).size() == 1, "closed at first")
	for id: StringName in Cup.OPENS:
		Progress.record(ChallengeLibrary.find(id), true, 1)
	check(await _press("Cup") and ui.stack[-1].name == "cup" and Cup.running(), "opens with a draw")
	check(await _press("Play the quarter-final") and ui.stack[-1].name == "lineup", "whose first tie starts like every match")
	ui.stack[-1].go()
	await seconds(2.2)
	check(world.runner.running() and world.runner.challenge.id == Cup.ID and world.rival.challenge == world.runner.challenge, "against that rival")
	_step("pause")
	await seconds(0.3)
	check(not await _press("Restart challenge"), "there is no second try")
	ui.close_all()
	world.runner._finish(true)
	check(await until(func() -> bool: return ui.stack and ui.stack[-1].name == "result", 4.0), "a win is shown")
	check(await _press("Continue") and ui.stack[-1].name == "cup" and Cup.stage() == 1 and world.runner.state == ChallengeRunner.State.IDLE, "and leads back to the draw")
	Cup.book(true, [5, 1])
	ui.close_all()
	world.runner.start(Cup.tie())
	await seconds(2.0)
	world.runner._finish(true)
	check(await until(func() -> bool: return ui.stack and ui.stack[-1].name == "result", 5.0) and Cup.won(), "the last win")
	await seconds(1.0)
	var avatar := world.player.avatar
	check(avatar._trophy != null and avatar._trophy.visible and avatar._trophy.global_position.y > 1.8, "puts the trophy over the head")
	check(await _press("Continue") and ui.stack[-1].name == "cup" and not avatar.gesturing() and world.camera._star == null, "until everybody goes home")
	check(await _press("New draw") and Cup.running(), "and the next cup is drawn")
	ui.close_all()
	world.runner.start(Cup.tie())
	await seconds(2.0)
	_step("pause")
	await seconds(0.3)
	check(await _press("Leave the cup") and await _press("Leave") and not Cup.running() and Progress.data.cup.titles == 1, "whoever leaves is out")
	Cup.draw()
	world.runner.start(Cup.tie())
	await seconds(2.0)
	world.runner.start(ChallengeLibrary.find(&"first_touches"))
	check(not Cup.running() and world.runner.challenge.id == &"first_touches", "and so is whoever starts something else")
	await seconds(1.0)
	check(ui.stack.is_empty() and world.runner.active(), "which goes on undisturbed")
	world.runner.close()
	Progress.reset()


func _step(action: String) -> void:
	ui._unhandled_input(_press_event(action))
