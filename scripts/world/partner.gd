class_name Partner
extends Node
## Gives someone of the crowd a body that can play. They take a pass, sometimes show a trick or two, and pass back;
## or they keep the ball up together with the player when asked to.
# shortcut: one person at a time, add a second body when two should play at once

signal rally_ended(passes: int, best: bool)

enum State { AWAY, RECEIVE, PLAY, WAIT, LEAVE }

const PASS_RANGE := 14.0
const ROOM := 2.8  ## metres to the player that they keep between two passes
const PASS_ANGLE := 0.3  ## radians a pass may miss them by
const PASS_SPEED := 11.0  ## anything faster is a shot
const ARRIVAL := 3.8  ## speed at which a pass reaches the feet, metres per second
const LEASH := 9.0  ## the game is over when the player walks further away
const PATIENCE := 7.0  ## seconds they wait for another pass
const ON_THE_GROUND: Array = [[&"stepover"], [&"drag_back"], [&"scissors"], [&"ball_roll"], [&"elastico"], [&"la_croqueta"], [&"toe_taps"], [&"body_feint", &"fake_shot"], [&"ball_roll", &"roll_stepover"], [&"scissors", &"heel_chop"], [&"toe_taps", &"foundations"], [&"la_croqueta", &"double_croqueta"]]
const IN_THE_AIR: Array = [[&"around_the_world"], [&"crossover"], [&"thigh_juggle"], [&"head_juggle"], [&"hop_the_world"], [&"instep_juggle", &"around_the_world"], [&"foot_stall"], [&"thigh_juggle", &"crossover"]]

var state := State.AWAY
var together := false  ## keeping it up with the player
var rally := 0  ## times the ball has gone over without touching the ground
var rng := RandomNumberGenerator.new()

var _person: Bystander
var _clock := 0.0  ## seconds in this state
var _loose := 0.0  ## seconds the ball has been lying closer to them than to the player
var _struck := false
var _side := Vector3.ZERO  ## direction from the player to where they stand while keeping it up
var _side_of := Vector3.INF  ## where the player was when that side was chosen

@onready var world: World = get_parent()
@onready var body: Freestyler = $Body
@onready var bot: Bot = $Bot
@onready var _crowd: Crowd = world.get_node("Crowd")
@onready var _player: Freestyler = world.get_node("Player")
@onready var _ball: Football = world.get_node("Football")


func _ready() -> void:
	bot.set_physics_process(false)
	body.hide()
	body.process_mode = Node.PROCESS_MODE_DISABLED
	body.play.mate = null
	body.ball_leaves = 1.6  # past the friends they stand with
	_crowd.avoid.append(body)
	_ball.kicked.connect(func(_strength: float, part: StringName) -> void: _struck = _struck or part == &"strike")
	body.play.passed.connect(_on_passed.bind(false))
	_player.play.passed.connect(_on_passed.bind(true))
	body.play.ball_grounded.connect(_end_rally)
	_player.play.ball_grounded.connect(_end_rally)
	Events.challenge_started.connect(func(_c: Challenge) -> void: leave())
	world.mode_changed.connect(_dismiss)  # also after travelling


# --- who joins in ---------------------------------------------------------------------------------
## The person the player could ask: near, on the same level, in sight.
func candidate(at: Vector3, reach: float) -> Bystander:
	var best: Bystander
	for b in _crowd.bodies():
		var gap: Vector3 = (body if b.away else b).global_position - at
		if (b.visible or b.away) and absf(gap.y) < 0.35 and gap.length() < reach:
			reach = gap.length()
			best = b
	return best


func ask(b: Bystander) -> void:
	_join(b)
	together = true
	rally = 0
	_side_of = Vector3.INF
	_player.play.mate = body.play
	_enter(State.WAIT)
	_player.get_node("Camera").recenter()


## They say goodbye and go back to where they were.
func leave() -> void:
	_end_rally()
	together = false
	_player.play.mate = null
	if state != State.AWAY:
		_enter(State.LEAVE)


