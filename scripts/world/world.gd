class_name World
extends Node3D
## The hall with everything in it: connects the player to the people and the goals, and runs the demo behind the main
## menu. Judging challenges, screens and sounds live in their own nodes.

signal near_changed  ## something to interact with came into or went out of reach
signal mode_changed
signal scored(metres: float)  ## a goal outside of challenges, from that far

enum Mode { MENU, PLAY }

const TALK := 2.5  ## metres at which a person can be asked
const DEMO: Array[StringName] = [&"toe_flick", &"around_the_world", &"crossover", &"thigh_juggle", &"hop_the_world", &"head_juggle", &"air_elastico", &"foot_stall", &"toe_taps", &"foundations"]  ## all of them on the spot, the menu's camera stands still

var mode := Mode.MENU
var near := {}  ## {"kind": "challenge" | "person" | "partner", "id", "title", "hint"}
var _look_around := 0.0
var _walked := Vector3.INF
var _shot_from := Vector3.INF
var _in_goal := false
var _ball_was := Vector3.ZERO
var _demo: Bot
var _party: Tween

@onready var player: Freestyler = $Player
@onready var ball: Football = $Football
@onready var camera: FollowCamera = $Player/Camera
@onready var control: PlayerInput = $Player/Input
@onready var runner: ChallengeRunner = $Runner
@onready var partner: Partner = $Partner
@onready var rival: Rival = $Rival
@onready var street_show: StreetShow = $StreetShow
@onready var replay: Replay = $Replay
@onready var menu_camera: Camera3D = $MenuCamera


func _ready() -> void:
	_relay()
	ball.lost.connect(_on_ball_lost)
	$Crowd.applauded.connect($Pitch.cheer)
	runner.shown.connect($Pitch.announce)
	runner.closed.connect(func() -> void:
		player.avatar.stop_gesture()
		camera.cut_back())
	runner.shown.connect(func(what: StringName) -> void:
		if what == &"panna":
			Sound.play(&"ooh"))
	runner.moment.connect(func(mine: bool) -> void:  # the cut hides behind the shout
		Sound.play(&"roar", 1.0 if mine else 0.45)
		get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
			if runner.objective is Duel:
				camera.star(runner.objective.bodies[0 if mine else 1], Duel.PARTY)))
	Events.challenge_started.connect(func(_c: Challenge) -> void:
		_set_near({})
		camera.arrive())
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		if passed:
			celebrate(3.2))
	Events.progress_changed.connect(_on_progress)
	Settings.changed.connect(func(_key: String) -> void: player.play.assist = Settings.values.assist)
	player.play.assist = Settings.values.assist
	ball.kicked.connect(func(_strength: float, part: StringName) -> void:
		if part == &"strike":
			_shot_from = player.global_position
			if Settings.values.ball_camera:
				camera.watch(ball.linear_velocity))
	_on_progress()
	to_menu()


## The player's ball play goes on the event bus, except while the menu demo is running.
func _relay() -> void:
	var play := player.play
	var live := func(s: Signal, args: Array) -> void:
		if mode == Mode.PLAY:
			s.emit.callv(args)
	play.trick_started.connect(func(t: Trick) -> void: live.call(Events.trick_started, [t]))
	play.trick_done.connect(func(t: Trick, q: int) -> void: live.call(Events.trick_done, [t, q]))
	play.trick_landed.connect(func(t: Trick, q: int) -> void: live.call(Events.trick_landed, [t, q]))
	play.trick_failed.connect(func(t: Trick, why: String) -> void: live.call(Events.trick_failed, [t, why]))
	play.touched.connect(func(part: StringName, side: int, q: int) -> void: live.call(Events.touched, [part, side, q]))
	play.stall_held.connect(func(part: StringName, seconds: float) -> void: live.call(Events.stall_held, [part, seconds]))
	play.ball_grounded.connect(func() -> void: live.call(Events.ball_grounded, []))
	play.saved.connect(func() -> void: live.call(Events.saved, []))
	play.combo_changed.connect(func(c: Combo) -> void: live.call(Events.combo_changed, [c]))
	play.combo_banked.connect(func(c: Combo, points: int, clean: bool) -> void: live.call(Events.combo_banked, [c, points, clean]))
	play.locked_trick.connect(func(t: Trick) -> void:
		live.call(Events.notice, ["%s opens at %s" % [t.title, Progress.TIERS[t.tier]]]))


