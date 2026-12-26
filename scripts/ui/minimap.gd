class_name Minimap
extends MapView
## Round plan around the player, turned with the camera. The nearest open challenge stays on the rim.

const REACH := 46.0  ## metres from the middle to the rim
const MARK := preload("res://assets/ui/mark.svg")
const DOT := preload("res://assets/ui/dot.svg")
const ARROW := preload("res://assets/ui/arrow.svg")

var world: World
var _near := 0.0  ## seconds until the marks are looked up again
var _spots: Array[Challenge] = []  ## open challenges on the map
var _goal: Challenge

@onready var _plan: ShaderMaterial = $Plan.material


func _ready() -> void:
	zoom = SPAN / (REACH * 2.0)
	_plan.set_shader_parameter("reach", REACH / SPAN)
	_plan.set_shader_parameter("rim", Color(Ui.INK, 0.85))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var at := world.player.get_global_transform_interpolated().origin
	origin = Vector2(at.x, at.z)
	turn = world.camera.yaw
	_plan.set_shader_parameter("middle", (origin - CENTER) / SPAN + Vector2(0.5, 0.5))
	_plan.set_shader_parameter("turn", turn)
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


## The marks; the plan below them is a shader.
func _draw() -> void:
	var middle := size / 2.0
	var rim := size.x / 2.0
	for c in _spots:
		if place(c.at).distance_to(middle) < rim:
			_mark(place(c.at), Ui.ACCENT if _open(c) else Ui.GOOD)
	if _goal and world.player.global_position.distance_to(_goal.at) >= REACH - 3.0:
		_mark(middle + (place(_goal.at) - middle).limit_length(rim - 11.0), Ui.ACCENT)
	if world.runner.active() and world.runner.objective is Objective.Gates and not world.runner.objective.done():
		var o: Objective.Gates = world.runner.objective
		_stamp(DOT, middle + (place(o.points[int(o.progress)]) - middle).limit_length(rim - 9.0), 6.0, Ui.GOLD)
	var b := place(world.ball.global_position)
	if b.distance_to(middle) > 7.0:
		_stamp(DOT, middle + (b - middle).limit_length(rim - 7.0), 4.0, Color.WHITE)
	draw_set_transform(middle, PI - world.player.heading + world.camera.yaw)
	_stamp(ARROW, Vector2.ZERO, 11.0, Ui.GOLD)
	draw_set_transform(Vector2.ZERO)


func _mark(at: Vector2, color: Color) -> void:
	_stamp(MARK, at, 9.0, Color(Ui.INK, 0.8))
	_stamp(MARK, at, 7.0, color)


## Pictures are drawn in one go, while every circle or polygon would be a new shape for the graphics chip.
func _stamp(picture: Texture2D, at: Vector2, r: float, color: Color) -> void:
	draw_texture_rect(picture, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, color)
