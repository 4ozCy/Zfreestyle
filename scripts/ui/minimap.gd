class_name Minimap
extends Control
## Round plan around the player, turned with the camera. The nearest open challenge stays on the rim.

const REACH := 46.0  ## metres from the middle to the rim

var world: World
var _view := MapView.new()
var _marks := Control.new()


func _ready() -> void:
	clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	for c: Control in [_view, _marks]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_marks.draw.connect(_draw_marks)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var at := world.player.get_global_transform_interpolated().origin
	_view.zoom = MapView.SPAN / (REACH * 2.0)
	_view.origin = Vector2(at.x, at.z)
	_view.turn = world.camera.yaw
	_view.queue_redraw()
	_marks.queue_redraw()


func _draw() -> void:
	draw_circle(size / 2.0, size.x / 2.0, Color.WHITE, true, -1.0, true)


func _draw_marks() -> void:
	var middle := size / 2.0
	var rim := size.x / 2.0
	var goal: Challenge
	var near := INF
	for s: ChallengeSpot in world.get_node("Spots").get_children():
		if not s.visible:
			continue
		var c := s.challenge
		var todo := not Progress.passed(c.id) if c.kind != Challenge.Kind.DAILY else not Progress.daily_done()
		var d := world.player.global_position.distance_to(c.at)
		if todo and d < near:
			near = d
			goal = c
		if d < REACH:
			_diamond(_view.place(c.at), 6.0, Ui.ACCENT if todo else Ui.GOOD)
	if goal and near >= REACH - 3.0:
		_diamond(middle + (_view.place(goal.at) - middle).limit_length(rim - 11.0), 6.0, Ui.ACCENT)
	if world.runner.active() and world.runner.objective is Objective.Gates and not world.runner.objective.done():
		var o: Objective.Gates = world.runner.objective
		_marks.draw_circle(middle + (_view.place(o.points[int(o.progress)]) - middle).limit_length(rim - 9.0), 6.0, Ui.GOLD, true, -1.0, true)
	var b := _view.place(world.ball.global_position)
	if b.distance_to(middle) > 7.0:
		_marks.draw_circle(middle + (b - middle).limit_length(rim - 7.0), 4.0, Color.WHITE, true, -1.0, true)
	_marks.draw_set_transform(middle, PI - world.player.heading + world.camera.yaw)
	_marks.draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)]), Ui.GOLD)
	_marks.draw_set_transform(Vector2.ZERO)
	_marks.draw_arc(middle, rim - 2.0, 0, TAU, 64, Color(Ui.INK, 0.85), 5.0, true)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r - 2), at + Vector2(r + 2, 0), at + Vector2(0, r + 2), at + Vector2(-r - 2, 0)]), Color(Ui.INK, 0.8))
	_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), color)
