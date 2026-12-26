extends Screen
## Every challenge: what is open, what is done, and what opens the rest.

const K := Challenge.Kind
const GROUPS := {
	"Keeping it up": [K.KEEP_UP, K.STALL, K.AIR], "Tricks": [K.EXECUTION, K.GROUND, K.VARIETY], "Combos": [K.COMBO, K.CREATIVE],
	"Running and shooting": [K.PRECISION, K.TIME_ATTACK], "Everything at once": [K.DAILY, K.MASTER],
}

var _list: VBoxContainer
var _info: VBoxContainer
var _current: Challenge


func setup(_args: Dictionary) -> void:
	var all := ChallengeLibrary.all()
	var body := page("Challenges", "%d of %d passed" % [Progress.passed_count(), all.size()])
	var left := Ui.column(body, 12)
	left.custom_minimum_size.x = 640
	_list = Ui.scroll(left)
	_info = Ui.panel(body)
	_info.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.get_parent().size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_info.add_theme_constant_override("separation", 12)
	_group("Rivals", all.filter(func(c: Challenge) -> bool: return c.rival != &""))
	for title: String in GROUPS:
		_group(title, all.filter(func(c: Challenge) -> bool: return c.kind in GROUPS[title] and not c.rival))
	_select(all[0])


func _group(title: String, list: Array[Challenge]) -> void:
	var head := Ui.label(_list, title, "Accent")
	head.custom_minimum_size.y = 44
	head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	for c in list:
		_row(c)


func _row(c: Challenge) -> void:
	var open := Progress.open(c)
	var b := Ui.button(_list, "", _select.bind(c), "Row")
	b.custom_minimum_size.y = 46
	b.focus_entered.connect(_select.bind(c))
	var r := HBoxContainer.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)
	r.offset_left = 14
	r.offset_right = -14
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)
	Ui.label(r, c.title, "", Color.TRANSPARENT if open else Ui.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(r)
	Ui.label(r, Challenge.KIND_NAMES[c.kind], "Small").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var done := Progress.daily_done() if c.kind == Challenge.Kind.DAILY else Progress.passed(c.id)
	Ui.picture(r, "lock" if not open else "check" if done else "challenge", 18, Ui.MUTED if not open else Ui.GOOD if done else Ui.ACCENT)


func _select(c: Challenge) -> void:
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
		Ui.paragraph(_info, needs(c), "Strong", 400)


## Why a challenge is still closed.
static func needs(c: Challenge) -> String:
	var need: Array[String] = []
	if Progress.tier() < c.tier:
		need.append("reach %s" % Progress.TIERS[c.tier])
	for id in c.after:
		if not Progress.passed(id):
			need.append("pass %s" % ChallengeLibrary.find(id).title)
	return "To open it, " + ", then ".join(need) + "."


func first_focus() -> Control:
	return _list.get_child(1)
