class_name Replay
extends Node3D
## Remembers the last seconds of everybody around the player and shows them again, at any speed and from any side.
## It keeps final poses, not inputs: the same inputs would never lead to the same ball twice.

const LENGTH := 9.0  ## seconds
const NEAR := 14.0  ## metres from the player within which others are remembered
const JUMP := 1.5  ## metres; whoever moves further between two samples was put somewhere else
const OFFER := 8.0  ## seconds the button for it is there after something worth seeing
const GOOD := 2500  ## points of a clean combo that are worth seeing
const SLOW := 0.25  ## speed around the best moments
const SPEEDS: Array[float] = [0.0, 1.0, 0.5, 0.25]  ## 0 = slower around the best moments
const VIEWS: Array[Dictionary] = [  ## yaw from the front of the body, how fast it goes round, metres, degrees
	{"title": "Director"},
	{"title": "Orbit", "yaw": 0.8, "pitch": 0.16, "far": 3.3, "fov": 52.0, "turn": 0.35},
	{"title": "Low", "yaw": 0.45, "pitch": -0.26, "far": 2.5, "fov": 62.0, "turn": 0.08},
	{"title": "Feet", "yaw": 1.2, "pitch": 0.10, "far": 1.7, "fov": 46.0, "turn": 0.10, "feet": true},
	{"title": "Stand", "yaw": -0.9, "pitch": 0.24, "far": 8.0, "fov": 21.0, "turn": 0.0, "fixed": true},
	{"title": "As played"},
]
const DIRECTOR: Array[int] = [1, 2, 4, 3]  ## views in the order in which they are cut to


## The past of one body or ball.
class Track:
	var what: Node3D
	var avatar: Avatar  ## null for a ball
	var every := 0.0  ## seconds between two samples
	var samples: Array[Array] = []  ## time, transform, ground under it, rotations of the bones, place of the hips
	var i := 0  ## sample before the moment that is looked at
	var k := 0.0  ## how far on the way to the next one
	var present := []  ## what to go back to afterwards

	func skin() -> GeometryInstance3D:
		return avatar.outfit() if avatar else what

	## Finds a moment. False when this was not there then.
	func seek(at: float) -> bool:
		if samples.is_empty() or at < samples[0][0] - 0.2 or at > samples[-1][0] + 0.4:
			return false
		i = clampi(i, 0, samples.size() - 1)
		while i > 0 and samples[i][0] > at:
			i -= 1
		while i < samples.size() - 1 and samples[i + 1][0] <= at:
			i += 1
		if i == samples.size() - 1:
			k = 0.0
			return true
		var gap: float = samples[i + 1][0] - samples[i][0]
		k = clampf((at - samples[i][0]) / gap, 0.0, 1.0)
		if (samples[i][1].origin as Vector3).distance_to(samples[i + 1][1].origin) > JUMP:
			k = 0.0
		return gap < 0.6

	func place() -> Transform3D:
		return (samples[i][1] as Transform3D).interpolate_with(samples[mini(i + 1, samples.size() - 1)][1], k)


var running := false
var held := false:  ## nothing is added: the end of a challenge stays while its result is read
	set(value):
		if held and not value:
			_cuts.append(_clock)
		held = value
var playing := true
var time := 0.0  ## seconds since the start of the recording
var speed := 0  ## index of SPEEDS
var view := 0:  ## index of VIEWS
	set(value):
		view = value
		_shot = Vector2.INF
var post := Vector3.INF  ## where a camera stands that follows the ball, instead of a view
var offer := 0.0  ## seconds the player is still told that there is something to see
var marks: Array[float] = []  ## the best moments, in the same time as `time`

var _clock := 0.0
var _tick := 1.0 / 60.0
var _first := 0.0
var _tracks: Array[Track] = []
var _me: Track
var _balls: Track
var _moments: Array[Vector2] = []  ## when, how good
var _sounds: Array[Array] = []  ## when, which, how loud
var _cuts: Array[float] = []  ## when the player was put somewhere else
var _eyes: Array[Array] = []  ## the camera as it was: when, transform, field of view
var _hidden: Array[Node3D] = []
var _camera_before: Camera3D
var _shot := Vector2.INF  ## view and stretch the camera is set up for
var _focus := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _hold := 0.0
var _query := PhysicsShapeQueryParameters3D.new()

