extends Screen
## Pause: everything a player may want mid-session, without losing the run by accident.


func setup(_args: Dictionary) -> void:
	var world := interface.world
	var runner := world.runner
	var busy := runner.active()
	$Side/Column.get_parent().offset_left -= Interface.safe_margins(self).left
	$Side/Column/Where.text = "%s, %s" % [Places.DISTRICTS[Places.district(world.player.global_position)].title, world.daylight.now()]
	_entry("Resume", interface.close_all)
	if busy:
		$Side/Column/Where.text = "%s  ·  %s" % [runner.challenge.title, runner.objective.text]
		_entry("Restart challenge", func() -> void:
			interface.close_all()
			runner.restart())
		_entry("Leave challenge", func() -> void:
			interface.close_all()
			runner.give_up()
			runner.close())
	if world.replay.ready_to_show():
		_entry("Replay", interface.open.bind("replay"))
	_entry("Trickbook", interface.open.bind("trickbook"))
	_entry("Challenges", interface.open.bind("challenges"))
	_entry("World Map", interface.open.bind("map"))
	_entry("Customization", interface.open.bind("wardrobe"))
	_entry("Settings", interface.open.bind("settings"))
	if not busy:
		_entry("Unstuck", func() -> void:
			interface.close_all()
			world.player.recover())
	_entry("Main menu", func() -> void:
		if busy or not world.player.play.combo.is_empty():
			interface.ask("Return to the main menu?", "The running %s ends here. Everything else is saved." % ("challenge" if busy else "combo"), "Leave", interface.to_menu)
		else:
			interface.to_menu())
	$Side/Column/Note.text = "Progress saves on its own. Your place in the city is kept as well."


func _entry(text: String, pressed: Callable) -> void:
	var b := Ui.button($Side/Column/Entries, text, pressed, "MenuEntry")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT


func first_focus() -> Control:
	return $Side/Column/Entries.get_child(0)
