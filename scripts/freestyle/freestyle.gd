class_name Freestyle
extends Node
## Ball play for one body: turns requests into tricks, times contacts, keeps possession, balance and combo.
## Input, bots and tests all drive it through press(), release() and perform().

signal trick_started(trick: Trick)
signal line_changed  ## more was added to the line that is on
signal trick_done(trick: Trick, quality: int)
signal trick_landed(trick: Trick, quality: int)
signal trick_failed(trick: Trick, reason: String)
signal touched(part: StringName, side: int, quality: int)
signal stall_held(part: StringName, seconds: float)
signal ball_grounded
signal combo_changed(combo: Combo)
signal combo_banked(combo: Combo, points: int, clean: bool)
signal locked_trick(trick: Trick)
signal passed  ## a touch has sent the ball over to the mate
signal saved  ## a ball that was as good as lost is up again
signal poked  ## a tackle reaches where the ball should be

enum Mode { FREE, GROUND, AIR, STALL }

const HOLD := 0.14  ## seconds a press that is too early waits, because it may become a drawing
const BUFFER := 0.45
const TAP := 0.12  ## seconds the button is held for a pass; longer and the player winds up for a shot
const FULL := 0.8  ## seconds to full power
const LEAD := 0.10  ## ideal time between the press and the contact
const EARLIEST := 0.55
const WINDOWS: Array[float] = [0.045, 0.09, 0.16]  ## perfect, great, good
const SPREAD: Array[float] = [0.32, 0.22, 0.11, 0.02]  ## metres the ball comes down off the comfortable spot at most, by quality
const WANDER: Array[float] = [0.09, 0.07, 0.055, 0.045]  ## how much the rhythm of a touch differs from the written one, by quality
const WINDOW_SCALE: Array[float] = [1.6, 1.2, 1.0]  ## by assist level: relaxed, standard, pro
const STEP_SPEED: Array[float] = [3.0, 2.5, 1.9]
const BALANCE_SCALE: Array[float] = [0.6, 1.0, 1.4]
const SIDE: Array[float] = [1.0, -1.0]
const HELD_BONUS := 0.74  ## extra apex while the touch button is held
const FIT := Vector2(0.90, 1.15)  ## share of its written time a leg trick takes at least and at most
const OVER := 0.78  ## metres a ball may rise so that the foot still gets over it
const TAPPED := 0.68  ## share of the apex for a quick tap
const QUICK := Vector2(0.05, 0.13)  ## seconds on the button: a quick tap, a normal press
const LIFT := 0.12  ## seconds after the contact in which a button that stays down takes the ball higher
const RESCUE := Vector2(0.10, 0.18)  ## seconds the foot needs to a ball that is nearly on the floor: at the feet, a long step away
const RESCUED := 1.2  ## metres above the floor that ball goes, for time to get back over the feet
const AGAIN := 2.5  ## seconds after a drop in which a touch flicks the ball straight back up
const APART := 2.7  ## metres between two who keep it up together
const PACE := 2.0  ## metres per second a held direction carries the ball along between two touches
const RUN := 3.1  ## the same with Run
const TURN := 2.2  ## radians per second the body turns towards the held direction meanwhile
const STEER := 1.2  ## radians the stick can bend the way out of a ground trick
const SWING := 8.0  ## metres per second a foot comes through to the ball
const STEP_IN := 0.25  ## seconds in which a ground trick gets the feet right to the ball
const PUSH_OFF := 0.05  ## seconds before the last touch at which the body starts to go
const EXIT := 3.0  ## metres per second the body runs after a ball it has sent on its way
const GOAL_CONE := 0.9  ## radians beside the way a shot goes in which it still finds a goal
const LATE := 0.15  ## seconds a recording may begin late and still look right
const SET_UP := 0.35  ## metres above the contact a ball is sent that is set up for a shot out of the air
const ASIDE := 0.8  ## metres a touch drawn to the side goes there
const SOON := 0.30  ## seconds before the contact at which a drawn move begins
const LIFTED: Array[float] = [0.10, 0.22]  ## seconds between lifting the thumb and the contact: perfect, great
const PARTS: Array[StringName] = [&"foot", &"thigh", &"chest", &"head"]  ## from the floor up, for passing the ball on from one to the next
## part -> [instability, reach of the offset in metres, pop-up apex above the ball]
const STALLS := {
	&"foot": [4.5, 0.07, 0.66], &"thigh": [5.0, 0.08, 0.45], &"chest": [3.4, 0.12, 0.20],
	&"head": [10.0, 0.06, 0.34], &"neck": [6.0, 0.10, 0.75], &"sole": [0.0, 0.0, 0.0],
}


class Request:
	var button := ""
	var control := false
	var direction := "N"
	var trick: Trick
	var side := -1
	var age := 0.0
	var drawn := false  ## drawn on the button: it waits for the ball instead of being timed
	var strokes: Array[Vector2i] = []  ## see Lines.spell; y < 0 = catch it
	var lean := 0.0  ## of a drawn ground trick, + = to the body's left


var mode := Mode.FREE
var combo := Combo.new()
var cur: Trick
var t := 0.0  ## trick clock; 0 is the first contact of aerial tricks
var tempo := 1.0  ## a touch in 1.1 times the written time sends the ball 1.1 squared times as high
var side := 1
var feet := {}  ## the keys of the feet in this trick, begun earlier when the foot had further to go
var quality := 0
var saving := false  ## this touch gets a ball that is nearly lost
var contact := Vector3.ZERO  ## predicted, then actual, first contact
var stall_part := &""
var stall_time := 0.0
var balance := Vector2.ZERO  ## stall drift inside the unit disc, x = left, y = forward
var charge := -1.0  ## seconds the strike button has been held, -1 when not charging
var previous := &""
var since_previous := 99.0
var root_motion := Vector3.INF  ## INF = the body walks by itself
var root_accel := 24.0
var assist := 1
var tier := 4  ## highest unlocked progression tier
var dribble := Dribble.new()
var mate: Freestyle  ## plain touches in the air go over to them
var hands_off := false  ## leaves a ball that comes near to the others
var foe: Freestyle  ## in a duel the other one; without the ball all there is to do is tackle
var stunned := 0.0  ## seconds off balance: no steps, no tricks
var goals: Array[Vector3] = Pitch.GOALS.duplicate()  ## the middle of every goal mouth, for shots out of the air
var shot := Callable()  ## (power, without a miss) -> velocity: where a strike goes in a duel
var rng := RandomNumberGenerator.new()

var _request: Request
var _tap: Request  ## the press that may still turn out to be the beginning of a drawing
var _held := {}
var _fired: Array[bool] = []
var _done := false
var _facing := Basis.IDENTITY
var _heading0 := 0.0
var _start := Vector3.ZERO  ## where the body would have to start for the ball to lie just right
var rush := 0.0  ## metres per second a ground trick goes forward faster than written, kept from the run into it
var _gap := Vector3.ZERO  ## from the body to _start when the trick began
var exit := Vector3.ZERO  ## where the body runs by itself after a ball it has sent on its way, metres per second
var _roll_from := {}
var _pushed := false
var _pending: Trick
var _pending_quality := 0
var _bounces := 0
var _grace := 0.0
var _lowering := false
var _balance_v := Vector2.ZERO
var _power := 0.0
var _follow := 0.0
var _sent := false
var _line := ""  ## the letters of the line that is being done, see Lines
var _starts := {}  ## when letters begin that were added during the flight
var _loose := false  ## the line began without a kick
var _by_hand := false  ## the trick was drawn: letting go in time makes it good
var _lifted := 99.0  ## seconds since the thumb was lifted, 99 while it draws
var _pressed := false  ## a plain press, neither drawn nor asked for by name
var _down_at := 0  ## physics frame in which the touch button went down
var _down_for := 0.0  ## seconds it stayed there
var _held_on := -1.0  ## seconds since the contact while the button takes the ball higher, else -1
var _drift := 0.0  ## -1 to 1, where the rhythm has wandered to
var _since_drop := AGAIN
var _miss := Vector3.ZERO  ## from the comfortable spot to where this touch sends the ball
var _bend := Vector2.ZERO  ## where the next touch goes: x to the body's left, y up
var _clip := &""  ## captured movement that is on
var _then: Trick  ## the shot the ball in the air is waiting for
var _then_side := 0  ## the foot for it: the body turns that way first
var _goal := Vector3.INF  ## where that shot goes, INF for just away

