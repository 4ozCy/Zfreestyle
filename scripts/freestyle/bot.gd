class_name Bot
extends Node
## Plays a list of tricks with good timing: menu background, trickbook demonstrations, street performers and tests.

signal finished

@export var body: Freestyler
@export var routine: Array[StringName] = []
@export var loop := true
@export_range(0.0, 0.12) var sloppiness := 0.0  ## seconds of timing error
@export var stall_for := 1.6
@export var touches_between := 1  ## plain keep-ups between two aerial tricks

var index := 0
var _touches := 0
var _wait := 0.0
var _error := 0.0
var _home := Vector3.INF


func _ready() -> void:
	body.recovered.connect(func() -> void: _home = Vector3.INF)  # put somewhere else: that is the new place


## Plays something else from here, once.
func start(tricks: Array[StringName]) -> void:
	routine = tricks
	loop = false
	index = 0
	_touches = 0
	_wait = 0.0
	_home = Vector3.INF
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var play := body.play
	if body.ball == null or routine.is_empty():
		return
	if _home == Vector3.INF:
		_home = body.global_position
	_wait -= delta
	body.wish = Vector3.ZERO
	if play.mode == Freestyle.Mode.STALL:
		_balance(play)
		return
	if play.busy() or play.waiting():
		var next := _next()
		if play.cur and play.t >= play.cur.again and not play.waiting() and next and play.cur.id in next.follows:  # the second leg goes round before the way out
			play.perform(next.id)
			_advance()
		return
	if play.mode == Freestyle.Mode.AIR:
		_air(play)
	elif play.ball_distance() < 1.4 and play.mode == Freestyle.Mode.GROUND:
		_ground(play)
	elif body.ball.linear_velocity.length() < 0.6 or play.ball_distance() > 5.0:
		_fetch()


func _balance(play: Freestyle) -> void:
	var push := play.balance * 1.6 + play._balance_v * 0.5
	body.wish = (body.global_basis * Vector3(-push.x, 0, -push.y)).limit_length(1.0)
	if play.stall_part == &"sole":
		body.wish = Vector3.ZERO
	if play.stall_time > stall_for:
		body.wish = Vector3.ZERO  # a held direction would carry the ball away
		var next := _next()
		if next and next.ball == Trick.Ball.GROUND and not next.stall:  # set it down for the next ground trick
			play.press("touch", true)
		else:
			play.press("touch")
		play.release("touch")


func _air(play: Freestyle) -> void:
	var trick := _next()
	if trick == null:
		return
	if trick.ball == Trick.Ball.GROUND:  # finish the aerial part first
		trick = Tricks.get_trick(&"foot_stall")
	elif _touches < touches_between and not trick.is_basic():
		trick = Tricks.get_trick(&"instep_juggle")
	var f := body.ball.fall(trick.meet.y)
	if f.w == INF and trick.meet.y > 0.5:  # too low for this part: set it up with a high touch
		f = body.ball.fall(Tricks.FOOT.y)
		if f.w <= maxf(Freestyle.LEAD + _error, 0.02):
			play.perform(&"high_pop")
			_error = randf_range(-sloppiness, sloppiness)
		return
	if f.w <= maxf(trick.lead + _error, 0.02):  # late at worst, but never not at all
		play.perform(trick.id)
		_error = randf_range(-sloppiness, sloppiness)
		if trick == _next():
			_advance()
		else:
			_touches += 1


func _ground(play: Freestyle) -> void:
	if _wait > 0.0:
		return
	var trick := _next()
	if trick == null:
		return
	var in_air := trick.ball == Trick.Ball.AIR
	var home := (_home - body.global_position).slide(Vector3.UP)
	if home.length() > 1.5 and trick.follows.is_empty() and trick.id not in Freestyle.KICKS and (in_air or body.global_basis.z.angle_to(home) > 0.6):  # the tricks travel: dribble back, or at least round
		body.wish = home.normalized()
		return
	if in_air:
		play.perform(&"toe_flick")
	else:
		play.perform(trick.id)
		_advance()
	_wait = 0.25


func _fetch() -> void:
	var gap := (body.ball.global_position - body.global_position).slide(Vector3.UP)
	if gap.length() > 8.0:
		body.recall_ball()
	body.wish = gap.normalized()


func _next() -> Trick:
	return Tricks.get_trick(routine[index]) if index < routine.size() else null


func _advance() -> void:
	index += 1
	_touches = 0
	if index >= routine.size():
		finished.emit()
		if loop:
			index = 0