@onready var world: World = get_parent()
@onready var _camera: Camera3D = $Camera
@onready var _player: Freestyler = world.get_node("Player")
@onready var _ball: Football = world.get_node("Football")


func _ready() -> void:
	_query.shape = SphereShape3D.new()
	_query.shape.radius = 0.2
	_query.collision_mask = 1
	_me = _watch(_player.avatar, 1.0 / 65.0)
	_balls = _watch(_ball.get_node("Mesh"), 1.0 / 65.0)
	_watch(world.get_node("Rival/Body/Avatar"), 1.0 / 32.0)
	_watch(world.get_node("Rival/Ball/Mesh"), 1.0 / 65.0)
	_watch(world.get_node("Partner/Body/Avatar"), 1.0 / 32.0)
	for b: Bystander in (world.get_node("Crowd") as Crowd).bodies():
		_watch(b.avatar, 1.0 / 32.0)
	_player.avatar.rig.modification_processed.connect(_take_picture)
	_player.recovered.connect(func() -> void: _cuts.append(_clock))
	(_ball.get_node("Feedback") as BallFeedback).sounded.connect(func(sound: StringName, volume: float) -> void: _sounds.append([_clock, sound, volume]))
	Events.trick_done.connect(func(t: Trick, quality: int) -> void:
		if quality > 0:
			_moments.append(Vector2(_clock - 0.2, t.difficulty * (1 + quality))))
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if clean and points >= GOOD:
			offer = OFFER)
	world.get_node("Runner").moment.connect(func(mine: bool) -> void:
		_moments.append(Vector2(_clock - 0.1, 100))
		offer = OFFER if mine else 0.0)
	world.mode_changed.connect(_forget)  # also after travelling


func _forget() -> void:
	for t in _tracks:
		t.samples.clear()
	for list: Array in [_moments, _sounds, _cuts, _eyes]:
		list.clear()
	offer = 0.0


# --- recording ----------------------------------------------------------------------------------------
func _watch(what: Node3D, every: float) -> Track:
	var t := Track.new()
	t.what = what
	t.avatar = what as Avatar
	t.every = every
	_tracks.append(t)
	if t.avatar and what != _player.avatar:  # their own pose is final at another time than the player's
		(t.avatar.rig.modification_processed if t.avatar.rig.active else t.avatar.posed).connect(_sample.bind(t))
	return t


func _recording() -> bool:
	return not (running or held or get_tree().paused) and world.mode == World.Mode.PLAY


func _physics_process(delta: float) -> void:
	if _recording():
		_clock += delta
		_tick = delta
		offer = maxf(offer - delta, 0.0)


## The moment that is on the screen: bodies are drawn between the last two physics steps.
func _shown() -> float:
	return _clock - (1.0 - Engine.get_physics_interpolation_fraction()) * _tick


## Once per frame, when the pose of the player is final.
func _take_picture() -> void:
	if not _recording():
		return
	for t in _tracks:
		if t == _me or t.avatar == null:
			_sample(t)
	_eyes.append([_shown(), world.camera.global_transform, world.camera.fov])
	var old := _clock - LENGTH
	for list: Array in [_eyes, _sounds]:
		while not list.is_empty() and list[0][0] < old:
			list.pop_front()
	while not _moments.is_empty() and _moments[0].x < old:
		_moments.pop_front()
	while not _cuts.is_empty() and _cuts[0] < old:
		_cuts.pop_front()


func _sample(t: Track) -> void:
	if not _recording():
		return
	var now := _clock if t.avatar and not t.avatar.rig.active else _shown()
	while not t.samples.is_empty() and t.samples[0][0] < _clock - LENGTH:
		t.samples.pop_front()
	if not t.samples.is_empty() and now < t.samples[-1][0] + t.every * Engine.time_scale:  # slow motion is what will be looked at
		return
	var body: Node3D = t.what.get_parent()  # whoever is only out of the camera's way counts
	if body.is_visible_in_tree() and body.global_position.distance_squared_to(_player.global_position) < NEAR * NEAR or t == _balls:
		t.samples.append(_read(t, now))


func _read(t: Track, now: float) -> Array:
	var s := [now, t.what.get_global_transform_interpolated(), t.skin().get_instance_shader_parameter(&"ground")]
	if t.avatar:
		var bones := t.avatar.rig.get_skeleton()
		var turns: Array[Quaternion] = []
		turns.resize(bones.get_bone_count())
		for i in turns.size():
			turns[i] = bones.get_bone_pose_rotation(i)
		s.append(turns)
		s.append(bones.get_bone_pose_position(0))
	return s


