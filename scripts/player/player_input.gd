class_name PlayerInput
extends Node
## Human control: touch and gamepad both arrive as input actions and end up here.

const TURN_PAD := 2.6  ## radians per second at full stick
const FIDGET := 8.0  ## seconds without input before the player puts the hands on the hips
const BUTTONS := {"touch": "touch", "trick": "trick", "jump": "jump", "shoot": "shoot"}

@export var body: Freestyler
@export var camera: FollowCamera

var enabled := true
var benched := false  ## somebody else's turn: all there is to do is look around, or hold the touch button to speed it up
var _idle := 0.0
var _down := {}  ## buttons that are held


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if benched:
		if event.is_action("touch"):
			Engine.time_scale = 2.0 if event.is_pressed() else 1.0
		return
	for button: String in BUTTONS:
		if event.is_action_pressed(button):
			if not _down.has(button):  # a trigger reports every bit it moves
				_down[button] = true
				_press(button)
		elif event.is_action_released(button):
			_down.erase(button)
			body.play.release(button)
	if event.is_action_pressed("recall_ball") and body.play.foe == null:
		if body.play.ball_distance() > 1.2 or body.play.mode == Freestyle.Mode.FREE:
			Events.ball_lost.emit()
			body.recall_ball()
	elif event.is_action_pressed("recenter_camera"):
		camera.recenter()
	for i in Settings.values.shortcuts.size():
		if event.is_action_pressed("shortcut_%d" % (i + 1)):
			_shortcut(Settings.values.shortcuts[i])


func _press(button: String) -> void:
	var play := body.play
	if button == "jump" and (play.mode == Freestyle.Mode.FREE or play.mode == Freestyle.Mode.GROUND and body.velocity.length() > 3.8 and not play.ball_in_air()):
		body.jump()
		return
	play.press(button, Input.is_action_pressed("control"), direction())


## The thumb draws on a button (see Stroke): turned from the screen into the body's own left and right.
func draw(button: String, strokes: Array[Vector2i], control: bool) -> void:
	if not enabled or benched:
		return
	var facing := signf(body.global_basis.x.dot(-camera.global_basis.x)) if absf(body.global_basis.x.dot(camera.global_basis.x)) > 0.05 else 1.0
	for k in strokes:
		var circle := absi(k.x) == 2  # clockwise from the bottom goes to the left of the screen first
		body.play.draw(button, Vector2i(int(k.x * facing) * (1 if circle else -1), k.y), control)


func sketch(button: String, control: bool) -> void:
	if enabled and not benched:
		body.play.sketch(button, control)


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
	for button: String in _down.keys():
		if not Input.is_action_pressed(button):  # let go while a menu was open
			_down.erase(button)
	_fidget(delta)  # also when disabled, or the pose would stay on into the menu
	if not enabled:
		body.wish = Vector3.ZERO
		body.sprinting = false
		return
	var v := Vector2.ZERO if benched else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var view := Basis(Vector3.UP, camera.yaw)
	body.wish = view * Vector3(v.x, 0, v.y)
	body.aim = view * Vector3.FORWARD
	body.sprinting = Input.is_action_pressed("sprint") and not benched
	body.close_control = Input.is_action_pressed("control") and not benched
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		camera.turn(look * look.length() * TURN_PAD * delta * float(Settings.values.stick_sensitivity))


func _fidget(delta: float) -> void:
	var before := _idle
	var quiet := enabled and body.wish == Vector3.ZERO and body.play.cur == null and body.play.mode in [Freestyle.Mode.FREE, Freestyle.Mode.GROUND] and body.is_on_floor()
	_idle = _idle + delta if quiet else 0.0
	if _idle >= FIDGET and before < FIDGET:
		body.avatar.gesture(&"hands_hips")
	elif before >= FIDGET and (not quiet or _idle > FIDGET + 5.0):
		body.avatar.stop_gesture()
		_idle = 0.0