@onready var body: Freestyler = owner


# --- requests --------------------------------------------------------------------------
func press(button: String, control := false, direction := "N") -> void:
	_held[button] = true
	if button == "touch":
		_down_at = Engine.get_physics_frames()
	if foe and hands_off:
		if button in ["touch", "shoot"]:
			poke()
		return
	_then = null
	if mode in [Mode.FREE, Mode.GROUND] and not ball_in_air() or mode == Mode.STALL and stall_part == &"sole":
		if button == "shoot" and ball_distance() < 1.7:
			if mode == Mode.STALL:
				_release_sole()
			if not control:
				charge = 0.0
				return
		elif button == "touch" and mode != Mode.STALL and not control:
			if fresh_drop():
				perform(&"toe_flick")
				return
			if body.wish.length() > 0.1:
				dribble.knock()
				return
			control = true  # standing there, the foot goes on the ball
	elif button == "shoot" and mate:
		control = false
		button = "touch"
	var r := Request.new()
	r.button = button
	r.control = control
	r.direction = direction
	_request = r
	_tap = r


func release(button: String) -> void:
	_held[button] = false
	if button == "touch":
		_down_for = float(Engine.get_physics_frames() - _down_at) / Engine.physics_ticks_per_second
	if button == "shoot" and charge >= 0.0:
		var held := charge
		charge = -1.0
		if cur and cur.id == &"strike":
			_power = clampf(held / FULL, 0.0, 1.0)  # wound up already, now it swings through
		else:
			strike(held / FULL)


## The thumb has begun to draw on a button: what the press alone started gives way, unless it is a touch, which can still be bent.
func sketch(button: String, control := false) -> void:
	if foe and hands_off or charge >= 0.0:
		return
	_lifted = 99.0
	if button == "touch" and cur and cur.is_basic():
		return
	if cur and cur.button == button and (t < 0.06 if cur.ball == Trick.Ball.AIR else t < 0.2 and not _fired.has(true)):
		cur = null
	_open_sheet(button, control)


func _open_sheet(button: String, control: bool) -> void:
	_request = Request.new()
	_request.button = button
	_request.control = control
	_request.drawn = true


## One stroke is clear: a swipe or a full circle, in the body's own left and up (see Lines.spell).
func draw(button: String, stroke: Vector2i, control := false) -> void:
	if foe and hands_off or charge >= 0.0:
		return
	if button == "touch" and cur and cur.is_basic() and t < 0.15:
		if stroke.y >= 0 and absi(stroke.x) < 2:
			_bend = Vector2(stroke)
			if t >= 0.0:
				_launch(cur.events[0].apex, cur.events[0].to, true)
			return
		if t < 0.0:  # catch it instead
			cur = null
	if _request == null or not _request.drawn or _request.button != button:
		_open_sheet(button, control)
	_request.strokes.append(stroke)
	_tap = null
	_request.age = 0.0


func lift(button: String) -> void:
	_lifted = 0.0
	if _request and _request.drawn and _request.button == button and _request.strokes.is_empty():  # it was a press after all, by a thumb that slipped
		if _tap and _tap.button == button:
			_tap.age += _request.age
		_request = _tap
	_tap = null
	if _by_hand and cur and t >= 0.0:  # a moment late is still good
		quality = maxi(quality, _timing(t))


## What the thumb has drawn so far, for the screen.
func sketched() -> String:
	var code := _line if cur and (cur.id == StringName("line_" + _line) or Lines.KNOWN.get(_line) == cur.id) else ""
	if _request and _request.drawn and _request.button == "trick" and mode != Mode.GROUND:
		code = Lines.spell(_request.strokes, SIDE[_fresh_foot()]) if code == "" else code
	return Lines.title(code) if code else ""


## Kicks the ball away at once, power 0..1.
func strike(power: float) -> void:
	_power = clampf(power, 0.0, 1.0)
	perform(&"strike" if _power > TAP / FULL else &"pass")


## Reaches for the other one's ball.
func poke() -> void:
	if busy() or not body.is_on_floor():
		return
	var to := body.ball.global_position - body.global_position
	body.heading = rotate_toward(body.heading, atan2(to.x, to.z), 0.8)
	body.global_basis = Basis(Vector3.UP, body.heading)
	_begin(Tricks.get_trick(&"poke"), 0.0, 0 if to.dot(body.global_basis.x) > 0.0 else 1)


## Asks for one specific trick: shortcuts, demonstrations, tests.
func perform(id: StringName, foot := -1) -> void:
	if foe and hands_off:
		return
	var r := Request.new()
	r.trick = Tricks.get_trick(id)
	r.button = r.trick.button
	r.control = r.trick.control
	r.side = foot
	_request = r


func cancel() -> void:
	_request = null
	charge = -1.0
	_then = null
	if mode == Mode.STALL:
		_leave_stall(Vector3(0, 0, 0.6))
	cur = null
	mode = Mode.FREE


## Ends the combo on a good note.
func finish() -> void:
	_land_pending()
	_bank(true)


## The ball is on its way over from the mate: get under it.
func receive() -> void:
	mode = Mode.AIR
	since_previous = 99.0
	_bounces = 0
	_lowering = false


func allowed(trick: Trick) -> bool:
	return trick.tier <= tier


## The ball has only just been lost: a touch flicks it up again.
func fresh_drop() -> bool:
	return _since_drop < AGAIN and mode in [Mode.FREE, Mode.GROUND] and foe == null


func waiting() -> bool:
	return _request != null


func busy() -> bool:
	return stunned > 0.0 or cur != null and t < cur.recover


func ball_in_air() -> bool:
	var b := body.ball
	return not b.on_ground and (b.height() > 0.42 or absf(b.linear_velocity.y) > 1.3)


func ball_distance() -> float:
	return (body.ball.global_position - body.global_position).slide(Vector3.UP).length()


# --- main step, called by the body every physics frame ----------------------------------------
func step(delta: float) -> void:
	root_motion = Vector3.INF
	exit = Vector3.ZERO
	since_previous += delta
	_since_drop += delta
	_lifted += delta if _lifted < 99.0 else 0.0
	if mode != Mode.STALL and (cur == null or cur.clip != _clip):
		_let_go()
	if not combo.is_empty():
		combo.duration += delta
	if charge >= 0.0:
		charge += delta
		if _request and cur and cur.id == &"strike":  # any other button while winding up makes it a fake
			cur = null
			charge = -1.0
		elif charge > TAP and cur == null and stunned <= 0.0 and mode == Mode.GROUND and body.wish == Vector3.ZERO and ball_distance() < 1.4:
			var shot_ := Tricks.get_trick(&"strike")
			_begin(shot_, shot_.keys.foot[0][0], _pick_side(shot_, Request.new()))
	if mate and cur == null and (mode == Mode.AIR or mode == Mode.FREE and body.wish == Vector3.ZERO):
		var over := mate.body.global_position - body.global_position
		body.heading = rotate_toward(body.heading, atan2(over.x, over.z), 5.0 * delta)
	_track(delta)
	if _then:
		_wait_for_it()
	if _request:
		_request.age += delta
		if _request.drawn:
			_draw(_request)
			if _request and _request.age > 1.6 and _lifted < 99.0:
				_request = null
		elif _request.age > BUFFER and not (busy() and cur and cur.ball == Trick.Ball.GROUND and not cur.is_kick()):  # a skill is let finish
			_request = null
		elif not busy():
			_resolve(_request)
		elif cur and t >= cur.again and _request.button == "trick" and not _done:
			_done = true
			_complete()
			_resolve(_request)
		elif t < -0.03 and cur.is_basic() and _request.button == "trick":  # upgrade a pending touch
			cur = null
			_resolve(_request)
		elif t < 0.0 and (cur.ball == Trick.Ball.AIR or cur.is_kick()):
			_request = null
	if cur:
		_run(delta)
	match mode:
		Mode.GROUND:
			if cur == null:
				_control(delta)
		Mode.AIR:
			if root_motion == Vector3.INF and exit == Vector3.ZERO:
				_chase()
		Mode.STALL:
			_hold(delta)
	if stunned > 0.0:
		stunned -= delta
		_request = null
		charge = -1.0
		root_motion = Vector3.ZERO
		root_accel = 9.0
	_combo_clock()