# --- playing back ---------------------------------------------------------------------------------------
func length() -> float:
	return _me.samples[-1][0] - _me.samples[0][0] if _me.samples.size() > 1 else 0.0


## The time of the recorder at which the recording starts.
func start() -> float:
	return _me.samples[0][0]


## When the player last did something as good as a goal, -1 if that is too long ago.
func highlight() -> float:
	var great := _moments.filter(func(m: Vector2) -> bool: return m.y >= 100.0)
	return great[-1].x if great else -1.0


func ready_to_show() -> bool:
	return length() > 2.0


## Everything around stands still meanwhile: the tree has to be paused.
func begin() -> void:
	running = true
	playing = true
	time = 0.0
	offer = 0.0
	_hold = 0.0
	_shot = Vector2.INF
	_first = _me.samples[0][0]
	_pick_marks()
	_camera_before = get_viewport().get_camera_3d()
	_camera.current = true
	for t in _tracks:
		t.samples = t.samples.filter(func(s: Array) -> bool: return s[0] >= _first - 0.1)
		t.i = 0
		if t.samples.is_empty():
			continue
		var body: Node3D = t.what.get_parent()
		t.present = [_read(t, 0.0), t.what.transform, t.what.visible, body.visible, t.avatar.rig.active if t.avatar else false]
		t.what.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		body.show()
		if t.avatar:
			t.avatar.rig.active = false  # the poses are final already
	for n: Node3D in get_tree().get_nodes_in_group(&"not_in_replay"):
		if n.visible:
			n.hide()
			_hidden.append(n)


func end() -> void:
	if not running:
		return
	running = false
	post = Vector3.INF
	for t in _tracks:
		if t.present.is_empty():
			continue
		_write(t, t.present[0], t.present[0], 0.0)
		t.what.transform = t.present[1]
		t.what.visible = t.present[2]
		(t.what.get_parent() as Node3D).visible = t.present[3]
		if t.avatar:
			t.avatar.rig.active = t.present[4]
		t.what.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		t.what.reset_physics_interpolation()
		t.present = []
	for n in _hidden:
		n.show()
	_hidden.clear()
	_camera_before.current = true


## The three best moments that are not too close together.
func _pick_marks() -> void:
	var best := _moments.duplicate()
	best.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y or a.y == b.y and a.x > b.x)
	marks.clear()
	for m: Vector2 in best:
		var at := m.x - _first
		if marks.size() < 3 and at > 0.0 and marks.all(func(other: float) -> bool: return absf(other - at) > 1.7):
			marks.append(at)
	marks.sort()


func pace() -> float:
	if SPEEDS[speed] > 0.0:
		return SPEEDS[speed]
	var gap := INF
	for m in marks:
		gap = minf(gap, absf(m - time))
	return lerpf(SLOW, 1.0, smoothstep(0.30, 0.75, gap))


func _process(delta: float) -> void:
	if not running:
		return
	var from := time
	if playing:
		time = minf(time + delta * pace(), length())
		for s in _sounds:
			if s[0] - _first > from and s[0] - _first <= time:
				Sound.play(s[1], s[2], lerpf(0.5, 1.0, pace()), 0.0)
		_hold = _hold + delta if time >= length() else 0.0
		if _hold > 0.8:
			time = 0.0
	_aim(delta)
	for t in _tracks:
		if t.present.is_empty():
			continue
		var there := t.seek(_first + time)
		t.what.visible = there and not (t.what.get_parent() is Bystander and Crowd.blocks(_camera.global_position, _focus, t.place().origin))
		if there:
			_write(t, t.samples[t.i], t.samples[mini(t.i + 1, t.samples.size() - 1)], t.k)


func _write(t: Track, a: Array, b: Array, k: float) -> void:
	t.what.global_transform = (a[1] as Transform3D).interpolate_with(b[1], k)
	if a[2] != null:
		t.skin().set_instance_shader_parameter(&"ground", a[2])
	if t.avatar:
		var bones := t.avatar.rig.get_skeleton()
		var from: Array[Quaternion] = a[3]
		var to: Array[Quaternion] = b[3]
		for i in from.size():
			bones.set_bone_pose_rotation(i, from[i].slerp(to[i], k))
		bones.set_bone_pose_position(0, (a[4] as Vector3).lerp(b[4], k))


