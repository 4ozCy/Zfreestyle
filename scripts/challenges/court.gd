class_name Court
extends Boards
## Boards and two small goals, put up for a duel and taken away again. z runs from the player's goal to the rival's.

const SIZE := Vector2(9.0, 14.0)
const GOAL := Vector3(1.7, 1.0, 0.8)  ## width, height, depth
const BOARD := 0.62
const FENCE := 4.0  ## the ball does not fly over the boards; higher than anybody gets it
const CORNER := 1.3


func _ready() -> void:
	var w := SIZE.x / 2.0
	var l := SIZE.y / 2.0
	var g := GOAL.x / 2.0
	for z: float in [-1.0, 1.0]:
		var corner: Array[Vector2] = [Vector2(-w, l - CORNER), Vector2(-w + CORNER, l), Vector2(-g, l), Vector2(g, l), Vector2(w - CORNER, l), Vector2(w, l - CORNER)]
		for i in 5:
			if i != 2:
				_board(corner[i] * Vector2(1, z), corner[i + 1] * Vector2(1, z))
		_goal(z * l, GOAL, Ui.ACCENT if z > 0.0 else PALE)
		_box(Vector3(0, 0.014, z * l), Vector3(GOAL.x, 0.012, 0.09), 0.0, Ui.ACCENT if z > 0.0 else PALE)
		_wall(Vector3(0, (GOAL.y + FENCE) / 2.0, z * (l + GOAL.z / 2.0)), Vector3(GOAL.x, FENCE - GOAL.y, GOAL.z))
	for x: float in [-w, w]:
		_board(Vector2(x, -l + CORNER), Vector2(x, l - CORNER))
	_show()


## Whether the ball at `at`, in the court's own frame, is over one of the goal lines: 1 the rival's, -1 the player's, 0 none.
static func scored(at: Vector3) -> int:
	if absf(at.z) < SIZE.y / 2.0 + Football.RADIUS or absf(at.x) > GOAL.x / 2.0 or at.y > GOAL.y:
		return 0
	return 1 if at.z > 0.0 else -1


func _board(a: Vector2, b: Vector2) -> void:
	var way := b - a
	var turn := atan2(way.x, way.y)
	var middle := (a + b) / 2.0
	_box(Vector3(middle.x, BOARD / 2.0, middle.y), Vector3(0.07, BOARD, way.length() + 0.05), turn, NAVY)
	_box(Vector3(middle.x, BOARD + 0.02, middle.y), Vector3(0.12, 0.05, way.length() + 0.08), turn, PALE)
	_wall(Vector3(middle.x, FENCE / 2.0, middle.y), Vector3(0.12, FENCE, way.length() + 0.05), turn)
