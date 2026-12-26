extends Screen
## Who meets whom, before a battle or a duel. Goes on by itself, or at a tap.

const SECONDS := 3.0

var _challenge: Challenge
var _over := false


func setup(args: Dictionary) -> void:
	_challenge = args.challenge
	covers = true
	var who: Dictionary = Rivals.TABLE[_challenge.rival]
	var ground := Control.new()
	ground.draw.connect(_paint.bind(ground))
	var stage := FaceOff.new()
	stage.rival = who
	var shade := Control.new()
	shade.draw.connect(func() -> void: Ui.sink(shade, Rect2(0, shade.size.y * 0.5, shade.size.x, shade.size.y * 0.5), Color(Ui.INK, 0.95)))
	for c: Control in [ground, stage, shade]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	var all := frame(64, 34, 0)
	Ui.spacer(all)
	var row := Ui.row(all, 20)
	var left := _side(row, "You", Progress.TIERS[Progress.open_tier()], HORIZONTAL_ALIGNMENT_LEFT, -240.0)
	var middle := Ui.column(row, 6)
	middle.alignment = BoxContainer.ALIGNMENT_END
	var kind := Ui.label(middle, Challenge.KIND_NAMES[_challenge.kind], "Title", Ui.INK)
	kind.uppercase = true
	kind.add_theme_stylebox_override("normal", Ui.slab(Ui.ACCENT, 34, 0))
	kind.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rule := Ui.label(middle, Objective.make(_challenge.stages[0]).text, "Strong")
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right := _side(row, who.name, ["Beginner", "Regular", "Strong", "Expert", "The best of the hall"][who.level], HORIZONTAL_ALIGNMENT_RIGHT, 240.0)
	left.size_flags_stretch_ratio = 1.0
	right.size_flags_stretch_ratio = 1.0
	create_tween().tween_callback(go).set_delay(SECONDS)


func _side(parent: Node, title: String, line: String, to: HorizontalAlignment, from: float) -> VBoxContainer:
	var v := Ui.column(parent, -14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_END
	var name_ := Ui.label(v, title, "Display")
	name_.uppercase = true
	name_.horizontal_alignment = to
	Ui.label(v, line, "Subheading", Ui.MUTED).horizontal_alignment = to
	v.offset_transform_enabled = true
	v.offset_transform_position.x = from
	v.create_tween().tween_property(v, "offset_transform_position:x", 0.0, 0.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return v


## Two halves in the colours of the two, parted by a stroke of the Z.
func _paint(on: Control) -> void:
	var w := on.size.x
	var h := on.size.y
	var lean := h * Ui.LEAN / 2.0
	var tones: Array[Color] = [Progress.look().top_color, Poster.tint(_challenge.rival)]
	on.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w / 2.0 + lean, 0), Vector2(w / 2.0 - lean, h), Vector2(0, h)]), tones[0].lerp(Ui.INK, 0.80))
	on.draw_colored_polygon(PackedVector2Array([Vector2(w / 2.0 + lean, 0), Vector2(w, 0), Vector2(w, h), Vector2(w / 2.0 - lean, h)]), tones[1].lerp(Ui.INK, 0.72))
	for side in 2:
		for i in 3:
			Ui.stroke(on, Vector2(w * (0.27 + 0.46 * side) - lean + (i - 1.4) * h * 0.30, 0), h * 0.19, h, Color(tones[side].lerp(Ui.INK, 0.34 + 0.16 * i), 0.8))
	Ui.stroke(on, Vector2(w / 2.0 - lean - 13.0, 0), 26.0, h, Ui.ACCENT)


func enter() -> void:
	focus()
	interface.look()
	Sound.play(&"applause", 0.5, 1.0, 2.0)


func go() -> void:
	if not _over:
		_over = true
		interface.start(_challenge)


func back() -> bool:
	go()
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		go()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		go()
