class_name Crowd
extends Node3D
## The people at the side of the pitch. Everyone has a place there; a battle or a duel draws them all round it.

signal applauded(volume: float)

const COUNT: Array[int] = [4, 7, 10]  ## by effects quality
const MINDFUL: Array[int] = [0, 1, 2]  ## by effects quality: how many of the closest balance, plant their feet and look at things
const PACE := 1.25
const VIEW := 0.65  ## metres kept free around the line from the camera to what it looks at
const BYSTANDER := preload("res://scenes/world/bystander.tscn")
## x, z, where they look in degrees, what they do
const PLACES: Array[Array] = [
	[11.4, -1.6, -20.0, "talk"], [11.7, -0.3, 200.0, "talk"], [-11.5, -4.4, 80.0, "watch"], [-11.4, 9.0, 95.0, "watch"],
	[11.3, 9.6, 265.0, "watch"], [-11.7, -5.6, 65.0, "watch"], [11.2, -11.0, 280.0, "watch"],
	[-11.5, 10.3, 100.0, "talk"], [-11.3, -13.5, 60.0, "watch"], [5.0, 21.9, 190.0, "watch"],
]

var avoid: Array[Node3D] = []  ## everybody who walks keeps clear of them

var _bodies: Array[Bystander] = []
var _next := 0.0
var _middle := Vector3.INF  ## of what they have all come to watch
var _far := Callable()


func _ready() -> void:
	for i in PLACES.size():
		var b := BYSTANDER.instantiate() as Bystander
		b.index = i
		b.others = avoid
		add_child(b)
		avoid.append(b)
		_bodies.append(b)
	gather()
	Settings.changed.connect(func(key: String) -> void:
		if key == "effects_quality":
			gather(_middle, _far))
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if clean and points >= 400:
			applaud(clampf(points / 6000.0, 0.35, 1.0)))
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		if passed:
			applaud(1.0))


func bodies() -> Array[Bystander]:
	return _bodies


## Clapping, as loud as there are people close enough to watch.
func applaud(volume: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var watching := _bodies.filter(func(b: Bystander) -> bool: return b.visible and b.global_position.distance_to(player.global_position) < Bystander.CHEER_RANGE).size()
	Sound.play(&"applause", volume * minf(watching / 4.0, 1.0), 1.0, 2.0)
	applauded.emit(volume)


## Everybody comes to watch what happens around `middle`; without arguments they go back to their places.
## `far` tells how many metres away they stand in a direction, 0 = nobody there.
func gather(middle := Vector3.INF, far := Callable()) -> void:
	_middle = middle
	_far = far
	var count := COUNT[Settings.values.effects_quality]
	var places: Array[Dictionary] = []
	if middle == Vector3.INF:
		for p: Array in PLACES:
			places.append({"at": Vector3(p[0], 0, p[1]), "yaw": deg_to_rad(p[2]), "act": p[3]})
	else:
		for i in 24:
			var turn := TAU * (i * 0.382 + 0.05)  # golden angle: any number of people is spread all round
			var way := Vector3(sin(turn), 0, cos(turn))
			var off: float = far.call(way)
			var at := place_for(get_world_3d().direct_space_state, middle, way, off + 0.45 * (i % 3)) if off > 0.0 else Vector3.INF
			if at != Vector3.INF and places.all(func(p: Dictionary) -> bool: return p.at.distance_to(at) > 0.8):
				places.append({"at": at, "yaw": atan2(-way.x, -way.z), "act": "watch"})
	for i in _bodies.size():
		if i < count and i < places.size():
			_bodies[i].enter(places[i])
		else:
			_bodies[i].leave()


## The ground `far` metres that way when somebody can stand there: nothing in between and no step. Else INF.
static func place_for(space: PhysicsDirectSpaceState3D, from: Vector3, way: Vector3, far: float) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = CapsuleShape3D.new()
	q.shape.radius = 0.4
	q.shape.height = 1.2
	q.collision_mask = 1 | 32 | 64
	q.transform.origin = from + Vector3.UP
	q.motion = way * (far + 0.4)
	return from + way * far if space.cast_motion(q)[0] >= 1.0 else Vector3.INF


## Whether somebody who stands `at` hides what the camera looks at.
static func blocks(eye: Vector3, target: Vector3, at: Vector3) -> bool:
	var line := (target - eye).slide(Vector3.UP)
	var off := (at - eye).slide(Vector3.UP)
	var along := clampf(off.dot(line) / maxf(line.length_squared(), 0.01), 0.0, 1.0)
	return (off - line * along).length() < VIEW


func _physics_process(delta: float) -> void:
	_next -= delta
	var camera := get_viewport().get_camera_3d()
	if _next > 0.0 or camera == null:
		return
	_next = 0.5
	var here := _bodies.filter(func(b: Bystander) -> bool: return b.visible)
	var off := func(b: Bystander) -> float: return camera.global_position.distance_to(b.global_position)
	var seen := func(b: Bystander) -> float: return off.call(b) + (0.0 if camera.is_position_in_frustum(b.global_position + Vector3.UP) else 50.0)
	here.sort_custom(func(a: Bystander, b: Bystander) -> bool: return seen.call(a) < seen.call(b))
	for i in here.size():
		here[i].set_distance(off.call(here[i]), i < MINDFUL[Settings.values.effects_quality] and seen.call(here[i]) < 14.0)
