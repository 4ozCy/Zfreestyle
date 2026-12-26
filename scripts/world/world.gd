class_name World
extends Node3D
## The open world: connects the player to everything around it. Exploration, interactions, safe positions,
## the demo behind the main menu. Judging challenges, screens and sounds live in their own nodes.

signal near_changed  ## something to interact with came into or went out of reach
signal mode_changed

enum Mode { MENU, PLAY }

const SPOT := preload("res://scenes/world/challenge_spot.tscn")
const PICKUP := preload("res://scenes/world/pickup.tscn")
const REACH := 1.9
const TALK := 2.5  ## metres at which a person can be asked
const AWAKE := 70.0  ## metres within which signs and golden balls move
const DEMO: Array[StringName] = [&"toe_flick", &"around_the_world", &"crossover", &"thigh_juggle", &"hop_the_world", &"head_juggle", &"air_elastico", &"foot_stall", &"elastico", &"roulette"]

var mode := Mode.MENU
var near := {}  ## {"kind": "challenge" | "rest" | "person" | "partner", "id", "title", "hint"}
var district: StringName = &""
var place := ""
var _look_around := 0.0
var _save_spot := 0.0
var _walked := Vector3.INF
var _demo: Bot

@onready var player: Freestyler = $Player
@onready var ball: Football = $Football
@onready var camera: FollowCamera = $Player/Camera
@onready var control: PlayerInput = $Player/Input
@onready var runner: ChallengeRunner = $Runner
@onready var partner: Partner = $Partner
@onready var rival: Rival = $Rival
@onready var street_show: StreetShow = $StreetShow
@onready var replay: Replay = $Replay
@onready var daylight: Daylight = $Daylight
@onready var menu_camera: Camera3D = $MenuCamera


func _ready() -> void:
	for c in ChallengeLibrary.all():
		var s := SPOT.instantiate() as ChallengeSpot
		s.challenge = c
		$Spots.add_child(s)
	for id: String in Places.PICKUPS:
		if not id in Progress.data.pickups:
			var p := PICKUP.instantiate() as Pickup
			p.id = id
			p.position = Places.PICKUPS[id]
			$Pickups.add_child(p)
	_relay()
	ball.lost.connect(_on_ball_lost)
	Events.challenge_started.connect(func(_c: Challenge) -> void: _set_near({}))
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		if passed:
			camera.cinematic(3.2)
			if not player.play.ball_in_air():
				player.avatar.gesture(&"cheer")
				get_tree().create_timer(2.4, false).timeout.connect(player.avatar.stop_gesture))
	Events.progress_changed.connect(_on_progress)
	Settings.changed.connect(func(_key: String) -> void: player.play.assist = Settings.values.assist)
	player.play.assist = Settings.values.assist
	daylight.clock = Progress.data.clock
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
	play.combo_changed.connect(func(c: Combo) -> void: live.call(Events.combo_changed, [c]))
	play.combo_banked.connect(func(c: Combo, points: int, clean: bool) -> void: live.call(Events.combo_banked, [c, points, clean]))
	play.locked_trick.connect(func(t: Trick) -> void:
		live.call(Events.notice, ["%s opens at %s" % [t.title, Progress.TIERS[t.tier]]]))


# --- menu and play ---------------------------------------------------------------------------------
func to_menu() -> void:
	mode = Mode.MENU
	runner.close()
	rival.look_out(Vector3.INF)
	_set_near({})
	control.enabled = false
	$Spots.visible = false
	player.play.tier = 4
	player.recover(Transform3D(Basis(Vector3.UP, deg_to_rad(28)), Vector3(0, 0.12, 8)))
	if _demo == null:
		_demo = Bot.new()
		_demo.body = player
		_demo.routine = DEMO
		player.add_child(_demo)
	menu_camera.current = true
	mode_changed.emit()


