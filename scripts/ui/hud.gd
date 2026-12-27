class_name Hud
extends Control
## Shown while playing: combo, tricks, what the ball is doing and which buttons matter right now.

const MILESTONES: Array[int] = [1000, 2500, 5000, 10000, 20000, 40000]
const ROUND: Array[int] = [25, 50, 100, 200, 300, 500, 1000]  ## touches worth a word
const WORTH := 10  ## a best below this is not worth one
const COMBO_WIDTH := 380.0

var world: World:
	set(value):
		world = value
		$Challenge.world = value
		$Versus.world = value
		$BallGuide.play = value.player.play
		$BallGuide.ball = value.ball
		$BallGuide.runner = value.runner
		value.player.play.trick_started.connect(func(t: Trick) -> void:  # says what it is while it can be seen
			if (t.ball == Trick.Ball.GROUND and t.button in ["trick", "jump"] or t.category == Trick.Category.SHOT) and Settings.values.hints:
				_show_pop(t.title, "", Ui.TEXT, 1.4))
		value.runner.stage_cleared.connect(func(text: String) -> void:
			Sound.play(&"stage")
			_show_pop("Next part", text, Ui.GOOD, 1.6))
		value.partner.rally_ended.connect(func(passes: int, best: bool) -> void:
			_show_pop("%d passes" % passes, "Your longest yet" if best else "Longest %d" % Progress.data.stats.best_rally, Ui.GOOD if best else Ui.TEXT, 1.6))
		value.street_show.changed.connect(_on_show)
		value.scored.connect(func(metres: float) -> void:
			Sound.play(&"bank")
			$Shout.say("Goal", Ui.ACCENT)
			_show_pop("From %d metres" % roundi(metres), "", Ui.GOLD, 1.8))
		value.runner.shown.connect(func(what: StringName) -> void: _shown_last = what)
		value.runner.moment.connect(func(mine: bool) -> void: $Shout.say(String(_shown_last), Ui.ACCENT if mine else Ui.MUTED))
		value.runner.announced.connect(func(title: String, line: String, color: Color) -> void: _show_pop(title, line, color, 1.3))
		value.runner.stumbled.connect(func(text: String) -> void:
			Sound.play(&"drop", 0.8, 1.0, 0.5)
			_show_pop("Dropped", text, Ui.BAD, 1.6))
var _hint_key := ""
var _shown_last := &"goal"
var _next_milestone := 0
var _combo_fade: Tween
var _pop_fade: Tween
var _shown_score := 0.0
var _next := 0.0  ## seconds until the hints are checked again
var _room := COMBO_WIDTH  ## for the names in the combo
var _kept := 0  ## touches of this run
var _to_beat := 0  ## the best before it
var _watched := 0  ## people of a street show, to notice a change

@onready var _combo: Control = $Bottom/Combo
@onready var _score: Label = $Bottom/Combo/Column/Row/Score
@onready var _multiplier: Label = $Bottom/Combo/Column/Row/Multiplier
@onready var _sequence: Label = $Bottom/Combo/Column/Sequence
@onready var _pop: VBoxContainer = $Pop
@onready var _hints: HBoxContainer = $Bottom/HintChip/Hints
@onready var _status: Label = $Bottom/Status
@onready var _fps: Label = $Fps
@onready var _prompt: PanelContainer = $Bottom/Prompt


func _ready() -> void:
	_pop.modulate.a = 0.0
	$Pop/Title.add_theme_stylebox_override("normal", Ui.slab(Color(Ui.INK, 0.86), 26, 0))
	$Pop/Line.add_theme_color_override("font_color", Ui.INK)
	Events.combo_changed.connect(_on_combo_changed)
	Events.combo_banked.connect(_on_combo_banked)
	Events.trick_done.connect(func(t: Trick, q: int) -> void:
		_show_pop(t.title, Combo.QUALITY_NAMES[q], Ui.QUALITY[q])
		Ui.pop(_pop, 1.05 + 0.1 * q))
	Events.touched.connect(_on_touched)
	Events.saved.connect(func() -> void: _show_pop("Saved", "", Ui.GOOD))
	Events.trick_failed.connect(func(t: Trick, why: String) -> void: _show_pop(t.title, why, Ui.BAD))
	Events.challenge_started.connect(func(c: Challenge) -> void: _show_pop(c.title, "Get ready", Ui.ACCENT, 1.2))
	Events.challenge_finished.connect(func(c: Challenge, passed: bool, r: Dictionary) -> void:
		_show_pop(("You beat %s" if c.rival else "%s passed") % c.title if passed else "Not this time", "" if passed else r.reason, Ui.BAD, 1.3)
		if passed:
			Ui.pop(_pop, 1.5))
	Settings.changed.connect(func(_key: String) -> void: _arrange())
	Settings.device_changed.connect(_arrange)
	resized.connect(_arrange)
	_arrange()


