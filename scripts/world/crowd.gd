class_name Crowd
extends Node3D
## The people of the city. Everyone has a fixed spot or a walking loop, but only a small pool of bodies exists:
## it is handed to whoever is closest to the player. Looks are seeded by index, so faces stay where they were.

const REACH := 62.0
const PACE := 1.25
const BODIES: Array[int] = [5, 8, 14]  ## by effects quality
const VIEW := 0.65  ## metres kept free around the line from the camera to what it looks at
const BYSTANDER := preload("res://scenes/world/bystander.tscn")

@export var spots: Array = []  ## [x, y, z, yaw in degrees, act]
@export var walks: Array = []  ## closed loops of [x, z]
@export var walkers_per_loop := 3

var avoid: Array[Node3D] = []  ## everybody walkers keep clear of

var _people: Array[Dictionary] = []
var _audience: Array[Dictionary] = []  ## places round a battle or a duel; while there are any, nobody is anywhere else
var _bodies: Array[Bystander] = []
var _clock := 0.0
var _next := 0.0


func _ready() -> void:
	for s: Array in spots:
		_people.append({"at": Vector3(s[0], s[1], s[2]), "yaw": deg_to_rad(s[3]), "act": s[4], "body": null})
	for w: Array in walks:
		var curve := Curve3D.new()
		for p: Array in w + [w[0]]:
			curve.add_point(Vector3(p[0], 0.08, p[1]))
		for i in walkers_per_loop:
			_people.append({"curve": curve, "start": curve.get_baked_length() * (i + 0.37 * (i % 2)) / walkers_per_loop, "act": "walk", "body": null})
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if clean and points >= 400:
			applaud(clampf(points / 6000.0, 0.35, 1.0)))
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		if passed:
			applaud(1.0))
	for i in BODIES[-1]:
		var b := BYSTANDER.instantiate() as Bystander
		add_child(b)
		b.leave()
		_bodies.append(b)
		b.others = avoid
		avoid.append(b)


func bodies() -> Array[Bystander]:
	return _bodies


## Clapping, as loud as there are people close enough to watch.
func applaud(volume: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var watching := _bodies.filter(func(b: Bystander) -> bool: return b.visible and b.global_position.distance_to(player.global_position) < Bystander.CHEER_RANGE).size()
	Sound.play(&"applause", volume * minf(watching / 4.0, 1.0), 1.0, 2.0)


## Everybody comes to watch what happens around `middle`; without arguments they go about their business again.
## `far` tells how many metres away they stand in a direction, 0 = nobody there.
func gather(middle := Vector3.INF, far := Callable()) -> void:
	for p in _audience:
		if p.body:
			p.body.leave()
	_audience.clear()
	_next = 0.0
	if middle == Vector3.INF:
		return
	for i in 24:
		var turn := TAU * (i * 0.382 + 0.05)  # golden angle: any number of people is spread all round
		var way := Vector3(sin(turn), 0, cos(turn))
		var off: float = far.call(way)
		if off <= 0.0:
			continue
		var at := place_for(get_world_3d().direct_space_state, middle, way, off + 0.45 * (i % 3))
		if at != Vector3.INF and _audience.all(func(p: Dictionary) -> bool: return p.at.distance_to(at) > 0.8):
			_audience.append({"at": at, "yaw": atan2(-way.x, -way.z), "act": "watch", "body": null, "index": 500 + i})


## The ground `far` metres that way when somebody can stand there: nothing in between and no step. Else INF.
static func place_for(space: PhysicsDirectSpaceState3D, from: Vector3, way: Vector3, far: float) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = CapsuleShape3D.new()
	q.shape.radius = 0.4
	q.shape.height = 1.2
	q.collision_mask = 1 | 32 | 64
	q.transform.origin = from + Vector3.UP
	q.motion = way * (far + 0.4)
	if space.cast_motion(q)[0] < 1.0:
		return Vector3.INF
	var down := PhysicsRayQueryParameters3D.create(from + way * far + Vector3.UP, from + way * far + Vector3.DOWN, 1 | 32)
	var hit := space.intersect_ray(down)
	return hit.position if hit and absf(hit.position.y - from.y) < 0.25 else Vector3.INF


## Whether somebody who stands `at` hides what the camera looks at.
static func blocks(eye: Vector3, target: Vector3, at: Vector3) -> bool:
	var line := (target - eye).slide(Vector3.UP)
	var off := (at - eye).slide(Vector3.UP)
	var along := clampf(off.dot(line) / maxf(line.length_squared(), 0.01), 0.0, 1.0)
	return (off - line * along).length() < VIEW


func _physics_process(delta: float) -> void:
	_clock += delta
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.5
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var here := camera.global_position
	var near: Array[Dictionary] = []
	for i in _people.size():
		var p := _people[i]
		var body: Bystander = p.body
		if p.has("curve"):
			p.at = body.global_position if body else p.curve.sample_baked(fposmod(p.start + _clock * PACE, p.curve.get_baked_length()))
		p.index = i
		p.far = here.distance_to(body.global_position if body else p.at)
		if p.far < REACH + (6.0 if p.body else 0.0):
			near.append(p)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	if not _audience.is_empty():
		near = _audience.duplicate()
		for p in near:
			p.far = here.distance_to(p.at)
	near.resize(mini(near.size(), BODIES[Settings.values.effects_quality]))
	for p in _people:
		if p.body and not p in near and not p.body.away:
			if p.has("curve"):
				p.start = p.body.progress() - _clock * PACE
			p.body.leave()
			p.body = null
	for p in near:
		if p.body:
			p.body.set_distance(p.far)
		if p.body == null and (p.far > 9.0 or _clock < 1.0 or p.act == "watch"):  # nobody else pops up right beside the player
			for b in _bodies:
				if not b.visible and not b.away:
					p.body = b
					b.enter(p)
					b.set_distance(p.far)
					break
