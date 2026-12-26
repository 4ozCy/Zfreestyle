extends Screen
## How a challenge ended, what it paid, and one press to try again.

var _first: Button


func setup(args: Dictionary) -> void:
	var c: Challenge = args.challenge
	var passed: bool = args.passed
	var result: Dictionary = args.result
	var runner := interface.world.runner
	var cup := c.id == Cup.ID  # no second try there
	interface.world.replay.held = true
	var column: VBoxContainer = $Card/Column
	var head := Ui.row(column, 14)
	var verdict := Ui.label(head, ("Champion" if cup and Cup.won() else "Winner" if c.rival else "Passed") if passed else "Knocked out" if cup else "Not this time", "Title", Ui.INK if passed else Ui.TEXT)
	verdict.uppercase = true
	verdict.add_theme_stylebox_override("normal", Ui.slab(Ui.ACCENT if passed else Color(Ui.TEXT, 0.14), 26, 0))
	Ui.spacer(head)
	Ui.label(head, c.kind_text() if c.rival else c.title, "Subheading", Ui.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var status := runner.objective.status() if runner.objective else ""
	if c.rival:
		_score(column, c, runner.objective)
	if not passed:
		Ui.paragraph(column, "%s." % result.reason if c.rival or not status else "%s. %s" % [result.reason, status], "Strong", 420)
	elif runner.objective is Battle:
		Ui.paragraph(column, status, "Muted", 420)
	var r := Ui.row(column, 30)
	if not c.rival:  # there the points of the tricks mean nothing
		_figure(r, "Score", int(result.score))
		_figure(r, "Best", int(result.best))
	var t := Ui.column(r, -4)
	Ui.label(t, "Time", "Muted")
	Ui.label(t, Ui.clock(result.seconds), "Heading")
	if result.record and passed and result.xp == 0 and not c.rival:
		var fresh := Ui.label(r, "New best", "Subheading", Ui.INK)
		fresh.add_theme_stylebox_override("normal", Ui.slab(Ui.GOLD, 16, 0))
		fresh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if result.xp > 0:
		column.add_child(HSeparator.new())
		_reward(column, result)
	var buttons := Ui.row(column)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	if interface.world.replay.ready_to_show():
		Ui.button(buttons, "Replay", interface.open.bind("replay"))
	var again := func() -> void:
		interface.close_all()
		runner.restart()
	if cup:
		_first = Ui.button(buttons, "Continue", _close, "Primary")
	elif passed:
		Ui.button(buttons, "Again", again)
		_first = Ui.button(buttons, "Continue", _close, "Primary")
	else:
		Ui.button(buttons, "Continue", _close)
		_first = Ui.button(buttons, "Try again", again, "Primary")


## Goals of a duel, or judges of a battle, between the two names.
func _score(column: VBoxContainer, c: Challenge, o: Objective) -> void:
	var points := o.sides()
	var row := Ui.row(column, 16)
	for part: Array in [["You", "Heading", HORIZONTAL_ALIGNMENT_RIGHT], ["%d : %d" % [points[0], points[1]], "Display", HORIZONTAL_ALIGNMENT_CENTER], [Rivals.TABLE[c.rival].name, "Heading", HORIZONTAL_ALIGNMENT_LEFT]]:
		var l := Ui.label(row, part[0], part[1])
		l.uppercase = true
		l.horizontal_alignment = part[2]
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if part[1] == "Heading":
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Experience fills up to where it is now, coins are counted, what was won is shown.
func _reward(column: VBoxContainer, result: Dictionary) -> void:
	var t := Progress.tier()
	var top := Progress.TIER_XP[mini(t + 1, Progress.TIER_XP.size() - 1)]
	var row := Ui.row(column, 12)
	Ui.label(row, Progress.TIERS[t], "Strong")
	if Progress.data.xp - result.xp < Progress.TIER_XP[t]:
		Ui.label(row, "New level", "Strong", Ui.GOLD)
	Ui.spacer(row)
	Ui.label(row, "+%d XP" % result.xp, "Subheading", Ui.GOOD)
	Ui.picture(row, "coin", 22, Ui.GOLD)
	Ui.label(row, "+%d" % result.coins, "Subheading", Ui.GOLD).tooltip_text = "Coins"
	var low := Progress.TIER_XP[t]
	var share := func(xp: float) -> float: return clampf(inverse_lerp(low, top, xp), 0.0, 1.0) if top > low else 1.0
	var bar := Ui.bar(column, share.call(Progress.data.xp - result.xp), 9)
	bar.create_tween().tween_property(bar, "value", share.call(Progress.data.xp), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.35)
	for item: Dictionary in result.items:
		var won := Ui.row(column, 14)
		var p := TextureRect.new()
		p.texture = load("res://assets/closet/%s_%s.png" % [item.slot, item.id])
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.custom_minimum_size = Vector2(96, 75)
		won.add_child(p)
		var v := Ui.column(won, -2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		Ui.label(v, item.title, "Subheading")
		Ui.label(v, "It is yours now, see Customization", "Small")


func _figure(parent: Node, title: String, value: int) -> void:
	var v := Ui.column(parent, -4)
	Ui.label(v, title, "Muted")
	var l := Ui.label(v, "0", "Heading")
	l.custom_minimum_size.x = 96
	create_tween().tween_method(func(x: float) -> void: l.text = Ui.number(int(x)), 0.0, float(value), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close() -> void:
	var cup := interface.world.runner.challenge.id == Cup.ID
	var close := func() -> void:
		interface.world.runner.close()
		interface.close_all()
		if cup:
			interface.open("cup")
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
