class_name Versus
extends PanelContainer
## The two sides of a battle or a duel: who is on, how long still, the score, and whom each judge prefers right now.

const BAR := 8.0

var world: World
var _names: Array[Label] = []
var _points: Array[Label] = []
var _time: Label
var _row: Control  ## of the judges
var _judges: Array[Control] = []
var _shares: Array[float] = [0.5, 0.5, 0.5]  ## the player's part of every bar
var _ticked := 0


func _ready() -> void:
	theme_type_variation = "Chip"
	mouse_filter = MOUSE_FILTER_IGNORE
	var column := Ui.column(self, 8)
	var head := Ui.row(column, 14)
	for i in 2:
		_names.append(Ui.label(null, "", "Subheading"))
		_points.append(Ui.label(null, "0", "Heading"))
		_names[i].custom_minimum_size.x = 120
		_names[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	_time = Ui.label(null, "", "Heading")
	_time.custom_minimum_size.x = 96
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [_names[0], _points[0], _time, _points[1], _names[1]]:
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(l)
	_row = Ui.row(column, 14)
	for i in Battle.JUDGES.size():
		var c := Ui.column(_row, 3)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(c, Battle.JUDGES[i], "Small", Ui.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bar := Control.new()
		bar.custom_minimum_size.y = BAR + 4.0
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		bar.draw.connect(_paint.bind(bar, i))
		c.add_child(bar)
		_judges.append(bar)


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
	_row.visible = o is Battle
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
		_names[i].modulate = Ui.ACCENT if o.owner == i else Color.WHITE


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
		_names[i].modulate = Ui.ACCENT if not over and o.whose() == i else Color.WHITE


static func _put(l: Label, text: String) -> void:
	if l.text != text:
		l.text = text
