class_name Battle
extends Objective
## A freestyle battle. The two take turns of the same length; three judges look for one thing each, two of them decide.

const TURN := 20.0
const CHANGE := 1.8  ## seconds between two turns
const VERDICT := 1.1  ## seconds each judge takes at the end
const JUDGES: Array[String] = ["Difficulty", "Variety", "Control"]
const AUDIENCE := 6.6  ## metres from the middle to the people watching


## What the judges have written down about one of the two.
class Sheet:
	const TIMING: Array[float] = [0.5, 0.8, 1.0, 1.2]
	var marks: Array[float] = [0.0, 0.0, 0.0]
	var seen := {}  ## trick -> how often

	func landed(trick: Trick, quality: int) -> void:
		var times: int = seen.get(trick.id, 0)
		seen[trick.id] = times + 1
		marks[0] += trick.difficulty * trick.difficulty * TIMING[quality] * pow(0.5, times)
		marks[1] += 2.0 if times == 0 else 0.0
		marks[2] += quality

	func touched(quality: int) -> void:
		marks[2] += quality * 0.3

	func held(delta: float) -> void:
		marks[2] += delta

	func dropped() -> void:
		marks[2] = maxf(marks[2] - 5.0, 0.0)


var rounds := 2
var sheets: Array[Sheet] = [Sheet.new(), Sheet.new()]  ## the player's and the rival's
var turn := -1  ## counts the turns of both; the rival has the even ones
var clock := TURN  ## seconds left in this turn
var votes: Array[int] = []  ## 0 for the player, 1 for the rival, one after the other
var name := ""  ## of the rival
var _wait := 0.0
var _runner: ChallengeRunner
var _wires: Array = []  ## [signal, callable] to the rival's play
var _verdict := ""


func prepare() -> void:
	text = "Win over two of the three judges"


## 0 = the player, 1 = the rival, -1 = nobody right now
func on() -> int:
	return -1 if _wait > 0.0 or turn >= rounds * 2 else whose()


func whose() -> int:
	return 1 - turn % 2


func status() -> String:
	var out: Array[String] = []
	for i in JUDGES.size():
		out.append("%s %d : %d" % [JUDGES[i], roundi(sheets[0].marks[i]), roundi(sheets[1].marks[i])])
	return "  ·  ".join(out)


func lost() -> String:
	return _verdict


func sides() -> Array[int]:
	return [votes.count(0), votes.count(1)]


func begin(runner: ChallengeRunner) -> void:
	_runner = runner
	var rival := runner.rival
	rival.face(runner.challenge)
	name = rival.who.name
	runner.player.recover(_place())
	var play := rival.body.play
	_wires = [
		[play.trick_landed, func(t: Trick, q: int) -> void: _seen(1, &"landed", [t, q])],
		[play.touched, func(_part: StringName, _side: int, q: int) -> void: _seen(1, &"touched", [q])],
		[play.stall_held, func(_part: StringName, seconds: float) -> void: _hold(1, seconds, runner.get_physics_process_delta_time())],
		[play.ball_grounded, func() -> void: _seen(1, &"dropped", [])],
		[play.combo_banked, func(_c: Combo, points: int, clean: bool) -> void:
			if runner.crowd and clean and points >= 300:
				runner.crowd.applaud(clampf(points / 4000.0, 0.3, 1.0))],
	]
	for w: Array in _wires:
		w[0].connect(w[1])
	if runner.crowd:
		runner.crowd.gather(runner.player.global_position.lerp(rival.body.global_position, 0.5), func(_way: Vector3) -> float: return AUDIENCE)
	_next()


func _place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(_runner.challenge.yaw)), _runner.challenge.at)


func end() -> void:
	for w: Array in _wires:
		if w[0].is_connected(w[1]):
			w[0].disconnect(w[1])
	_wires.clear()
	if _runner:
		_runner.rival.rest()
		_runner.spotlight(null)


# --- what the judges see ----------------------------------------------------------------------------
func _seen(who: int, what: StringName, args: Array) -> void:
	if on() == who:
		sheets[who].callv(what, args)


func _hold(who: int, seconds: float, delta: float) -> void:
	if seconds < 3.0:  # standing there for longer is no better
		_seen(who, &"held", [delta])


func landed(trick: Trick, quality: int) -> void:
	_seen(0, &"landed", [trick, quality])


func touched(_part: StringName, _side: int, quality: int) -> void:
	_seen(0, &"touched", [quality])


func held(_part: StringName, seconds: float, delta: float) -> void:
	_hold(0, seconds, delta)


func dropped() -> void:
	_seen(0, &"dropped", [])


# --- turns ---------------------------------------------------------------------------------------------
func tick(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_go()
	elif turn < rounds * 2:
		clock -= delta
		if clock <= 0.0:
			_stop()
			_next()


## Gets the next turn ready: everybody stands still, the camera is on whoever comes on.
func _next() -> void:
	turn += 1
	_wait = CHANGE
	clock = TURN
	if turn >= rounds * 2:
		_runner.spotlight(null)
		_runner.announced.emit("Time", "The judges decide", Ui.GOLD)
	elif whose() == 1:
		_runner.spotlight(_runner.rival.body)
		_runner.announced.emit("%s is on" % name, "Round %d of %d" % [turn / 2 + 1, rounds], Ui.TEXT)
	else:
		_runner.spotlight(null)
		_runner.announced.emit("Your turn", "Hard tricks, many different ones, no drops", Ui.ACCENT)


func _go() -> void:
	if turn >= rounds * 2:
		_judge()
	elif whose() == 1:
		_runner.rival.perform(turn / 2)
	if turn < rounds * 2:
		Sound.play(&"stage", 0.7)


func _stop() -> void:
	if whose() == 1:
		_runner.rival.rest()
	else:
		_runner.player.play.finish()
		_runner.player.recover(_place())


## One hand after the other goes up.
func _judge() -> void:
	if votes.size() == JUDGES.size():
		var mine := votes.count(0)
		if mine >= 2:
			progress = goal
			_runner.rival.body.avatar.gesture(&"hands_hips")
		else:
			_verdict = "%s judges went for %s" % ["All three" if mine == 0 else "Two", name]
			_runner.rival.body.avatar.celebrate()
		return
	var i := votes.size()
	votes.append(0 if roundi(sheets[0].marks[i]) >= roundi(sheets[1].marks[i]) else 1)  # when in doubt for the challenger
	_runner.announced.emit("%s: %s" % [JUDGES[i], "you" if votes[i] == 0 else name], "%d to %d" % [roundi(sheets[0].marks[i]), roundi(sheets[1].marks[i])], Ui.GOOD if votes[i] == 0 else Ui.BAD)
	Sound.play(&"gate", 1.0, 1.0 if votes[i] == 0 else 0.75)
	_wait = VERDICT
