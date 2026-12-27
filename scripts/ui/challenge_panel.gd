class_name ChallengePanel
extends PanelContainer
## The running challenge: objective, progress, time, drops, score. Also shows a trick being practised.

var world: World
var practising: Trick
var _shown := ""
var _landed := 0
var _ticked := 0  ## last of the final seconds that was heard

@onready var _title: Label = $Column/Head/Title
@onready var _time: Label = $Column/Head/Time
@onready var _goal: Label = $Column/Goal
@onready var _bar: ProgressBar = $Column/Bar
@onready var _status: Label = $Column/Foot/Status
@onready var _score: Label = $Column/Foot/Score
@onready var _hint: Label = $Column/Hint


func _ready() -> void:
	Events.trick_landed.connect(func(t: Trick, q: int) -> void:
		if t == practising:
			_landed += 1
			_status.text = "%s  ·  %d landed" % [Combo.QUALITY_NAMES[q], _landed])


func practise(t: Trick) -> void:
	practising = t
	_landed = 0
	_shown = ""
	_status.text = "Not landed yet"


func _process(_delta: float) -> void:
	var runner := world.runner
	visible = (runner.active() or practising != null) and not runner.objective is Battle and not runner.objective is Duel  # those have a panel of their own
	if not visible:
		return
	if not runner.active():
		_title.text = "Practice"
		_time.text = ""
		_goal.text = practising.title
		_set_hint(practising.input_text())
		_bar.value = Progress.mastery(practising.id)
		_score.text = ""
		return
	var o := runner.objective
	_title.text = runner.challenge.title + ("  %d/%d" % [runner.stage + 1, runner.challenge.stages.size()] if runner.challenge.stages.size() > 1 else "")
	if runner.state == ChallengeRunner.State.READY:
		_time.text = "Ready"
	elif runner.challenge.time > 0.0:
		var left := runner.time_left()
		_time.text = Ui.clock(ceilf(left)) if left >= 10.0 else "%.1f" % left
		_time.modulate = Ui.BAD if left < 10.0 else Color.WHITE
		if left < 5.0 and left > 0.0 and ceili(left) != _ticked:
			_ticked = ceili(left)
			Sound.play(&"tick")
	else:
		_time.text = Ui.clock(runner.clock)
		_time.modulate = Color.WHITE
	_goal.text = o.text
	_set_hint(Ui.with_keys(o.hint) if o.hint else "")
	_bar.value = o.progress / o.goal
	_status.text = o.status()
	var drops := ""
	if runner.challenge.lives > 0:
		drops = "%d of %d drops   " % [runner.drops, runner.challenge.lives]
	_score.text = drops + "%s pts" % Ui.number(runner.score())


func _set_hint(text: String) -> void:
	if text != _shown:
		_shown = text
		_hint.text = text
		_hint.visible = text != ""
