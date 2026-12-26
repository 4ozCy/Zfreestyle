class_name Bystander
extends AnimatableBody3D
## One person of the crowd: stands, talks, watches, and cheers when the player does something good nearby.
## A StreetShow can call them over: they walk to a place, watch from there, and later go back to where they came from.

const CHEER_RANGE := 16.0
const WATCH_RANGE := 9.0
const LEAD := 1.1  ## metres between a walker and the point they head for
const SPACE := 0.72  ## metres kept between two people
const LANES: Array[float] = [0.0, 0.8, -0.8, 1.4, -1.4]  ## metres beside the way, tried in this order: pass on the right
const FORESIGHT := 1.8  ## seconds a walker looks ahead for others in the way
const HURRY := 2.3  ## metres per second when there is something to see

var index := 0  ## who they are: looks and habits follow from it
var velocity := Vector3.ZERO
var others: Array[Node3D] = []  ## everyone to keep clear of, themselves included
var look := {}
var away := false  ## a Partner plays in their place

var _person := {}
var _lane := 0.0
var _errand := Vector3.INF  ## where they go or stand instead of their place
var _stage := Vector3.INF  ## what they watch from there; INF on the way back
var _blocked := false
var _speed := 0.0
var _heading := 0.0
var _gesture_in := 0.0
var _watching := 0.0
var _rng := RandomNumberGenerator.new()
var _pause := 1  ## physics steps between two poses, more for people far away
var _steps := randi() % 8
var _sweep := PhysicsShapeQueryParameters3D.new()

@onready var avatar: Avatar = $Avatar
@onready var _seen: VisibleOnScreenNotifier3D = $Seen
@onready var _player: Freestyler = get_tree().get_first_node_in_group("player")


func _ready() -> void:
	avatar.rig.active = false  # no balancing or foot work needed at a distance
	avatar.set_process(false)
	_rng.seed = 100 + index
	look = Wardrobe.random_look(_rng)
	avatar.wear(look)
	avatar.scale = Vector3.ONE * _rng.randf_range(0.93, 1.05)
	_sweep.shape = CapsuleShape3D.new()
	_sweep.shape.radius = 0.3
	_sweep.shape.height = 1.3
	_sweep.collision_mask = 1 | 32 | 64
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if clean and points >= 400:
			_cheer())
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		if passed:
			_cheer())
	Events.combo_milestone.connect(func(_points: int) -> void:
		if visible and global_position.distance_to(_player.global_position) < WATCH_RANGE:
			_watching = maxf(_watching, 5.0))


func enter(person: Dictionary) -> void:
	if away:
		return
	_person = person
	_watching = 0.0
	_errand = Vector3.INF
	_gesture_in = _rng.randf_range(0.5, 4.0)
	_heading = person.yaw
	global_transform = Transform3D(Basis(Vector3.UP, _heading), person.at)
	_appear()


func _appear() -> void:
	_speed = 0.0
	reset_physics_interpolation()
	avatar.stand_on(global_position)
	avatar.set_motion(Vector3.ZERO, true)
	avatar.advance(0.1)  # or they stand there with their arms out until the camera has seen them once
	show()
	process_mode = Node.PROCESS_MODE_INHERIT
	collision_layer = 8


## Walks over to `at` to watch what happens at `stage`. The way there has to be free, see Crowd.place_for.
func visit(at: Vector3, stage: Vector3) -> void:
	_errand = at
	_stage = stage


## Has seen enough.
func go_back() -> void:
	if _errand != Vector3.INF:
		_errand = _person.at
		_stage = Vector3.INF


func visiting() -> bool:
	return _errand != Vector3.INF


## Leaves the stage to a Partner who looks the same.
func step_out() -> void:
	leave()
	away = true


func step_back(at: Vector3, heading: float) -> void:
	away = false
	_heading = heading
	global_transform = Transform3D(Basis(Vector3.UP, heading), at)
	_appear()


## Where they belong: their place in a circle or at the side.
func home() -> Vector3:
	return _errand if visiting() else _person.at


## Only people close to the camera throw a shadow and move at the full rate.
func set_distance(far: float) -> void:
	_pause = 1 if far < 9.0 else 2 if far < 22.0 else 4
	Wardrobe.shade(avatar.outfit(), far < 25.0)
	avatar.life.active = far < 12.0
	avatar.contact.visible = avatar.life.active  # it moves the dark under the feet


func leave() -> void:
	hide()
	collision_layer = 0
	velocity = Vector3.ZERO
	process_mode = Node.PROCESS_MODE_DISABLED
	avatar.stop_gesture()