## Thumbs need the lower corners on touch screens: the combo goes between the buttons.
func _arrange() -> void:
	var middle := size.x / 2.0
	_room = COMBO_WIDTH
	if Settings.use_touch():
		var k := float(Settings.values.touch_scale)
		var run: Array = TouchControls.BUTTONS.sprint
		var mod: Array = TouchControls.BUTTONS.control
		var left: float = (run[4].x + run[2]) * k + 28.0
		var right: float = size.x + (mod[4].x - mod[2]) * k - 28.0
		_room = clampf(right - left, 120.0, COMBO_WIDTH)
		middle = clampf(middle, left + _room / 2.0, maxf(right - _room / 2.0, left + _room / 2.0))
	$Bottom.position.x = middle - $Bottom.size.x / 2.0


func practise(t: Trick) -> void:
	$Challenge.practise(t)


# --- combo ------------------------------------------------------------------------------------------
func _on_combo_changed(combo: Combo) -> void:
	if combo.is_empty():
		_next_milestone = 0
		return
	if world.player.play.foe:  # goals are what counts there
		_combo.hide()
		return
	if _combo_fade:
		_combo_fade.kill()
	if not _combo.visible:
		_shown_score = 0.0
	_combo.show()
	_combo.modulate.a = 1.0
	_multiplier.text = "×%.1f" % combo.multiplier
	_sign(_multiplier, Ui.ACCENT.lerp(Ui.GOLD, inverse_lerp(1.0, 5.0, combo.multiplier)))
	var names := combo.sequence.slice(-4).map(func(id: StringName) -> String: return Tricks.get_trick(id).title)
	var font := _sequence.get_theme_font("font")
	while names.size() > 1 and font.get_string_size("  +  ".join(names), HORIZONTAL_ALIGNMENT_LEFT, -1, _sequence.get_theme_font_size("font_size")).x > _room:
		names.pop_front()
	_sequence.text = "  +  ".join(names)
	if _next_milestone < MILESTONES.size() and combo.score() >= MILESTONES[_next_milestone]:
		while _next_milestone < MILESTONES.size() and combo.score() >= MILESTONES[_next_milestone]:
			_next_milestone += 1
		Events.combo_milestone.emit(MILESTONES[_next_milestone - 1])
		Ui.pop(_score, 1.45)
	else:
		Ui.pop(_score, 1.06)


func _on_touched(_part: StringName, _side: int, _quality: int) -> void:
	if _kept == 0 or Progress.juggle < _kept:
		_to_beat = Progress.data.stats.best_juggle if Progress.data.stats.best_juggle > Progress.juggle else 0
	_kept = Progress.juggle
	var best := _to_beat >= WORTH and _kept == _to_beat + 1
	if best or _kept in ROUND:
		Sound.play(&"milestone" if best else &"stage")
		_show_pop("New best" if best else "%d in the air" % _kept, "%d touches" % _kept if best else "", Ui.GOLD, 1.2)


func _on_combo_banked(combo: Combo, points: int, clean: bool) -> void:
	if not clean and _kept >= 5 and not world.runner.active():
		var short: int = Progress.data.stats.best_juggle - _kept
		_show_pop("%d touches" % _kept, "%d more for your best" % (short + 1) if short > 0 else "Your best" if _kept >= WORTH else "", Ui.GOLD, 1.6)
	_kept = 0
	if points < 40 or world.player.play.foe:
		_combo.hide()
		return
	_score.text = Ui.number(points)
	_multiplier.text = "Clean finish" if clean else "Dropped: the multiplier is gone" if combo.multiplier > 1.3 else "Dropped"
	_sign(_multiplier, Ui.GOOD if clean else Ui.MUTED)
	if _combo_fade:
		_combo_fade.kill()
	_combo_fade = create_tween()
	_combo_fade.tween_interval(1.9)
	_combo_fade.tween_property(_combo, "modulate:a", 0.0, 0.5)
	_combo_fade.tween_callback(_combo.hide)


## People stop to watch, somebody joins or leaves, there is a tip, or it is over.
func _on_show(people: int, tips: int) -> void:
	var row := $Show/Row
	if people == 0:
		$Show.hide()
		if tips > 0:
			_show_pop("Street show", "%d coins in tips" % tips, Ui.GOLD, 1.8)
	else:
		if _watched == 0:
			_show_pop("People stop to watch", "A clean finish earns tips", Ui.GOLD, 1.8)
		$Show.show()
		Ui.clear(row)
		Ui.picture(row, "people", 20)
		Ui.label(row, str(people), "Strong")
		Ui.picture(row, "coin", 20, Ui.GOLD)
		Ui.label(row, str(tips), "Strong", Ui.GOLD)
		Ui.pop($Show, 1.12)
	_watched = people


## Dark writing on a slanted plate in a colour.
func _sign(l: Label, color: Color) -> void:
	l.add_theme_color_override("font_color", Ui.INK)
	l.add_theme_stylebox_override("normal", Ui.slab(color, 18, 0))


