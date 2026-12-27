class_name Pitch
extends Boards
## The futsal hall, all of the map: a 40 by 20 metre pitch with two real goals, boards round it, a stand on one side.
## The long way is z. Built when the game starts, drawn in one go.

const SIZE := Vector2(20.0, 40.0)
const ROOM := 3.0  ## metres between the lines and the boards
const GOAL := Vector3(3.0, 2.0, 1.0)
const GOALS: Array[Vector3] = [Vector3(0, 0, -20.0), Vector3(0, 0, 20.0)]
const BOARD := 1.0
const FENCE := 6.0  ## top of the net above the boards; the ball stays in up to the roof
const HOME := Vector3(0, 0.05, 5.0)
const TOUCHLINE := Vector3(-11.4, 0.05, 2.0)  ## where the next rival warms up
const BENCH := 0.40
## Discs on the sheet that covers the far goal for shooting practice: x, y, z, radius.
const TARGETS := [[-1.0, 0.5, -19.94, 0.4], [0.0, 1.5, -19.94, 0.4], [1.0, 0.5, -19.94, 0.4], [-1.0, 1.5, -19.94, 0.4], [0.0, 0.5, -19.94, 0.4], [1.0, 1.5, -19.94, 0.4]]

const COURT := Color("2b7389")
const AREA := Color("215f74")
const EMBLEM := Color("3b88a0")
const APRON := Color("b65a3c")
const LINE := Color("f2f4f1")
const WALL := Color("34475a")
const NETTING := Color("212c37")
const STEEL := Color("4a5a68")
const STEPS := [Color("313f4d"), Color("394959")]
const LAMPS := [Vector2(-5, -16), Vector2(-5, -8), Vector2(-5, 0), Vector2(-5, 8), Vector2(-5, 16), Vector2(5, -16), Vector2(5, -8), Vector2(5, 0), Vector2(5, 8), Vector2(5, 16)]
const LAMP_HEIGHT := 8.2
const HALL := Vector3(21.0, 10.5, 31.0)  ## from the middle to the walls, and up to the roof
const ROWS := 5
const SEAT := 0.62
const FULL := 0.78  ## share of the seats that are taken
const SHOWS := {&"goal": 5, &"panna": 6, &"winner": 7}  ## layers of the LED boards, tools/build_hall.py
const FLOOR := preload("res://assets/materials/floor.tres")
const LED := preload("res://assets/materials/led.tres")
const PEOPLE := preload("res://assets/materials/crowd.tres")

var _marks := SurfaceTool.new()
var _ground := SurfaceTool.new()
var _boards := SurfaceTool.new()
var _people := SurfaceTool.new()
var _excited: Tween
var _announcing: Tween


func _ready() -> void:
	for part: SurfaceTool in [_marks, _ground, _boards, _people]:
		part.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_ := StaticBody3D.new()
	floor_.collision_mask = 0
	floor_.physics_material_override = preload("res://assets/materials/surfaces/court.tres")
	_wall(Vector3.DOWN * 0.5, Vector3(60, 1, 80), 0.0, floor_)
	_wall(Vector3.UP * (HALL.y + 0.5), Vector3(60, 1, 80), 0.0, _netting)
	add_child(floor_)
	_emblem()  # before the floor, so that what it hides is not drawn
	_floor()
	_markings()
	for z: float in [-1.0, 1.0]:
		_goal(z * SIZE.y / 2.0, GOAL, PALE, RED)
	_fence()
	_benches()
	for side: Array in [[0.0, SIZE.y], [PI / 2.0, SIZE.x], [PI, SIZE.y], [-PI / 2.0, SIZE.x]]:
		_stand(side[0], side[1])
	_hall()
	var mesh := _show()
	for part: Array in [[_ground, FLOOR], [_marks, preload("res://assets/materials/marking.tres")], [_boards, LED], [_people, PEOPLE]]:
		part[0].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
	announce(&"", 0.0)
	cheer(0.0)