func _track(delta: float) -> void:
	var ball := body.ball
	var distance := ball_distance()
	match mode:
		Mode.FREE:
			var closing := (ball.linear_velocity - body.velocity).length()
			if cur == null and not hands_off and distance < 1.1 and ball.height() < 0.35 and closing < 6.5 and body.is_on_floor():
				mode = Mode.GROUND
		Mode.GROUND:
			if cur == null and (distance > 2.6 or ball.height() > 1.0):
				mode = Mode.FREE
		Mode.AIR:
			if ball.on_ground and (cur == null or t > cur.recover or cur.ball == Trick.Ball.AIR and t > 0.05):
				if _lowering:
					_lowering = false
					ball.linear_velocity *= Vector3(0.5, 0.0, 0.5)  # laid down, not dropped: a hop would swallow the next ground trick
					mode = Mode.GROUND
					_bank(true)
					return
				if _bounces == 0 or _grace < 0.85:
					_bounces += 1
					_grace = 1.0
					if _bounces == 1:
						combo.stumble()
						ball_grounded.emit()
						combo_changed.emit(combo)
			if _bounces > 0:
				_grace -= delta
			if _bounces >= 2 or _bounces > 0 and _grace <= 0.0 or distance > 4.0:
				_drop()


func _drop() -> void:
	mode = Mode.GROUND if ball_distance() < 1.6 else Mode.FREE
	if _pending:
		trick_failed.emit(_pending, "Dropped")
		_pending = null
	cur = null
	_request = null
	_then = null
	_since_drop = 0.0
	_bank(false)


func _bank(clean: bool) -> void:
	if not combo.is_empty():
		combo_banked.emit(combo, combo.total(clean), clean)
	combo = Combo.new()
	combo_changed.emit(combo)


func _combo_clock() -> void:
	if combo.is_empty() or cur != null:
		return
	if mode == Mode.FREE:
		_bank(false)
	elif mode == Mode.GROUND and since_previous > 1.5:
		_bank(ball_distance() < 1.6)


# --- choosing a trick ----------------------------------------------------------------------------
func _resolve(r: Request) -> void:
	if mode == Mode.STALL:
		_request = null
		_from_stall(r)
	elif not body.is_on_floor():
		return
	elif ball_in_air() or mode == Mode.AIR and not _lowering and r.button == "touch":  # also a ball that only hops
		_request = null
		_choose_air(r)
	elif ball_distance() < 2.0:
		_choose_ground(r)
	else:
		_request = null


## The trick a button would start right now, or null. For hints on screen.
func preview(button: String, control: bool, direction: String) -> Trick:
	var r := Request.new()
	r.button = button
	r.control = control
	r.direction = direction
	var options := _options(r, Trick.Ball.AIR if mode in [Mode.AIR, Mode.STALL] else Trick.Ball.GROUND, true)
	return options[0] if not options.is_empty() else null


func _options(r: Request, ball: Trick.Ball, quiet := false) -> Array[Trick]:
	var out: Array[Trick] = []
	if r.trick:
		if r.trick.ball == ball:
			out.append(r.trick)
		return out
	for d: String in Tricks.FALLBACK[r.direction]:
		out = Tricks.matching(r.button, r.control, d, ball, previous if since_previous < 0.6 else &"", r.drawn)
		var open := out.filter(allowed)
		if not quiet and out.any(func(x: Trick) -> bool: return x.direction == d and not allowed(x)):
			locked_trick.emit(out.filter(func(x: Trick) -> bool: return x.direction == d and not allowed(x))[0])
		if not open.is_empty():
			return open
		if since_previous < 0.6:  # the follow-up is still locked: the plain move it would replace
			open = Tricks.matching(r.button, r.control, d, ball, &"").filter(allowed)
			if not open.is_empty():
				return open
	return out.filter(allowed)


## The body part whose height the falling ball reaches closest to the ideal press.
func _choose_air(r: Request) -> void:
	var ball := body.ball
	var best: Trick
	var when := Vector4(0, 0, 0, INF)
	var options := _options(r, Trick.Ball.AIR)
	for o in options:
		var f := ball.fall(o.meet.y)
		if f.w == INF and o.meet.y < 0.5 and ball.height() > 0.12 and not o.is_kick():  # dig out a ball that is already low
			f = Vector4(ball.global_position.x, ball.global_position.y, ball.global_position.z, 0.0)
		if f.w < INF and (best == null or absf(f.w - o.lead) < absf(when.w - best.lead)):
			best = o
			when = f
	if r.button == "shoot" and not options.is_empty() and (best == null or when.w > _run_up(best) or _too_low(best, when.w)):
		_then = best if best else options[0]
		_then_side = _pick_side(_then, r)
		_goal = _goal_for(_then)
		_request = null
		return
	if best == null:
		if r.trick == null:
			_save()
		return
	if when.w > EARLIEST:
		return
	var error := when.w + r.age - best.lead
	if when.w == 0.0:
		error -= maxf(best.meet.y - ball.height(), 0.0) / maxf(absf(ball.linear_velocity.y), 1.0)
	quality = rate(error)
	if quality == 0 and _bounces > 0:  # do not wait for a second bounce
		_save()
		return
	if quality < best.min_quality:
		if error > 0.0 and r == _tap and r.age < HOLD:
			_request = r
			return
		trick_failed.emit(best, "Too early" if error > 0.0 else "Too late")
		best = Tricks.get_trick(&"instep_juggle")
		when = ball.fall(best.meet.y)
		quality = 0
		if when.w > EARLIEST:
			return
	contact = Vector3(when.x, when.y, when.z)
	_by_hand = false
	_begin(best, -when.w, _pick_side(best, r))
	_pressed = r.trick == null
	saving = best.id == &"instep_juggle" and when.w == 0.0 and ball.height() < 0.26


## Gets a foot under a ball that is on or just above the floor. Whatever is within a long step comes up again.
func _save() -> void:
	var ball := body.ball
	var gap := (ball.global_position - body.global_position).slide(Vector3.UP).length() - Tricks.FOOT.z
	if ball.height() > 0.6 or absf(gap) > 1.1:
		return
	var trick := Tricks.get_trick(&"instep_juggle")
	var need := lerpf(RESCUE.x, RESCUE.y, clampf(absf(gap) / 0.6, 0.0, 1.0))
	contact = ball.global_position
	quality = 0
	_by_hand = false
	_begin(trick, -need, _pick_side(trick, Request.new()))
	saving = true


## Seconds before the contact at which the body has to begin.
func _run_up(trick: Trick) -> float:
	return -trick.clip_at if trick.clip else -float(trick.keys.foot[0][0]) if trick.keys.has("foot") else 0.3


func _too_low(trick: Trick, w: float) -> bool:
	return w < (_run_up(trick) - LATE if trick.backwards else _run_up(trick) * 0.5) or w == INF