func _show_pop(title: String, line: String, color: Color, seconds := 0.9) -> void:
	var fresh: bool = $Pop/Title.text != title or _pop.modulate.a < 0.9
	$Pop/Title.text = title
	$Pop/Line.text = line
	$Pop/Line.visible = line != ""
	_sign($Pop/Line, color)
	if _pop_fade:
		_pop_fade.kill()
	_pop.modulate.a = 1.0
	_pop_fade = create_tween()
	_pop_fade.tween_interval(seconds)
	_pop_fade.tween_property(_pop, "modulate:a", 0.0, 0.35)
	if not fresh:
		return
	Ui.pop(_pop, 1.10)
	_pop.offset_transform_enabled = true
	_pop.offset_transform_position.x = -46.0
	_pop.create_tween().tween_property(_pop, "offset_transform_position:x", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# --- state of the ball, hints, prompt -------------------------------------------------------------------
func _process(delta: float) -> void:
	if _fps.visible != Settings.values.show_fps:
		_fps.visible = Settings.values.show_fps
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), _fps.visible)
	if _fps.visible:
		var screen := get_viewport().get_viewport_rid()
		_fps.text = "%d fps · %d lines · scripts %.0f+%.0f ms · drawing %.0f ms · graphics %.0f ms · %s · %s" % [Engine.get_frames_per_second(), Settings.lines(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu(),
				RenderingServer.viewport_get_measured_render_time_gpu(screen), Phone.driver(), RenderingServer.get_video_adapter_name()]
	if not is_visible_in_tree():
		return
	_pop.anchor_top = 0.17 if $Versus.visible else 0.09
	_pop.anchor_bottom = _pop.anchor_top
	var play := world.player.play
	if not play.combo.is_empty():
		var score := float(play.combo.score())
		_shown_score = move_toward(_shown_score, score, maxf(absf(score - _shown_score) * 9.0, 60.0) * delta)  # counts up
		_score.text = Ui.number(roundi(_shown_score))
	_status.text = _state(play)
	_status.visible = _status.text != ""
	_next -= delta
	if _next < 0.0:
		_next = 0.1
		_update_hints(play)


func _state(play: Freestyle) -> String:
	if world.partner.together:
		return "%d passes" % world.partner.rally if world.partner.rally > 1 else ""
	match play.mode:
		Freestyle.Mode.AIR:
			var best: int = Progress.data.stats.best_juggle
			return "" if Progress.juggle < 2 else "%d in the air, best %d" % [Progress.juggle, best] if best > Progress.juggle and best >= WORTH else "%d in the air" % Progress.juggle
		Freestyle.Mode.STALL:
			return "" if play.stall_part == &"sole" else "Stall %.1f s" % play.stall_time
	var far := play.ball_distance()
	return "Ball %d m away" % int(far) if far > 3.0 and play.foe == null else ""


## Rebuilds the hint line only when its content changes.
func _update_hints(play: Freestyle) -> void:
	var near := world.near
	var lines: Array = []  # [[actions], text]
	if Settings.values.hints and not Settings.use_touch():  # the touch buttons say it themselves
		var way := PlayerInput.direction()
		var trick := play.preview("trick", false, way)
		if play.foe:
			lines = [[["shoot"], "Tackle"]] if play.hands_off else [[["shoot"], "Shoot, hold for power, tap for the legs"], [["trick"], trick]]
		else:
			match play.mode:
				_ when play.fresh_drop():
					lines = [[["touch"], "Again"]]
				Freestyle.Mode.FREE:
					if play.ball_distance() > 4.0:
						lines.append([["recall_ball"], "Bring the ball back"])
				Freestyle.Mode.GROUND:
					lines = [[["jump"], play.preview("jump", false, way)], [["trick"], trick], [["shoot"], "Pass, hold to shoot"]]
				Freestyle.Mode.AIR:
					lines = [[["touch"], "Pass it over" if play.mate else "Keep up"], [["trick"], trick], [["control", "touch"], "Stall"]] + ([] if play.mate else [[["shoot"], play.preview("shoot", false, way)]])
				Freestyle.Mode.STALL:
					if play.stall_part == &"foot":
						lines = [[["touch"], "Pop up"], [["trick"], trick], [["control", "touch"], "Set down"]]
					elif play.stall_part != &"sole":
						lines = [[["touch"], "Pop up"]]
	var key := str(Settings.device, Settings.use_touch(), near, lines.map(func(l: Array) -> String: return str(l[0], l[1].id if l[1] is Trick else l[1])))
	if key == _hint_key:
		return
	_hint_key = key
	Ui.clear(_hints)
	for l: Array in lines:
		if l[1] == null:
			continue
		var r := Ui.row(_hints, 6)
		for action: String in l[0]:
			Ui.keycap(r, action)
		Ui.label(r, l[1].title if l[1] is Trick else l[1], "Small", Ui.TEXT)
	$Bottom/HintChip.visible = _hints.get_child_count() > 0
	_prompt.visible = not near.is_empty()
	if not near.is_empty():
		var row: HBoxContainer = _prompt.get_child(0)
		Ui.clear(row)
		Ui.keycap(row, "interact")
		Ui.label(row, near.title, "Strong")
		Ui.label(row, near.hint, "Muted")
