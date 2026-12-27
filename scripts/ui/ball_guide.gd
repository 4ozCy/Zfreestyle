class_name BallGuide
extends Control
## Drawn next to the ball: a ring that closes when it is time to touch, the balance of a stall, the power and path of a strike.

const FOOT_HEIGHT := 0.33
const FONT := preload("res://assets/fonts/barlow-condensed-bold.ttf")
const COUNT_FROM := 3  ## touches, below that a number is only noise

var play: Freestyle
var ball: Football
var runner: ChallengeRunner
var _wait := INF
var _path: PackedVector3Array = []
var _hit := 0.0  ## a ring that opens where the ball was met, coloured by how well
var _hit_at := Vector3.ZERO
var _hit_quality := 0
var _count := 0  ## touches so far, written where the last one was
var _count_left := 0.0
var _legs := Vector3.INF  ## between the other one's feet, when a tap would go through
var _busy := false  ## there was something to draw


func _ready() -> void:
	Events.touched.connect(func(_part: StringName, _side: int, quality: int) -> void:
		_hit = 1.0
		_hit_at = ball.global_position
		_hit_quality = quality
		_count = Progress.juggle
		_count_left = 1.0 if _count >= COUNT_FROM else 0.0)


func _physics_process(_delta: float) -> void:
	_wait = INF
	_path.clear()
	if play == null or not is_visible_in_tree():
		return
	if play.mode == Freestyle.Mode.AIR and ball.linear_velocity.y < 1.5:
		_wait = ball.fall(FOOT_HEIGHT).w - Freestyle.LEAD
	if play.charge > 0.12:
		var aim := play.body.aim if play.body.aim != Vector3.ZERO else play.body.global_basis.z
		var power := clampf(play.charge / Freestyle.FULL, 0.0, 1.0)
		_path = ball.predict(70, ball.global_position, play.shot.call(power, true) if play.shot.is_valid() else play.strike_velocity(aim, power))
	var duel := runner.objective as Duel
	_legs = duel.legs(1) + Vector3.UP * 0.12 if duel and duel.owner == 0 and duel.panna_on(0) else Vector3.INF


func _process(delta: float) -> void:
	_hit = maxf(_hit - delta / 0.32, 0.0)
	_count_left = maxf(_count_left - delta / 0.65, 0.0)
	var busy := play and (_count_left > 0.0 or _legs != Vector3.INF or _hit > 0.0 or _wait < 0.5 or play.charge > 0.12 or play.mode == Freestyle.Mode.STALL)
	if busy or _busy:
		queue_redraw()
	_busy = busy


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if play == null or camera == null:
		return
	var at := ball.get_global_transform_interpolated().origin
	if camera.is_position_behind(at):
		return
	if _legs != Vector3.INF and not camera.is_position_behind(_legs):
		var gate := camera.unproject_position(_legs)
		var wide := camera.unproject_position(_legs + camera.global_basis.x * 0.2).distance_to(gate)
		draw_arc(gate, wide, PI, TAU, 24, Ui.GOLD, 5.0, true)
	var c := camera.unproject_position(at)
	var r := camera.unproject_position(at + camera.global_basis.x * Football.RADIUS).distance_to(c)
	if _hit > 0.0 and _hit_quality > 0 and not camera.is_position_behind(_hit_at):
		var spread := 1.0 - _hit * _hit
		var spot := camera.unproject_position(_hit_at)
		var color := Color(Ui.QUALITY[_hit_quality], _hit)
		draw_arc(spot, r + spread * (14.0 + 14.0 * _hit_quality), 0, TAU, 40, color, 1.0 + 5.0 * _hit, true)
		for i in 8 if _hit_quality == 3 else 0:
			var ray := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
			draw_line(spot + ray * (r + 14.0 + spread * 34.0), spot + ray * (r + 24.0 + spread * 50.0), color, 4.0 * _hit, true)
	if _count_left > 0.0 and not camera.is_position_behind(_hit_at):
		var up := 1.0 - _count_left
		var high := int(size.y * 0.075 * (1.0 + 0.45 * maxf(1.0 - up * 6.0, 0.0)))
		var where := camera.unproject_position(_hit_at) + Vector2(r + 30.0, high * 0.36 - up * 26.0)
		var fade := smoothstep(0.0, 0.35, _count_left)
		draw_string_outline(FONT, where, str(_count), HORIZONTAL_ALIGNMENT_LEFT, -1, high, 10, Color(Ui.INK, 0.7 * fade))
		draw_string(FONT, where, str(_count), HORIZONTAL_ALIGNMENT_LEFT, -1, high, Color(Ui.QUALITY[_hit_quality], fade))
	if play.mode == Freestyle.Mode.STALL and play.stall_part != &"sole":
		_balance(camera, c + Vector2(r + 58, -14))
	elif _wait < 0.5 and _wait > -0.12 and Settings.values.hints and play.assist < 2:
		var window := Freestyle.WINDOWS[1] * Freestyle.WINDOW_SCALE[play.assist]
		var now := absf(_wait) < window
		var alpha := smoothstep(0.5, 0.3, _wait)
		draw_arc(c, r + 5.0 + maxf(_wait, 0.0) * 170.0, 0, TAU, 48, Color(Ui.GOLD if now else Ui.TEXT, alpha * (0.95 if now else 0.45)), 4.0 if now else 2.0, true)
	for i in range(2, _path.size(), 3):
		if camera.is_position_behind(_path[i]):
			break
		if _path[i].y < ball.floor_y + 0.08:
			break
		draw_circle(camera.unproject_position(_path[i]), 3.0 - i * 0.03, Color(Ui.TEXT, 0.75 - i * 0.008), true, -1.0, true)
	if play.charge > 0.12:
		draw_arc(c, r + 8.0, -PI / 2, -PI / 2 + TAU * clampf(play.charge / Freestyle.FULL, 0.02, 1.0), 40, Ui.ACCENT, 5.0, true)


## The dot shows where the ball is slipping, seen from the camera; steer against it.
func _balance(camera: Camera3D, c: Vector2) -> void:
	var slip := play.body.global_basis * Vector3(play.balance.x, 0, play.balance.y)
	var ahead := Vector3.UP.cross(camera.global_basis.x)
	var dot := Vector2(slip.dot(camera.global_basis.x), slip.dot(ahead)) * 24.0
	var danger := smoothstep(0.45, 0.95, play.balance.length())
	draw_circle(c, 29.0, Color(Ui.INK, 0.5), true, -1.0, true)
	draw_arc(c, 28.0, 0, TAU, 40, Ui.TEXT.lerp(Ui.BAD, danger), 2.0 + danger * 2.0, true)
	draw_circle(c + dot, 6.0, Ui.GOOD.lerp(Ui.BAD, danger), true, -1.0, true)