## Everybody in the stands with something to cheer about: how many get up, 0..1.
func cheer(share: float, seconds := 3.5) -> void:
	if _excited:
		_excited.kill()
	PEOPLE.set_shader_parameter(&"cheer", share)
	if share > 0.0:
		_excited = create_tween()
		_excited.tween_interval(seconds * 0.6)
		_excited.tween_property(PEOPLE, ^"shader_parameter/cheer", 0.0, seconds * 0.4)


## One of SHOWS on all boards for a while.
func announce(what: StringName, seconds := 5.0) -> void:
	if _announcing:
		_announcing.kill()
	for m: ShaderMaterial in [LED, FLOOR]:
		m.set_shader_parameter(&"announced", SHOWS.get(what, -1))
	if what in SHOWS:
		_announcing = create_tween()
		_announcing.tween_callback(announce.bind(&"", 0.0)).set_delay(seconds)


## Whether the ball is in one of the goals: -1 the far one, 1 the near one, 0 none.
static func scored(at: Vector3) -> int:
	var deep := absf(at.z) - SIZE.y / 2.0
	if deep < Football.RADIUS or deep > GOAL.z or absf(at.x) > GOAL.x / 2.0 or at.y > GOAL.y:
		return 0
	return 1 if at.z > 0.0 else -1


## Whether the ball has just gone past one of the goals so closely that the hall holds its breath.
static func missed(from: Vector3, to: Vector3) -> bool:
	var line := SIZE.y / 2.0
	if absf(from.z) >= line or absf(to.z) < line:
		return false
	var at := from.lerp(to, inverse_lerp(absf(from.z), absf(to.z), line))
	var wide := maxf(absf(at.x) - GOAL.x / 2.0, at.y - GOAL.y)
	return wide > 0.0 and wide < 0.6


## Pools of light under the lamps, dark beyond the boards, a little shade at their feet.
func _light(at: Vector3) -> float:
	var sum := 0.0
	for l: Vector2 in LAMPS:
		sum += 1.0 / (1.0 + Vector2(at.x, at.z).distance_squared_to(l) / 26.0)
	var out := maxf(absf(at.x) - SIZE.x / 2.0 - ROOM, absf(at.z) - SIZE.y / 2.0 - ROOM)
	var shade := 1.0 - 0.24 * smoothstep(-1.1, 0.0, out) * (1.0 - smoothstep(0.0, 0.3, at.y))
	return clampf(0.34 + sum * 0.28, 0.0, 1.0) * shade * (1.0 - 0.5 * smoothstep(0.1, 5.0, out)) * (1.0 - 0.8 * smoothstep(2.5, HALL.y, at.y))


func _floor() -> void:
	var w := SIZE.x / 2.0
	var l := SIZE.y / 2.0
	for x in range(-13, 13):
		for z in range(-23, 23):
			var inside := x >= -w and x < w and z >= -l and z < l
			var color := COURT if inside else APRON
			color = color.lightened(0.022) if (x + z) % 2 else color
			_tile([Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)], color)


func _tile(corners: Array[Vector2], color: Color, y := 0.0) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		var at := _on(corners[i], y)
		_ground.set_color(_lit(color, _light(at)))
		_ground.add_vertex(at)


## The ball of the logo, painted into the centre circle.
func _emblem() -> void:
	var disc := _arc(Vector2.ZERO, 3.0, 0.0, TAU, 96)
	var out := _arc(Vector2.ZERO, 2.3, 0.0, TAU, 60)
	var inner := _arc(Vector2.ZERO, 0.95, PI / 2.0, PI / 2.0 + TAU, 5)
	for i in 5:
		_tile([inner[i], inner[i + 1], Vector2.ZERO, Vector2.ZERO], AREA, 0.007)
		var way := inner[i].normalized()
		var side := way.orthogonal() * 0.13
		_tile([inner[i] - side, inner[i] + side, way * 2.31 + side, way * 2.31 - side], AREA, 0.007)
	for i in 60:
		_tile([out[i], out[i + 1], Vector2.ZERO, Vector2.ZERO], EMBLEM, 0.005)
	for i in 96:
		_tile([disc[i], disc[i + 1], Vector2.ZERO, Vector2.ZERO], AREA, 0.003)


