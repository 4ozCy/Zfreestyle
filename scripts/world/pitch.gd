class_name Pitch
extends Boards
## The futsal hall, all of the map: a 40 by 20 metre pitch with two real goals, boards round it, a stand on one side.
## The long way is z. Built when the game starts, drawn in one go.

const SIZE := Vector2(20.0, 40.0)
const ROOM := 3.0  ## metres between the lines and the boards
const GOAL := Vector3(3.0, 2.0, 1.0)
const BOARD := 1.0
const FENCE := 6.0  ## top of the net above the boards; the ball stays in up to the roof
const HOME := Vector3(0, 0.05, 5.0)
const TOUCHLINE := Vector3(-11.4, 0.05, 2.0)  ## where the next rival warms up
const BENCH := 0.40
## Discs on the sheet that covers the far goal for shooting practice: x, y, z, radius.
const TARGETS := [[-1.0, 0.5, -19.94, 0.4], [0.0, 1.5, -19.94, 0.4], [1.0, 0.5, -19.94, 0.4], [-1.0, 1.5, -19.94, 0.4], [0.0, 0.5, -19.94, 0.4], [1.0, 1.5, -19.94, 0.4]]

const COURT := Color("2f7484")
const AREA := Color("286675")
const APRON := Color("b65a3c")
const LINE := Color("f2f4f1")
const WALL := Color("34475a")
const NETTING := Color("212c37")
const STEEL := Color("4a5a68")
const SEATS := [Color("3a4a5a"), Color("435565")]
const SHIRTS := [Color("8b4a3a"), Color("39606b"), Color("8a7a5c"), Color("4d5a68"), Color("6d6f73"), Color("2f3c49")]
const LAMPS := [Vector2(-5, -16), Vector2(-5, -8), Vector2(-5, 0), Vector2(-5, 8), Vector2(-5, 16), Vector2(5, -16), Vector2(5, -8), Vector2(5, 0), Vector2(5, 8), Vector2(5, 16)]
const LAMP_HEIGHT := 8.2
const HALL := Vector3(21.0, 10.5, 31.0)  ## from the middle to the walls, and up to the roof
const MARKING := preload("res://assets/materials/marking.tres")
const WORDS := ["ZFREESTYLE", "KEEP IT UP", "NUTMEG NIGHT", "ZFREESTYLE", "LEFT RIGHT LEFT", "BALL FIRST"]

var _marks := SurfaceTool.new()


func _ready() -> void:
	_marks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_ := StaticBody3D.new()
	floor_.collision_mask = 0
	floor_.physics_material_override = preload("res://assets/materials/surfaces/court.tres")
	_wall(Vector3.DOWN * 0.5, Vector3(60, 1, 80), 0.0, floor_)
	_wall(Vector3.UP * (HALL.y + 0.5), Vector3(60, 1, 80), 0.0, _netting)
	add_child(floor_)
	_floor()
	_markings()
	for z: float in [-1.0, 1.0]:
		_goal(z * SIZE.y / 2.0, GOAL, PALE, RED)
	_fence()
	_benches()
	_stand()
	_hall()
	_marks.commit(_show()).surface_set_material(2, MARKING)


## Whether the ball is in one of the goals: -1 the far one, 1 the near one, 0 none.
static func scored(at: Vector3) -> int:
	var deep := absf(at.z) - SIZE.y / 2.0
	if deep < Football.RADIUS or deep > GOAL.z or absf(at.x) > GOAL.x / 2.0 or at.y > GOAL.y:
		return 0
	return 1 if at.z > 0.0 else -1


## Pools of light under the lamps, dark beyond the boards, a little shade at their feet.
func _light(at: Vector3) -> float:
	var sum := 0.0
	for l: Vector2 in LAMPS:
		sum += 1.0 / (1.0 + Vector2(at.x, at.z).distance_squared_to(l) / 26.0)
	var out := maxf(absf(at.x) - SIZE.x / 2.0 - ROOM, absf(at.z) - SIZE.y / 2.0 - ROOM)
	var shade := 1.0 - 0.24 * smoothstep(-1.1, 0.0, out) * (1.0 - smoothstep(0.0, 0.3, at.y))
	return clampf(0.56 + sum * 0.24, 0.0, 1.0) * shade * (1.0 - 0.5 * smoothstep(0.1, 5.0, out)) * (1.0 - 0.8 * smoothstep(2.5, HALL.y, at.y))


func _floor() -> void:
	var w := SIZE.x / 2.0
	var l := SIZE.y / 2.0
	for x in range(-13, 13):
		for z in range(-23, 23):
			var inside := x >= -w and x < w and z >= -l and z < l
			var color := COURT if inside else APRON
			color = color.lightened(0.022) if (x + z) % 2 else color
			_face(Vector3(x, 0, z), Vector3(x + 1, 0, z), Vector3(x + 1, 0, z + 1), Vector3(x, 0, z + 1), color)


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
			_face(_on(edge[i], 0.006), _on(edge[i + 1], 0.006), _on(middle, 0.006), _on(middle, 0.006), AREA)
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


