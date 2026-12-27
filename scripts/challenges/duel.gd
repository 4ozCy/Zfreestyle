class_name Duel
extends Objective
## One against one on a small court. A goal counts one, the ball through the other one's legs counts two if whoever
## played it gets it back. First to five. The player is 0, the rival is 1; the player's goal is at -z.

const POINTS := 5
const TIME := 150.0
const PARTY := 3.8  ## the same after a goal
const SHOUT := 0.9  ## of these for the word across the picture
const WAIT := 1.6  ## seconds between a goal and the next kick-off
const STILL := 0.6  ## seconds nobody moves after it
const TAKE := 0.95  ## metres from which a loose ball can be picked up
const FAST := 4.5  ## metres per second past somebody: then only a leg in the way stops it
const REACH := 1.2  ## of a tackle, from the middle of the body
const LEG := 0.165  ## ball and shin: closer than this it does not get past
const TRUNK := 0.30
const OPEN := 0.36  ## metres between the feet that let a ball through
const FAILED := 0.6  ## seconds a missed tackle costs
const NUTMEG := 0.55  ## and a ball between the legs
const BACK := 2.0  ## seconds to get the ball back after that
const SHOT := Vector2(7.5, 17.0)  ## metres per second, tapped and fully charged
const THREAD := 7.0  ## metres per second through the legs

var points: Array[int] = [0, 0]
var clock := TIME
var owner := -1  ## who has the ball, -1 = nobody
var bodies: Array[Freestyler] = []
var brains: Array[DuelBrain] = [null, null]  ## who plays by themselves
var place := Transform3D.IDENTITY  ## the court's frame
var name := ""
var pannas: Array[int] = [0, 0]
var golden := false  ## level after the time: the next goal decides
var _runner: ChallengeRunner
var _ball: Football
var _wires: Array = []
var _pause := 0.0  ## until the next kick-off
var _starter := 0
var _last := 0  ## who played the ball last
var _from := 0.0  ## z of the ball when it was struck
var _again: Array[float] = [0.0, 0.0]  ## seconds until somebody may take the ball again
var _through := {}  ## by, left: the ball has gone through somebody's legs
var _was := Vector3.ZERO  ## where the ball was
var _verdict := ""


func prepare() -> void:
	text = "First to %d. Through the legs counts double" % POINTS


func status() -> String:
	return "%d : %d" % [points[0], points[1]]


func lost() -> String:
	return _verdict


func sides() -> Array[int]:
	return points


func goal_of(who: int) -> Vector3:
	return place * Vector3(0, 0, -Court.SIZE.y / 2.0 if who == 0 else Court.SIZE.y / 2.0)


func begin(runner: ChallengeRunner) -> void:
	_runner = runner
	var c := runner.challenge
	place = Transform3D(Basis(Vector3.UP, deg_to_rad(c.yaw)), c.at)
	runner.rival.face(c)
	name = runner.rival.who.name
	bodies.assign([runner.player, runner.rival.body])
	_ball = runner.player.ball
	runner.rival.share(_ball)
	brains[1] = DuelBrain.new(self, 1, runner.rival.who.level, runner.rival.who.moves)
	for i in 2:
		var play := bodies[i].play
		play.foe = bodies[1 - i].play
		play.shot = _shot.bind(i)
		play.goals = [goal_of(1 - i)]
		_wires.append([play.poked, _on_poked.bind(i)])
	_wires.append([_ball.kicked, _on_kicked])
	for w: Array in _wires:
		w[0].connect(w[1])
	if runner.crowd:
		runner.crowd.gather(c.at, _edge)
	var court := Court.new()
	court.transform = place
	runner.put_up(court)
	if runner.player.has_node("Camera"):
		runner.player.get_node("Camera").along = deg_to_rad(c.yaw) + PI
	_line_up()
	for b in bodies:
		b.play.stunned = ChallengeRunner.COUNTDOWN


func end() -> void:
	for w: Array in _wires:
		if w[0].is_connected(w[1]):
			w[0].disconnect(w[1])
	if _wires.is_empty():
		return
	_wires.clear()
	for b in bodies:
		b.play.foe = null
		b.play.shot = Callable()
		b.play.goals = Pitch.GOALS.duplicate()
		b.play.hands_off = false
		b.play.stunned = 0.0
		b.guarding = false
		b.side_on = 0.0
		b.wish = Vector3.ZERO
	_runner.rival.share(null)
	if _runner.player.has_node("Camera"):
		_runner.player.get_node("Camera").along = INF