func _markings() -> void:
	var w := SIZE.x / 2.0
	var l := SIZE.y / 2.0
	for x: float in [-w, w]:
		_line([Vector2(x, -l), Vector2(x, l)])
	for z: float in [-l, 0.0, l]:
		_line([Vector2(-w, z), Vector2(w, z)])
	_line(_arc(Vector2.ZERO, 3.0, 0.0, TAU, 96))
	_spot(Vector2.ZERO, 0.08)
	for s: float in [-1.0, 1.0]:
		var half := GOAL.x / 2.0
		var edge: Array[Vector2] = []  # six metres from the posts
		edge.append_array(_arc(Vector2(-half, s * l), 6.0, PI, PI + s * PI / 2.0, 32))
		edge.append_array(_arc(Vector2(half, s * l), 6.0, s * -PI / 2.0, 0.0, 32))
		var middle := Vector2(0, s * l)
		for i in edge.size() - 1:
			_tile([edge[i], edge[i + 1], middle, middle], AREA, 0.006)
		_line(edge)
		_spot(Vector2(0, s * (l - 6.0)), 0.08)
		_spot(Vector2(0, s * (l - 10.0)), 0.08)
		for x: float in [-w, w]:
			var from := (0.0 if x < 0.0 else PI / 2.0) if s < 0.0 else (-PI / 2.0 if x < 0.0 else PI)
			_line(_arc(Vector2(x, s * l), 0.5, from, from + PI / 2.0, 5))
			_line([Vector2(x - 0.4, s * 5.0), Vector2(x + 0.4, s * 5.0)])  # substitutions