## The hall is the winner's for a moment. Whoever has won the cup keeps it up until everybody goes home.
func celebrate(seconds: float, trophy := false) -> void:
	$Pitch.announce(&"winner")
	if runner.challenge.rival:
		$Confetti.burst(player.global_position)
	if trophy:
		rival.body.recover(Transform3D(Basis(Vector3.UP, PI / 2.0), Pitch.TOUCHLINE))  # out of the picture
		camera.star(player, INF, 1.2)  # beside the result
	else:
		camera.cinematic(seconds)
	if trophy or not player.play.ball_in_air():
		player.avatar.celebrate(trophy)
	if _party:
		_party.kill()
	if trophy:
		Sound.play(&"roar")
		Sound.play(&"tier")
	else:
		_party = create_tween()
		_party.tween_callback(player.avatar.stop_gesture).set_delay(seconds - 1.0)


# --- menu and play ---------------------------------------------------------------------------------
func to_menu() -> void:
	mode = Mode.MENU
	runner.close()
	rival.look_out(false)
	_set_near({})
	control.enabled = false
	player.play.tier = 4
	player.recover(Transform3D(Basis(Vector3.UP, deg_to_rad(28)), Pitch.HOME))
	if _demo == null:
		_demo = Bot.new()
		_demo.body = player
		_demo.routine = DEMO
		player.add_child(_demo)
	menu_camera.current = true
	mode_changed.emit()


func enter(at := Transform3D(Basis(Vector3.UP, PI), Pitch.HOME)) -> void:
	Progress.juggle = 0  # whoever left in the middle begins anew
	if mode == Mode.MENU:
		player.play.combo = Combo.new()  # the demo's points are not the player's
	mode = Mode.PLAY
	if _demo:
		_demo.queue_free()
		_demo = null
	player.play.tier = Progress.open_tier()
	player.recover(at)
	_walked = player.global_position
	Progress.data.started = true
	control.enabled = true
	camera.current = true
	camera.snap()
	camera.arrive()
	mode_changed.emit()


# --- free play ---------------------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if mode != Mode.PLAY:
		return
	Progress.data.stats.play_time += delta
	_look_around -= delta
	if _look_around < 0.0:
		_look_around = 0.15
		_explore()
	var goal := Pitch.scored(ball.global_position) != 0
	if goal and not _in_goal and _shot_from != Vector3.INF and not runner.active():
		Progress.scored()
		scored.emit((_shot_from - ball.global_position).slide(Vector3.UP).length())
		Sound.play(&"roar", 0.7)
		$Crowd.applaud(0.6)
		$Pitch.announce(&"goal")
		_shot_from = Vector3.INF
	elif _shot_from != Vector3.INF and Pitch.missed(_ball_was, ball.global_position):
		Sound.play(&"ooh")
	_in_goal = goal
	_ball_was = ball.global_position


func _explore() -> void:
	var at := player.global_position
	Progress.data.stats.distance += minf(at.distance_to(_walked), 5.0)
	_walked = at
	rival.look_out(true)
	_set_near({} if runner.active() else _closest(at))


func _closest(at: Vector3) -> Dictionary:
	if partner.together:
		return {"kind": "partner", "title": "Stop playing", "hint": "Keepy uppy"}
	if rival.challenge and not rival.busy and at.distance_to(rival.body.global_position) < TALK:
		return {"kind": "challenge", "id": rival.challenge.id, "title": "Take on %s" % rival.who.name, "hint": Challenge.KIND_NAMES[rival.challenge.kind]}
	var b := partner.candidate(at, TALK)
	return {"kind": "person", "id": b, "title": "Play keepy uppy", "hint": "Ask them to join in"} if b else {}


func _set_near(n: Dictionary) -> void:
	if n != near:
		near = n
		near_changed.emit()


func _on_ball_lost() -> void:
	Events.ball_lost.emit()
	player.recall_ball()


func _on_progress() -> void:
	if mode == Mode.PLAY:
		player.play.tier = Progress.open_tier()
	player.avatar.wear(Progress.look())
	Closet.dress_ball(ball, Progress.ball())


## The menu shot: the freestyler on the right of the frame, drifting slowly.
func _process(delta: float) -> void:
	if mode != Mode.MENU:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var focus := player.get_global_transform_interpolated().origin.lerp(Pitch.HOME, 0.5) + Vector3.UP * 1.12
	var yaw := deg_to_rad(16.0) + sin(t * 0.07) * 0.35
	var out := Basis(Vector3.UP, yaw) * Vector3(0, 0.10, 1.0).normalized()
	menu_camera.global_position = menu_camera.global_position.lerp(focus + out * 4.3, 1.0 - exp(-2.0 * delta) if menu_camera.has_meta("placed") else 1.0)
	menu_camera.set_meta("placed", true)
	menu_camera.look_at(focus)
	menu_camera.h_offset = -0.95
	menu_camera.v_offset = -0.30  # the feet above the tiles