## Starts or continues the career. `at` overrides the saved position.
func enter(at := Transform3D.IDENTITY) -> void:
	if mode == Mode.MENU:
		player.play.combo = Combo.new()  # the demo's points are not the player's
	mode = Mode.PLAY
	if _demo:
		_demo.queue_free()
		_demo = null
	player.play.tier = Progress.open_tier()
	var p: Array = Progress.data.position
	if at != Transform3D.IDENTITY:
		player.recover(at)
	elif p.size() == 4:
		player.recover(Transform3D(Basis(Vector3.UP, p[3]), Vector3(p[0], p[1] + 0.05, p[2])))
	else:
		player.recover(Transform3D(Basis(Vector3.UP, PI), Places.HOME))
	_walked = player.global_position
	Progress.data.started = true
	control.enabled = true
	$Spots.visible = true
	camera.current = true
	camera.snap()
	mode_changed.emit()


func travel(id: String) -> void:
	var c: Vector3 = Places.SPOTS[id][1]
	runner.give_up()
	runner.close()
	enter(Transform3D(Basis(Vector3.UP, PI), _ground(c)))


func _ground(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.5, at + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position if hit else at) + Vector3.UP * 0.05


# --- exploring ----------------------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if mode != Mode.PLAY:
		return
	Progress.data.stats.play_time += delta
	_look_around -= delta
	if _look_around < 0.0:
		_look_around = 0.15
		_explore()
	_save_spot += delta
	if _save_spot > 4.0 and not runner.active():
		_save_spot = 0.0
		var s := player.safe_spot
		Progress.data.position = [s.origin.x, s.origin.y, s.origin.z, s.basis.get_euler().y]
		Progress.data.clock = daylight.clock


func _explore() -> void:
	var at := player.global_position
	Progress.data.stats.distance += minf(at.distance_to(_walked), 5.0)
	_walked = at
	for n: Node3D in $Spots.get_children() + $Pickups.get_children():
		n.process_mode = Node.PROCESS_MODE_INHERIT if at.distance_to(n.global_position) < AWAKE else Node.PROCESS_MODE_DISABLED
	var d := Places.district(at)
	if d != district:
		district = d
		Events.district_entered.emit(d)
	rival.look_out(at)
	place = Places.spot(at)
	if place != "" and Progress.find_place(place):
		Events.place_found.emit(place, Places.SPOTS[place][0])
	$Spots.visible = not runner.active()
	_set_near({} if runner.active() else _closest(at))


func _closest(at: Vector3) -> Dictionary:
	if partner.together:
		return {"kind": "partner", "title": "Stop playing", "hint": "Keepy uppy"}
	var best := {}
	var reach := REACH
	for s: ChallengeSpot in $Spots.get_children():
		var far := at.distance_to(s.global_position)
		if s.visible and far < reach:
			reach = far
			best = {"kind": "challenge", "id": s.challenge.id, "title": s.challenge.title, "hint": Challenge.KIND_NAMES[s.challenge.kind]}
	for id: String in Places.RESTS:
		var far := at.distance_to(Places.RESTS[id])
		if far < reach:
			reach = far
			best = {"kind": "rest", "id": id, "title": "Take a break", "hint": "Moves the day on"}
	if best.is_empty():
		var b := partner.candidate(at, TALK)
		if b:
			best = {"kind": "person", "id": b, "title": "Play keepy uppy", "hint": "Ask them to join in"}
	return best


func _set_near(n: Dictionary) -> void:
	if n != near:
		near = n
		near_changed.emit()


func rest() -> void:
	daylight.skip()
	Progress.save()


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
	var focus := player.get_global_transform_interpolated().origin.lerp(Vector3(0, 0, 8), 0.5) + Vector3.UP * 1.12
	var yaw := deg_to_rad(16.0) + sin(t * 0.07) * 0.35
	var out := Basis(Vector3.UP, yaw) * Vector3(0, 0.10, 1.0).normalized()
	menu_camera.global_position = menu_camera.global_position.lerp(focus + out * 4.3, 1.0 - exp(-2.0 * delta) if menu_camera.has_meta("placed") else 1.0)
	menu_camera.set_meta("placed", true)
	menu_camera.look_at(focus)
	menu_camera.h_offset = -0.95
