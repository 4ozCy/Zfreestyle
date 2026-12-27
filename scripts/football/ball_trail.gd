class_name BallTrail
extends MeshInstance3D
## A short ribbon behind hard shots, and in gold behind difficult tricks that were hit well and while everything goes right.

const LENGTH := 12
const FLOW := 8  ## clean touches in a row from which it stays on
const GOLD := Color(1.0, 0.72, 0.08)  ## deeper than the gold of the interface, the tone mapping takes some of it

var _points: PackedVector3Array = []
var _shine := 0.0

@onready var _ball: Football = get_parent()


func _ready() -> void:
	top_level = true  # the points are world positions
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY
	mesh = ImmediateMesh.new()
	Events.combo_changed.connect(func(c: Combo) -> void:
		if c.rhythm >= FLOW:
			_shine = maxf(_shine, minf(0.85 + 0.03 * (c.rhythm - FLOW), 1.3)))
	Events.trick_done.connect(func(t: Trick, quality: int) -> void:
		if quality >= 2 and t.difficulty >= 3:
			_shine = 0.4 + 0.2 * (quality - 1))


func _process(delta: float) -> void:
	_shine = move_toward(_shine, 0.0, delta * 0.7)
	var ribbon: ImmediateMesh = mesh
	ribbon.clear_surfaces()
	var speed := _ball.linear_velocity.length()
	var power := maxf(smoothstep(9.0, 17.0, speed) * 0.55, _shine * smoothstep(1.0, 3.0, speed))
	var camera := get_viewport().get_camera_3d()
	if power < 0.03 or camera == null:
		_points.clear()
		return
	var at := _ball.get_global_transform_interpolated().origin
	if not _points.is_empty() and _points[0].distance_to(at) > 2.5:  # the ball was moved, not kicked
		_points.clear()
	_points.insert(0, at)
	var length := LENGTH * 2 if _shine > 0.0 else LENGTH
	if _points.size() > length:
		_points.resize(length)
	if _points.size() < 3:
		return
	var color := Color.WHITE.lerp(GOLD, clampf(_shine * 3.0, 0.0, 1.0))
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _points.size():
		var p := _points[i]
		var along := _points[maxi(i - 1, 0)] - _points[mini(i + 1, _points.size() - 1)]
		var side := along.cross(camera.global_position - p).normalized() * Football.RADIUS * 0.8
		var left := 1.0 - float(i) / (_points.size() - 1)
		color.a = power * lerpf(left * left, sqrt(left), clampf(_shine, 0.0, 1.0))  # gold needs body, or the floor shines through
		for s: float in [-left, left]:
			ribbon.surface_set_color(color)
			ribbon.surface_add_vertex(p + side * s)
	ribbon.surface_end()
