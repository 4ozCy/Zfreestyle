class_name DuelBrain
extends RefCounted
## Plays one side of a duel. It sees the ball a moment late and goes where it should be by now, so a quick move to
## the side beats it, and a feint may make it stab at nothing. Better rivals see earlier and fall for less.

const REACT: Array[float] = [0.42, 0.32, 0.23, 0.16, 0.11]  ## seconds, by level
const PACE: Array[float] = [0.70, 0.80, 0.90, 0.97, 1.0]
const TACKLE: Array[float] = [0.30, 0.42, 0.55, 0.50, 0.45]  ## chance per look when the ball is far enough from the other's feet; the best are patient
const STAB: Array[float] = [0.26, 0.22, 0.17, 0.12, 0.08]  ## chance per look when it is not
const BITE: Array[float] = [0.90, 0.75, 0.58, 0.42, 0.28]  ## chance to fall for a feint, less each time it is seen again
const LEGS: Array[float] = [0.0, 0.12, 0.25, 0.35, 0.45]  ## chance per try to go through open legs
const SIDE_ON: Array[float] = [0.0, 0.2, 0.45, 0.7, 0.9]  ## radians the hips are turned while defending: a smaller gap between the legs
const LOOK := 0.2  ## seconds between two decisions
const PATIENCE := 3.5  ## seconds of standing off before it goes for the ball anyway

var corner := 0.0  ## of the goal the next shot goes to, -1..1
var wild := 0.0  ## how far its shots stray, on top of what everybody's do
var fooled := false  ## this tackle was provoked by a feint
var _duel: Duel
var _me := 1
var _level := 0
var _moves: Array[StringName] = []
var _past: Array[Array] = []  ## [ball, its velocity, the other one's] of the last steps, oldest first
var _look := 0.0
var _bite := 0.0
var _met := {}  ## feint -> how often it was seen
var _trick: Trick  ## the other one's, to notice a new one
var _waited := 0.0
var _rest := 0.0  ## seconds until the next move
var _dash := 0.0
var _way := Vector3.ZERO  ## of the dash
var _frozen := 0.0  ## seconds until it has understood that the ball was struck
var _weave := 1.0


func _init(duel: Duel, me: int, level: int, moves: Array) -> void:
	_duel = duel
	_me = me
	_level = level
	wild = (4 - level) * 0.035
	_moves.assign(moves)
	_duel.bodies[_me].side_on = SIDE_ON[level]


func reset() -> void:
	_past.clear()
	_bite = 0.0
	_dash = 0.0
	_rest = 0.6
	_waited = 0.0
	_frozen = 0.0
	fooled = false


func on_strike() -> void:
	_frozen = REACT[_level]


func step(delta: float) -> void:
	var body := _duel.bodies[_me]
	var ball := body.ball
	_past.append([ball.global_position, ball.linear_velocity, _duel.bodies[1 - _me].velocity])
	while _past.size() > 1 + int(REACT[_level] * Engine.physics_ticks_per_second):
		_past.pop_front()
	_look -= delta
	_rest -= delta
	body.wish = Vector3.ZERO
	body.sprinting = false
	if _duel.owner != 1 - _me:
		_waited = 0.0
	if _duel.owner == _me:
		body.guarding = false
		_attack(body, delta)
	elif _duel.owner == 1 - _me:
		body.guarding = true
		_defend(body, delta)
	elif _frozen > 0.0:
		_frozen -= delta
	else:
		body.guarding = false
		_chase(body)


## Where the ball is, judging by what was seen a moment ago.
func _ball_now() -> Vector3:
	var old: Array = _past[0]
	var at: Vector3 = old[0] + (old[1] as Vector3) * (_past.size() - 1.0) / Engine.physics_ticks_per_second
	return _inside(at)


func _inside(at: Vector3) -> Vector3:
	var local := _duel.place.affine_inverse() * at
	var half := Court.SIZE / 2.0 - Vector2(0.3, 0.3)
	return _duel.place * Vector3(clampf(local.x, -half.x, half.x), local.y, clampf(local.z, -half.y, half.y))


# --- without the ball -----------------------------------------------------------------------------------------
## Stays between the ball and the own goal, a step off, and waits for the ball to come loose from the feet.
func _defend(body: Freestyler, delta: float) -> void:
	var foe := _duel.bodies[1 - _me]
	_notice(foe, body)
	if _bite > 0.0:
		_bite -= delta
		if _bite <= 0.0:
			fooled = true
			body.play.poke()
	if body.play.busy():
		return
	# keeps pace with the other one as they were a moment ago, so it takes a change of direction to get away
	var ball := _ball_now()
	var pace := (_past[0][2] as Vector3).slide(Vector3.UP)
	var home := (_duel.goal_of(_me) - ball).slide(Vector3.UP)
	_waited += delta
	var gap := 0.75 if _waited > PATIENCE else clampf(1.1 + pace.length() * 0.2, 1.1, 2.1)
	var to := (ball + home.normalized() * minf(gap, home.length() - 0.4) - body.global_position).slide(Vector3.UP)
	var run := pace + to * 3.0
	body.sprinting = run.length() > body.jog_speed
	body.guarding = not body.sprinting
	body.wish = (run / (body.sprint_speed if body.sprinting else body.jog_speed)).limit_length(1.0) * PACE[_level]
	if _look > 0.0:
		return
	_look = LOOK
	if (ball - body.global_position).slide(Vector3.UP).length() < 1.3:
		var loose := (body.ball.global_position - foe.global_position).slide(Vector3.UP).length() > 0.62
		if body.play.rng.randf() < (TACKLE if loose or _waited > PATIENCE else STAB)[_level]:
			fooled = false
			body.play.poke()
			_waited = 0.0


