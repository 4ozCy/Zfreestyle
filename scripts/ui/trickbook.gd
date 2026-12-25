extends Screen
## All tricks with a live demonstration, the input, mastery, favourites, shortcuts and practice.

const FILTERS: Array[String] = ["All", "Ground", "Juggling", "Aerial", "Flick-ups", "Body & stalls", "Favourites"]

var _filter := 0
var _trick: Trick
var _list: VBoxContainer
var _tabs: HBoxContainer
var _info: VBoxContainer
var _demo: TrickDemo


func setup(_args: Dictionary) -> void:
	var body := page("Trickbook", "%d of %d landed, %d mastered" % [Progress.data.tricks.size(), Tricks.all.size(), Progress.mastered_count()])
	var left := Ui.column(body, 12)
	left.custom_minimum_size.x = 640
	_tabs = Ui.row(left, 0)
	var group := ButtonGroup.new()
	for i in FILTERS.size():
		var b := Ui.button(_tabs, FILTERS[i], _show_filter.bind(i), "Tab")
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == 0
	_list = Ui.scroll(left)
	var right := Ui.column(body, 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo = TrickDemo.new()
	_demo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_demo)
	_info = Ui.column(right, 8)
	_info.custom_minimum_size.y = 200
	_show_filter(0)


func _show_filter(i: int) -> void:
	_filter = i
	Ui.clear(_list)
	for t in Tricks.all:
		if i in range(1, 6) and t.category != i - 1 or i == 6 and not String(t.id) in Progress.data.favourites:
			continue
		_row(t)
	if _list.get_child_count() == 0:
		Ui.label(_list, "No favourites yet. Star a trick and it shows up here.", "Muted")
	elif _trick == null:
		_select(Tricks.all[0])


func _row(t: Trick) -> void:
	var open := t.tier <= Progress.open_tier()
	var b := Ui.button(_list, "", _select.bind(t), "Row")
	b.custom_minimum_size.y = 46
	b.focus_entered.connect(_select.bind(t))
	var r := HBoxContainer.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)
	r.offset_left = 14
	r.offset_right = -14
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)
	Ui.label(r, t.title, "", Color.TRANSPARENT if open else Ui.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if String(t.id) in Progress.data.favourites:
		Ui.picture(r, "star", 16, Ui.GOLD)
	Ui.spacer(r)
	if not open:
		Ui.picture(r, "lock", 16, Ui.MUTED)
		Ui.label(r, Progress.TIERS[t.tier], "Small").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif Progress.mastered(t.id):
		Ui.picture(r, "check", 18, Ui.GOOD)
	else:
		var m := Ui.bar(r, Progress.mastery(t.id), 4, Ui.GOOD)
		m.custom_minimum_size.x = 90
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Pips.add(r, t.difficulty)


func _select(t: Trick) -> void:
	if t == _trick:
		return
	_trick = t
	_demo.perform(t)
	_describe()


func _describe() -> void:
	var t := _trick
	var open := t.tier <= Progress.open_tier()
	Ui.clear(_info)
	var head := Ui.row(_info, 14)
	Ui.label(head, t.title, "Heading")
	Pips.add(head, t.difficulty)
	Ui.label(head, "%s  ·  starts %s  ·  %d points" % [Trick.CATEGORY_NAMES[t.category], "on the ground" if t.ball == Trick.Ball.GROUND else "in the air", t.points], "Muted").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.paragraph(_info, t.tip, "")
	var how := Ui.row(_info, 10)
	Ui.label(how, "Input", "Muted")
	Ui.label(how, t.input_text(), "Strong", Ui.ACCENT)
	var landed := int(Progress.data.tricks.get(String(t.id), {}).get("landed", 0))
	Ui.spacer(how)
	Ui.label(how, "Unlocks at %s" % Progress.TIERS[t.tier] if not open else "Mastered, landed %d times" % landed if Progress.mastered(t.id) else "Mastery %d%%, landed %d times" % [int(Progress.mastery(t.id) * 100), landed], "Muted")
	var r := Ui.row(_info, 10)
	var fav: bool = String(t.id) in Progress.data.favourites
	var star := Ui.button(r, "Favourite", _toggle_favourite)
	star.icon = Ui.icon("star" if fav else "star_line")
	star.expand_icon = true
	star.add_theme_color_override("icon_normal_color", Ui.GOLD if fav else Ui.TEXT)
	star.custom_minimum_size.x = 150
	if open and not t.is_basic() and not Settings.use_touch():
		Ui.label(r, "Shortcut", "Muted").size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for i in Settings.values.shortcuts.size():
			var b := Ui.button(r, Settings.key_name("shortcut_%d" % (i + 1)), _assign.bind(i))
			b.toggle_mode = true
			b.set_pressed_no_signal(Settings.values.shortcuts[i] == String(t.id))
			b.tooltip_text = "Now: %s" % Tricks.get_trick(Settings.values.shortcuts[i]).title if Tricks.by_id.has(StringName(Settings.values.shortcuts[i])) else "Empty"
	Ui.spacer(r)
	if open and interface.playing() and not interface.world.runner.active():
		Ui.button(r, "Practise", func() -> void:
			interface.hud.practise(t)
			interface.close_all(), "Primary")


func _toggle_favourite() -> void:
	var f: Array = Progress.data.favourites
	if String(_trick.id) in f:
		f.erase(String(_trick.id))
	else:
		f.append(String(_trick.id))
	Progress.changed()
	_describe()
	_show_filter(_filter)


func _assign(slot: int) -> void:
	Settings.values.shortcuts[slot] = String(_trick.id)
	Settings.set_value("shortcuts", Settings.values.shortcuts)
	_describe()


func first_focus() -> Control:
	return _list.get_child(0) if _list.get_child(0) is Button else _tabs.get_child(0)
