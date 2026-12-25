class_name Preview
extends Stage
## The player's own look on a turntable, with the ball at their feet.

const AVATAR := preload("res://scenes/player/avatar.tscn")

var _avatar: Avatar
var _ball: Node3D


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
	Closet.dress_ball(_ball, Progress.data.ball)


## Moves in on what is being changed.
func show_slot(slot: String) -> void:
	var frame: Array = {"hair": [Vector3(0, 1.58, 0), 1.7], "accessory": [Vector3(0, 1.45, 0), 2.2], "boots": [Vector3(0, 0.22, 0.1), 1.9], "socks": [Vector3(0, 0.35, 0.1), 2.0],
		"ball": [Vector3(-0.42, 0.14, 0.3), 1.5]}.get(slot, [Vector3(0, 0.95, 0), 4.3])
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "focus", frame[0], 0.45)
	t.tween_property(self, "distance", frame[1], 0.45)


func _physics_process(delta: float) -> void:
	_avatar.set_motion(Vector3.ZERO, false, true, delta)
