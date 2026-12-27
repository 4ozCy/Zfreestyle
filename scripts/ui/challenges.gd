extends Screen
## Every challenge: the rivals as posters, the rest as lists; what is open, what is done, and what opens the rest.

const K := Challenge.Kind
const GROUPS := {
	"Rivals": [K.BATTLE, K.DUEL], "Keep-ups": [K.KEEP_UP, K.STALL, K.AIR], "Tricks": [K.EXECUTION, K.GROUND, K.VARIETY], "Combos": [K.COMBO, K.CREATIVE],
	"Speed and aim": [K.PRECISION, K.TIME_ATTACK], "Mixed": [K.DAILY, K.MASTER],
}

var _tabs: HBoxContainer
var _list: VBoxContainer
var _info: VBoxContainer
var _current: Challenge
var _first: Button


func setup(_args: Dictionary) -> void:
	var body := page("Challenges", "%d of %d passed" % [Progress.passed_count(), ChallengeLibrary.all().size()])
	var left := Ui.column(body, 14)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.35
	_tabs = Ui.tabs(left, GROUPS.keys(), "Rivals", _show)
	_list = Ui.column(left)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info = Ui.panel(body)
	_info.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.get_parent().size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_show("Rivals")


func _show(group: String) -> void:
	Ui.clear(_list)
	_first = null
	var picks := ButtonGroup.new()
	if group == "Rivals":
		for battles: bool in [true, false]:
			var line := Ui.row(_list, 10)
			line.size_flags_vertical = Control.SIZE_EXPAND_FILL
			for c in ChallengeLibrary.all():
				if c.rival and (c.kind == K.BATTLE) == battles:
					_add(Poster.add(line, c, _select.bind(c)), c, picks)
		_select(Rival.next())
		return
	var rows := Ui.scroll(_list, 6)
	var list := ChallengeLibrary.all().filter(func(c: Challenge) -> bool: return c.kind in GROUPS[group] and not c.rival)
	for c: Challenge in list:
		_add(_row(rows, c), c, picks)
	_select(list[0])


func _add(b: Button, c: Challenge, picks: ButtonGroup) -> void:
	b.toggle_mode = true
	b.button_group = picks
	b.set_meta("challenge", c)
	b.focus_entered.connect(_select.bind(c))
	if _first == null:
		_first = b


func _row(rows: VBoxContainer, c: Challenge) -> Button:
	var open := Progress.open(c)
	var b := Ui.button(rows, "", _select.bind(c), "Row")
	b.custom_minimum_size.y = 58
	var r := Ui.inside(b, 16)
	var done := Progress.daily_done() if c.kind == K.DAILY else Progress.passed(c.id)
	Ui.picture(r, "lock" if not open else "check" if done else "challenge", 20, Ui.MUTED if not open else Ui.GOOD if done else Ui.ACCENT)
	Ui.label(r, c.title, "Strong", Color.TRANSPARENT if open else Ui.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(r)
	Ui.label(r, Challenge.KIND_NAMES[c.kind], "Small").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _select(c: Challenge) -> void:
	for b: Button in _list.find_children("*", "Button", true, false):
		if b.has_meta("challenge") and b.get_meta("challenge") == c:
			b.set_pressed_no_signal(true)
	if c == _current:
		return
	_current = c
	Ui.clear(_info)
	ChallengeCard.details(_info, c)
	if Progress.open(c):
		var r := Ui.row(_info)
		r.alignment = BoxContainer.ALIGNMENT_END
		Ui.button(r, "Start", interface.start.bind(c), "Primary")
	else:
		var r := Ui.row(_info)
		Ui.picture(r, "lock", 20, Ui.MUTED)
		Ui.paragraph(r, ChallengeCard.needs(c), "Strong").size_flags_horizontal = Control.SIZE_EXPAND_FILL


func first_focus() -> Control:
	return _first
