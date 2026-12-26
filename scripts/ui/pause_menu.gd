extends Screen
## Pause: everything a player may want mid-session, without losing the run by accident.


func setup(_args: Dictionary) -> void:
	var world := interface.world
	var runner := world.runner
	var busy := runner.active()
	$Side/Column.get_parent().offset_left -= Interface.safe_margins(self).left
	$Dim.draw.connect(func() -> void:
		var wide: float = $Side.offset_right + 60.0
		Ui.stroke($Dim, Vector2(-400, 0), 400.0 + wide - $Dim.size.y * Ui.LEAN * 0.5, $Dim.size.y, Color(Ui.INK, 0.95))
		Ui.stroke($Dim, Vector2(wide - $Dim.size.y * Ui.LEAN * 0.5 + 10.0, 0), 8.0, $Dim.size.y, Ui.ACCENT))
	$Side/Column/Where.text = "Free play"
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
	$Side/Column/Note.text = "Progress saves on its own."


func _entry(text: String, pressed: Callable) -> void:
	var b := Ui.button($Side/Column/Entries, text, pressed, "MenuEntry")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 330


func first_focus() -> Control:
	return $Side/Column/Entries.get_child(0)