## How far from the middle the people stand: round the rival's half, as the camera is over the player's.
func _edge(way: Vector3) -> float:
	var v := place.basis.inverse() * way
	if v.z < -0.15:
		return 0.0
	return minf((Court.SIZE.x / 2.0 + 1.0) / maxf(absf(v.x), 0.01), (Court.SIZE.y / 2.0 + 1.9) / maxf(absf(v.z), 0.01))


# --- flow ----------------------------------------------------------------------------------------------------
func tick(delta: float) -> void:
	var at := place.affine_inverse() * _ball.global_position
	if _pause > 0.0:
		if _pause > PARTY - SHOUT and _pause - delta <= PARTY - SHOUT:
			bodies[1 - _starter].avatar.celebrate()
		_pause -= delta
		for b in bodies:  # a moment to look at what happened
			b.play.stunned = 0.1
		if _pause <= 0.0:
			_pause = INF
			_runner.cut.call(_line_up)
		_was = at
		return
	if not golden:
		clock = maxf(clock - delta, 0.0)
		if clock == 0.0 and _time_up():
			return
	for i in 2:
		_again[i] -= delta
		if brains[i]:
			brains[i].step(delta)
		if owner < 0:
			_round(i)
	bodies[0].guarding = owner == 1 and not bodies[0].sprinting and bodies[0].play.ball_distance() < 4.0
	_legs(_was, at)
	at = place.affine_inverse() * _ball.global_position
	_possess()
	_count_panna(delta)
	var side := Court.scored(at)
	if side:
		_goal(0 if side > 0 else 1)
	elif at.length() > 14.0:  # should not happen
		_stop(1 - _last)
	_was = at


## Both stop, and after a moment they are back in their places and `who` has the ball.
func _stop(who: int) -> void:
	_starter = who
	_pause = WAIT
	_through = {}
	_have(-1)


## After a goal, before the next kick-off.
func resting() -> bool:
	return _pause > 0.0 and _pause != INF


## Behind the rival's goal, where the player's shots come from the front.
func post() -> Vector3:
	return place * Vector3(1.2, 1.7, Court.SIZE.y / 2.0 + 2.4)


## Whoever has seen enough of the celebration.
func hurry() -> void:
	if resting() and _pause < PARTY - SHOUT - 0.4:
		_pause = 0.01


func kick_off() -> void:
	if resting():
		_line_up()


func _line_up() -> void:
	if _wires.is_empty():  # left while the picture was dark
		return
	for i: int in [1 - _starter, _starter]:  # the ball goes to whoever is put down last
		var side := -1.0 if i == 0 else 1.0
		var z := side * (3.4 if i == _starter else 1.6)
		bodies[i].recover(place * Transform3D(Basis(Vector3.UP, 0.0 if i == 0 else PI), Vector3(0, 0.02, z)))
		bodies[i].avatar.stop_gesture()
		bodies[i].play.stunned = STILL
	_pause = 0.0
	_again = [0.0, 0.0]
	_give(_starter)
	for b in brains:
		if b:
			b.reset()
	if _runner.running():
		_runner.announced.emit("Your ball" if _starter == 0 else "%s's ball" % name, status(), Ui.TEXT)
		Sound.play(&"stage", 0.7)


func _time_up() -> bool:
	if points[0] == points[1]:
		golden = true
		_runner.announced.emit("Golden goal", "The next one decides", Ui.GOLD)
		return false
	_finish()
	return true


func _finish() -> void:
	_have(-1)
	var winner := 0 if points[0] > points[1] else 1
	for i in 2:
		bodies[i].wish = Vector3.ZERO
		if i == winner:
			bodies[i].avatar.celebrate()
		else:
			bodies[i].avatar.gesture(&"hands_hips")
	if winner == 0:
		progress = goal
	else:
		_verdict = "%s was better this time" % name


func _add(who: int, amount: int, title: String) -> void:
	points[who] += amount
	_runner.moment.emit(who == 0)
	_runner.announced.emit(title, "%d : %d" % [points[0], points[1]], Ui.GOOD if who == 0 else Ui.BAD)
	if _runner.crowd:
		_runner.crowd.applaud(1.0 if amount > 1 else 0.7)
	if golden or points[who] >= POINTS:
		_finish()


