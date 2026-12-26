extends Screen
## The knockout cup: the whole draw with its scores, and the way into the player's next tie.

var _bracket: Bracket
var _info: VBoxContainer
var _go: Button


func setup(_args: Dictionary) -> void:
	var titles: int = Progress.data.cup.titles
	var body := page("Cup", "Lose and you are out" if titles == 0 else "Won once" if titles == 1 else "Won %d times" % titles)
	_bracket = Bracket.new()
	_bracket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bracket.size_flags_stretch_ratio = 1.7
	body.add_child(_bracket)
	_info = Ui.panel(body)
	_info.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.get_parent().size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if Progress.data.cup.seats.is_empty():
		Cup.draw()
	_fill()


func _fill() -> void:
	Ui.clear(_info)
	_bracket.show_up()
	if Cup.running():
		var tie := Cup.tie()
		ChallengeCard.details(_info, tie)
		_button("Play the %s" % tie.heading.to_lower(), interface.start.bind(tie))
		return
	var best := Cup.winner(Cup.FIRST[2])
	var banner := Control.new()
	banner.custom_minimum_size.y = 250
	banner.clip_contents = true
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trophy := preload("res://assets/ui/trophy.png")
	var face: Texture2D = null if best == Cup.YOU else Poster.picture(best)
	banner.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, banner.size)
		if best == Cup.YOU:
			banner.draw_rect(box, Ui.GOLD.lerp(Ui.INK, 0.80))
			for i in 3:
				Ui.stroke(banner, Vector2(box.size.x * 0.5 + (i - 1.8) * 92.0, 0), 60.0, box.size.y, Color(Ui.GOLD.lerp(Ui.INK, 0.25 + 0.18 * i), 0.9))
		else:
			Poster.paint(banner, box, face, Poster.tint(best), 0.36)
		var high := box.size.y * 0.94
		banner.draw_texture_rect(trophy, Rect2(box.size.x * (0.5 if best == Cup.YOU else 0.74) - high * 0.416, box.size.y * 0.03, high * 0.833, high), false))
	_info.add_child(banner)
	if best == Cup.YOU:
		Ui.label(_info, "Champion", "Title", Ui.GOLD).uppercase = true
		Ui.paragraph(_info, "Three wins and the trophy is yours. Everybody wants it back.", "", 420)
	else:
		var r := Cup.stage()
		Ui.label(_info, "%s wins the cup" % Rivals.TABLE[StringName(best)].name, "Title").uppercase = true
		Ui.paragraph(_info, "You went out in the %s against %s." % [Cup.ROUNDS[r].to_lower(), Rivals.TABLE[StringName(Cup.who(Cup.FIRST[r], 1))].name], "", 420)
	_button("New draw", func() -> void:
		Cup.draw()
		_fill()
		focus())


func _button(text: String, go: Callable) -> void:
	var r := Ui.row(_info)
	r.alignment = BoxContainer.ALIGNMENT_END
	_go = Ui.button(r, text, go, "Primary")


func first_focus() -> Control:
	return _go


