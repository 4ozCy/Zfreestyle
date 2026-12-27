class_name Football
extends RigidBody3D
## The ball. Jolt handles collisions; this adds air drag, Magnus lift, spin decay and rolling resistance,
## answers "where will it be" questions with the same integrator, and carries out foot contacts.

signal bounced(speed: float, surface: Surface)
signal kicked(strength: float, part: StringName)
signal lost  ## fell out of the world or into the sea

const RADIUS := 0.11

@export_group("Flight")
@export_range(0.0, 1.0) var drag_coefficient := 0.25
@export_range(0.0, 0.02) var magnus := 0.0058  ## lift per rad/s of spin and m/s of speed
@export_range(0.0, 3.0) var spin_decay := 0.5
@export_group("Ground")
@export_range(0.0, 3.0) var roll_drag_scale := 1.0
@export_range(0.0, 1.0) var settle_speed := 0.12
@export_group("Touch")
@export_range(0.5, 1.5) var touch_strength := 1.0  ## scales every ground push
@export_range(0.5, 1.5) var launch_strength := 1.0  ## scales the height of every aerial launch

var floor_y := 0.0  ## height of the ground under the ball
var on_ground := false
var air_time := 0.0
var surface: Surface
var contact_points: PackedVector3Array = []

var _guide_pos := Vector3.INF
var _guide_vel := Vector3.ZERO
var _guide_grip := 0.0
var _since_bounce := 1.0
var _last_bounce := 0.0
var _g := 9.81
var _fall := {}  ## answers of fall() for the current position and velocity
var _fall_key: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _ray := PhysicsRayQueryParameters3D.new()

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	_g = ProjectSettings.get_setting("physics/3d/default_gravity")
	_ray.collision_mask = 1 | 32
	surface = Surface.of(null)


# --- contacts -------------------------------------------------------------------
## An instantaneous touch: replaces the velocity (and optionally the spin). Call from physics processing.
func kick(velocity: Vector3, part: StringName = &"foot", spin := Vector3.INF) -> void:
	var strength := (velocity - linear_velocity).length()
	linear_velocity = velocity
	if spin != Vector3.INF:
		angular_velocity = spin
	_guide_pos = Vector3.INF
	on_ground = false
	sleeping = false
	kicked.emit(strength, part)  # last: who listens wants to know where it goes


## Temporary contact assistance for rolls and stalls: pulls the ball to a moving point. Call every physics step.
func guide(point: Vector3, velocity: Vector3, grip := 0.35) -> void:
	_guide_pos = point
	_guide_vel = velocity
	_guide_grip = grip
	sleeping = false


## Moves the ball outside ordinary play (respawn, recall, demo start).
func place(point: Vector3, velocity := Vector3.ZERO) -> void:
	global_position = point
	linear_velocity = velocity
	angular_velocity = Vector3.ZERO
	_guide_pos = Vector3.INF
	air_time = 0.0
	sleeping = false
	reset_physics_interpolation()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var v := state.linear_velocity
	var w := state.angular_velocity
	contact_points.clear()
	on_ground = false
	_since_bounce += dt
	var hardest := 0.55
	var against: Surface
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		contact_points.append(state.get_contact_local_position(i))
		var hit := state.get_contact_impulse(i).length() / mass
		var s := Surface.of(state.get_contact_collider_object(i))
		if n.y > 0.7:
			on_ground = true
			surface = s
		if hit > hardest:
			hardest = hit
			against = s
	if against and (_since_bounce > 0.07 or hardest > _last_bounce * 1.5):  # one impact spans several contacts and steps
		_since_bounce = 0.0
		_last_bounce = hardest
		bounced.emit(hardest, against)
	if _guide_pos != Vector3.INF:
		var pull := (_guide_pos - state.transform.origin) * _guide_grip / dt
		v = _guide_vel + pull.limit_length(6.0)
		if not on_ground:
			v.y += _g * dt  # gravity is added by the engine after this callback
		var flat := Vector3(v.x, 0, v.z)
		w = w.lerp(Vector3.UP.cross(flat) / RADIUS, 0.4)
		_guide_pos = Vector3.INF
	else:
		v += _aero(v, w) * dt
		if on_ground:
			var flat := Vector3(v.x, 0, v.z)
			var slow := surface.roll_drag * roll_drag_scale * dt
			if flat.length() < settle_speed and absf(v.y) < 0.2:
				v = Vector3(0, v.y, 0)
				w *= 0.8
			else:
				v -= flat.limit_length(slow)
				w -= w.limit_length(slow / RADIUS)
		w *= 1.0 - spin_decay * dt
	air_time = 0.0 if on_ground else air_time + dt
	state.linear_velocity = v
	state.angular_velocity = w


func _aero(v: Vector3, w: Vector3) -> Vector3:
	return -v * v.length() * 0.0531 * drag_coefficient + w.cross(v) * magnus


func _physics_process(_delta: float) -> void:
	_ray.from = global_position + Vector3.UP * 0.05
	_ray.to = global_position + Vector3.DOWN * 40.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit:
		floor_y = hit.position.y
		_mesh.set_instance_shader_parameter(&"ground", Vector4(hit.normal.x, hit.normal.y, hit.normal.z, hit.normal.dot(hit.position)))  # of its flat shadow
	if global_position.y < -4.0:
		lost.emit()


# --- prediction --------------------------------------------------------------------
func height() -> float:
	return global_position.y - floor_y


## Free flight for `steps` physics steps, ignoring obstacles.
func predict(steps: int, from := Vector3.INF, vel := Vector3.INF) -> PackedVector3Array:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var p := global_position if from == Vector3.INF else from
	var v := linear_velocity if vel == Vector3.INF else vel
	var out: PackedVector3Array = [p]
	for i in steps:
		v += (_aero(v, angular_velocity) + Vector3.DOWN * _g) * dt
		p += v * dt
		out.append(p)
	return out


## Where the ball falls through `h` above the floor (xyz) and in how many seconds (w = INF if it will not).
func fall(h: float) -> Vector4:
	if _fall_key[0] != global_position or _fall_key[1] != linear_velocity:
		_fall_key = [global_position, linear_velocity]
		_fall.clear()
	if not _fall.has(h):  # several systems ask the same question every step
		_fall[h] = _fall_through(h)
	return _fall[h]


func _fall_through(h: float) -> Vector4:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var p := global_position
	var v := linear_velocity
	for i in int(1.8 / dt):
		v += (_aero(v, angular_velocity) + Vector3.DOWN * _g) * dt
		p += v * dt
		if v.y < 0.0 and p.y - floor_y <= h:
			return Vector4(p.x, p.y, p.z, (i + 1) * dt) if p.y - v.y * dt - floor_y > h else Vector4(p.x, p.y, p.z, INF)
	return Vector4(p.x, p.y, p.z, INF)


## Velocity that carries the ball from `from` over `apex` (height above from) down to `to`, and the flight time as w.
func launch_velocity(from: Vector3, to: Vector3, apex: float) -> Vector4:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var up := sqrt(2.0 * _g * maxf(apex * launch_strength, 0.05))
	var t := up / _g + sqrt(2.0 * maxf(apex * launch_strength - (to.y - from.y), 0.01) / _g)
	var v := Vector3((to.x - from.x) / t, up, (to.z - from.z) / t)
	var steps := int(round(t / dt))  # whole ones, or the ball would be up to 9 cm off the foot in the step of the next touch
	for i in 2:  # correct for drag
		var miss := to - predict(steps, from, v)[steps]
		v += miss / t
	return Vector4(v.x, v.y, v.z, t)