## Begins the shot that was asked for early as soon as the ball comes down to it. A ball that is too low for it goes up first.
func _wait_for_it() -> void:
	var next := _then
	if mode != Mode.AIR:
		_then = null
		return
	if next.clip and _goal != Vector3.INF and (cur == null or t > 0.05):  # the back to the goal, or the shoulder, as the swing begins
		var to := _goal - body.global_position
		var way := atan2(to.x, to.z) + (PI if next.backwards else 0.0) - MotionPlayer.LIBRARY.path(next.clip, 0.0, -next.clip_at).z * SIDE[_then_side]
		body.heading = rotate_toward(body.heading, way, 8.0 * get_physics_process_delta_time())
	var f := body.ball.fall(next.meet.y)
	var trick := next
	if _too_low(next, f.w):
		trick = Tricks.get_trick(&"high_pop")
		f = body.ball.fall(trick.meet.y)
		if f.w == INF:
			f = Vector4(body.ball.global_position.x, body.ball.global_position.y, body.ball.global_position.z, 0.0)
	if f.w <= _run_up(trick) and not busy():
		contact = Vector3(f.x, f.y, f.z)
		_by_hand = false
		quality = 2
		_begin(trick, -f.w, _then_side if trick == next else _pick_side(trick, Request.new()))
		if trick != next:
			_then = next


func rate(error: float) -> int:
	for i in WINDOWS.size():
		if absf(error) <= WINDOWS[i] * WINDOW_SCALE[assist]:
			return 3 - i
	return 0


# --- drawing --------------------------------------------------------------------------------------
## Does what the thumb has drawn as soon as the ball allows it.
func _draw(r: Request) -> void:
	if mode == Mode.STALL:
		if stall_part == &"sole":
			_release_sole()
		elif not r.strokes.is_empty():
			_draw_stall(r)
	elif ball_in_air():
		if r.button == "trick" and _add(r) or busy() or not body.is_on_floor():
			return
		_draw_air(r)
	elif not busy() and body.is_on_floor() and ball_distance() < 2.0 and not r.strokes.is_empty():
		_draw_ground(r)


## Puts more circles into the flight that is on. True when all of them found a place.
func _add(r: Request) -> bool:
	var rest := body.ball.fall(Tricks.FOOT.y).w
	var on := cur != null and cur.category == Trick.Category.AERIAL and _line != "" and not _done
	rest /= tempo if on else 1.0  # by the clock of the trick
	var free := cur == null or t >= 0.0 and cur.is_basic() or cur.category == Trick.Category.FLICK and _done  # flicked up and round it goes
	if r.strokes.is_empty() or rest == INF or not on and (not free or body.ball.height() > 1.5):
		return false
	var now := t if on else 0.0
	var foot := side if on else _fresh_foot()
	if not on and (r.strokes.any(func(k: Vector2i) -> bool: return k.y < 0) or Lines.length(Lines.spell(r.strokes, SIDE[foot]), {0: 0.12}) + Lines.SPARE > rest):
		return false  # all of it or nothing: the next kick makes the room
	while not r.strokes.is_empty() and r.strokes[0].y >= 0:
		var code := (_line if on else "") + Lines.spell([r.strokes[0]], SIDE[foot])
		if on and now < 0.0:  # not kicked yet: the ball goes as high as it needs
			if not Lines.fits(code):
				return false
			cur = Tricks.line(code)
		else:
			var starts := _starts.duplicate() if on else {0: 0.12}
			if on and now + 0.05 > Lines.length(_line, _starts):
				starts[_line.length()] = now + 0.05
			if Lines.length(code, starts) + Lines.SPARE > now + rest:
				return false
			_starts = starts
			_loose = _loose or not on
			cur = Tricks.line(code, _starts, _loose)
			if not on:
				t = 0.0
				tempo = 1.0
				side = foot
				_by_hand = true
				_facing = body.global_basis
		_line = code
		if on:
			line_changed.emit()
		else:
			trick_started.emit(cur)
		on = true
		_done = false
		_fired.clear()
		for e in cur.events:
			_fired.append(e.t <= now)
		r.strokes.pop_front()
	if r.strokes.is_empty() and _lifted < 99.0:
		_request = null
	return true


func _draw_air(r: Request) -> void:
	var trick: Trick
	var foot := _fresh_foot()
	var code := ""
	if r.strokes.is_empty():
		trick = Tricks.get_trick(&"instep_juggle")  # still drawing: the foot keeps the ball up until it is clear what comes
	elif r.button == "touch" or r.strokes[0].y < 0 and r.button == "trick":
		trick = _next_part(r.strokes[0].y < 0, r.button == "trick")
	elif r.button == "jump":
		var step := _step_of(r)
		var options := _options(step, Trick.Ball.AIR)
		trick = options[0] if not options.is_empty() else Tricks.get_trick(&"high_pop")
		var way := MotionPlayer.LIBRARY.path(trick.clip).x if trick.clip else 0.0
		if step.lean != 0.0 and absf(way) > 0.3:  # the side it goes to
			foot = 0 if step.lean * way > 0.0 else 1
	else:
		for k in r.strokes:
			var longer := code + Lines.spell([k], SIDE[foot])
			if k.y < 0 or code and not Lines.fits(longer):
				break
			code = longer
		trick = Tricks.line(code)
	var f := body.ball.fall(trick.meet.y)
	if f.w == INF and body.ball.height() > 0.12 and trick.meet.y < 0.5:
		f = Vector4(body.ball.global_position.x, body.ball.global_position.y, body.ball.global_position.z, 0.0)
	if f.w > (SOON if not r.strokes.is_empty() else 0.05):
		return
	if r.button == "touch" and not r.strokes.is_empty() and r.strokes[0].y >= 0:
		_bend = Vector2(r.strokes[0])
	for i in maxi(code.length(), 1):
		r.strokes.pop_front()
	contact = Vector3(f.x, f.y, f.z)
	_by_hand = true
	quality = 1
	_line = code
	_begin(trick, -f.w, foot)
	if r.strokes.is_empty() and _lifted < 99.0:
		_request = null


## The body part the falling ball comes to next, to touch or to catch it.
func _next_part(catch: bool, feet_only: bool) -> Trick:
	var best := Tricks.get_trick(&"foot_stall" if catch else &"instep_juggle")
	if feet_only:
		return best
	var first := body.ball.fall(best.meet.y).w
	for o in Tricks.matching("touch", catch, "*" if catch else "N", Trick.Ball.AIR, &""):
		var w := body.ball.fall(o.meet.y).w
		if allowed(o) and w > 0.10 and w < first:
			best = o
			first = w
	return best


## The first stroke as a request of its own.
func _step_of(r: Request) -> Request:
	var k := r.strokes[0]
	var step := Request.new()
	step.button = r.button
	step.control = r.control
	step.drawn = r.button == "jump" and mode != Mode.GROUND or absi(k.x) == 2
	step.lean = signf(k.x)
	step.direction = "O" if absi(k.x) == 2 else ("F" if k.y > 0 else "B" if k.y < 0 else "") + ("S" if k.x != 0 else "")
	return step


func _draw_ground(r: Request) -> void:
	var step := _step_of(r)
	if step.direction == "O" and r.button == "trick":  # the first one is a scissors with the foot that goes this way round, then the feet take turns
		step.side = 1 - side if since_previous < 0.6 else 1 if r.strokes[0].x > 0 else 0
		var outside: bool = r.strokes[0].x * SIDE[step.side] > 0.0
		step.trick = Tricks.get_trick((&"sole_circle" if outside else &"hocus_pocus") if r.control else &"quick_stepover" if outside else &"quick_scissors")
		if not allowed(step.trick):
			locked_trick.emit(step.trick)
			step.trick = Tricks.get_trick(&"sole_circle")
	_choose_ground(step)
	if _request == null:
		r.strokes.pop_front()
		r.age = 0.0
		if not r.strokes.is_empty() or _lifted == 99.0:
			_request = r


