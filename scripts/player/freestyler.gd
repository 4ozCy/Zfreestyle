class_name Freestyler
extends CharacterBody3D
## A freestyler's body: walking, jogging, sprinting, turning, jumping and recovery.
## Players, demonstration figures and bots share it; whoever controls it sets `wish` and talks to `play`.

signal landed(strength: float)
signal stepped(surface: Surface, speed: float)
signal recovered

const STEP := 0.3  ## highest curb the body walks up without jumping

@export var ball: Football
@export_group("Speed")
@export var walk_speed := 1.5
@export var jog_speed := 3.3
@export var sprint_speed := 5.4
@export_group("Handling")
@export var strength := 11.0  ## metres per second², the most the legs give to a change of speed or direction
@export var quickness := 8.5  ## how soon small changes are done, per second
@export var air_control := 4.0
@export var turn_rate := 10.0
@export var jump_velocity := 4.2

var wish := Vector3.ZERO  ## desired direction in the world, length 0..1
var sprinting := false
var close_control := false  ## walk and strafe without turning away
var guarding := false  ## stay in front of whoever has the ball, on wide legs
var side_on := 0.0  ## radians turned away from the ball meanwhile, so that it does not go through them as easily
var ball_leaves := 0.55  ## metres a ball that was played away goes before it can bounce off the body again
var aim := Vector3.ZERO  ## where strikes go, usually the camera direction
var heading := 0.0
var floor_y := 0.0
var surface: Surface
var safe_spot := Transform3D.IDENTITY

var _jump_buffer := 0.0
var _coyote := 0.0
var _spin := 0.0  ## turning speed, radians per second
var _push := Vector3.ZERO  ## acceleration: it builds up and dies down, weight cannot jump
var _goal := Vector3.ZERO  ## the speed the legs work towards, and how soon they get there
var _rate := 1.0
var _path := PackedFloat32Array()  ## the next steps in body space, for the animation
var _was_on_floor := true
var _safe_timer := 0.0
var _lift := 0.0  ## how far the figure still trails behind a step up
var _g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _ray := PhysicsRayQueryParameters3D.new()

@onready var avatar: Avatar = $Avatar
@onready var play: Freestyle = $Freestyle


func _ready() -> void:
	heading = global_basis.get_euler().y
	safe_spot = global_transform
	surface = Surface.of(null)
	_ray.collision_mask = 1 | 32
	avatar.footstep.connect(func(_foot: int) -> void: stepped.emit(surface, velocity.length()))


func jump() -> void:
	_jump_buffer = 0.12


func target_speed() -> float:
	if close_control:
		return walk_speed
	if sprinting:
		return sprint_speed * (0.9 if play.mode == Freestyle.Mode.GROUND else 1.0)
	return jog_speed


func _physics_process(delta: float) -> void:
	if ball:
		play.step(delta)
		_block_ball()
	var on_floor := is_on_floor()
	var flat := velocity.slide(Vector3.UP)
	var playing := play.root_motion != Vector3.INF
	if playing:
		_spin = 0.0
		_push = Vector3.ZERO
		_path.clear()
		flat = flat.move_toward(play.root_motion, play.root_accel * delta)
	elif avatar.motion.clip in MotionPlayer.TRAVELS:
		var go := avatar.motion.travel()
		_spin = 0.0
		_push = Vector3.ZERO
		_path.clear()
		heading = wrapf(heading + go.z * delta, -PI, PI)
		flat = Basis(Vector3.UP, heading) * Vector3(go.x, 0, go.y)
		if wish.length() > 0.3 and avatar.motion.contact != [false, false]:
			avatar.stop_gesture()
	else:
		_goal = wish * target_speed() if play.exit == Vector3.ZERO else play.exit
		_rate = minf(quickness, strength * exp(1.0) / maxf(flat.distance_to(_goal), 0.01))
		if on_floor:
			var j := _push + (flat - _goal) * _rate
			flat = _goal + (flat - _goal + j * delta) * exp(-_rate * delta)
			_push = (_push - j * _rate * delta) * exp(-_rate * delta)
		else:
			flat = flat.move_toward(_goal, air_control * delta)
			_push = Vector3.ZERO
		var face := _goal
		if close_control:
			face = aim if ball == null or play.ball_distance() > 2.0 else ball.global_position - global_position
		elif guarding:  # the faster it gets, the more it turns into running
			var to := ball.global_position - global_position
			var run := smoothstep(1.4, 3.2, flat.length()) * 0.8
			face = Basis(Vector3.UP, lerp_angle(atan2(to.x, to.z) + side_on, atan2(flat.x, flat.z), run)).z
		var way := atan2(face.x, face.z) if face.length() > 0.1 else heading + _spin * 0.05
		_spin += (angle_difference(heading, way) * turn_rate * turn_rate - 2.0 * turn_rate * _spin) * delta  # critically damped: the turn starts and ends softly
		heading = wrapf(heading + _spin * delta, -PI, PI)
		velocity = flat + Vector3.UP * velocity.y
		_plan(way)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if is_on_wall():
		_push = _push.slide(get_wall_normal())

	_coyote = 0.1 if on_floor else _coyote - delta
	_jump_buffer -= delta
	if _jump_buffer > 0.0 and _coyote > 0.0 and not playing:
		velocity.y = jump_velocity
		_coyote = 0.0
		_jump_buffer = 0.0
	elif not on_floor:
		velocity.y -= _g * delta
	var fall := -velocity.y
	global_basis = Basis(Vector3.UP, heading)
	if on_floor:
		_step_up(delta)
	move_and_slide()

	on_floor = is_on_floor()
	if on_floor:
		floor_y = global_position.y
		avatar.stand_on(global_position, get_floor_normal())
		_read_floor()
		if not _was_on_floor:
			landed.emit(clampf(fall / 8.0, 0.0, 1.0))
		_keep_safe_spot(delta)
	_was_on_floor = on_floor
	if global_position.y < -8.0:
		recover()
	_lift = move_toward(_lift, 0.0, delta * 1.8)
	avatar.position.y = _lift
	avatar.set_motion(global_basis.inverse() * velocity, on_floor or playing or play.mode == Freestyle.Mode.AIR, guarding and flat.length() < 2.6, _path)
	avatar.rig.velocity = velocity
	_probe_feet()