# --- camera -----------------------------------------------------------------------------------------------
func turn(by: Vector2) -> void:
	_yaw = wrapf(_yaw - by.x, -PI, PI)
	_pitch = clampf(_pitch + by.y, -0.5, 1.2)


## Start and end of the stretch around a moment in which the player was not put somewhere else.
func _stretch(at: float) -> Vector2:
	var out := Vector2(_first, _first + length())
	for c in _cuts:
		if c <= at:
			out.x = maxf(out.x, c + 0.05)
		else:
			out.y = minf(out.y, c - 0.05)
	return Vector2(out.x, maxf(out.x, out.y))


## What the picture is about: the body and, less so, the ball. Averaged over a moment before and after, not across a cut.
func _middle(at: float, feet := false) -> Vector3:
	var stretch := _stretch(at)
	var both := world.runner.objective is Duel  # there the ball matters more than the player
	var sum := Vector3.ZERO
	for i in 5:
		var then := clampf(at + (i - 2) * 0.16, stretch.x, stretch.y)
		_me.seek(then)
		_balls.seek(then)
		var body := _me.place().origin
		var ball := (_balls.place().origin - body).limit_length(7.0 if both else 3.0)
		sum += body + (Vector3.UP * 0.35).lerp(ball, 0.5) if feet else body + (Vector3.UP * 0.95).lerp(ball, 0.6 if both else 0.35)
	return sum / 5.0


func _aim(delta: float) -> void:
	var now := _first + time
	if post != Vector3.INF:
		_balls.seek(now)
		_focus = _middle(now).lerp(_balls.place().origin, 0.5)
		_camera.global_position = post
		_camera.look_at(_focus)
		_camera.fov = 48.0
		return
	var wanted := view
	if view == 0:
		wanted = DIRECTOR[marks.filter(func(m: float) -> bool: return m - 0.9 <= time).size() % DIRECTOR.size()]
	var v := VIEWS[wanted]
	_focus = _middle(now, v.has("feet"))
	if not v.has("yaw"):
		_as_played(now)
		return
	var stretch := _stretch(now)
	var stand := _middle((stretch.x + stretch.y) / 2.0) if v.has("fixed") else _focus
	if _shot != Vector2(wanted, stretch.x):
		_shot = Vector2(wanted, stretch.x)
		_me.seek(now)
		var face := _me.place().basis.z
		_pitch = maxf(v.pitch, 0.5) if v.pitch > 0.0 and world.runner.objective is Duel else v.pitch  # over the boards of a court
		_yaw = _open_side(stand, atan2(face.x, face.z) + v.yaw, v.far)
	_yaw += v.turn * delta
	var out := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch)
	_camera.global_transform = Transform3D(out, stand + out.z * maxf(_free(stand, out.z * v.far) - 0.05, 0.5))
	_camera.fov = v.fov
	if v.has("fixed") and _camera.global_position.distance_to(_focus) > 0.5:
		_camera.look_at(_focus)


## Metres the camera can go that way before something is in between.
func _free(from: Vector3, way: Vector3) -> float:
	_query.transform.origin = from
	_query.motion = way
	return get_world_3d().direct_space_state.cast_motion(_query)[0] * way.length()


## The direction nearest to the wanted one in which the camera has room.
func _open_side(from: Vector3, yaw: float, far: float) -> float:
	var best := yaw
	var most := 0.0
	for n: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.5, -2.5]:
		var room := _free(from, Basis(Vector3.UP, yaw + n) * Basis(Vector3.RIGHT, -_pitch) * Vector3(0, 0, far))
		if room > most + far * 0.15:
			most = room
			best = yaw + n
	return best


func _as_played(now: float) -> void:
	var i := _eyes.size() - 1
	while i > 0 and _eyes[i][0] > now:
		i -= 1
	var a := _eyes[i]
	var b := _eyes[mini(i + 1, _eyes.size() - 1)]
	var k := clampf((now - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0)
	if (a[1].origin as Vector3).distance_to(b[1].origin) > JUMP:
		k = 0.0
	_camera.global_transform = (a[1] as Transform3D).interpolate_with(b[1], k)
	_camera.fov = lerpf(a[2], b[2], k)
