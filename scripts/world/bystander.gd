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
const ROOM := 0.95  ## metres they want between themselves and somebody, or a ball, that comes at them
const ASIDE := 1.1  ## metres they step out of the way at most
const NOTICE := 0.8  ## seconds before it gets there that they see it coming
const TURN: Array[float] = [3.5, 5.0]  ## how fast they turn round, standing and walking
const NECK := 0.9  ## radians: up to here only the head turns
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
var _spin := 0.0
var _way := 0.0  ## where the body is turning to
var _turn := TURN[0]
var _path: PackedFloat32Array = []
var _aside := Vector3.ZERO  ## from their place, to let somebody through
var _step := Spring.new()  ## on the way there
var _calm := 0.0  ## seconds until they step back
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
	_aside = Vector3.ZERO
	_step = Spring.new()
	global_transform = Transform3D(Basis(Vector3.UP, person.yaw), person.at)
	_appear(person.yaw)


func _appear(heading: float) -> void:
	_heading = heading
	_way = heading
	_spin = 0.0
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
	global_transform = Transform3D(Basis(Vector3.UP, heading), at)
	_appear(heading)


## Where they belong: their place in a circle or at the side.
func home() -> Vector3:
	return _errand if visiting() else _person.at


## Only people close to the camera throw a shadow and move at the full rate, and the closest few balance and look at things.
func set_distance(far: float, mindful: bool) -> void:
	_pause = 1 if far < 9.0 or mindful else 2 if far < 22.0 else 4
	avatar.rig.active = mindful
	avatar.set_process(mindful)  # and then once per picture, the rig needs that
	Wardrobe.shade(avatar.outfit(), far < 25.0)
	avatar.life.active = mindful or far < 8.0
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
		_make_room(delta)
		_step.step(_aside, 1.1, 1.0, delta)
		velocity = _step.speed
		_face(atan2(to_player.x, to_player.z) if _watching > 0.0 else _person.yaw, NECK if _watching > 0.0 else 0.2, delta)
		global_transform = Transform3D(Basis(Vector3.UP, _heading), _person.at + _step.value)
		if _gesture_in < 0.0:
			_fidget(_person.act)
	var pause := _pause if _seen.is_on_screen() else 4  # behind the camera only those who can come into a replay move at all
	if _steps % pause == 0 and (_pause == 1 or _seen.is_on_screen()):
		avatar.stand_on(global_position)
		_plan()
		avatar.rig.velocity = velocity
		avatar.set_motion(global_basis.orthonormalized().inverse() * velocity, true, false, _path)
		if avatar.rig.active:
			_look_around(to_player, delta * pause)
		else:
			avatar.advance(delta * pause)


## Turns the body that way, softly. Standing, it lets the head do the first `spare` radians.
func _face(way: float, spare: float, delta: float) -> void:
	if velocity.length() > 0.3 or absf(angle_difference(_heading, way)) > spare:
		_way = way
	_turn = TURN[int(velocity.length() > 0.1)]
	_spin += (angle_difference(_heading, _way) * _turn * _turn - 2.0 * _turn * _spin) * delta
	_heading = wrapf(_heading + _spin * delta, -PI, PI)


## Where they will be and which way they will face, so that the feet step round with the body.
func _plan() -> void:
	_path.resize(12)
	var gap := angle_difference(_way, _heading)
	var go := Basis(Vector3.UP, -_heading) * velocity
	for i in 3:
		var t: float = MotionPlayer.LIBRARY.horizon[i]
		var turn := (gap + (_spin + gap * _turn) * t) * exp(-_turn * t) - gap
		var to := go.rotated(Vector3.UP, turn * 0.5) * t
		_path[i * 2] = to.x
		_path[i * 2 + 1] = to.z
		_path[6 + i * 2] = sin(turn)
		_path[7 + i * 2] = cos(turn)


## Eyes on the ball while somebody plays near them, on the way while they walk.
func _look_around(to_player: Vector3, delta: float) -> void:
	var p := avatar.rig.pose
	var near := _player != null and to_player.length() < WATCH_RANGE and absf(angle_difference(_heading, atan2(to_player.x, to_player.z))) < 1.7
	if near and _player.play.mode != Freestyle.Mode.GROUND or near and _player.ball.linear_velocity.length() > 2.0:
		p.look_at = _player.ball.global_position
	elif near:
		p.look_at = _player.global_position + Vector3.UP * 1.5
	p.look = move_toward(p.look, 0.85 if near else 0.0, delta * 2.0)


## Steps out of the way of somebody, or a ball, that is about to run into them, and back when it is quiet again.
func _make_room(delta: float) -> void:
	_calm -= delta
	if _steps % 6 != 0 or _player == null:
		return
	var out := Vector3.ZERO
	for comes: Array in [[_player.global_position, _player.velocity], [_player.ball.global_position, _player.ball.linear_velocity]]:
		var gap: Vector3 = (comes[0] - global_position).slide(Vector3.UP)
		var moving: Vector3 = comes[1].slide(Vector3.UP)
		if gap.length_squared() > 100.0 or moving.length() < 0.5 and gap.length() > ROOM:
			continue
		var closest := gap + moving * clampf(-gap.dot(moving) / maxf(moving.length_squared(), 0.01), 0.0, NOTICE)
		if closest.length() < ROOM:
			var away := -closest if closest.length() > 0.15 else moving.cross(Vector3.UP)
			out += away.normalized() * (ROOM - closest.length() + 0.15)
	if out != Vector3.ZERO:
		_calm = 1.6
		_sweep.transform.origin = global_position + Vector3.UP
		_sweep.motion = out + out.normalized() * 0.15
		if get_world_3d().direct_space_state.cast_motion(_sweep)[0] >= 1.0:
			_aside = (_step.value + out).limit_length(ASIDE)
	elif _calm < 0.0:
		_aside = Vector3.ZERO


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
		velocity = Vector3.ZERO
		_face(atan2(to_player.x, to_player.z), 0.35, delta)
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
	_face(atan2(face.x, face.z), 0.0, delta)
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
