class_name Preview
extends Stage
## The player's own look on a turntable, with the ball at their feet.

const AVATAR := preload("res://scenes/player/avatar.tscn")

var _avatar: Avatar
var _ball: Node3D
var _dance := false  ## shows the celebration


func build() -> void:
	yaw = 0.35
	distance = 4.3
	_avatar = AVATAR.instantiate() as Avatar
	view.add_child(_avatar)
	_ball = Node3D.new()
	_ball.add_child(TrickDemo.FOOTBALL.instantiate().get_node("Mesh").duplicate())
	_ball.position = Vector3(-0.42, 0.11, 0.30)
	view.add_child(_ball)
	refresh()


func refresh() -> void:
	_avatar.wear(Progress.look())
	Closet.dress_ball(_ball, Progress.ball())
	if _dance:
		_avatar.celebrate()


## Shows a celebration that is not the player's yet.
func demonstrate(id: String) -> void:
	_avatar.gesture(StringName(id))


## Moves in on what is being changed.
func show_slot(slot: String) -> void:
	_dance = slot == "celebration"
	_ball.visible = not _dance
	if _dance:
		_avatar.celebrate()
	else:
		_avatar.stop_gesture()
	var frame: Array = {"skin": [Vector3(0, 1.62, 0), 1.3], "hair": [Vector3(0, 1.60, 0), 1.5], "accessory": [Vector3(0, 1.45, 0), 2.2], "boots": [Vector3(0, 0.22, 0.1), 1.9], "socks": [Vector3(0, 0.35, 0.1), 2.0],
		"ball": [Vector3(-0.42, 0.14, 0.3), 1.5], "celebration": [Vector3(0, 1.12, 0), 5.6]}.get(slot, [Vector3(0, 0.95, 0), 4.3])
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "focus", frame[0], 0.45)
	t.tween_property(self, "distance", frame[1], 0.45)
