extends "res://tests/test_case.gd"
## The way a player starts the game: the main scene, the loading screen, the menu, the first step onto the pitch.

func test_the_game_starts() -> void:
	Progress.reset()
	add_child(load(ProjectSettings.get_setting("application/run/main_scene")).instantiate())
	var arrived := await until(func() -> bool: return get_tree().current_scene is World and get_tree().current_scene.is_node_ready(), 10.0)
	if not check(arrived, "the loading screen hands over to the hall"):
		return
	var world: World = get_tree().current_scene
	var ui: Interface = world.get_node("Interface")
	check(await until(func() -> bool: return not ui.stack.is_empty() and ui.stack[-1].name == "menu", 2.0), "the menu is open")
	ui.play()
	check(await until(func() -> bool: return ui.playing(), 2.0), "and leads onto the pitch")
	await seconds(0.5)
	check(ui.stack.size() == 1 and ui.stack[0].name == "confirm", "where a new player is offered the lesson")
	ui.close_all()  # the dialog has stopped the shared physics space
	world.free()
