class_name FollowCamera
extends Camera3D
## Third-person camera: orbit, collision, gentle recentring, ball framing while juggling and short cinematic shots.

@export var body: Freestyler

const PITCH_MIN := -0.35
const PITCH_MAX := 1.15
const FAR := 7.5
const RADIUS := 0.22
const REST_PITCH := 0.30  ## high enough to see the ball past the legs
const FRONT := 2.15  ## radians round from the back while juggling: the face, the chest and the ball in front of it
const BESIDE := 1.15  ## the same with a partner to show as well
const LENS := 50.0  ## degrees, long enough that people do not bend at the edges
const ASIDE := 0.55  ## radians between the line to somebody else and the body standing around there
const STAR_FAR := 4.4  ## metres to whoever celebrates
const STAR_AIM := Vector3(0, 1.2, 0)
const WATCH := 1.5
const SHOULDER := 0.34  ## metres the body stands left of the centre while walking

## Somebody else to look at for a while.
var guest: Freestyler:
	set(value):
		if value == guest:
			return
		guest = value
		_side = 0.0
		_framing = 0.0
		yaw = guest.heading + ASIDE if guest else body.heading + PI  # from the front, or over the player's shoulder
var along := INF  ## direction of the court in a duel: the view keeps coming back to it, from further away
var yaw := 0.0
var pitch := REST_PITCH
var distance := 4.2
var trauma := 0.0

var _focus := Vector3.ZERO
var _clear := 4.2  ## distance after collision
var _framing := 0.0  ## 0 = walking, 1 = juggling
var _feet := 0.0  ## 1 = a trick on the ground: closer and from higher up, to see what the feet do
var _watch := 0.0  ## seconds the view still turns after a shot
var _watch_yaw := 0.0
var _sky := 0.0  ## 1 = the ball is far up: from further away, to have both in the picture
var _side := 0.0  ## +1 or -1 once a side view has been chosen for this juggle
var _idle := 0.0
var _recenter := 0.0
var _shot := {}
var _arriving := 0.0  ## 1 = far up in the hall, 0 = behind the player
var _shot_time := 0.0
var _star_aside := 0.0
var _star: Freestyler  ## who the television shows right now
var _star_yaw := 0.0
var _star_left := 0.0
var _star_time := 0.0
var _star_far := STAR_FAR
var _noise := FastNoiseLite.new()
var _clock := 0.0
var _sphere := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	top_level = true
	_noise.frequency = 0.9
	_sphere.radius = RADIUS
	_query.shape = _sphere
	_query.collision_mask = 1
	distance = Settings.values.camera_distance
	Settings.changed.connect(func(key: String) -> void:
		if key == "camera_distance":
			distance = Settings.values.camera_distance)
	body.recovered.connect(snap)
	snap.call_deferred()


func turn(delta: Vector2) -> void:
	yaw = wrapf(yaw - delta.x, -PI, PI)
	pitch = clampf(pitch + delta.y * (-1.0 if Settings.values.invert_y else 1.0), PITCH_MIN, PITCH_MAX)
	_idle = 0.0
	_recenter = 0.0
	if _framing > 0.0:  # whoever turns the camera keeps it until the ball is down again
		_side = 0.0


func recenter() -> void:
	_recenter = 0.6


func add_trauma(amount: float) -> void:
	trauma = minf(trauma + amount * float(Settings.values.camera_motion), 0.6)


func snap() -> void:
	_star = null
	yaw = body.heading + PI
	_focus = body.global_position + Vector3.UP * 1.35
	_clear = distance


## Comes down from the roof to the player.
func arrive() -> void:
	_arriving = 1.0
	global_position = _focus + basis.z * FAR


## After a shot the view goes round to where the ball flies.
func watch(way: Vector3) -> void:
	_watch = WATCH
	_watch_yaw = atan2(-way.x, -way.z)


## Slow orbit around the player for a few seconds, e.g. after a completed challenge.
func cinematic(seconds: float) -> void:
	_star = null
	_shot = {"yaw": yaw, "for": seconds}
	_shot_time = 0.0


