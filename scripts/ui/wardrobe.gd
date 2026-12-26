extends Screen
## Customization: try on, buy with coins earned in play, pick colours. The figure turns by dragging.

var _slot := "top"
var _items: VBoxContainer
var _preview: Preview
var _tabs: HBoxContainer


func setup(_args: Dictionary) -> void:
	var body := page("Customization", "Coins come from challenges, tiers and tips.")
	var left := Ui.column(body, 14)
	left.custom_minimum_size.x = 700
	_tabs = Ui.row(left, 0)
	var group := ButtonGroup.new()
	for slot: String in ["skin"] + Closet.SLOTS.keys():
		var b := Ui.button(_tabs, Closet.SLOTS.get(slot, "Face"), _show_slot.bind(slot), "Tab")
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = slot == _slot
	_items = Ui.scroll(left, 14)
	_preview = Preview.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_preview)
	_show_slot(_slot)


func _show_slot(slot: String) -> void:
	_slot = slot
	_preview.show_slot(slot)
	_refresh()


func _refresh() -> void:
	Ui.clear(_items)
	if _slot == "skin":
		_faces()
		_swatches("skin", Wardrobe.SKIN_TONES)
		return
	var grid := GridContainer.new()
	grid.columns = 3
	_items.add_child(grid)
	var worn := Progress.ball() if _slot == "ball" else String(Progress.look()[_slot])
	for item in Closet.in_slot(_slot):
		_card(grid, item, item.id == worn)
	for key: String in Closet.COLORS[_slot]:
		if _slot != "accessory" or worn != "None":
			_swatches(key, Wardrobe.HAIR_COLORS if key == "hair_color" else Closet.CLOTH)
	if _slot == "top" and worn != "Hoodie":
		_shirt_number()


func _faces() -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	_items.add_child(grid)
	for i in Wardrobe.FACES.size():
		var b := Ui.button(grid, "Face %d" % (i + 1), _choose.bind("face", Wardrobe.FACES[i]))
		b.custom_minimum_size = Vector2(157, 64)
		b.toggle_mode = true
		b.set_pressed_no_signal(Progress.look().face == Wardrobe.FACES[i])


## 0 leaves the shirt without a number.
func _shirt_number() -> void:
	Ui.label(_items, "Number", "Muted")
	var row := Ui.row(_items, 8)
	var now: int = Progress.look().number
	for step: int in [-10, -1, 0, 1, 10]:
		if step == 0:
			var l := Ui.label(row, str(now) if now > 0 else "None", "Title")
			l.custom_minimum_size.x = 90
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			Ui.button(row, "%+d" % step, _choose.bind("number", posmod(now + step, 100))).custom_minimum_size = Vector2(72, 52)


func _choose(key: String, value: Variant) -> void:
	Progress.wear(key, value)
	_preview.refresh()
	_refresh()


func _card(grid: GridContainer, item: Dictionary, worn: bool) -> void:
	var b := Ui.button(grid, "", _pick.bind(item))
	b.custom_minimum_size = Vector2(214, 78)
	b.toggle_mode = true
	b.set_pressed_no_signal(worn)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_right = -12
	v.offset_top = 10
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	Ui.label(v, item.title, "Strong")
	var r := Ui.row(v, 6)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if worn:
		Ui.picture(r, "check", 16, Ui.GOOD)
		Ui.label(r, "On", "Small")
	elif Progress.owns(item):
		Ui.label(r, "Owned", "Small")
	elif item.has("price"):
		Ui.picture(r, "coin", 16, Ui.GOLD)
		Ui.label(r, str(item.price), "Small", Ui.TEXT if Progress.data.coins >= item.price else Ui.BAD)
	elif item.has("challenge"):
		Ui.picture(r, "challenge", 15, Ui.ACCENT)
		Ui.label(r, "Win %s" % ChallengeLibrary.find(item.challenge).title, "Small").add_theme_font_size_override("font_size", 14)
	else:
		Ui.picture(r, "ball", 16, Ui.GOLD)
		Ui.label(r, "%d / %d goals" % [Progress.data.stats.goals, item.goals], "Small").add_theme_font_size_override("font_size", 14)


func _pick(item: Dictionary) -> void:
	if Progress.owns(item):
		_put_on(item)
	elif not item.has("price"):
		Events.notice.emit("Not yours yet: %s" % ("win %s first" % ChallengeLibrary.find(item.challenge).title if item.has("challenge") else "score %d goals in free play" % item.goals))
		_refresh()
	elif Progress.data.coins < item.price:
		Events.notice.emit("%d coins short" % (item.price - Progress.data.coins))
		_refresh()
	else:
		interface.ask("Buy %s?" % item.title, "%d of your %d coins." % [item.price, Progress.data.coins], "Buy", func() -> void:
			if Progress.buy(item):
				_put_on(item))
		_refresh()


func _put_on(item: Dictionary) -> void:
	Progress.wear(item.slot, item.id)
	_preview.refresh()
	_refresh()


func _swatches(key: String, colors: Array[Color]) -> void:
	Ui.label(_items, Closet.COLOR_NAMES[key], "Muted")
	var flow := HFlowContainer.new()
	_items.add_child(flow)
	var now: Color = Progress.look()[key]
	for c in colors:
		var b := Ui.button(flow, "", _choose.bind(key, c))
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = "#" + c.to_html(false)
		for state: String in ["normal", "hover", "pressed"]:
			var s := (b.get_theme_stylebox(state) as StyleBoxFlat).duplicate() as StyleBoxFlat
			s.bg_color = c if state == "normal" else c.lightened(0.12)
			if c.is_equal_approx(now):
				s.set_border_width_all(3)
				s.border_color = Ui.TEXT if c.get_luminance() < 0.6 else Ui.ACCENT
			b.add_theme_stylebox_override(state, s)


func first_focus() -> Control:
	return _tabs.get_child(2)