func _goal(who: int) -> void:
	if _last == who and (_from < 0.0) == (who == 0) and not golden:
		_runner.announced.emit("No goal", "It counts from the other half", Ui.BAD)
		_stop(1 - who)
		return
	Sound.play(&"gate")
	_ball.linear_velocity *= 0.15  # the net
	if not _through.is_empty() and _through.by == who:
		pannas[who] += 1
		_runner.shown.emit(&"panna")
		_add(who, 2, "In, through the legs!")
	else:
		_runner.shown.emit(&"goal")
		_add(who, 1, "You score" if who == 0 else "%s scores" % name)
	if not done() and not _verdict:
		_stop(1 - who)
		_pause = PARTY


# --- the ball ----------------------------------------------------------------------------------------------------
func _have(who: int) -> void:
	owner = who
	for i in 2:
		bodies[i].play.hands_off = i != who
	if who >= 0:
		_last = who


## The ball lies at somebody's feet.
func _give(who: int) -> void:
	_ball.place(bodies[who].global_transform * Vector3(0, Football.RADIUS, 0.55))
	_was = place.affine_inverse() * _ball.global_position
	_have(who)


func _on_kicked(_strength: float, part: StringName) -> void:
	if part == &"strike" and owner >= 0:
		_again[owner] = 0.3
		_last = owner
		_from = (place.affine_inverse() * _ball.global_position).z
		if brains[1 - owner]:
			brains[1 - owner].on_strike()
		_have(-1)


func _lose(who: int) -> void:
	bodies[who].play.cancel()
	_have(-1)


## Whoever is close to a loose ball gets it; it is lost again when it rolls too far away.
func _possess() -> void:
	if owner >= 0:
		if bodies[owner].play.ball_distance() > 2.2:
			_have(-1)
		return
	var best := TAKE
	var who := -1
	for i in 2:
		var play := bodies[i].play
		var closing := (_ball.linear_velocity - bodies[i].velocity).length()
		if _again[i] <= 0.0 and play.stunned <= 0.0 and play.ball_distance() < best and _ball.height() < 0.9 and closing < FAST:
			best = play.ball_distance()
			who = i
	if who < 0:
		return
	if _ball.linear_velocity.length() > 3.0:  # takes the pace off it
		_ball.linear_velocity *= 0.35
	_have(who)


## On the way to a loose ball: round the other one instead of into them.
func _round(who: int) -> void:
	var body := bodies[who]
	var way := body.wish.normalized()
	var foe := (bodies[1 - who].global_position - body.global_position).slide(Vector3.UP)
	if foe.length() < minf(1.2, body.play.ball_distance()) and foe.normalized().dot(way) > 0.6:
		var aside := Vector3.UP.cross(foe.normalized())
		body.wish = (way + aside * (1.2 if aside.dot(way) >= 0.0 else -1.2)).normalized() * body.wish.length()


## Where a strike goes: through open legs right in front, otherwise at the goal, into the corner the body moves to.
## `sure` leaves out what makes it miss, for the line that shows the way.
func _shot(power: float, sure: bool, who: int) -> Vector3:
	var from := _ball.global_position
	if power < 0.2 and panna_on(who):
		var gap := legs(1 - who)
		gap += bodies[1 - who].velocity * gap.distance_to(from) / THREAD  # where they will be when the ball gets there
		return (gap - from).slide(Vector3.UP).normalized() * THREAD
	var to := goal_of(1 - who)
	var aside := (place.basis.inverse() * bodies[who].wish).x
	if brains[who]:
		aside = brains[who].corner
	var flat := (to - from).slide(Vector3.UP)
	var under := bodies[1 - who].global_position.distance_to(from) < 1.4
	var wild := flat.length() * (0.02 + 0.05 * power * power + (0.03 if under else 0.0) + (0.0 if brains[who] == null else brains[who].wild))
	to += place.basis.x * (clampf(aside, -1.0, 1.0) * 0.55 + (0.0 if sure else bodies[who].play.rng.randfn() * wild))
	flat = (to - from).slide(Vector3.UP)
	var speed := lerpf(SHOT.x, SHOT.y, power)
	var t := flat.length() / speed
	var high := lerpf(0.0, 0.7, power)
	return flat / t + Vector3.UP * (high / t + 4.9 * t if power > 0.15 else 0.0)


## The point between somebody's feet.
func legs(who: int) -> Vector3:
	var feet := bodies[who].avatar.rig.foot_world
	return (feet[0] + feet[1]) / 2.0


