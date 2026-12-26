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
	var slots: Array = ["skin"] + Closet.SLOTS.keys()
	var names := slots.map(func(slot: String) -> String: return Closet.SLOTS.get(slot, "Face"))
	_tabs = Ui.tabs(left, names, Closet.SLOTS[_slot], func(name: String) -> void: _show_slot(slots[names.find(name)]))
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
		_shelf(grid, "skin_%s" % Wardrobe.FACES[i], "Face %d" % (i + 1), Vector2(158, 124), _choose.bind("face", Wardrobe.FACES[i]), Progress.look().face == Wardrobe.FACES[i])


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
	var b := _shelf(grid, "%s_%s" % [item.slot, item.id], item.title, Vector2(214, 158), _pick.bind(item), worn)
	var v := Ui.column(b, 0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -8
	v.offset_bottom = -8
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	elif not item.has("goals"):
		Ui.picture(r, "challenge", 15, Ui.ACCENT)
		Ui.label(r, "Win %s" % _prize_of(item), "Small").add_theme_font_size_override("font_size", 14)
	else:
		Ui.picture(r, "ball", 16, Ui.GOLD)
		Ui.label(r, "%d / %d goals" % [Progress.data.stats.goals, item.goals], "Small").add_theme_font_size_override("font_size", 14)


static func _prize_of(item: Dictionary) -> String:
	return ChallengeLibrary.find(item.challenge).title if item.has("challenge") else "the Cup"


## A picture to choose.
func _shelf(grid: GridContainer, picture: String, title: String, room: Vector2, choose: Callable, worn: bool) -> Button:
	var b := Ui.button(grid, "", choose, "Item")
	b.custom_minimum_size = room
	b.tooltip_text = title
	b.accessibility_name = title
	b.toggle_mode = true
	b.set_pressed_no_signal(worn)
	var t := TextureRect.new()
	t.texture = load("res://assets/closet/%s.png" % picture)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	if room.y > 150:
		t.offset_bottom = -50
	b.add_child(t)
	return b


func _pick(item: Dictionary) -> void:
	if item.slot == "celebration":
		_preview.demonstrate(item.id)
	if Progress.owns(item):
		_put_on(item)
	elif not item.has("price"):
		Events.notice.emit("Not yours yet: %s" % ("score %d goals in free play" % item.goals if item.has("goals") else "win %s first" % _prize_of(item)))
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
		var b := Ui.button(flow, "", _choose.bind(key, c), "Swatch")
		b.custom_minimum_size = Vector2(48, 44)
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