func _draw_stall(r: Request) -> void:
	var k := r.strokes[0]
	if r.button == "touch":
		var i := PARTS.find(stall_part)
		var part := &"head" if stall_part == &"neck" else &"neck" if stall_part == &"head" and k.x != 0 else PARTS[clampi(i + signi(k.y), 0, 3)] if absi(k.x) < 2 else stall_part
		r.strokes.pop_front()
		if part != stall_part:
			_pass_on(part)
	elif stall_part != &"foot" or k.y < 0 and r.button == "trick":  # down to the foot first
		if k.y < 0 and r.button == "trick":
			r.strokes.pop_front()
		_from_stall(Request.new())
	else:
		quality = 3 if balance.length() < 0.35 else 2 if balance.length() < 0.7 else 1
		var foot := side
		mode = Mode.AIR
		cur = null
		_draw_air(r)
		if cur:
			t = 0.0
			side = foot
	if _request and r.strokes.is_empty() and _lifted < 99.0:
		_request = null


## From one body part to another without a touch in between.
func _pass_on(part: StringName) -> void:
	var goal := Tricks.get_trick(StringName(part + "_stall"))
	if not allowed(goal):
		locked_trick.emit(goal)
		return
	var ball := body.ball
	var to := _meet_point(goal, side)
	quality = 3 if balance.length() < 0.35 else 2 if balance.length() < 0.7 else 1
	var v := ball.launch_velocity(ball.global_position, to, maxf(to.y - ball.global_position.y, 0.0) + 0.24)
	ball.kick(Vector3(v.x, v.y, v.z), stall_part, Vector3.ZERO)
	mode = Mode.AIR
	_bounces = 0
	_by_hand = false
	var f := ball.fall(goal.meet.y)
	contact = Vector3(f.x, f.y, f.z) if f.w < INF else to
	_begin(goal, -f.w if f.w < INF else -0.3, side)


## How well the thumb let go: `late` seconds after the contact, or before it by the time since then.
func _timing(late := 0.0) -> int:
	var off := maxf(_lifted, late) / WINDOW_SCALE[assist]
	return 3 if off < LIFTED[0] else 2 if off < LIFTED[1] else 1


func _fresh_foot() -> int:
	var x := (body.global_basis.inverse() * (body.ball.global_position - body.global_position)).x
	return (0 if x > 0.0 else 1) if absf(x) > 0.16 else 1 - side


func _choose_ground(r: Request) -> void:
	var options := _options(r, Trick.Ball.GROUND)
	if options.is_empty():
		_request = null
		return
	var trick := options[0]
	var foot := _pick_side(trick, r)
	var miss := (body.ball.global_position - _meet_point(trick, foot)).slide(Vector3.UP).length()
	if miss > trick.reach:  # step up to the ball while the request is buffered
		_approach(trick, foot, 4.0)
		return
	_request = null
	_by_hand = false
	quality = 3 if miss < 0.2 else 2 if miss < 0.36 else 1
	if not trick.follows.is_empty() or since_previous < 0.25:  # chained in rhythm
		quality = mini(quality + 1, 3)
	_begin(trick, -0.56 * clampf(miss - 0.15, 0.0, 0.5) if trick.is_kick() else -_swing_through(trick, foot), foot)  # a kick on the run needs a last long step


## Seconds a foot that is still behind the body needs to get to the ball, more than the trick itself gives it.
func _swing_through(trick: Trick, foot: int) -> float:
	var keys: Array = trick.keys.get("foot", [])
	if keys.size() < 2 or keys[0][0] != 0.0 or keys[1][1] == "s":
		return 0.0
	var far := body.avatar.rig.foot_world[foot].distance_to(body.ball.global_position) - 0.15
	return clampf(far / SWING - float(keys[1][0]), 0.0, 0.15)


## 0 = left, 1 = right. A held direction decides; otherwise the nearer or the fresher foot.
func _pick_side(trick: Trick, r: Request) -> int:
	if r.side >= 0:
		return r.side
	if trick.ball == Trick.Ball.AIR and trick.is_basic() and body.wish != Vector3.ZERO and body.velocity.length() > 1.2:  # on the run the leg that swings anyway
		var m := body.avatar.motion
		return 0 if cos(TAU * (m.phase + m.cadence * maxf(body.ball.fall(trick.meet.y).w, 0.0))) > 0.0 else 1
	var local := Vector3(r.lean, 0, 0) if r.lean != 0.0 else body.global_basis.inverse() * body.wish
	if trick.direction in ["S", "FS", "BS"] and absf(local.x) > 0.2:
		var foot := 0 if local.x > 0.0 else 1
		return 1 - foot if trick.ball == Trick.Ball.GROUND and _exit(trick) < 0.0 else foot
	var x := (body.global_basis.inverse() * ((contact if trick.ball == Trick.Ball.AIR else body.ball.global_position) - body.global_position)).x
	if trick.part == &"foot" and absf(x) > 0.16:
		return 0 if x > 0.0 else 1
	if not trick.follows.is_empty() or trick.ball == Trick.Ball.AIR:
		return 1 - side
	return 0 if x > 0.02 else 1


## Which way a ground trick takes the ball: negative = across the body, positive = outside.
func _exit(trick: Trick) -> float:
	var sum := 0.0
	for e in trick.events:
		if e.do in ["push", "roll"]:
			sum += (e.v as Vector3).x
	return sum


func _meet_point(trick: Trick, foot: int) -> Vector3:
	return body.global_position + body.global_basis * (trick.meet * Vector3(SIDE[foot], 1, 1))


func _approach(trick: Trick, foot: int, limit: float) -> void:
	var gap := (body.ball.global_position - _meet_point(trick, foot)).slide(Vector3.UP)
	root_motion = (gap / 0.12 + body.ball.linear_velocity.slide(Vector3.UP)).limit_length(limit)
	root_accel = 40.0


# --- running a trick --------------------------------------------------------------------------------
func _let_go() -> void:
	if _clip != &"":
		body.avatar.led = false
		body.avatar.stop_gesture()
		_clip = &""


## Gets the body to where the ball meets it, with the face or the back to the goal.
func _line_up(delta: float) -> void:
	var left := maxf(-t, delta)
	var way := Vector3.ZERO  # what the recording still does by itself
	if cur.clip and t >= cur.clip_at:
		way = MotionPlayer.LIBRARY.path(cur.clip, t - cur.clip_at, -cur.clip_at) * Vector3(SIDE[side], 1, SIDE[side])
	var face := body.heading + way.z
	if _goal != Vector3.INF:
		var to := _goal - body.ball.global_position
		var off := angle_difference(face, atan2(to.x, to.z) + (PI if cur.backwards else 0.0))
		body.heading += clampf(off / left, -5.0, 5.0) * delta
		face = body.heading + way.z
	var at := body.global_position + Basis(Vector3.UP, body.heading) * Vector3(way.x, 0, way.y)
	var gap := contact - at - Basis(Vector3.UP, face) * (cur.meet * Vector3(SIDE[side], 1, 1))
	var by := (gap.slide(Vector3.UP) / maxf(left, 0.05)).limit_length(4.0)
	root_motion = by + (root_motion if way != Vector3.ZERO and root_motion != Vector3.INF else Vector3.ZERO)
	root_accel = 60.0


## The goal this shot can find from how the body stands, or INF. For one over the head there is time to turn round first: the nearer one.
func _goal_for(trick: Trick) -> Vector3:
	var out := Vector3.INF
	var best := INF
	for g in goals:
		var to := (g - body.global_position).slide(Vector3.UP)
		var off := body.global_basis.z.angle_to(to)
		if (minf(off, PI - off) if trick.backwards else off) < GOAL_CONE and to.length() < best:
			best = to.length()
			out = g
	return out