func _physics_process(delta: float) -> void:
	_steps += 1
	_watching -= delta
	_gesture_in -= delta
	var to_player := (_player.global_position - global_position) if _player else Vector3.INF
	to_player.y = 0.0
	if _errand != Vector3.INF:
		_run_errand(delta, to_player)
	else:
		_heading = lerp_angle(_heading, atan2(to_player.x, to_player.z) if _watching > 0.0 else _person.yaw, 1.0 - exp(-4.0 * delta))
		global_transform = Transform3D(Basis(Vector3.UP, _heading), _person.at)
		if _gesture_in < 0.0:
			_fidget(_person.act)
	var pause := _pause if _seen.is_on_screen() else 4  # behind the camera only those who can come into a replay move at all
	if _steps % pause == 0 and (_pause == 1 or _seen.is_on_screen()):
		avatar.stand_on(global_position)
		avatar.set_motion(Vector3(0, 0, _speed), true)
		avatar.advance(delta * pause)


func _fidget(act: String) -> void:
	_gesture_in = _rng.randf_range(5.0, 11.0)
	avatar.gesture(&"listen" if _rng.randf() < 0.6 else &"talk" if act == "talk" else &"stretch")


## To the place in the circle, a while there, and back.
func _run_errand(delta: float, to_player: Vector3) -> void:
	var gap := (_errand - global_position).slide(Vector3.UP)
	if gap.length() > 0.15:
		if _stage == Vector3.INF:
			_watching = 0.0
		_walk(delta, to_player, HURRY if _stage != Vector3.INF else Crowd.PACE)
	elif _stage == Vector3.INF:
		_errand = Vector3.INF
	else:
		_speed = move_toward(_speed, 0.0, delta * 6.0)
		_heading = lerp_angle(_heading, atan2(to_player.x, to_player.z), 1.0 - exp(-4.0 * delta))
		velocity = Vector3.ZERO
		global_transform = Transform3D(Basis(Vector3.UP, _heading), global_position)
		if _gesture_in < 0.0:
			_fidget("watch")


## Heads for where they want to go, or a little beside it while someone is in the way.
func _walk(delta: float, to_player: Vector3, pace: float) -> void:
	if _steps % 6 == 0:
		_choose_lane()
	var way := _route(_lane)
	var off := absf(angle_difference(_heading, atan2(way.x, way.z)))
	_speed = move_toward(_speed, 0.0 if _blocked or _watching > 0.0 else pace * clampf(1.3 - off, 0.0, 1.0), delta * 2.5)
	var face := to_player if _watching > 0.0 and _speed < 0.1 else way
	_heading = lerp_angle(_heading, atan2(face.x, face.z), 1.0 - exp(-5.0 * delta))
	velocity = Vector3(sin(_heading), 0, cos(_heading)) * _speed
	global_transform = Transform3D(Basis(Vector3.UP, _heading), global_position + velocity * delta)


func _route(lane: float) -> Vector3:
	var way := (_errand - global_position).slide(Vector3.UP)
	return way.limit_length(LEAD) + way.normalized().cross(Vector3.UP) * lane * minf(way.length(), 1.0)


func _choose_lane() -> void:
	for lane in LANES:
		if _free(lane):
			_lane = lane
			_blocked = false
			return
	_blocked = true  # wait until somebody moves


## Whether nobody comes too close on the way to that lane, and no wall is in between.
func _free(lane: float) -> bool:
	var way := _route(lane)
	var step := way.normalized() * Crowd.PACE
	for o in others:
		if o != self and o.visible and _meets(o.global_position, o.velocity, step):
			return false
	if _player and (_meets(_player.global_position, _player.velocity, step) or _meets(_player.ball.global_position, _player.ball.linear_velocity, step)):
		return false
	if lane == 0.0:
		return true
	_sweep.transform.origin = global_position + Vector3.UP
	_sweep.motion = way + way.normalized() * 0.4
	return get_world_3d().direct_space_state.cast_motion(_sweep)[0] >= 1.0


func _meets(at: Vector3, moving: Vector3, step: Vector3) -> bool:
	var gap := (at - global_position).slide(Vector3.UP)
	if gap.length_squared() > 25.0:
		return false
	var drift := (moving - step).slide(Vector3.UP)
	var closest := gap + drift * clampf(-gap.dot(drift) / maxf(drift.length_squared(), 0.01), 0.0, FORESIGHT)
	return closest.length() < SPACE and closest.length() < gap.length() - 0.02


func _cheer() -> void:
	if visible and _player and global_position.distance_to(_player.global_position) < CHEER_RANGE:
		_watching = 4.0
		_gesture_in = 6.0
		get_tree().create_timer(_rng.randf_range(0.0, 0.6), false).timeout.connect(avatar.gesture.bind(&"cheer"))