## Boards with a net above them. Every panel is painted, some have something to say.
func _fence() -> void:
	const PANEL := 4.0
	const CORNER := 3.0
	var w := SIZE.x / 2.0 + ROOM
	var l := SIZE.y / 2.0 + ROOM
	var ring: Array[Vector2] = [Vector2(-w, -l + CORNER), Vector2(-w + CORNER, -l), Vector2(w - CORNER, -l), Vector2(w, -l + CORNER), Vector2(w, l - CORNER), Vector2(w - CORNER, l), Vector2(-w + CORNER, l), Vector2(-w, l - CORNER)]
	var said := 0
	for i in 8:
		var a := ring[i]
		var way := ring[(i + 1) % 8] - a
		var turn := atan2(way.x, way.y)
		var middle := a + way / 2.0
		_wall(_on(middle, BOARD / 2.0), Vector3(0.12, BOARD, way.length() + 0.1), turn)
		_wall(_on(middle, (BOARD + HALL.y) / 2.0), Vector3(0.12, HALL.y - BOARD, way.length() + 0.1), turn, _netting)
		var n := roundi(way.length() / PANEL)
		for k in n:
			var from := a + way * k / n
			var to := a + way * (k + 1) / n
			_net(_on(from, BOARD), _on(to, BOARD), _on(to, FENCE), _on(from, FENCE), NETTING, 0.5)
			var at := a + way * ((k + 0.5) / n)
			var color: Color = NAVY if n == 1 or k % 3 == 1 else APRON.darkened(0.25) if k % 3 == 0 else PALE.darkened(0.1)
			_box(_on(at, BOARD / 2.0), Vector3(0.08, BOARD, way.length() / n - 0.02), turn, color)
			if n > 1 and k % 3 == 1:
				var face := Basis(Vector3.UP, turn - PI / 2.0)
				_write(WORDS[said % WORDS.size()], Transform3D(face, _on(at, BOARD / 2.0) + face.z * 0.045), 0.46, PALE)
				said += 1
		_box(_on(middle, BOARD + 0.02), Vector3(0.13, 0.05, way.length() + 0.05), turn, PALE)
	for x: float in [-w, w]:  # posts of the net
		for z in range(-20, 21, 8):
			_box(Vector3(x + signf(x) * 0.1, FENCE / 2.0, z), Vector3(0.07, FENCE, 0.07), 0.0, STEEL)


## Letters as a flat mesh, read from +z of `at`.
func _write(text: String, at: Transform3D, height: float, color: Color) -> void:
	var t := TextMesh.new()
	t.font = preload("res://assets/fonts/barlow-condensed-bold.ttf")
	t.text = text
	t.font_size = 32
	t.pixel_size = height / 23.0
	t.depth = 0.0
	t.curve_step = 6.0
	var a := t.get_mesh_arrays()
	for i: int in a[Mesh.ARRAY_INDEX]:
		var p: Vector3 = at * (a[Mesh.ARRAY_VERTEX][i] as Vector3)
		_faces.set_color(_lit(color, _light(p)))
		_faces.add_vertex(p)


func _benches() -> void:
	for z: float in [-5.5, 5.5]:
		_box(Vector3(12.35, BENCH - 0.03, z), Vector3(0.42, 0.06, 3.4), 0.0, PALE.darkened(0.2))
		for k: float in [-1.4, 0.0, 1.4]:
			_box(Vector3(12.35, BENCH / 2.0 - 0.03, z + k), Vector3(0.36, BENCH - 0.06, 0.06), 0.0, NAVY)
		_wall(Vector3(12.35, BENCH / 2.0, z), Vector3(0.42, BENCH, 3.4))


## Four rows with people who are only shapes in the dark.
func _stand() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for row in 4:
		var x := -15.6 - row * 0.95
		var y := 0.45 * (row + 1)
		_box(Vector3(x, y / 2.0, 0), Vector3(0.95, y, 38.0), 0.0, SEATS[row % 2])
		for seat in 56:
			var z := -18.6 + seat * 0.67
			_box(Vector3(x - 0.12, y + 0.17, z), Vector3(0.4, 0.05, 0.46), 0.0, SEATS[1].lightened(0.12))
			if rng.randf() < 0.34:
				var shirt: Color = SHIRTS[rng.randi() % SHIRTS.size()]
				var lean := rng.randf_range(-0.04, 0.10)
				_box(Vector3(x + 0.12, y + 0.24, z), Vector3(0.44, 0.15, 0.32), 0.0, WALL)
				_box(Vector3(x + 0.30, y - 0.02, z), Vector3(0.12, 0.42, 0.30), 0.0, WALL)
				_box(Vector3(x - 0.14 + lean, y + 0.52, z), Vector3(0.24, 0.52, 0.40), 0.0, shirt)
				_box(Vector3(x - 0.10 + lean * 1.8, y + 0.92, z), Vector3(0.19, 0.24, 0.17), 0.0, [Color("b98a68"), Color("6e4a36"), Color("d7ab88")][rng.randi() % 3])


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
		_write("ZFREESTYLE", Transform3D(Basis(Vector3.UP, 0.0 if s < 0.0 else PI), Vector3(0, 5.6, s * (HALL.z - 0.05))), 2.6, LINE)
	for l: Vector2 in LAMPS:
		for k: float in [-0.55, 0.55]:
			_glow(Vector3(l.x + k, LAMP_HEIGHT, l.y), Vector2(0.45, 1.3))


func _glow(at: Vector3, half: Vector2) -> void:
	for p: Vector3 in [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, 0, half.y), Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y)]:
		_faces.set_color(Color("fdf6e6"))
		_faces.add_vertex(at + p)
