class_name TrickDemo
extends Stage
## Performs a trick over and over with the real body, ball and physics.

const FREESTYLER := preload("res://scenes/player/freestyler.tscn")
const FOOTBALL := preload("res://scenes/football/football.tscn")

var _bot := Bot.new()
var _body: Freestyler


func _init() -> void:
	rings = [1.75, 1.80, 4.2, 4.26, 9.0]  # tricks travel


func build() -> void:
	distance = 4.1
	yaw = 0.7
	focus = Vector3(0, 1.0, 0.2)
	var ball := FOOTBALL.instantiate() as Football
	_body = FREESTYLER.instantiate() as Freestyler
	_body.ball = ball
	ball.position = Vector3(0, 0.3, 0.5)
	view.add_child(ball)
	view.add_child(_body)
	_body.avatar.wear(Progress.look())
	Closet.dress_ball(ball, Progress.ball())
	_bot.body = _body
	_bot.touches_between = 2
	view.add_child(_bot)


func perform(trick: Trick) -> void:
	var routine: Array[StringName] = []
	if not trick.follows.is_empty():
		routine.append(trick.follows[0])
	routine.append(trick.id)
	_bot.routine = routine
	_bot.index = 0
	_body.recover(Transform3D.IDENTITY)


func _process(delta: float) -> void:
	super(delta)
	if _body.play.ball_distance() > 3.5 and not _body.play.busy():  # shot away: another one
		_body.recall_ball()
	focus = focus.lerp(_body.global_position + Vector3(0, 1.0, 0) + _body.global_basis.z * 0.2, 1.0 - exp(-4.0 * delta))
