class_name PlayerInput
extends Node
## Human control: keyboard, mouse, gamepad and touch all arrive as input actions and end up here.

const TURN_PAD := 2.6  ## radians per second at full stick
const BUTTONS := {"touch": "touch", "trick": "trick", "jump": "jump"}

@export var body: Freestyler
@export var camera: FollowCamera

var enabled := true


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera.turn(event.relative * 0.0024 * float(Settings.values.mouse_sensitivity))
		return
	if event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:  # finger taps become touch controls, not strikes
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Settings.use_touch() and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
	for button: String in BUTTONS:
		if event.is_action_pressed(button):
			_press(button)
		elif event.is_action_released(button):
			body.play.release(button)
	if event.is_action_pressed("recall_ball"):
		if body.play.ball_distance() > 1.2 or body.play.mode == Freestyle.Mode.FREE:
			Events.ball_lost.emit()
			body.recall_ball()
	elif event.is_action_pressed("recenter_camera"):
		camera.recenter()
	elif event.is_action_pressed("camera_near"):
		camera.zoom(-0.4)
	elif event.is_action_pressed("camera_far"):
		camera.zoom(0.4)
	for i in 4:
		if event.is_action_pressed("shortcut_%d" % (i + 1)):
			_shortcut(Settings.values.shortcuts[i])


func _press(button: String) -> void:
	var play := body.play
	if button == "jump" and (play.mode == Freestyle.Mode.FREE or play.mode == Freestyle.Mode.GROUND and body.velocity.length() > 3.8 and not play.ball_in_air()):
		body.jump()
		return
	play.press(button, Input.is_action_pressed("control"), direction())


func _shortcut(id: String) -> void:
	if not Tricks.by_id.has(id):
		return
	var trick := Tricks.get_trick(id)
	if body.play.allowed(trick):
		body.play.perform(id)
	else:
		body.play.locked_trick.emit(trick)


## Eight-way stick position as a trick direction: N, F, B, S, FS or BS.
static func direction() -> String:
	var v := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if v.length() < 0.35:
		return "N"
	var a := absf(rad_to_deg(v.angle()))  # 0 or 180 = sideways, 90 = forward or back
	var slant := minf(a, 180.0 - a)
	if slant < 25.0:
		return "S"
	var way := "F" if v.y > 0.0 else "B"
	return way if slant > 65.0 else way + "S"


func _physics_process(delta: float) -> void:
	if not enabled:
		body.wish = Vector3.ZERO
		body.sprinting = false
		return
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var view := Basis(Vector3.UP, camera.yaw)
	body.wish = view * Vector3(v.x, 0, v.y)
	body.aim = view * Vector3.FORWARD
	body.sprinting = Input.is_action_pressed("sprint")
	body.close_control = Input.is_action_pressed("control") and body.play.mode in [Freestyle.Mode.FREE, Freestyle.Mode.GROUND]
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		camera.turn(look * look.length() * TURN_PAD * delta * float(Settings.values.stick_sensitivity))
