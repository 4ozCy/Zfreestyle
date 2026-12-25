class_name BallDebug
extends MeshInstance3D
## A setting shows it: collision shapes of ball and player, the ball's velocity, spin axis, contact points and predicted flight.

@export var ball: Football
@export var player: Freestyler

var _lines := ImmediateMesh.new()
var _label := Label3D.new()


func _ready() -> void:
	mesh = _lines
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	material_override = m
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.font_size = 28
	_label.outline_size = 8
	add_child(_label)
	Settings.changed.connect(func(key: String) -> void:
		if key == "show_physics":
			_show())
	_show()


func _show() -> void:
	visible = Settings.values.show_physics
	set_process(visible)


func _process(_delta: float) -> void:
	var at := ball.get_global_transform_interpolated().origin
	var v := ball.linear_velocity
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for n: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:
		_circle(at, n, Football.RADIUS, Color.CYAN)
	var body := player.get_global_transform_interpolated().origin
	var shape := player.get_node("Shape") as CollisionShape3D
	var capsule := shape.shape as CapsuleShape3D
	for h: float in [capsule.radius, capsule.height - capsule.radius]:
		_circle(body + Vector3.UP * h, Vector3.UP, capsule.radius, Color.LIME_GREEN)
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		_line(body + side * capsule.radius + Vector3.UP * capsule.radius, body + side * capsule.radius + Vector3.UP * (capsule.height - capsule.radius), Color.LIME_GREEN)
	_line(at, at + v * 0.2, Color.YELLOW)
	_line(at, at + ball.angular_velocity * 0.02, Color.MAGENTA)
	for p in ball.contact_points:
		for axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:
			_line(p - axis * 0.06, p + axis * 0.06, Color.RED)
	if not ball.on_ground:
		var path := ball.predict(90)
		for i in range(1, path.size()):
			_line(path[i - 1], path[i], Color(1, 0.6, 0.2, 1.0 - i / 110.0))
			if path[i].y < ball.floor_y + Football.RADIUS:
				_circle(path[i], Vector3.UP, 0.12, Color.ORANGE)
				break
	_lines.surface_end()
	_label.global_position = at + Vector3.UP * 0.5
	_label.text = "%.1f m/s  spin %.0f  height %.2f\n%s  %s" % [v.length(), ball.angular_velocity.length(), ball.height(), Freestyle.Mode.keys()[player.play.mode], Surface.Step.keys()[ball.surface.step].to_lower() if ball.on_ground else "in flight"]


func _line(a: Vector3, b: Vector3, c: Color) -> void:
	for p: Vector3 in [a, b]:
		_lines.surface_set_color(c)
		_lines.surface_add_vertex(p)


func _circle(at: Vector3, normal: Vector3, r: float, c: Color) -> void:
	var u := normal.cross(Vector3(0.3, 0.5, 0.81)).normalized() * r
	for i in 24:
		_line(at + u.rotated(normal, i * TAU / 24), at + u.rotated(normal, (i + 1) * TAU / 24), c)