## Falls for a trick that leaves the ball where it is, less so when it has been seen before.
func _notice(foe: Freestyler, body: Freestyler) -> void:
	var trick := foe.play.cur
	if trick == _trick:
		return
	_trick = trick
	if trick == null or trick.ball != Trick.Ball.GROUND or trick.events.any(func(e: Dictionary) -> bool: return e.do in ["push", "roll", "launch", "strike", "poke"]):
		return
	var times: int = _met.get(trick.id, 0)
	_met[trick.id] = times + 1
	if foe.global_position.distance_to(body.global_position) < 2.8 and body.play.rng.randf() < BITE[_level] * pow(0.65, times):
		_bite = 0.08 + REACT[_level] * 0.4


func _chase(body: Freestyler) -> void:
	var ball := _ball_now()
	var v: Vector3 = _past[0][1]
	var far := (ball - body.global_position).slide(Vector3.UP).length()
	var at := _inside(ball + v.slide(Vector3.UP) * minf(far / body.sprint_speed, 0.6))
	body.wish = ((at - body.global_position).slide(Vector3.UP) * 3.0).limit_length(1.0) * PACE[_level]
	body.sprinting = far > 1.0


# --- with the ball ----------------------------------------------------------------------------------------------
func _attack(body: Freestyler, delta: float) -> void:
	var play := body.play
	if play.busy() or play.waiting():
		body.wish = _way * 0.8 if _dash > 0.0 else Vector3.ZERO
		return
	var ball := body.ball.global_position
	var foe := _duel.bodies[1 - _me]
	var to := (_duel.goal_of(1 - _me) - ball).slide(Vector3.UP)
	var way := to.normalized()
	var across := Vector3.UP.cross(way)
	var gap := (foe.global_position - ball).slide(Vector3.UP)
	var ahead := gap.normalized().dot(way)
	var beaten := foe.play.stunned > 0.15
	var local := _duel.place.affine_inverse() * ball
	var there := local.z * (1.0 if _me == 0 else -1.0) > 0.2  # over the halfway line
	if there and play.ball_distance() < 1.2 and (to.length() < 2.5 or to.length() < 6.5 and (ahead < 0.6 or gap.length() > 3.0 or beaten and absf(gap.dot(across)) > 0.4)):
		corner = -1.0 if gap.dot(_duel.place.basis.x) > 0.0 else 1.0
		play.strike(clampf(0.16 + to.length() * 0.06, 0.2, 0.6))
		return
	if _dash > 0.0:
		_dash -= delta
		body.wish = _way * PACE[_level]
		body.sprinting = true
		return
	if gap.length() < 2.3 and ahead > 0.3 and not beaten:
		if _rest <= 0.0 and play.ball_distance() < 1.1:
			_rest = lerpf(1.1, 0.5, _level / 4.0)
			if gap.length() < 1.9 and _duel.panna_on(_me) and play.rng.randf() < LEGS[_level]:
				play.strike(0.0)
				return
			if not _moves.is_empty():
				_move(body, way, across, gap)
				return
		body.wish = (way * 0.35 + across * _weave).normalized() * 0.45  # holds it, looking for the way past
		return
	_weave = -1.0 if gap.dot(across) > 0.0 else 1.0
	body.wish = (way + across * _weave * (0.35 if ahead > 0.6 and gap.length() < 4.0 else 0.0)).normalized() * PACE[_level]
	body.sprinting = _level >= 1 or beaten


## A move, and off to the side it opens.
func _move(body: Freestyler, way: Vector3, across: Vector3, gap: Vector3) -> void:
	var rng := body.play.rng
	var trick := Tricks.get_trick(_moves[rng.randi() % _moves.size()])
	var x := (_duel.place.basis.inverse() * (body.global_position - _duel.place.origin)).x
	var side := -signf(gap.dot(across)) if absf(gap.dot(across)) > 0.3 else 1.0 if rng.randf() < 0.5 else -1.0
	var along := across.dot(_duel.place.basis.x) * side
	if absf(x) > Court.SIZE.x / 2.0 - 1.4 and signf(x) == signf(along):  # no room there
		side = -side
	var exit := body.play._exit(trick)
	var left := across.dot(body.global_basis.x) * side > 0.0
	body.play.perform(trick.id, 0 if left == (exit >= 0.0) else 1)
	_way = (way * 0.75 + across * side).normalized()
	_dash = 0.65
