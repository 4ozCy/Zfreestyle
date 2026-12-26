class_name SpeedTest
extends Screen
## Finds out which graphics driver this phone draws faster with: measures the running one, starts the game once with
## the other, measures again and keeps the better. That start is a one-off, so a driver that crashes locks nobody out,
## and one that shows nothing does not count, however fast it is at that.

const PATH := "user://speed.json"
const FRESH := {"trying": "", "done": false, "news": false, "fps": {}}  ## fps: driver -> frames per second in each of the sizes
const FINER := 1080  ## lines of the larger picture, the smaller one has two thirds
const SETTLE := 1.5
const SECONDS := 3.5

static var _data := {}

var _bar: ProgressBar
var _measuring := false


static func data() -> Dictionary:
	if _data.is_empty():
		_data = SaveFile.read(PATH, FRESH)
	return _data


## Whether the title screen should open this: never measured, in the middle of it, or results nobody has seen.
static func due() -> bool:
	return Phone.here() and (not data().done or data().news)


static func forget() -> void:
	_data = FRESH.duplicate(true)
	_save()


static func _save() -> void:
	SaveFile.write(PATH, _data)


static func sizes() -> Array[int]:
	var top := mini(FINER, Phone.screen().y)
	return [top, top * 2 / 3]


func setup(_args: Dictionary) -> void:
	if data().done:
		_show_results()
	elif _data.trying and _data.trying != Phone.driver():  # it never got here
		_data.fps[_data.trying] = [0.0, 0.0]
		_finish()
	else:
		_measure()


func _card(title: String, text: String) -> VBoxContainer:
	Ui.clear(self)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom.offset_bottom = -44
	bottom.alignment = BoxContainer.ALIGNMENT_END
	add_child(bottom)
	var card := Ui.panel(bottom, "")
	card.get_parent().size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_constant_override("separation", 14)
	Ui.label(card, title, "Heading")
	Ui.paragraph(card, text, "", 640)
	return card


func _measure() -> void:
	var card := _card("Finding the fastest graphics for your phone", "This happens once and takes about half a minute. The game starts again by itself, once or twice.")
	_bar = Ui.bar(card, 0.0, 8)
	Ui.button(Ui.row(card), "Skip", interface.back)
	_measuring = true
	var fps: Array[float] = []
	for lines in sizes():
		Settings.held_lines = lines
		await _wait(SETTLE)
		var from := Time.get_ticks_usec()
		var frames := Engine.get_frames_drawn()
		await _wait(SECONDS)
		fps.append(snappedf((Engine.get_frames_drawn() - frames) * 1e6 / (Time.get_ticks_usec() - from), 0.1))
	if not _measuring:
		return
	_measuring = false
	Settings.held_lines = 0
	var picture := get_viewport().get_texture().get_image()
	var k := Vector2(picture.get_size()) / get_viewport().get_visible_rect().size
	var bar := picture.get_pixelv(_bar.get_global_rect().get_center() * k)
	if not shows_city(picture) or absf(bar.h - Ui.ACCENT.h) > 0.05 or bar.s < 0.4:
		fps = [0.0, 0.0]
	_data.fps[Phone.driver()] = fps
	for other: String in Phone.DRIVERS:
		if not _data.fps.has(other):
			_data.trying = other
			_save()
			Phone.restart(other)
			return
	_finish()


func _wait(seconds: float) -> void:
	create_tween().tween_property(_bar, "value", _bar.value + seconds / (sizes().size() * (SETTLE + SECONDS)), seconds)
	await get_tree().create_timer(seconds).timeout


func _finish() -> void:
	var best := fastest(_data.fps, Phone.driver())
	_data.merge({"trying": "", "done": true, "news": best != Phone.driver()}, true)
	_save()
	Phone.choose(best)
	Settings.set_value("auto_quality", true)
	Settings.set_value("auto_level", Settings.finest() if _data.fps[best][0] >= AutoQuality.SMOOTH else level_for(sizes()[1]))
	Settings.save()
	if _data.news:
		Phone.restart()
	else:
		_show_results()


## Whether there are houses in the upper half: sharp steps from left to right, which an empty screen or a bare sky has not.
static func shows_city(picture: Image) -> bool:
	var steps := 0
	for y in range(1, 10):
		var before := -1.0
		for x in range(1, 40):
			var l := picture.get_pixel(picture.get_width() * x / 40, picture.get_height() * y / 20).get_luminance()
			steps += int(before >= 0.0 and absf(l - before) > 0.05)
			before = l
	return steps >= 40


## The better driver over both sizes. `now` stays when the other is hardly faster.
static func fastest(fps: Dictionary, now: String) -> String:
	var best := now
	for d: String in fps:
		if fps[d][0] + fps[d][1] > (fps[best][0] + fps[best][1]) * 1.04:
			best = d
	return best


## The automatic level nearest to a height.
static func level_for(lines: int) -> int:
	var best := 0
	for i in Settings.LINES.size():
		if absi(Settings.LINES[i] - lines) < absi(Settings.LINES[best] - lines):
			best = i
	return best


func _show_results() -> void:
	if _data.news:
		_data.news = false
		_save()
	var card := _card("Fastest on your phone: %s" % Phone.driver(), report())
	var r := Ui.row(card)
	Ui.button(r, "Copy results", func() -> void:
		DisplayServer.clipboard_set(report())
		Events.notice.emit("Copied"))
	Ui.button(r, "Done", interface.back, "Primary")


static func report() -> String:
	var out: Array[String] = []
	for d: String in _data.fps:
		var fps: Array = _data.fps[d]
		out.append("%s: %s" % [d, "does not work" if fps[1] == 0.0 else "%d fps with %d lines, %d fps with %d" % [roundi(fps[0]), sizes()[0], roundi(fps[1]), sizes()[1]]])
	out.append("%s, %s, screen %d × %d at %d Hz" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), Phone.screen().x, Phone.screen().y, roundi(DisplayServer.screen_get_refresh_rate())])
	return "\n".join(out)


## Leaving early counts as "no, thanks".
func back() -> bool:
	if _measuring:
		_stop()
		_data.done = true
		_save()
	return false


func _stop() -> void:
	_measuring = false
	Settings.held_lines = 0
	_data.trying = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _measuring:  # frames in the background say nothing, so it is offered again at the next start
		_stop()
		_save()
		interface.back.call_deferred()
