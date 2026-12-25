extends SceneTree
## Writes assets/materials/ui_theme.tres: the look of every screen. Run: godot --headless -s tools/build_theme.gd
const INK := Color("12161c")
const PANEL := Color("1a2028")
const RAISED := Color("242d38")
const LINE := Color("36424f")
const TEXT := Color("f3f0ea")
const MUTED := Color("a3aeb9")
const ACCENT := Color("ff7a52")
const DARK := Color("20130e")

var theme := Theme.new()


func _initialize() -> void:
	var body: Font = load("res://assets/fonts/barlow-medium.ttf")
	var strong: Font = load("res://assets/fonts/barlow-semibold.ttf")
	var title: Font = load("res://assets/fonts/barlow-condensed-bold.ttf")
	var sub: Font = load("res://assets/fonts/barlow-condensed-semibold.ttf")
	theme.default_font = body
	theme.default_font_size = 20
	theme.set_color("font_color", "Label", TEXT)
	for s: Array in [
			["Display", title, 92, TEXT], ["Title", title, 52, TEXT], ["Heading", title, 34, TEXT], ["Subheading", sub, 26, TEXT],
			["Strong", strong, 20, TEXT], ["Muted", body, 18, MUTED], ["Small", body, 16, MUTED], ["Score", title, 64, TEXT], ["Accent", sub, 24, ACCENT]]:
		theme.set_type_variation(s[0], "Label")
		theme.set_font("font", s[0], s[1])
		theme.set_font_size("font_size", s[0], s[2])
		theme.set_color("font_color", s[0], s[3])
	theme.set_constant("line_spacing", "Display", -12)
	theme.set_type_variation("Overlay", "Label")  # small text straight on the picture
	theme.set_font("font", "Overlay", strong)
	theme.set_font_size("font_size", "Overlay", 19)
	theme.set_constant("outline_size", "Overlay", 7)
	theme.set_color("font_outline_color", "Overlay", Color(INK, 0.6))

	# buttons: default, primary, list row, menu entry, tab
	_button("Button", strong, 20, box(RAISED, 8, 18, 10), box(Color("2e3945"), 8, 18, 10), box(Color("1f2731"), 8, 18, 10), TEXT, TEXT)
	_button("Primary", strong, 21, box(ACCENT, 8, 24, 12), box(Color("ff9370"), 8, 24, 12), box(Color("e5653f"), 8, 24, 12), DARK, DARK)
	_button("Row", body, 19, box(Color(1, 1, 1, 0.0), 6, 14, 9), box(Color(1, 1, 1, 0.06), 6, 14, 9), box(Color(1, 1, 1, 0.11), 6, 14, 9), TEXT, TEXT)
	var bar := box(Color(0, 0, 0, 0), 0, 22, 3)
	var lit := box(Color(0, 0, 0, 0), 0, 22, 3)
	lit.border_width_left = 5
	lit.border_color = ACCENT
	_button("MenuEntry", title, 36, bar, lit, lit, Color(TEXT, 0.82), TEXT)
	theme.set_stylebox("focus", "MenuEntry", lit)
	var tab := box(Color(0, 0, 0, 0), 0, 14, 8)
	var tab_on := box(Color(0, 0, 0, 0), 0, 14, 8)
	tab_on.border_width_bottom = 3
	tab_on.border_color = ACCENT
	_button("Tab", sub, 24, tab, tab, tab_on, MUTED, TEXT)
	theme.set_color("font_pressed_color", "Tab", TEXT)
	_button("Icon", body, 18, box(Color(1, 1, 1, 0.05), 8, 10, 8), box(Color(1, 1, 1, 0.12), 8, 10, 8), box(Color(1, 1, 1, 0.18), 8, 10, 8), TEXT, TEXT)

	# containers
	theme.set_stylebox("panel", "PanelContainer", box(PANEL, 12, 24, 22))
	for p: Array in [["Sheet", Color(INK, 0.94), 0, 40, 32], ["Card", PANEL, 12, 26, 22], ["Chip", Color(INK, 0.62), 8, 14, 7], ["Keycap", Color(TEXT, 0.14), 5, 8, 1], ["Inset", Color(0, 0, 0, 0.22), 10, 14, 12]]:
		theme.set_type_variation(p[0], "PanelContainer")
		theme.set_stylebox("panel", p[0], box(p[1], p[2], p[3], p[4]))
	var drawer := box(Color(INK, 0.94), 0, 40, 44)
	drawer.content_margin_left = 104
	theme.set_type_variation("Drawer", "PanelContainer")
	theme.set_stylebox("panel", "Drawer", drawer)
	for c: Array in [["HBoxContainer", 12], ["VBoxContainer", 10]]:
		theme.set_constant("separation", c[0], c[1])
	for c in ["h_separation", "v_separation"]:
		theme.set_constant(c, "GridContainer", 10)
		theme.set_constant(c, "HFlowContainer", 8)
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var focus := box(Color(0, 0, 0, 0), 6, 0, 0)
	focus.set_border_width_all(2)
	focus.border_color = Color(ACCENT, 0.8)
	theme.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	var line := StyleBoxLine.new()
	line.color = Color(LINE, 0.8)
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", 14)

	# bars and sliders
	theme.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.12), 3, 0, 0))
	theme.set_stylebox("fill", "ProgressBar", box(ACCENT, 3, 0, 0))
	theme.set_font_size("font_size", "ProgressBar", 1)
	var rail := box(Color(1, 1, 1, 0.14), 3, 0, 3)
	theme.set_stylebox("slider", "HSlider", rail)
	theme.set_stylebox("grabber_area", "HSlider", box(ACCENT, 3, 0, 3))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box(Color("ff9370"), 3, 0, 3))
	theme.set_icon("grabber", "HSlider", knob(TEXT, 20))
	theme.set_icon("grabber_highlight", "HSlider", knob(Color.WHITE, 24))
	theme.set_stylebox("focus", "HSlider", focus)
	for b in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", b, box(Color(1, 1, 1, 0.04), 3, 3, 3))
		theme.set_stylebox("grabber", b, box(Color(1, 1, 1, 0.20), 3, 3, 3))
		theme.set_stylebox("grabber_highlight", b, box(Color(1, 1, 1, 0.35), 3, 3, 3))
		theme.set_stylebox("grabber_pressed", b, box(ACCENT, 3, 3, 3))
		theme.set_stylebox("scroll_focus", b, box(Color(1, 1, 1, 0.08), 3, 3, 3))
	theme.set_color("default_color", "RichTextLabel", TEXT)
	theme.set_font("normal_font", "RichTextLabel", body)
	theme.set_font("bold_font", "RichTextLabel", strong)
	theme.set_stylebox("panel", "TooltipPanel", box(INK, 6, 12, 8))
	print("theme ", error_string(ResourceSaver.save(theme, "res://assets/materials/ui_theme.tres")))
	quit()


func box(color: Color, radius: int, h: float, v: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = h
	s.content_margin_right = h
	s.content_margin_top = v
	s.content_margin_bottom = v
	s.anti_aliasing = radius > 0
	return s


func knob(color: Color, size: int) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.86, 1.0])
	g.colors = PackedColorArray([color, color, Color(color, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t


func _button(type: String, font: Font, size: int, normal: StyleBox, hover: StyleBox, pressed: StyleBox, color: Color, active: Color) -> void:
	if type != "Button":
		theme.set_type_variation(type, "Button")
	theme.set_font("font", type, font)
	theme.set_font_size("font_size", type, size)
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, hover)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	var off := normal.duplicate() as StyleBoxFlat
	off.bg_color.a *= 0.45
	theme.set_stylebox("disabled", type, off)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = ACCENT if type != "Primary" else TEXT
	theme.set_stylebox("focus", type, focus)
	theme.set_color("font_color", type, color)
	for c in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(c, type, active)
	theme.set_color("font_disabled_color", type, Color(color, 0.38))
	theme.set_color("icon_disabled_color", type, Color(1, 1, 1, 0.35))
	theme.set_constant("h_separation", type, 10)