## Cuts to somebody's front, as television does after a goal, until snap or for some seconds; `aside` metres left of the middle.
func star(who: Freestyler, seconds: float, aside := 0.0) -> void:
	var people := PhysicsShapeQueryParameters3D.new()
	people.shape = SphereShape3D.new()
	people.shape.radius = 1.6
	people.collision_mask = 8
	people.exclude = [who.get_rid()]
	var most := -INF
	for far: float in [STAR_FAR, STAR_FAR - 1.4]:
		for off: float in [0.45, -0.45, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
			var way := Basis(Vector3.UP, who.heading + off)
			var room := minf(_reach(who, who.heading + off), far)
			people.transform.origin = who.global_position + Vector3.UP + way.z * room + way.x * aside
			var worth := room if get_world_3d().direct_space_state.intersect_shape(people, 1).is_empty() else room - FAR
			if worth > most + 0.1:
				most = worth
				_star_far = room
				_star_yaw = who.heading + off
	_clear = _star_far
	_star_time = 0.0
	_star = who
	_star_left = seconds
	_star_aside = aside
	_focus = who.global_position + STAR_AIM


## Back to the player, if somebody is being shown.
func cut_back() -> void:
	if _star:
		snap()


func _follow_star(delta: float) -> void:
	_star_left -= delta
	if _star_left < 0.0 or not is_instance_valid(_star):
		snap()
		return
	_focus = _focus.lerp(_star.get_global_transform_interpolated().origin + STAR_AIM, 1.0 - exp(-5.0 * delta))
	_star_time += delta
	basis = Basis(Vector3.UP, _star_yaw + 0.15 * sin(_star_time * 0.67)) * Basis(Vector3.RIGHT, -0.02)
	global_position = _focus + basis.z * minf(_star_far - 0.5 + 0.18 * minf(_star_left, 3.0), _clear)
	fov = 40.0
	h_offset = _star_aside
	v_offset = 0.0


func _physics_process(_delta: float) -> void:
	var out := basis.z
	_query.transform = Transform3D(Basis.IDENTITY, _focus)
	_query.motion = out * FAR
	var hit := get_world_3d().direct_space_state.cast_motion(_query)
	_clear = maxf(hit[0] * FAR - 0.05, 0.6)


## Metres free for a camera that looks at the body from there.
func _reach(who: Freestyler, from: float) -> float:
	_query.transform = Transform3D(Basis.IDENTITY, who.global_position + Vector3.UP * 0.8)
	_query.motion = Basis(Vector3.UP, from).z * FAR
	return get_world_3d().direct_space_state.cast_motion(_query)[0] * FAR


func _process(delta: float) -> void:
	_clock += delta
	_idle += delta
	if _star:
		_follow_star(delta)
		return
	var who := guest if guest else body
	var play := who.play
	var speed := who.velocity.slide(Vector3.UP).length()
	var here := who.get_global_transform_interpolated().origin
	var juggling: bool = who.ball != null and (play.mode in [Freestyle.Mode.AIR, Freestyle.Mode.STALL] or play.mate != null and speed < 1.0) and Settings.values.ball_camera
	_framing = move_toward(_framing, 1.0 if juggling else 0.0, delta * 1.6)
	var k := smoothstep(0.0, 1.0, _framing)
	var skill: bool = not juggling and along == INF and play.cur != null and play.cur.ball == Trick.Ball.GROUND and not play.cur.is_kick() and Settings.values.ball_camera
	_feet = move_toward(_feet, 1.0 if skill else 0.0, delta * (3.5 if skill else 0.9))
	var low := smoothstep(0.0, 1.0, _feet) * (1.0 - k)

	var target := here + Vector3.UP * 1.35
	var high := 0.0
	if who.ball:
		var ball := who.ball.get_global_transform_interpolated().origin
		var up := clampf(ball.y - here.y, 0.4, 2.6)
		high = clampf((ball.y - here.y - 1.6) / 1.8, 0.0, 1.0) * k if juggling else 0.0
		var middle := here.lerp(Vector3(ball.x, here.y, ball.z), 0.35)
		if play.mate:  # both in the picture
			middle = here.lerp(play.mate.body.get_global_transform_interpolated().origin, 0.45)
		target = target.lerp(middle + Vector3.UP * (0.85 + up * 0.18), k)
		if along != INF:
			target = target.lerp(Vector3(ball.x, target.y, ball.z), 0.3)
	_sky = lerpf(_sky, high, 1.0 - exp((-7.0 if high > _sky else -2.5) * delta))
	target.y += 0.55 * _sky
	# vertical motion is filtered harder so steps and hops do not bob the view
	var ease := 1.0 - exp(-14.0 * delta)
	_focus.x = lerpf(_focus.x, target.x, ease)
	_focus.z = lerpf(_focus.z, target.z, ease)
	_focus.y = lerpf(_focus.y, target.y, 1.0 - exp((-5.0 if who.is_on_floor() else -9.0) * delta))

	var behind := angle_difference(yaw, who.heading + PI)
	if juggling and _side == 0.0 and _idle > 0.8 and who.wish == Vector3.ZERO:
		_side = 1.0 if behind < 0.0 else -1.0
		if play.mate and _reach(who, who.heading + PI - _side * BESIDE) > _reach(who, who.heading + PI + _side * BESIDE) + 0.5:
			_side = -_side
	elif not juggling or who.wish != Vector3.ZERO:  # whoever runs with it needs up to stay up
		_side = 0.0
	var round := BESIDE if play.mate else FRONT
	if _side != 0.0 and absf(behind) < round:
		yaw += _side * (round + 0.05 - absf(behind)) * (1.0 - exp(-2.2 * delta))
	_watch -= delta
	if _watch > 0.0 and _watch < WATCH - 0.2 and _idle > 0.3 and along == INF:  # the kick itself is still seen from the side
		yaw = lerp_angle(yaw, _watch_yaw, 1.0 - exp(-4.5 * delta))
	if guest:  # whoever is waiting does not stand in the picture
		var line := body.global_position - guest.global_position
		var off := angle_difference(atan2(line.x, line.z), yaw)
		if absf(off) < ASIDE and line.length() < distance + 1.5:
			yaw += (ASIDE - absf(off)) * (1.0 if off >= 0.0 else -1.0) * (1.0 - exp(-4.0 * delta))
	if along != INF:
		if _idle > 0.8:
			yaw = lerp_angle(yaw, along, 1.0 - exp(-3.0 * delta))
			pitch = lerpf(pitch, 0.40, 1.0 - exp(-3.0 * delta))
	elif _recenter > 0.0:
		_recenter -= delta
		yaw = lerp_angle(yaw, who.heading + PI, 1.0 - exp(-9.0 * delta))
		pitch = lerpf(pitch, REST_PITCH, 1.0 - exp(-9.0 * delta))
	elif Settings.values.recenter and _idle > 1.6 and speed > 2.0 and not juggling:
		if absf(behind) < 2.4:  # running toward the camera should not spin it around
			yaw += behind * delta * 0.7
	var p := lerpf(pitch, 0.14, k) if _side != 0.0 else pitch + 0.14 * low
	var want := maxf(distance, 6.2) if along != INF else lerpf(distance, clampf(distance, 2.8, 3.4) if play.mate == null else maxf(distance, 5.2), k)
	want = lerpf(want, minf(want, 3.3), low) + 1.7 * _sky
	var view_yaw := yaw
	if not _shot.is_empty():
		_shot_time += delta
		var s: float = _shot_time / _shot["for"]
		var arc := smoothstep(0.0, 0.25, s) * smoothstep(1.0, 0.8, s)
		view_yaw += arc * lerpf(0.9, 2.3, s)  # round to the face
		p = lerpf(p, 0.06, arc)
		want = lerpf(want, 2.9, arc)
		if s >= 1.0 or Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3 and s > 0.35:
			_shot = {}
	if _arriving > 0.0:
		_arriving = maxf(_arriving - delta / 1.3, 0.0)
		var far := smoothstep(0.0, 1.0, _arriving)
		view_yaw += far * 0.7
		p = lerpf(p, 0.75, far)
		want = lerpf(want, FAR, far)
	basis = Basis(Vector3.UP, view_yaw) * Basis(Vector3.RIGHT, -p)
	var d := minf(want, _clear)
	var current := (global_position - _focus).dot(basis.z)
	# pull in at once when something is in the way, ease back out
	d = d if d < current else lerpf(current, d, 1.0 - exp(-6.0 * delta))
	global_position = _focus + basis.z * clampf(d, 0.6, FAR)
	fov = lerpf(fov, LENS + clampf(speed - 4.0, 0.0, 2.0) * 2.5 * float(Settings.values.camera_motion) - 7.0 * minf(play.charge, 0.8) - 7.0 * low, 1.0 - exp(-4.0 * delta))
	trauma = maxf(trauma - delta * 1.8, 0.0)
	var shake := trauma * trauma * 0.25
	h_offset = SHOULDER * (1.0 - k) * clampf(d / 3.0, 0.0, 1.0) + _noise.get_noise_2d(_clock * 40.0, 0.0) * shake
	v_offset = _noise.get_noise_2d(0.0, _clock * 40.0) * shake
