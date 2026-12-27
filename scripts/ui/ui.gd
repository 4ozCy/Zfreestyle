class_name Ui
extends RefCounted
## Colours and small builders the screens share. Fonts, sizes and boxes come from assets/materials/ui_theme.tres.

const INK := Color("12161c")
const TEXT := Color("f3f0ea")
const MUTED := Color("a3aeb9")
const ACCENT := Color("ff7a52")
const GOLD := Color("f3c04e")
const GOOD := Color("6fc3b0")
const BAD := Color("e8705f")
const QUALITY: Array[Color] = [MUTED, TEXT, GOOD, GOLD]
const LEAN := 0.42  ## of the strokes: how far to the right they are at the top, per height


static func icon(name: String) -> Texture2D:
	return load("res://assets/ui/%s.svg" % name)


static func label(parent: Node, text: String, style := "", color := Color.TRANSPARENT) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = style
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	if parent:
		parent.add_child(l)
	return l


static func paragraph(parent: Node, text: String, style := "", width := 0.0) -> Label:
	var l := label(parent, text, style)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(parent: Node, text: String, pressed: Callable, style := "") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = style
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # lets a swipe that starts on it scroll the list
	b.pressed.connect(pressed)
	if style != "Row":
		springy(b)
	parent.add_child(b)
	return b


## Gives a little under the finger.
static func springy(b: BaseButton) -> void:
	b.offset_transform_enabled = true
	b.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	b.button_down.connect(func() -> void: b.create_tween().tween_property(b, "offset_transform_scale", Vector2.ONE * 0.95, 0.06))
	b.button_up.connect(func() -> void: b.create_tween().tween_property(b, "offset_transform_scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## One stroke like the middle one of the Z. `at` is its upper left corner without the lean.
static func stroke(on: Control, at: Vector2, wide: float, high: float, color: Color) -> void:
	if wide <= 0.0 or high <= 0.0:
		return
	var lean := Vector2(high * LEAN, 0)
	on.draw_colored_polygon(PackedVector2Array([at + lean, at + lean + Vector2(wide, 0), at + Vector2(wide, high), at + Vector2(0, high)]), color)


## Grows darker towards the lower edge, so writing can stand there.
static func sink(on: Control, box: Rect2, color: Color) -> void:
	var none := Color(color, 0.0)
	on.draw_polygon(PackedVector2Array([box.position, box.position + Vector2(box.size.x, 0), box.end, box.position + Vector2(0, box.size.y)]), PackedColorArray([none, none, color, color]))


static func picture(parent: Node, name: String, size := 22.0, color := TEXT) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.self_modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(t)
	return t


static func row(parent: Node, gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	parent.add_child(h)
	return h


static func column(parent: Node, gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v


static func panel(parent: Node, style := "Card") -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = style
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(p)
	return column(p)


## A row of tabs of which one is chosen; `show` gets its name.
static func tabs(parent: Node, names: Array, at: String, show: Callable) -> HBoxContainer:
	var r := row(parent, 2)
	var group := ButtonGroup.new()
	for name: String in names:
		var b := button(r, name, show.bind(name), "Tab")
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = name == at
	return r


## A row over the whole of a button.
static func inside(b: Button, edge: float) -> HBoxContainer:
	var r := row(b)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)
	r.offset_left = edge
	r.offset_right = -edge
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A slanted box in a colour, for writing that stands on it.
static func slab(color: Color, aside := 18.0, above := 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.skew.x = 0.2
	s.content_margin_left = aside
	s.content_margin_right = aside
	s.content_margin_top = above
	s.content_margin_bottom = above
	return s


## Pushes what follows to the far end of a row or column.
static func spacer(parent: Node) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c


## A column that scrolls and keeps the focused entry in view.
static func scroll(parent: Node, gap := 2) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.follow_focus = true
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(s)
	var v := column(s, gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


## The key or button currently bound to an action, drawn as a cap.
static func keycap(parent: Node, action: String) -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "Keycap"
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)
	label(p, key(action), "Strong").add_theme_font_size_override("font_size", 16)


static func key(action: String) -> String:
	if Settings.use_touch():
		return {"touch": "Touch", "shoot": "Shoot", "trick": "Trick", "jump": "Flick", "control": "Mod", "interact": "Use", "recall_ball": "Ball"}.get(action, "")
	return Settings.key_name(action)


## Replaces {action} in a text with the bound key.
static func with_keys(text: String) -> String:
	var thumb := Settings.use_touch()
	text = text.replace("{circle}", "draw a circle on {trick}" if thumb else "hold a sideways direction and press {trick}")
	text = text.replace("{catch}", "swipe down on {touch}" if thumb else "hold {control} and press {touch}")
	for action: String in Settings.ACTIONS:
		text = text.replace("{%s}" % action, key(action))
	return text.replace("{move}", "the stick" if Settings.use_touch() else "the left stick")


static func bar(parent: Node, ratio: float, height := 5.0, color := ACCENT) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.value = ratio
	b.custom_minimum_size.y = height
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color != ACCENT:
		var fill := (b.get_theme_stylebox("fill", "ProgressBar") as StyleBoxFlat).duplicate() as StyleBoxFlat
		fill.bg_color = color
		b.add_theme_stylebox_override("fill", fill)
	parent.add_child(b)
	return b


static func clear(parent: Node) -> void:
	for c in parent.get_children():
		parent.remove_child(c)
		c.queue_free()


static func number(n: int) -> String:
	var s := str(absi(n))
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return "-" + s if n < 0 else s


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


static func pop(c: Control, amount := 1.12) -> void:
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2.ONE * amount
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
