class_name Versus
extends VBoxContainer
## The two sides of a battle or a duel: who is on, how long still, the score, and whom each judge prefers right now.

const BAR := 8.0

var world: World
var _names: Array[Label] = []
var _points: Array[Label] = []
var _time: Label
var _judging: PanelContainer
var _judges: Array[Control] = []
var _shares: Array[float] = [0.5, 0.5, 0.5]  ## the player's part of every bar
var _ticked := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	var head := Ui.row(self, 3)
	for i in 2:
		_names.append(_plate("", "Subheading", Color(Ui.INK, 0.86), Ui.TEXT, 150))
		_points.append(_plate("0", "Heading", Ui.TEXT, Ui.INK, 62))
	_time = _plate("", "Heading", Color(Ui.INK, 0.86), Ui.TEXT, 104)
	for l: Label in [_names[0], _points[0], _time, _points[1], _names[1]]:
		head.add_child(l)
	_names[0].uppercase = true
	_names[1].uppercase = true
	_judging = PanelContainer.new()
	_judging.add_theme_stylebox_override("panel", Ui.slab(Color(Ui.INK, 0.76), 26, 6))
	add_child(_judging)
	var row := Ui.row(_judging, 14)
	for i in Battle.JUDGES.size():
		var c := Ui.column(row, 3)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(c, Battle.JUDGES[i], "Small", Ui.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bar := Control.new()
		bar.custom_minimum_size.y = BAR + 4.0
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		bar.draw.connect(_paint.bind(bar, i))
		c.add_child(bar)
		_judges.append(bar)


func _plate(text: String, style: String, color: Color, writing: Color, wide: float) -> Label:
	var l := Ui.label(null, text, style, writing)
	l.custom_minimum_size.x = wide
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_FILL
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wide > 120 else Control.SIZE_FILL
	l.add_theme_stylebox_override("normal", Ui.slab(color, 12, 2))
	return l


## Whose turn or whose ball it is.
func _mark(i: int, on: bool) -> void:
	if not _names[i].has_meta("on") or _names[i].get_meta("on") != on:
		_names[i].set_meta("on", on)
		_names[i].add_theme_stylebox_override("normal", Ui.slab(Ui.ACCENT if on else Color(Ui.INK, 0.86), 12, 2))
		_names[i].add_theme_color_override("font_color", Ui.INK if on else Ui.TEXT)


## The player's part in the accent colour from the left, the rival's from the right.
func _paint(bar: Control, i: int) -> void:
	var cut := bar.size.x * _shares[i]
	bar.draw_rect(Rect2(0, 0, cut - 1.5, BAR), Ui.ACCENT)
	bar.draw_rect(Rect2(cut + 1.5, 0, bar.size.x - cut - 1.5, BAR), Color(Ui.TEXT, 0.55))


func _process(delta: float) -> void:
	var o := world.runner.objective
	visible = (o is Battle or o is Duel) and world.runner.state != ChallengeRunner.State.IDLE
	if not visible:
		return
	_judging.visible = o is Battle
	if o is Battle:
		_battle(o, delta)
	else:
		_duel(o)


func _duel(o: Duel) -> void:
	var left := ceili(o.clock)
	_put(_time, "Next goal" if o.golden else Ui.clock(left))
	_time.modulate = Ui.BAD if left <= 10 and not o.golden else Color.WHITE
	for i in 2:
		_put(_names[i], "You" if i == 0 else o.name)
		_put(_points[i], str(o.points[i]))
		_mark(i, o.owner == i)


func _battle(o: Battle, delta: float) -> void:
	var ahead := [0, 0]
	for i in _judges.size():
		var mine := o.sheets[0].marks[i]
		var theirs := o.sheets[1].marks[i]
		ahead[0] += int(mine > theirs)
		ahead[1] += int(theirs > mine)
		var share := clampf(mine / (mine + theirs), 0.03, 0.97) if mine + theirs > 0.0 else 0.5
		if absf(share - _shares[i]) > 0.002:
			_shares[i] = move_toward(_shares[i], share, delta * 0.8)
			_judges[i].queue_redraw()
	if not o.votes.is_empty():
		ahead = [o.votes.count(0), o.votes.count(1)]
	var left := ceili(o.clock)
	var over := o.turn >= o.rounds * 2
	_put(_time, "" if over else Ui.clock(left))
	_time.modulate = Ui.BAD if left <= 5 and not over else Color.WHITE
	if left <= 3 and left > 0 and left != _ticked and o.on() == 0:
		Sound.play(&"tick")
	_ticked = left
	for i in 2:
		_put(_names[i], "You" if i == 0 else o.name)
		_put(_points[i], str(ahead[i]))
		_mark(i, not over and o.whose() == i)


static func _put(l: Label, text: String) -> void:
	if l.text != text:
		l.text = text
		if l.text.is_valid_int() and l.text != "0":  # a point
			Ui.pop(l, 1.5)