func _begin(trick: Trick, start: float, foot: int) -> void:
	_let_go()
	if trick.is_kick() and trick != _then:
		_goal = _goal_for(trick)
	_then = null
	cur = trick
	t = start
	side = foot
	body.avatar.rig.carry_side = foot
	tempo = 1.0
	_pressed = false
	saving = false
	_since_drop = AGAIN
	_held_on = -1.0
	_done = false
	_pushed = false
	_starts = {}
	_loose = false
	if Lines.KNOWN.get(_line) != trick.id and trick.id != StringName("line_" + _line):
		_line = Lines.KNOWN.find_key(trick.id) if trick.id in Lines.KNOWN.values() else ""
	_roll_from.clear()
	_fired.clear()
	_fired.resize(trick.events.size())
	feet = trick.keys
	if start < 0.0 and trick.ball == Trick.Ball.GROUND and not trick.is_kick():
		feet = feet.duplicate()
		feet.foot = [[start, "s"]] + feet.foot.slice(1)
	_stand()
	if not trick.follows.is_empty():  # still rolling off from the trick before
		body.ball.linear_velocity *= 0.4
	rush = clampf(body.velocity.dot(_facing.z) - 1.5, 0.0, 1.5) if trick.travels else 0.0
	trick_started.emit(trick)


## Where the trick starts from, as long as it has not begun.
func _stand() -> void:
	_facing = body.global_basis
	_heading0 = body.heading
	_start = body.global_position + (body.ball.global_position - _meet_point(cur, side)).slide(Vector3.UP)
	_gap = _start - body.global_position


func _run(delta: float) -> void:
	var trick := cur
	if t < 0.0 and trick.ball == Trick.Ball.GROUND and not trick.is_kick():
		_stand()
	t += delta / tempo
	if saving and t < 0.0:  # it hops
		contact = body.ball.predict(ceili(-t * Engine.physics_ticks_per_second))[-1]
		contact.y = maxf(contact.y, body.ball.floor_y + Football.RADIUS)
	if _held_on >= 0.0:
		_raise(delta)
	if trick.is_kick() and trick.ball == Trick.Ball.GROUND:
		if charge >= 0.0 and t <= delta and trick.id == &"strike":  # once it swings, it swings
			t = minf(t, float(trick.keys.foot[0][0]) * (1.0 - clampf((charge - TAP) / (FULL - TAP), 0.0, 1.0)) ** 2)  # the harder, the further back
			if body.wish != Vector3.ZERO or ball_distance() > 1.7:  # off again, still charging
				cur = null
				return
		elif t < 0.0:
			t = minf(t + delta * 1.5, 0.0)
		if not _pushed and body.aim != Vector3.ZERO and not trick.backwards:
			body.heading = rotate_toward(body.heading, atan2(body.aim.x, body.aim.z), 11.0 * delta)
	if trick.clip and t >= trick.clip_at:
		pass
	elif t > trick.leaves - PUSH_OFF:
		if body.wish == Vector3.ZERO:
			exit = mirror(trick.way_out).limit_length(EXIT)
		if t > trick.leaves + Trick.FOLLOW and t - delta <= trick.leaves + Trick.FOLLOW:
			body.avatar.take_over()
	elif trick.ball == Trick.Ball.GROUND and mode != Mode.AIR and not trick.stall:
		if not _pushed:
			_approach(trick, side, 7.0 if trick.is_kick() else 4.5)
		else:
			root_motion = body.wish * body.target_speed()
			if trick.id == &"strike" and body.wish == Vector3.ZERO:  # the swing takes the body along
				root_motion = body.global_basis.z * lerpf(0.9, 0.0, t / trick.duration)
			root_accel = 14.0
	if trick.clip and t >= trick.clip_at:
		if _clip != trick.clip:
			_clip = trick.clip
			body.avatar.led = true
			body.avatar.gesture(_clip, side == 1, maxf(t - trick.clip_at, 0.0) if trick.is_kick() else 0.0)
		var go := body.avatar.motion.travel()
		body.heading = wrapf(body.heading + go.z * delta, -PI, PI)
		root_motion = Basis(Vector3.UP, body.heading) * Vector3(go.x, 0, go.y)
		root_accel = 60.0
	if trick.is_kick() and trick.ball == Trick.Ball.AIR:
		if t < 0.0:
			_line_up(delta)
		elif trick.clip == &"":  # the swing is not over yet
			root_motion = Vector3.ZERO
			root_accel = 9.0
	for i in trick.events.size():
		var e := trick.events[i]
		if e.has("until"):
			if t >= e.t - 0.004 and t < e.until:
				_sustain(i, e)
		elif not _fired[i] and t >= e.t - 0.004:
			_fired[i] = true
			_fire(e, i)
			if cur != trick:
				return
	if not _done and t >= trick.recover:
		_done = true
		_complete()
	if t >= trick.duration and not trick.stall:
		cur = null
		if trick.ball == Trick.Ball.GROUND:
			_follow = 1.2


## The first steps make up for a ball that lay a bit off.
func _step_in() -> Vector3:
	var u := clampf(t / STEP_IN, 0.0, 1.0)
	return _gap * 6.0 * u * (1.0 - u) / STEP_IN


## The body as it would have stood at the start with the ball in exactly the right place.
func start_frame() -> Transform3D:
	return Transform3D(_facing, _start)


func mirror(v: Vector3) -> Vector3:
	return _facing * (v * Vector3(SIDE[side], 1, 1))


func _sustain(i: int, e: Dictionary) -> void:
	match e.do:
		"roll":
			if not _roll_from.has(i):
				_roll_from[i] = body.ball.global_position
			var v := mirror(e.v + Vector3(0, 0, rush))
			var at: Vector3 = _roll_from[i] + v * (t - e.t)
			if e.v.y == 0.0:
				at.y = body.ball.global_position.y
			body.ball.guide(at, v, 0.5)
			_pushed = true
			root_motion = Vector3.ZERO
			root_accel = 16.0
		"slide":
			root_motion = mirror(e.v + Vector3(0, 0, rush))
			root_accel = 30.0
			if cur.ball == Trick.Ball.GROUND:
				root_motion += _step_in()
				root_accel = 60.0
		"turn":
			var k := smoothstep(e.t, e.until - 0.02, t)
			body.heading = _heading0 + deg_to_rad(lerpf(e.get("from", 0.0), e.yaw, k)) * SIDE[side]


func _fire(e: Dictionary, i: int) -> void:
	var ball := body.ball
	match e.do:
		"launch":
			if cur.ball == Trick.Ball.AIR and t < 0.05 and not _reachable():  # a second touch is somewhere else than the first one
				trick_failed.emit(cur, "Out of reach")
				cur = null
				return
			if _by_hand:
				quality = _timing()
			_launch(e.apex, e.to)
			if cur.ball == Trick.Ball.AIR and i <= 1 and t < 0.05:
				_register_touch()
			if _sent:
				_sent = false
				mode = Mode.FREE
				finish()
				mate.receive()
				passed.emit()
		"push":
			var way := _steer(mirror(e.v))
			var v := way * ball.touch_strength + body.velocity.slide(Vector3.UP) * 0.35
			ball.kick(v, &"foot", Vector3.UP.cross(v) / Football.RADIUS)
			_pushed = true
			mode = Mode.GROUND
		"catch":
			if not _reachable():
				trick_failed.emit(cur, "Out of reach")
				cur = null
				return
			if _by_hand:
				quality = _timing()
			_catch()
		"hop":
			body.velocity.y = e.v
		"strike":
			_power = e.get("power", _power)
			_strike()
		"volley":
			if not _reachable():
				trick_failed.emit(cur, "Out of reach")
				cur = null
				return
			_volley()
		"poke":
			_pushed = true
			poked.emit()


func _reachable() -> bool:
	var gap := body.ball.global_position - _meet_point(cur, side)
	gap.y = 0.0 if cur.ball == Trick.Ball.GROUND else gap.y * 0.8
	return gap.length() < cur.reach + (0.4 if saving else 0.0)


## A ground trick lets the ball go where the stick points, as far as the foot can still turn it.
func _steer(v: Vector3) -> Vector3:
	if body.wish.length() < 0.2:
		return v
	return v.rotated(Vector3.UP, clampf(angle_difference(atan2(v.x, v.z), atan2(body.wish.x, body.wish.z)), -STEER, STEER)) * (1.25 if body.sprinting else 1.0)


