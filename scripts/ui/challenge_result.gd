extends Screen
## How a challenge ended, what it paid, and one press to try again.

var _first: Button
var _next: Challenge


func setup(args: Dictionary) -> void:
	var c: Challenge = args.challenge
	var passed: bool = args.passed
	var result: Dictionary = args.result
	var runner := interface.world.runner
	interface.world.replay.held = true
	var column: VBoxContainer = $Card/Column
	Ui.label(column, c.title, "Accent")
	Ui.label(column, "Done" if passed else "Not this time", "Title")
	var status := runner.objective.status() if runner.objective else ""
	if not passed:
		Ui.paragraph(column, "%s. %s" % [result.reason, status] if status else "%s." % result.reason, "", 420)
	elif c.rival:
		Ui.paragraph(column, "You beat %s. %s" % [c.title, status], "", 420)
	var r := Ui.row(column, 26)
	if not c.rival:  # there the points of the tricks mean nothing
		_figure(r, "Score", int(result.score))
		_figure(r, "Best", int(result.best))
	var t := Ui.column(r, 0)
	Ui.label(t, "Time", "Muted")
	Ui.label(t, Ui.clock(result.seconds), "Heading")
	if result.record and passed and result.xp == 0 and not c.rival:
		Ui.label(column, "New best", "Strong", Ui.GOLD)
	if result.xp > 0:
		column.add_child(HSeparator.new())
		var pay := Ui.row(column, 18)
		Ui.label(pay, "+%d XP" % result.xp, "Subheading", Ui.GOOD)
		Ui.label(pay, "+%d coins" % result.coins, "Subheading", Ui.GOLD)
		for title: String in result.items:
			Ui.label(pay, title, "Subheading")
	var buttons := Ui.row(column)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	if interface.world.replay.ready_to_show():
		Ui.button(buttons, "Replay", interface.open.bind("replay"))
	var done := Ui.button(buttons, "Continue", _close, "Primary" if passed else "")
	var again := Ui.button(buttons, "Try again" if not passed else "Again", func() -> void:
		interface.close_all()
		runner.restart(), "" if passed else "Primary")
	_first = done if passed else again


func _figure(parent: Node, title: String, value: int) -> void:
	var v := Ui.column(parent, 0)
	Ui.label(v, title, "Muted")
	var l := Ui.label(v, "0", "Heading")
	l.custom_minimum_size.x = 96
	create_tween().tween_method(func(x: float) -> void: l.text = Ui.number(int(x)), 0.0, float(value), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close() -> void:
	var close := func() -> void:
		interface.world.runner.close()
		interface.close_all()
	if interface.world.runner.challenge.rival:  # an audience does not vanish into thin air
		interface.through_dark(close)
	else:
		close.call()


func leave() -> void:
	interface.world.replay.held = false
	super()


func back() -> bool:
	_close()
	return true


func first_focus() -> Control:
	return _first