## Whether a tap goes for the legs: they are open and right in front, on the way to the goal.
func panna_on(who: int) -> bool:
	var from := _ball.global_position
	var to := (bodies[1 - who].global_position - from).slide(Vector3.UP)
	var way := (goal_of(1 - who) - from).slide(Vector3.UP).normalized()
	var feet := bodies[1 - who].avatar.rig.foot_world
	var wide := absf((feet[0] - feet[1]).dot(Vector3.UP.cross(to.normalized())))  # as seen from the ball
	return wide > OPEN and to.length() < 2.4 and to.normalized().dot(way) > 0.35


## The ball against shins and bodies. What passes between two feet is a panna, if it is got back.
func _legs(from: Vector3, to: Vector3) -> void:
	var a := place * from
	var b := place * to
	for i in 2:
		if i == owner or _again[i] > 0.0 and i == _last:
			continue
		var body := bodies[i]
		var h := b.y - body.global_position.y
		if h > 1.75 or h < -0.2:
			continue
		var feet := body.avatar.rig.foot_world
		var p := Vector2(a.x, a.z)
		var q := Vector2(b.x, b.z)
		var hit := Vector2.INF
		if h < 0.75:
			for f in feet:
				var hip := Vector2(body.global_position.x, body.global_position.z)
				var leg := Vector2(f.x, f.z).lerp(hip, clampf(h / 0.9, 0.0, 1.0))
				if Geometry2D.get_closest_point_to_segment(leg, p, q).distance_to(leg) < LEG:
					hit = leg
		else:
			var trunk := Vector2(body.global_position.x, body.global_position.z)
			if Geometry2D.get_closest_point_to_segment(trunk, p, q).distance_to(trunk) < TRUNK:
				hit = trunk
		if hit != Vector2.INF:
			_block(i, Vector3(hit.x, b.y, hit.y))
		elif h < 0.5 and p != q and Geometry2D.segment_intersects_segment(p, q, Vector2(feet[0].x, feet[0].z), Vector2(feet[1].x, feet[1].z)):
			if _through.is_empty():
				Feel.slow(_runner.get_tree(), 0.14)
				body.play.cancel()
				body.play.stunned = NUTMEG
			_through = {"by": owner if owner >= 0 else _last, "left": BACK}


func _block(who: int, leg: Vector3) -> void:
	var out := (_ball.global_position - leg).slide(Vector3.UP).normalized()
	var v := _ball.linear_velocity
	if v.dot(out) >= 0.0 and v.length() > 0.5:  # already on its way off
		return
	_through = {}
	_ball.kick(v.bounce(out) * 0.35 + out * 0.9 + bodies[who].velocity * 0.4, &"thigh")
	if owner >= 0:
		_again[owner] = 0.25
		_lose(owner)
	_last = who
	_from = (place.affine_inverse() * _ball.global_position).z


func _count_panna(delta: float) -> void:
	if _through.is_empty():
		return
	_through.left -= delta
	if _through.left <= 0.0 or owner == 1 - _through.by:
		_through = {}
	elif owner == _through.by and _through.left < BACK - 0.15:
		var who: int = _through.by
		_through = {}
		pannas[who] += 1
		_runner.shown.emit(&"panna")
		_add(who, 2, "Panna!" if who == 0 else "Through your legs")


func _on_poked(who: int) -> void:
	var body := bodies[who]
	var to := (_ball.global_position - body.global_position).slide(Vector3.UP)
	var hit := to.length() < REACH and to.normalized().dot(body.global_basis.z) > 0.3 and _ball.height() < 0.6 and not _shielded(who)
	if not hit or brains[who] and brains[who].fooled:
		body.play.stunned = FAILED
		return
	var side := body.global_basis.x * (0.5 if to.dot(body.global_basis.x) > 0.0 else -0.5)
	var was := owner
	_ball.kick((body.global_basis.z * 0.5 + side).normalized() * 2.4 + body.velocity * 0.5, &"foot")
	if was >= 0:
		_again[was] = 0.6
		_lose(was)
		bodies[was].play.stunned = 0.25
	_last = who
	_through = {}
	_again[who] = 0.0


## The other body stands between the ball and whoever wants it.
func _shielded(who: int) -> bool:
	var a := bodies[who].global_position
	var b := _ball.global_position
	var c := bodies[1 - who].global_position
	var on := Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return owner == 1 - who and on.distance_to(Vector2(c.x, c.z)) < 0.2