func _join(b: Bystander) -> void:
	if state != State.AWAY:
		if b == _person:
			return
		_dismiss()
	_person = b
	b.step_out()
	body.avatar.wear(b.look)
	body.avatar.scale = b.avatar.scale
	body.ball = null
	body.recover(b.global_transform)
	body.ball = _ball
	body.show()
	body.process_mode = Node.PROCESS_MODE_INHERIT


## The bystander takes over again, right here.
func _dismiss() -> void:
	if state == State.AWAY:
		return
	leave()
	state = State.AWAY
	bot.set_physics_process(false)
	body.play.cancel()
	_ball.set_collision_mask_value(4, true)
	body.hide()
	body.process_mode = Node.PROCESS_MODE_DISABLED
	_person.step_back(body.global_position, body.heading)
	_person = null


func _enter(s: State) -> void:
	state = s
	_clock = 0.0
	_loose = 0.0
	body.play.mate = null
	body.play.hands_off = s in [State.WAIT, State.LEAVE]
	body.wish = Vector3.ZERO
	bot.set_physics_process(false)
	if body.play.hands_off and body.play.mode != Freestyle.Mode.FREE:
		body.play.cancel()


# --- passes ----------------------------------------------------------------------------------------
## A strike along the ground towards someone finds their feet.
func _take_pass() -> void:
	var v := _ball.linear_velocity
	if state == State.PLAY:
		_roll_to(_player.global_position)
		_enter(State.WAIT)
	elif world.mode == World.Mode.PLAY and not world.runner.active() and v.y < 2.5 and v.length() < PASS_SPEED:
		var to := _receiver(v.slide(Vector3.UP).normalized())
		if to:
			_player.play.finish()
			_roll_to(to.global_position)
			if to is Bystander:
				_join(to)
			_enter(State.RECEIVE)


func _receiver(way: Vector3) -> Node3D:
	var best: Node3D
	var off := PASS_ANGLE
	var people: Array[Node3D] = [body]
	if state == State.AWAY:
		people.assign(_crowd.bodies().filter(func(b: Bystander) -> bool: return b.visible))
	for b in people:
		var gap := b.global_position - _ball.global_position
		var flat := gap.slide(Vector3.UP)
		if flat.length() < PASS_RANGE and flat.length() > 1.0 and absf(gap.y + Football.RADIUS) < 0.5 and flat.angle_to(way) < off:
			var line := PhysicsRayQueryParameters3D.create(_ball.global_position + Vector3.UP * 0.1, b.global_position + Vector3.UP * 0.3, 1 | 8 | 32, [(b as CollisionObject3D).get_rid()])
			if world.get_world_3d().direct_space_state.intersect_ray(line).is_empty():
				off = flat.angle_to(way)
				best = b
	return best


func _roll_to(at: Vector3) -> void:
	var way := (at - _ball.global_position).slide(Vector3.UP)
	var v := way.normalized() * sqrt(ARRIVAL * ARRIVAL + 2.0 * _ball.surface.roll_drag * way.length())
	_ball.linear_velocity = v + Vector3.UP * 0.7
	_ball.angular_velocity = Vector3.UP.cross(v) / Football.RADIUS


func _on_passed(by_player: bool) -> void:
	rally += 1
	if by_player:
		_play()
	else:
		_enter(State.WAIT)


func _end_rally() -> void:
	if rally > 1:
		rally_ended.emit(rally, Progress.rallied(rally))
	rally = 0


# --- behaviour ----------------------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if _struck:  # one step later, when the ball is on its way
		_struck = false
		_take_pass()
	if state == State.AWAY:
		return
	_clock += delta
	var away := (_player.global_position - body.global_position).slide(Vector3.UP)
	body.aim = away.normalized()
	body.close_control = state == State.WAIT
	if state != State.LEAVE and away.length() > (LEASH if together else PASS_RANGE + 4.0):
		leave()
	match state:
		State.RECEIVE:
			_receive()
		State.PLAY:
			_show_off(away)
		State.WAIT:
			_wait(away, delta)
		State.LEAVE:
			_go_home()