## All seven ties from left to right, joined by lines.
class Bracket extends Control:
	const HIGH := 44.0  ## of one name
	const GAP := 40.0  ## between two rounds
	const FACE := Rect2(130, 88, 160, 160)  ## on a portrait

	var _shown := 0.0  ## rounds that have appeared
	var _faces := {}  ## drawing alone does not keep a picture loaded

	func show_up() -> void:
		for id: String in Progress.data.cup.seats:
			_faces[id] = Ui.icon("player") if id == Cup.YOU else Poster.picture(StringName(id))
		_shown = 0.0
		var t := create_tween()
		t.tween_method(func(x: float) -> void:
			_shown = x
			queue_redraw(), 0.0, 3.0, 0.9)
		accessibility_name = ", ".join(range(Cup.TIES).map(_told).filter(func(s: String) -> bool: return s != ""))

	func _told(tie: int) -> String:
		var score: Array = Progress.data.cup.ties[tie]
		return "%s %d, %s %d" % [_name(Cup.who(tie, 0)), score[0], _name(Cup.who(tie, 1)), score[1]] if score else ""

	func _name(id: String) -> String:
		return "–" if id == "" else "You" if id == Cup.YOU else Rivals.TABLE[StringName(id)].name

	func _box(tie: int) -> Rect2:
		var r := 0 if tie < Cup.FIRST[1] else 1 if tie < Cup.FIRST[2] else 2
		var wide := (size.x - GAP * 2.0) / 3.0
		var room := (size.y - 40.0) / (4 >> r)
		return Rect2(r * (wide + GAP), 40.0 + room * (tie - Cup.FIRST[r] + 0.5) - HIGH, wide, HIGH * 2.0)

	func _draw() -> void:
		var head := get_theme_font("font", "Subheading")
		var next := Cup.FIRST[Cup.stage()] if Cup.running() else -1
		for r in 3:
			var on := clampf(_shown - r, 0.0, 1.0)
			draw_string(head, Vector2(_box(Cup.FIRST[r]).position.x, 22), Cup.ROUNDS[r].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(Ui.ACCENT if r == Cup.stage() and Cup.running() else Ui.MUTED, on))
		for tie in Cup.TIES:
			var r := 0 if tie < Cup.FIRST[1] else 1 if tie < Cup.FIRST[2] else 2
			var on := clampf(_shown - r, 0.0, 1.0)
			if on == 0.0:
				continue
			var box := _box(tie)
			if r > 0:
				for side in 2:
					var from := _box((tie - Cup.FIRST[r]) * 2 + side + Cup.FIRST[r - 1])
					var a := Vector2(from.end.x, from.get_center().y)
					var b := Vector2(box.position.x, box.position.y + HIGH * (side + 0.5))
					draw_polyline(PackedVector2Array([a, Vector2(a.x + GAP / 2.0, a.y), Vector2(a.x + GAP / 2.0, b.y), b]), Color(Ui.ACCENT if Cup.who(tie, side) == Cup.YOU else Color(Ui.TEXT, 0.25), on * 0.9), 3.0)
			for side in 2:
				_entry(Rect2(box.position + Vector2(0, HIGH * side), Vector2(box.size.x, HIGH)), tie, side, on, head)
			if tie == next:
				draw_rect(box.grow(3.0), Color(Ui.ACCENT, on), false, 3.0)

	func _entry(box: Rect2, tie: int, side: int, on: float, font: Font) -> void:
		var id := Cup.who(tie, side)
		var score: Array = Progress.data.cup.ties[tie]
		var lost := id != "" and score and Cup.winner(tie) != id
		draw_rect(box.grow_individual(0, -1, 0, -1), Color(Color("1e2731") if not lost else Color("171d25"), on))
		var tone: Color = Ui.MUTED if id == "" else Progress.look().top_color if id == Cup.YOU else Poster.tint(StringName(id))
		var face := Rect2(box.position + Vector2(0, 1), Vector2(HIGH + 14.0, HIGH - 2.0))
		draw_rect(face, Color(tone.lerp(Ui.INK, 0.45 if not lost else 0.8), on))
		var dim := Color(1, 1, 1, on) if not lost else Color(0.45, 0.45, 0.45, on)
		if id == Cup.YOU:
			draw_texture_rect(_faces[id], Rect2(face.get_center() - Vector2.ONE * 15.0, Vector2.ONE * 30.0), false, Color(Ui.INK if tone.get_luminance() > 0.45 else Ui.TEXT, on))
		elif id != "":
			var cut := FACE
			cut.size.y = FACE.size.x * face.size.y / face.size.x
			draw_texture_rect_region(_faces[id], face, cut, dim)
		var ink := Color(Ui.ACCENT if id == Cup.YOU else Ui.TEXT, on) if not lost else Color(Ui.MUTED, on * 0.7)
		var line := box.position.y + HIGH / 2.0 + 9.0
		draw_string(font, Vector2(face.end.x + 14.0, line), _name(id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - face.size.x - 60.0, 24, ink)
		if score:
			draw_string(font, Vector2(box.end.x - 44.0, line), str(int(score[side])), HORIZONTAL_ALIGNMENT_CENTER, 34.0, 26, ink)
