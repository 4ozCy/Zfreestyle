class_name FaceOff
extends Stage
## The player and a rival side by side, from the hips up, looking into the camera.

const HIGH := 1.16  ## metres in the picture

var rival: Dictionary
var _sides: Array[Avatar] = []


func build() -> void:
	camera.fov = 16.0
	yaw = 0.0
	pitch = 0.02
	focus = Vector3(0, 1.40, 0)
	distance = HIGH / 2.0 / tan(deg_to_rad(8.0))
	for i in 2:
		var a := Preview.AVATAR.instantiate() as Avatar
		view.add_child(a)
		a.wear(Progress.look() if i == 0 else rival.look)
		a.outfit().lod_bias = 4.0
		a.rotation.y = 0.45 if i == 0 else -0.45
		a.rig.pose.look = 1.0
		a.rig.pose.look_at = Vector3(0, 1.6, 4.0)
		_sides.append(a)
	_place(1.7)
	create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).tween_method(_place, 1.7, 0.0, 0.75)


## `off` metres outside of where they stand in the end.
func _place(off: float) -> void:
	var x := HIGH * size.x / maxf(size.y, 1.0) * 0.27 + off
	_sides[0].position.x = -x
	_sides[1].position.x = x


func _process(delta: float) -> void:
	super(delta)
	distance -= delta * 0.05  # slowly closer