static func _on(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _arc(middle: Vector2, radius: float, from: float, to: float, steps: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in steps + 1:
		out.append(middle + Vector2.from_angle(lerpf(from, to, float(i) / steps)) * radius)
	return out


func _line(points: Array[Vector2]) -> void:
	const HALF := 0.045
	for i in points.size() - 1:
		var way := (points[i + 1] - points[i]).normalized()
		var side := way.orthogonal()
		var a := points[i] - way * HALF
		var b := points[i + 1] + way * HALF
		var steps := ceili(a.distance_to(b) / 2.0)  # the light on it changes along the way, and so does its width in pixels
		for k in steps:
			var p := a.lerp(b, float(k) / steps)
			var q := a.lerp(b, float(k + 1) / steps)
			_mark([p - side * HALF, q - side * HALF, q + side * HALF, p + side * HALF], side, [-1.0, -1.0, 1.0, 1.0], HALF * 2.0)


func _mark(corners: Array[Vector2], across: Vector2, ends: Array[float], width: float) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		var at := _on(corners[i], 0.012)
		_marks.set_color(_lit(LINE, _light(at)))
		_marks.set_normal(_on(across, 0.0))
		_marks.set_uv(Vector2(width, ends[i]))
		_marks.add_vertex(at)


func _spot(at: Vector2, radius: float) -> void:
	var ring := _arc(at, radius, 0.0, TAU, 12)
	for i in 12:
		_face(_on(ring[i], 0.012), _on(ring[i + 1], 0.012), _on(at, 0.012), _on(at, 0.012), LINE)


## LED boards with a net above them.
func _fence() -> void:
	const CORNER := 3.0
	const GAP := 4.0  ## metres of net between two posts
	var w := SIZE.x / 2.0 + ROOM
	var l := SIZE.y / 2.0 + ROOM
	var ring: Array[Vector2] = [Vector2(-w, -l + CORNER), Vector2(-w + CORNER, -l), Vector2(w - CORNER, -l), Vector2(w, -l + CORNER), Vector2(w, l - CORNER), Vector2(w - CORNER, l), Vector2(-w + CORNER, l), Vector2(-w, l - CORNER)]
	for i in 8:
		var a := ring[i]
		var b := ring[(i + 1) % 8]
		var way := b - a
		var turn := atan2(way.x, way.y)
		var middle := (a + b) / 2.0
		_wall(_on(middle, BOARD / 2.0), Vector3(0.12, BOARD, way.length() + 0.1), turn)
		_wall(_on(middle, (BOARD + HALL.y) / 2.0), Vector3(0.12, HALL.y - BOARD, way.length() + 0.1), turn, _netting)
		var n := roundi(way.length() / GAP)
		for k in n:
			var from := a + way * k / n
			var to := a + way * (k + 1) / n
			_net(_on(from, BOARD), _on(to, BOARD), _on(to, FENCE), _on(from, FENCE), NETTING, 0.5)
		_box(_on(middle, BOARD / 2.0) - _on(way.normalized().orthogonal(), 0.0) * -0.06, Vector3(0.10, BOARD, way.length() + 0.08), turn, NAVY)
		_screen(a, b, 0.05, BOARD - 0.03)
		_box(_on(middle, BOARD), Vector3(0.2, 0.05, way.length() + 0.08), turn, STEEL)
	for x: float in [-w, w]:  # posts of the net
		for z in range(-20, 21, 8):
			_box(Vector3(x + signf(x) * 0.16, FENCE / 2.0, z), Vector3(0.07, FENCE, 0.07), 0.0, STEEL)


## A LED board from a to b, to be read from its left when walking that way.
func _screen(a: Vector2, b: Vector2, low: float, high: float, light := 1.0) -> void:
	var way := (b - a).normalized()
	var front := Vector2(-way.y, way.x) * 0.01
	for c: Array in [[a, 0.0], [b, 1.0], [b, 0.0], [a, 0.0], [a, 1.0], [b, 1.0]]:
		var at: Vector2 = c[0]
		_boards.set_uv(Vector2(at.dot(way), c[1]))
		_boards.set_color(Color.WHITE * light)
		_boards.add_vertex(_on(at + front, lerpf(low, high, c[1])))


func _benches() -> void:
	for z: float in [-5.5, 5.5]:
		_box(Vector3(12.35, BENCH - 0.03, z), Vector3(0.42, 0.06, 3.4), 0.0, PALE.darkened(0.2))
		for k: float in [-1.4, 0.0, 1.4]:
			_box(Vector3(12.35, BENCH / 2.0 - 0.03, z + k), Vector3(0.36, BENCH - 0.06, 0.06), 0.0, NAVY)
		_wall(Vector3(12.35, BENCH / 2.0, z), Vector3(0.42, BENCH, 3.4))


## Steps with people on one side of the pitch, `turn` 0 = left of it.
func _stand(turn: float, length: float) -> void:
	const DEEP := 0.9
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + roundi(turn * 10.0)
	var t := Transform3D(Basis(Vector3.UP, -turn), Vector3.ZERO)
	var front := (SIZE.x if length == SIZE.y else SIZE.y) / 2.0 + ROOM + 2.0
	_box(t * Vector3(-front + 0.05, 0.65, 0), Vector3(0.1, 1.3, length + 0.4), -turn, NAVY)
	_box(t * Vector3(-front + 0.05, 1.32, 0), Vector3(0.14, 0.05, length + 0.4), -turn, STEEL)
	for row in ROWS:
		var x := -front - DEEP * (row + 0.5)
		var y := 0.7 + 0.48 * row
		_box(t * Vector3(x, y / 2.0, 0), Vector3(DEEP, y, length), -turn, STEPS[row % 2])
		var seats := floori(length / SEAT)
		for i in seats:
			if i % 14 == 13:
				continue  # stairs
			var at := t * Vector3(x + 0.1, y, (i - (seats - 1) / 2.0) * SEAT)
			var who := rng.randi() % 15 if rng.randf() < FULL else 15
			var data := Color(who / 15.0, rng.randf(), (0.66 - 0.075 * row) * rng.randf_range(0.88, 1.0))
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				_people.set_color(data)
				_people.set_uv(corner)
				_people.add_vertex(at)


## Walls that lose themselves in the dark, and the lamps under the roof.
func _hall() -> void:
	for y in 6:
		var low := y * HALL.y / 6.0
		var high := low + HALL.y / 6.0
		for s: float in [-1.0, 1.0]:
			for k in 8:
				var a := lerpf(-1.0, 1.0, k / 8.0)
				var b := lerpf(-1.0, 1.0, (k + 1) / 8.0)
				_face(Vector3(s * HALL.x, low, a * HALL.z), Vector3(s * HALL.x, low, b * HALL.z), Vector3(s * HALL.x, high, b * HALL.z), Vector3(s * HALL.x, high, a * HALL.z), WALL)
				_face(Vector3(a * HALL.x, low, s * HALL.z), Vector3(b * HALL.x, low, s * HALL.z), Vector3(b * HALL.x, high, s * HALL.z), Vector3(a * HALL.x, high, s * HALL.z), WALL)
	for s: float in [-1.0, 1.0]:
		_face(Vector3(-HALL.x, 0, s * HALL.z), Vector3(HALL.x, 0, s * HALL.z), Vector3(HALL.x, 0, s * 23.0), Vector3(-HALL.x, 0, s * 23.0), WALL, 0.7)
		_face(Vector3(s * HALL.x, 0, -23), Vector3(s * 13.0, 0, -23), Vector3(s * 13.0, 0, 23), Vector3(s * HALL.x, 0, 23), WALL, 0.7)
	var x := HALL.x - 0.1
	var z := HALL.z - 0.1
	for side: Array in [[Vector2(-x, z), Vector2(-x, -z)], [Vector2(-x, -z), Vector2(x, -z)], [Vector2(x, -z), Vector2(x, z)], [Vector2(x, z), Vector2(-x, z)]]:
		_screen(side[0], side[1], 5.6, 6.5, 0.45)
	for i in 5:
		_box(Vector3(0, LAMP_HEIGHT + 0.35, (i - 2) * 8.0), Vector3(HALL.x * 2.0, 0.22, 0.22), 0.0, STEEL)
	for l: Vector2 in LAMPS:
		_halo(Vector3(l.x, LAMP_HEIGHT + 0.6, l.y), 3.4)
		for k: float in [-0.55, 0.55]:
			_glow(Vector3(l.x + k, LAMP_HEIGHT, l.y), Vector2(0.45, 1.3))


## The air shines round a lamp.
func _halo(at: Vector3, radius: float) -> void:
	for i in 16:
		for ring: Array in [[0.0, 0.45, 0.42, 0.13], [0.45, 1.0, 0.13, 0.0]]:
			var a := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0)) * radius
			var b := Vector3(cos(TAU * (i + 1) / 16.0), 0, sin(TAU * (i + 1) / 16.0)) * radius
			for p: Array in [[a * ring[0], ring[2]], [a * ring[1], ring[3]], [b * ring[1], ring[3]], [a * ring[0], ring[2]], [b * ring[1], ring[3]], [b * ring[0], ring[2]]]:
				_faces.set_color(DARK.lerp(Color("cfd9e6"), p[1]))
				_faces.add_vertex(at + p[0])


func _glow(at: Vector3, half: Vector2) -> void:
	for p: Vector3 in [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, 0, half.y), Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y)]:
		_faces.set_color(Color("fdf6e6"))
		_faces.add_vertex(at + p)
