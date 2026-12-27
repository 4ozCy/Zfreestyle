class_name Dribble
extends RefCounted
## Close control on the ground: touches timed to the stride that keep the ball ahead of a moving player.

const REACH := 0.95
const LEAD_DISTANCE := 0.55
const KNOCK := 3.0  ## metres per second a long touch is faster than the body

var foot := 0  ## foot of the last or next touch
var next_touch := INF  ## seconds until the foot meets the ball, for the animation
var since_touch := INF
var push_dir := Vector3.ZERO
var _cooldown := 0.0
var _knock := 0.0  ## seconds the next touch is still meant to be a long one


## The next touch sends the ball well ahead, to run after it.
func knock() -> void:
	_knock = 0.5


func step(body: Freestyler, ball: Football, delta: float) -> void:
	_cooldown -= delta
	_knock -= delta
	since_touch += delta
	next_touch = INF
	var to_ball := (ball.global_position - body.global_position).slide(Vector3.UP)
	var ball_v := ball.linear_velocity.slide(Vector3.UP)
	var speed := body.velocity.slide(Vector3.UP).length()
	if to_ball.length() > REACH or ball.height() > 0.35:
		return
	if body.wish.length() < 0.1:
		if speed < 2.6 and ball_v.length() > 0.3 and _cooldown <= 0.0:  # settle it in front of the feet
			var rest := body.global_position + body.global_basis.z * 0.42
			var pull := (rest - ball.global_position).slide(Vector3.UP)
			foot = 0 if to_ball.dot(body.global_basis.x) > 0.0 else 1
			_touch(ball, (pull * 2.2).limit_length(1.6), 0.35)
		return
	var dir := body.wish.normalized()
	var cadence := maxf(body.avatar.motion.cadence, 1.2)
	var stride := fposmod(body.avatar.motion.phase, 0.5)
	var wait := (0.5 - stride) / cadence
	var turning := ball_v.length() < 0.8 or ball_v.angle_to(dir) > 0.6
	var ahead := to_ball.dot(dir)
	if turning or _knock > 0.0:
		wait = minf(wait, 0.09)
	elif ahead > 0.35 + speed * 0.09:  # still far enough in front, let it roll
		return
	# the foot that swings forward, or on a sudden turn whichever is off the floor
	foot = 0 if fposmod(body.avatar.motion.phase + (0.25 if turning else 0.0), 1.0) >= 0.5 else 1
	var stands := body.avatar.motion.contact
	if turning and stands[0] != stands[1]:
		foot = 1 if stands[0] else 0
	next_touch = maxf(wait, _cooldown)
	if next_touch > delta:
		return
	var interval := 0.5 / cadence if speed < 3.6 else 1.0 / cadence
	var pace := body.target_speed()
	if _knock > 0.0:
		_knock = 0.0
		_touch(ball, dir * (pace + KNOCK), 0.4)
		return
	var target := body.global_position + body.ahead(interval) + dir * (LEAD_DISTANCE + pace * 0.05)
	var v := (target - ball.global_position).slide(Vector3.UP) / interval
	v += v.normalized() * ball.surface.roll_drag * interval * 0.5
	_touch(ball, v.limit_length(pace * (1.2 if turning else 1.4)), interval * 0.55)


func _touch(ball: Football, v: Vector3, pause: float) -> void:
	v *= ball.touch_strength
	push_dir = v.normalized()
	ball.kick(v, &"dribble", Vector3.UP.cross(v) / Football.RADIUS)
	since_touch = 0.0
	next_touch = 0.0
	_cooldown = pause