## Up to `apex` above where it is, and down at `to` in front of where the body will be by then. `again`: bent just after the touch.
func _launch(apex: float, to: Vector3, again := false) -> void:
	var ball := body.ball
	var local := to * Vector3(SIDE[side], 1, 1)
	var goal := body.global_position + body.global_basis * local
	goal.y = body.floor_y + to.y
	var basic := cur != null and cur.is_basic() and cur.button == "touch"
	_sent = mate != null and basic
	if _sent:
		var way := (mate.body.global_position - body.global_position).slide(Vector3.UP)
		goal = body.global_position + way.normalized() * (clampf(APART, way.length() - 0.3, way.length() + 0.3) - Tricks.FOOT.z)
		goal.y = mate.body.floor_y + Tricks.FOOT.y
		apex = maxf(1.75 - ball.height(), 0.25)
	else:
		if basic and (_by_hand or _bend != Vector2.ZERO):
			apex += HELD_BONUS if _held.get("touch", false) or _bend.y > 0.0 else 0.0
			_held_on = -1.0
		elif saving:
			apex = body.floor_y + RESCUED - ball.global_position.y
		elif _pressed and basic and not again:
			if _held.get("touch", false):
				_held_on = 0.0
				if cur.id == &"instep_juggle":
					feet = {"foot": Tricks._strike() + Tricks.SCOOP}
			else:
				apex *= lerpf(TAPPED, 1.0, smoothstep(QUICK.x, QUICK.y, _down_for))
		if cur and not again:
			if cur.is_basic():
				_drift = lerpf(_drift, rng.randf_range(-1.0, 1.0), 0.6)
				tempo = 1.0 + _drift * WANDER[quality]
			else:
				tempo = _fit(cur)
			apex *= tempo * tempo
		if body.wish.length() > 0.1 and (cur == null or not cur.clip):
			var up := sqrt(2.0 * apex / 9.81) + sqrt(2.0 * maxf(apex + ball.global_position.y - goal.y, 0.0) / 9.81)
			var turn := 0.0 if body.close_control else clampf(angle_difference(body.heading, atan2(body.wish.x, body.wish.z)), -1.0, 1.0)
			var there := body.global_position + body.wish * _pace() * up + Basis(Vector3.UP, clampf(turn, -TURN * up, TURN * up)) * body.global_basis * local
			goal = Vector3(there.x, goal.y, there.z)
		if basic:
			goal += body.global_basis.x * _bend.x * ASIDE
	_bend = Vector2.ZERO
	var spin := Vector3(-7.0 * (1.0 + quality * 0.3), 0, 0)
	if not again:
		var struck := cur != null and cur.ball == Trick.Ball.AIR and not cur.events.any(func(e: Dictionary) -> bool: return e.do == "launch" and e.t > t + 0.02)  # from the floor, out of a stall or between two touches of a trick it is easier to place
		_miss = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * SPREAD[quality] * rng.randf_range(0.6, 1.0) * (1.0 if struck else 0.5)
		if struck:
			var askew := 6.0 - 1.5 * quality
			spin = Vector3(spin.x * rng.randf_range(0.7, 1.15), rng.randf_range(-askew, askew), rng.randf_range(-askew, askew))
			ball.angular_velocity = body.global_basis * spin  # before the flight is worked out, because it bends it
	goal += _miss
	var v := ball.launch_velocity(ball.global_position, goal, apex)
	if again:
		ball.linear_velocity = Vector3(v.x, v.y, v.z)
		return
	ball.kick(Vector3(v.x, v.y, v.z), cur.part if cur else stall_part, body.global_basis * spin)
	mode = Mode.AIR
	_bounces = 0
	_lowering = false


## The leg goes round a ball that comes from high up in a wide, slow turn, and round a low one in a short, quick one.
## A hop takes as long as gravity wants, and a second touch waits for the ball.
func _fit(trick: Trick) -> float:
	if trick.category != Trick.Category.AERIAL or trick.events.any(func(e: Dictionary) -> bool: return e.do != "launch" or e.t > 0.0):
		return 1.0
	var fallen := body.ball.linear_velocity.y ** 2 / 19.62
	var most := clampf(sqrt(OVER / float(trick.events[0].apex)), 1.0, FIT.y)
	return clampf(1.0 + 0.4 * (sqrt(fallen / 0.62) - 1.0) + rng.randf_range(-0.02, 0.02), FIT.x, most)


## The longer the button stays down after the contact, the higher the ball goes. The foot goes up with it, see SCOOP.
func _raise(delta: float) -> void:
	_held_on += delta
	if not _held.get("touch", false) or _held_on > LIFT + delta * 0.5:
		_held_on = -1.0
		return
	var apex: float = cur.events[0].apex
	apex = (apex + HELD_BONUS * minf(_held_on / LIFT, 1.0) ** 1.4) * tempo * tempo
	_launch(apex + contact.y - body.ball.global_position.y, cur.events[0].to, true)


## How fast the ball travels along while it is kept up; the legs need time for a line.
func _pace() -> float:
	return (RUN if body.sprinting else PACE) * (1.0 if cur == null or cur.is_basic() else 0.6)


func _register_touch() -> void:
	touched.emit(cur.part, side, quality)
	if saving:
		saved.emit()
	contact = body.ball.global_position
	_land_pending()
	if cur.is_basic():
		combo.add(cur, quality)
		since_previous = 0.0
		combo_changed.emit(combo)


func _land_pending() -> void:
	if _pending:
		trick_landed.emit(_pending, _pending_quality)
		_pending = null


func _complete() -> void:
	previous = cur.id
	since_previous = 0.0
	if cur.is_basic() or cur.id in [&"strike", &"pass", &"poke"]:
		return
	var airborne := mode == Mode.AIR
	var good := mode == Mode.STALL if cur.stall else body.ball.height() > 0.14 if airborne else ball_distance() < 2.1
	if not good and not cur.is_kick():
		trick_failed.emit(cur, "Lost the ball")
		return
	combo.add(cur, quality)
	trick_done.emit(cur, quality)
	combo_changed.emit(combo)
	if cur.is_kick():  # nothing finishes a combo better
		trick_landed.emit(cur, quality)
		finish()
	elif airborne:
		_pending = cur
		_pending_quality = quality
	else:
		trick_landed.emit(cur, quality)


func _strike() -> void:
	var aim := -body.global_basis.z if cur.backwards else body.aim if body.aim != Vector3.ZERO else body.global_basis.z
	var v := strike_velocity(aim, _power)
	if shot.is_valid() and not cur.backwards:
		v = shot.call(_power, false)
		aim = v.slide(Vector3.UP).normalized()
	body.ball.kick(v, &"strike", Vector3.UP.cross(aim) * 12.0)
	_pushed = true
	mode = Mode.FREE
	if cur.id in [&"strike", &"pass"]:
		finish()
	else:
		_done = true
		_complete()


## Out of the air: into a corner of the goal that lies that way, the better the contact the truer, or just away if there is none.
func _volley() -> void:
	var ball := body.ball
	var way := body.global_basis.z * (-1.0 if cur.backwards else 1.0)
	var pace := 13.0 + 2.0 * quality
	ball.angular_velocity = Vector3.ZERO  # it is struck without spin, so it must be aimed without
	var v := (way + Vector3.UP * 0.3) * pace
	if shot.is_valid():
		v = shot.call(0.7, false)
	elif _goal != Vector3.INF:
		var miss: float = [1.8, 0.8, 0.3, 0.1][quality]
		var to := _goal + Vector3(1.15 * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf_range(0.4, 1.6), 0.0) + Vector3(rng.randfn(0.0, miss), rng.randfn(0.0, miss * 0.6), 0.0)
		var steps := maxi(int((to - ball.global_position).length() / pace * Engine.physics_ticks_per_second), 1)
		var time := float(steps) / Engine.physics_ticks_per_second
		v = (to - ball.global_position) / time + Vector3.UP * 4.9 * time
		for i in 2:  # correct for drag
			v += (to - ball.predict(steps, ball.global_position, v)[steps]) / time
	ball.kick(v, &"strike", Vector3.ZERO)
	touched.emit(cur.part, side, quality)
	_land_pending()
	mode = Mode.FREE
	_done = true
	_complete()