func _receive() -> void:
	var gap := (_ball.global_position - body.global_position).slide(Vector3.UP)
	var v := _ball.linear_velocity.slide(Vector3.UP)
	if body.play.mode == Freestyle.Mode.GROUND:
		body.wish = Vector3.ZERO
		if v.length() < 1.8:
			_play()
		return
	if _clock > 6.0 or gap.length() > PASS_RANGE + 2.0:
		_enter(State.WAIT)
		return
	if v.length() > 1.0 and v.dot(gap) < 0.0:  # it is coming: step into its line
		gap += v * (-gap.dot(v) / v.length_squared())
	body.wish = Vector3.ZERO if gap.length() < 0.2 else gap.limit_length(1.0)


## Straight back, or after a trick or two.
func _play() -> void:
	var in_air := body.play.mode == Freestyle.Mode.AIR
	var routine: Array[StringName] = []
	if rng.randf() < 0.55:
		var tricks := IN_THE_AIR if in_air or together or rng.randf() < 0.3 else ON_THE_GROUND
		routine.assign(tricks[rng.randi() % tricks.size()])
	routine.append(&"instep_juggle" if together else &"pass")
	_enter(State.PLAY)
	var away := (_player.global_position - body.global_position).slide(Vector3.UP).normalized()
	_side = open_side(body.global_position, away.rotated(Vector3.UP, PI / 2.0), 3.0)
	bot.start(routine)


func _show_off(away: Vector3) -> void:
	var play := body.play
	if play.mode == Freestyle.Mode.GROUND and bot.index >= bot.routine.size() and not play.busy() and not play.waiting():
		bot.index = bot.routine.size() - 1  # did not get to the ball in time: once more
	play.mate = _player.play if together and bot.index >= bot.routine.size() else null  # once the last touch is on its way
	var next := bot.index if bot.index < bot.routine.size() else 0
	var way := away if next == bot.routine.size() - 1 else _side  # tricks go across in front of the player, the pass goes to them
	var turn := play.mode == Freestyle.Mode.GROUND and not together and not play.busy() and Tricks.get_trick(bot.routine[next]).follows.is_empty() and absf(angle_difference(body.heading, atan2(way.x, way.z))) > 0.35
	bot.set_physics_process(not turn)
	if turn:  # take the ball round first
		body.wish = way.normalized() * 0.5
	if _clock > 15.0 or play.mode == Freestyle.Mode.FREE and (play.ball_distance() > 2.5 or _clock > 1.0) and not play.busy() or _player.play.mode == Freestyle.Mode.GROUND and _player.play.ball_distance() < play.ball_distance():
		_enter(State.WAIT)  # lost it, or the player took it back


func _wait(away: Vector3, delta: float) -> void:
	if not together:
		body.wish = open_side(body.global_position, -away.normalized(), 1.5) * 0.6 if away.length() < ROOM else Vector3.ZERO
		if _clock > PATIENCE:
			leave()
		return
	if _side_of.distance_to(_player.global_position) > 1.2:
		_side_of = _player.global_position
		_side = open_side(_side_of, -away.normalized(), Freestyle.APART)
	var gap := away + _side * Freestyle.APART
	body.wish = (gap * 1.5).limit_length(1.0) if gap.length() > 0.35 else Vector3.ZERO
	var mine := _player.play.mode in [Freestyle.Mode.FREE, Freestyle.Mode.GROUND] and _ball.on_ground and body.play.ball_distance() < _player.play.ball_distance() and _player.play.ball_distance() > 1.0
	_loose = _loose + delta if mine else 0.0
	if _loose > 0.5:
		_enter(State.RECEIVE)


## The direction closest to `way` with room to play: nothing solid and no step within `far` metres.
func open_side(from: Vector3, way: Vector3, far: float) -> Vector3:
	for k in 12:
		var side := way.rotated(Vector3.UP, TAU / 12.0 * ceilf(k / 2.0) * (1.0 if k % 2 else -1.0))
		if Crowd.place_for(world.get_world_3d().direct_space_state, from, side, far + 0.5) != Vector3.INF:
			return side
	return way


func _go_home() -> void:
	var home := _person.home()
	var gap := (home - body.global_position).slide(Vector3.UP)
	body.wish = gap.limit_length(1.0) * 0.6
	if gap.length() < 0.15 or _clock > 5.0:
		_dismiss()
