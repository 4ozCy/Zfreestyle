class_name ChallengeRunner
extends Node3D
## Runs one challenge at a time: puts the player in place, feeds the current objective, enforces the rules, books the result.

signal stage_cleared(text: String)
signal stumbled(text: String)  ## a drop that did not end the run
signal announced(title: String, line: String, color: Color)
signal shown(what: StringName)  ## for the boards round the pitch, one of Pitch.SHOWS
signal closed  ## back to free play
signal moment(mine: bool)  ## something worth seeing again

enum State { IDLE, READY, RUNNING, DONE }

const COUNTDOWN := 1.4

@export var player: Freestyler
@export var course: Course
@export var rival: Rival
@export var crowd: Crowd

var state := State.IDLE
var challenge: Challenge
var objective: Objective
var stage := 0
var clock := 0.0  ## countdown while READY, then seconds since the start
var drops := 0
var banked := 0
var result := {}
var cut := func(change: Callable) -> void: change.call()  ## how people are put somewhere else; the interface darkens the picture for it
var _ball_was := Vector3.ZERO
var _props: Array[Node3D] = []  ## what a stage has put up, until the run is left


func _ready() -> void:
	var play := player.play
	play.touched.connect(func(part: StringName, side: int, quality: int) -> void: _feed(&"touched", [part, side, quality]))
	play.trick_landed.connect(func(trick: Trick, quality: int) -> void: _feed(&"landed", [trick, quality]))
	play.combo_changed.connect(func(combo: Combo) -> void: _feed(&"scored", [combo]))
	play.stall_held.connect(func(part: StringName, seconds: float) -> void: _feed(&"held", [part, seconds, get_physics_process_delta_time()]))
	play.combo_banked.connect(_on_banked)
	play.ball_grounded.connect(_on_grounded)
	player.ball.bounced.connect(_on_bounced)


## Somebody else is on: the camera looks at them and the player's buttons rest. null = back to the player.
func spotlight(on: Freestyler) -> void:
	Engine.time_scale = 1.0
	if player.has_node("Camera"):
		player.get_node("Camera").guest = on
		player.get_node("Input").benched = on != null


func put_up(prop: Node3D) -> void:
	_props.append(prop)
	add_child(prop)


func running() -> bool:
	return state == State.RUNNING


func active() -> bool:
	return state in [State.READY, State.RUNNING]


func time_left() -> float:
	return maxf(challenge.time - clock, 0.0) if state == State.RUNNING else challenge.time


func score() -> int:
	return banked + (player.play.combo.score() if state == State.RUNNING else 0)


# --- flow ------------------------------------------------------------------------------------
func start(c: Challenge) -> void:
	if active() and challenge.id == Cup.ID:
		give_up()  # else starting something else would undo a tie that goes badly
	_leave()
	challenge = c
	state = State.READY
	clock = COUNTDOWN
	stage = 0
	drops = 0
	banked = 0
	result = {}
	player.recover(Transform3D(Basis(Vector3.UP, deg_to_rad(c.yaw)), c.at))
	_enter_stage()
	Events.challenge_started.emit(c)


func restart() -> void:
	if challenge:
		start(challenge)


func give_up(reason := "Stopped") -> void:
	if active():
		_finish(false, reason)


func close() -> void:
	state = State.IDLE
	_leave()
	course.clear()
	closed.emit()


## The rival goes back to their spot and the audience to its own business.
func _leave() -> void:
	if objective:
		objective.end()
		objective = null
	for p in _props:
		p.queue_free()
	_props.clear()
	if rival:
		rival.busy = false
	if crowd:
		crowd.gather()


func _enter_stage() -> void:
	if objective:
		objective.end()
	objective = Objective.make(challenge.stages[stage])
	if objective is Objective.Gates:
		objective.start = challenge.at if stage == 0 else player.global_position
	course.present(objective, challenge)
	objective.begin(self)


func _finish(success: bool, reason := "") -> void:
	var left := time_left()
	banked = score() + (int(left * 10.0) if success else 0)
	state = State.DONE
	result = Progress.record(challenge, success, banked, objective.sides())
	result.merge({"score": banked, "reason": reason, "seconds": clock, "best": Progress.best(challenge.id)})
	course.clear()
	objective.end()
	Events.challenge_finished.emit(challenge, success, result)


func _physics_process(delta: float) -> void:
	match state:
		State.READY:
			clock -= delta
			_ball_was = player.ball.global_position
			if clock <= 0.0:
				clock = 0.0
				state = State.RUNNING
		State.RUNNING:
			clock += delta
			var at := player.ball.global_position
			var controlled := player.play.ball_distance() < 2.6 and player.ball.linear_velocity.length() < 10.0  # dribbled, not shot
			_feed(&"moved", [_ball_was, at, controlled])
			_ball_was = at
			_feed(&"tick", [delta])
			if state != State.RUNNING:
				return
			if challenge.time > 0.0 and clock >= challenge.time:
				_finish(false, "Out of time")
			elif challenge.area > 0.0 and (at - challenge.at).slide(Vector3.UP).length() > challenge.area + Football.RADIUS:
				_finish(false, "The ball left the circle")


# --- judging ------------------------------------------------------------------------------------
func _feed(what: StringName, args: Array) -> void:
	if state != State.RUNNING:
		return
	objective.callv(what, args)
	if objective.done():
		stage += 1
		if stage >= challenge.stages.size():
			_finish(true)
		else:
			stage_cleared.emit(objective.text)
			_enter_stage()
	elif objective.lost():
		_finish(false, objective.lost())


func _on_banked(combo: Combo, points: int, clean: bool) -> void:
	if state != State.RUNNING:
		return
	banked += points
	_feed(&"banked", [combo, points, clean])


func _on_grounded() -> void:
	if state != State.RUNNING:
		return
	if challenge.no_ground:
		_finish(false, "The ball touched the floor")
		return
	var had := objective.progress
	_feed(&"dropped", [])
	if challenge.lives > 0:
		drops += 1
		if drops >= challenge.lives:
			_finish(false, "Dropped at %s" % str(int(had)) if objective is Objective.Touches else "No drops left")
			return
		stumbled.emit("%d of %d drops" % [drops, challenge.lives])
	elif had >= 3.0 and objective is Objective.Touches:
		stumbled.emit("Dropped at %d. Go again" % had)


func _on_bounced(_speed: float, _surface: Surface) -> void:
	var at := player.ball.global_position
	if player.global_position.distance_to(at) > 4.0:  # shots, not a ball carried to the wall
		_feed(&"hit", [at])