## Tap = firm pass along the floor, full charge = a shot that stays under the bar.
func strike_velocity(aim: Vector3, power: float) -> Vector3:
	return (aim * lerpf(6.0, 19.0, power) + Vector3.UP * lerpf(0.0, 6.0, smoothstep(0.1, 1.0, power))) * body.ball.touch_strength


# --- keeping the ball ---------------------------------------------------------------------------------
## Steps under the falling ball.
func _chase() -> void:
	var ball := body.ball
	var before := cur != null and t < 0.0
	if body.wish.length() > 0.1 and not body.close_control and mate == null:
		body.heading = rotate_toward(body.heading, atan2(body.wish.x, body.wish.z), TURN * get_physics_process_delta_time())
	var off_chest := cur.part == &"chest" if cur else since_previous < 0.3 and (stall_part == &"chest" or previous == &"chest_control")
	var turning := cur != null and cur.events.any(func(e: Dictionary) -> bool: return e.do == "turn" and t < e.until)
	if (off_chest or turning) and not before:  # let the ball fall clear of the chest, or fly over the head, first; on the run keep up with it
		root_motion = body.wish * _pace()
		return
	var meet := cur.meet if before else Tricks.FOOT
	var foot := side if before else 1 - side
	if not before:  # a high ball may be met closer to the body, with the chest or the head: wait where one step does for either
		meet.z = lerpf(meet.z, 0.38, smoothstep(0.95, 1.5, ball.height()))
	var at := Vector4(contact.x, contact.y, contact.z, -t) if before else ball.fall(meet.y)
	if at.w == INF:
		at = Vector4(ball.global_position.x, 0, ball.global_position.z, 0.12)
	var goal := Vector3(at.x, 0, at.z) - body.global_basis * (meet * Vector3(SIDE[foot], 0, 1))
	var gap := (goal - body.global_position).slide(Vector3.UP)
	var overhead := not before and ball.height() > 1.4 and body.global_basis.z.dot(ball.global_position - body.global_position) < 0.35  # from behind: let it come past the face first
	root_motion = Vector3.ZERO if gap.length() < 0.03 else (gap / maxf(at.w * (1.3 if overhead else 0.7), 0.09)).limit_length(maxf(STEP_SPEED[assist], _pace() * 1.4 * body.wish.length()))
	root_accel = 22.0


func _control(delta: float) -> void:
	dribble.step(body, body.ball, delta)
	_follow -= delta
	if body.wish.length() > 0.1:
		_follow = 1.2  # after letting go, step after the ball and trap it
		var gap := (body.ball.global_position + body.ball.linear_velocity * 0.2 - body.global_position).slide(Vector3.UP)
		if ball_distance() > Dribble.REACH * 0.8 and gap.normalized().dot(body.wish.normalized()) < 0.8:  # turning: reach the ball first, then take it along
			root_motion = gap.normalized() * body.target_speed() * 1.15
			root_accel = 30.0
			body.heading = rotate_toward(body.heading, atan2(gap.x, gap.z), 12.0 * delta)
	elif _follow > 0.0 and ball_distance() > 0.55:  # collect the ball
		var gap := (body.ball.global_position + body.ball.linear_velocity * 0.25 - body.global_position).slide(Vector3.UP)
		root_motion = (gap * 3.0).limit_length(3.4)
		root_accel = 14.0
		if body.ball.linear_velocity.length() < 7.0:  # a dribbling touch, not a shot: it had backspin on it
			body.ball.linear_velocity *= exp(-2.2 * delta)
		body.heading = rotate_toward(body.heading, atan2(gap.x, gap.z), 9.0 * delta)


func _catch() -> void:
	stall_part = &"sole" if cur.ball == Trick.Ball.GROUND else cur.part
	mode = Mode.STALL
	stall_time = 0.0
	_bounces = 0
	balance = Vector2.RIGHT.rotated(rng.randf() * TAU) * [0.5, 0.35, 0.2, 0.06][quality]
	_balance_v = Vector2.ZERO
	body.ball.kicked.emit(1.2, stall_part)
	if stall_part != &"sole":
		touched.emit(stall_part, side, quality)
	if stall_part in [&"foot", &"thigh"] and _clip == &"":  # on one leg, the way somebody really stands on one
		_clip = &"balance"
		body.avatar.led = true
		body.avatar.gesture(_clip, side == 0)
	_land_pending()


func _hold(delta: float) -> void:
	stall_time += delta
	since_previous = 0.0
	root_motion = Vector3.ZERO
	root_accel = 14.0
	var s: Array = STALLS[stall_part]
	var local := body.global_basis.inverse() * body.wish
	if stall_part == &"sole":
		if stall_time > 0.3 and not combo.is_empty():
			_bank(true)
		if local.length() > 0.2 and stall_time > 0.2:
			_release_sole()
			return
	else:
		var k: float = s[0] * BALANCE_SCALE[assist] * minf(stall_time / 1.6, 1.0)  # time to look round first
		var wobble := Vector2(sin(stall_time * 2.3 + side), cos(stall_time * 1.7)) * 0.5
		_balance_v += (balance * k + wobble - _balance_v * 2.5 + Vector2(local.x, local.z) * 9.0) * delta
		balance += _balance_v * delta
		combo.hold(delta)
		stall_held.emit(stall_part, stall_time)
		if balance.length() > 1.0:
			trick_failed.emit(cur, "Lost balance")
			_leave_stall(body.global_basis * Vector3(balance.x, 0.4, balance.y) * 0.9)
			return
	var offset: Vector3 = Vector3(balance.x, -0.25 * balance.length_squared(), balance.y) * s[1]
	var rest: Vector3 = body.avatar.rig.carry.get(stall_part, cur.meet * Vector3(SIDE[side], 1, 1))
	var anchor: Vector3 = body.global_position + body.global_basis * (rest + offset)
	body.ball.guide(anchor, body.velocity, 0.3)


func _leave_stall(v: Vector3) -> void:
	body.ball.kick(v, stall_part, Vector3.ZERO)
	cur = null
	mode = Mode.AIR
	_bounces = 0


func _release_sole() -> void:
	cur = null
	mode = Mode.GROUND


func _from_stall(r: Request) -> void:
	if stall_part == &"sole":
		_release_sole()
		if r.button != "touch":
			_request = r
			_choose_ground(r)
		return
	quality = 3 if balance.length() < 0.35 else 2 if balance.length() < 0.7 else 1
	if stall_part == &"foot":
		if r.button == "trick":
			var options := _options(r, Trick.Ball.AIR).filter(func(x: Trick) -> bool: return x.part == &"foot" and not x.stall)
			if not options.is_empty():
				contact = body.ball.global_position
				mode = Mode.AIR
				_begin(options[0], 0.0, side)
				return
		elif r.control and r.button == "touch":  # set it down gently: a controlled finish
			_leave_stall(body.global_basis.z * 0.35)
			_lowering = true
			return
	var shoot: Trick = _options(r, Trick.Ball.AIR)[0] if r.button == "shoot" else null
	_launch(maxf(shoot.meet.y + SET_UP - body.ball.height(), STALLS[stall_part][2]) if shoot else STALLS[stall_part][2] + (0.9 if r.button == "jump" else 0.0), Tricks.FOOT + Vector3(0, 0, 0.45 if stall_part == &"chest" else 0.0))  # clear of the chin
	cur = null
	_then = shoot
	if shoot:
		_then_side = _pick_side(shoot, r)