## How far the body gets in t seconds if nothing changes.
func ahead(t: float) -> Vector3:
	var off := velocity.slide(Vector3.UP) - _goal
	var j := _push + off * _rate
	return _goal * t + (off + j / _rate - (off + j * t + j / _rate) * exp(-_rate * t)) / _rate


## Where the body will be and which way it will face: the captured movement is picked by it.
func _plan(way: float) -> void:
	_path.resize(12)
	var back := Basis(Vector3.UP, -heading)
	var gap := angle_difference(way, heading)
	for i in 3:
		var t: float = MotionPlayer.LIBRARY.horizon[i]
		var to := back * ahead(t)
		var turn := way - heading + (gap + (_spin + gap * turn_rate) * t) * exp(-turn_rate * t)
		_path[i * 2] = to.x
		_path[i * 2 + 1] = to.z
		_path[6 + i * 2] = sin(turn)
		_path[7 + i * 2] = cos(turn)


## Lifts the body over curbs and single steps the capsule would bump into.
func _step_up(delta: float) -> void:
	var ahead := velocity.slide(Vector3.UP) * delta
	if ahead.length() < 0.005 or not test_move(global_transform, ahead):
		return
	ahead += ahead.normalized() * 0.08
	var above := global_transform.translated(Vector3.UP * STEP)
	if test_move(global_transform, Vector3.UP * STEP) or test_move(above, ahead):
		return
	var hit := KinematicCollision3D.new()
	if test_move(above.translated(ahead), Vector3.DOWN * STEP, hit) and hit.get_normal().y > 0.7:
		var rise := STEP - hit.get_travel().length()
		if rise > 0.03:
			global_position.y += rise + 0.01
			_lift -= rise


## A loose ball bounces off the body; one that is being played passes freely between the limbs.
func _block_ball() -> void:
	var loose := play.mode == Freestyle.Mode.FREE
	var bit := 4 if get_collision_layer_value(4) else 2  # people of the crowd have a layer of their own
	if play.foe:  # the duel looks after legs in the way
		ball.set_collision_mask_value(bit, false)
		return
	if loose and not ball.get_collision_mask_value(bit) and play.ball_distance() < ball_leaves and ball.global_position.y < global_position.y + 1.9:
		return  # still leaving the body
	ball.set_collision_mask_value(bit, loose)


func _read_floor() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.7:
			surface = Surface.of(c.get_collider())


func _keep_safe_spot(delta: float) -> void:
	_safe_timer += delta
	if _safe_timer > 1.0 and get_floor_normal().y > 0.95:
		_safe_timer = 0.0
		safe_spot = global_transform


## Floor height under each foot, so the legs reach steps and slopes.
func _probe_feet() -> void:
	var space := get_world_3d().direct_space_state
	for i in 2:
		var f := avatar.rig.foot_world[i]
		_ray.from = Vector3(f.x, global_position.y + 0.45, f.z)
		_ray.to = _ray.from + Vector3.DOWN * 0.8
		var hit := space.intersect_ray(_ray) if is_on_floor() and f != Vector3.ZERO else {}
		var h: float = hit.position.y - global_position.y if hit and hit.normal.y > 0.6 else 0.0
		avatar.rig.ground[i] = lerpf(avatar.rig.ground[i], clampf(h, -0.3, 0.3), 0.35)


## Puts the body (and the ball) somewhere safe: the start of a challenge, unstuck.
func recover(to := safe_spot) -> void:
	play.cancel()
	global_transform = to.orthonormalized()
	heading = to.basis.get_euler().y
	_spin = 0.0
	_push = Vector3.ZERO
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	if ball:
		recall_ball()
	recovered.emit()


## Lays the ball in front of the feet.
func recall_ball() -> void:
	play.cancel()
	ball.place(global_position + global_basis.z * 0.55 + Vector3.UP * (Football.RADIUS + 0.01))
