class_name Minimap
extends MapView
## Round plan around the player, turned with the camera. The nearest open challenge stays on the rim.

const REACH := 46.0  ## metres from the middle to the rim

const CORNERS := 48

var world: World
var _near := 0.0  ## seconds until the marks are looked up again
var _spots: Array[Challenge] = []  ## open challenges on the map
var _goal: Challenge
var _circle: PackedVector2Array = []


func _ready() -> void:
	zoom = SPAN / (REACH * 2.0)
	for i in CORNERS:
		_circle.append(Vector2.from_angle(TAU * i / CORNERS))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var at := world.player.get_global_transform_interpolated().origin
	origin = Vector2(at.x, at.z)
	turn = world.camera.yaw
	_near -= delta
	if _near < 0.0:
		_near = 0.3
		_look()
	queue_redraw()


func _look() -> void:
	_spots.clear()
	_goal = null
	var near := INF
	for s: ChallengeSpot in world.get_node("Spots").get_children():
		if not s.visible:
			continue
		var d := world.player.global_position.distance_to(s.challenge.at)
		if d < REACH + 3.0:
			_spots.append(s.challenge)
		if d < near and _open(s.challenge):
			near = d
			_goal = s.challenge


func _open(c: Challenge) -> bool:
	return not Progress.passed(c.id) if c.kind != Challenge.Kind.DAILY else not Progress.daily_done()


func _draw() -> void:
	var middle := size / 2.0
	var rim := size.x / 2.0
	var on_picture := Transform2D(-turn, Vector2.ONE * rim / scale_factor() / SPAN, 0.0, (origin - CENTER) / SPAN + Vector2(0.5, 0.5))
	draw_colored_polygon(Transform2D(0.0, Vector2.ONE * rim, 0.0, middle) * _circle, Color(0.80, 0.82, 0.86), on_picture * _circle, PICTURE)
	for c in _spots:
		if place(c.at).distance_to(middle) < rim:
			_diamond(place(c.at), 6.0, Ui.ACCENT if _open(c) else Ui.GOOD)
	if _goal and world.player.global_position.distance_to(_goal.at) >= REACH - 3.0:
		_diamond(middle + (place(_goal.at) - middle).limit_length(rim - 11.0), 6.0, Ui.ACCENT)
	if world.runner.active() and world.runner.objective is Objective.Gates and not world.runner.objective.done():
		var o: Objective.Gates = world.runner.objective
		draw_circle(middle + (place(o.points[int(o.progress)]) - middle).limit_length(rim - 9.0), 6.0, Ui.GOLD, true, -1.0, true)
	var b := place(world.ball.global_position)
	if b.distance_to(middle) > 7.0:
		draw_circle(middle + (b - middle).limit_length(rim - 7.0), 4.0, Color.WHITE, true, -1.0, true)
	draw_set_transform(middle, PI - world.player.heading + world.camera.yaw)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)]), Ui.GOLD)
	draw_set_transform(Vector2.ZERO)
	draw_arc(middle, rim - 2.0, 0, TAU, 64, Color(Ui.INK, 0.85), 5.0, true)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r - 2), at + Vector2(r + 2, 0), at + Vector2(0, r + 2), at + Vector2(-r - 2, 0)]), Color(Ui.INK, 0.8))
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), color)
