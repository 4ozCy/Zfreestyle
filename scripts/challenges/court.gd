class_name Court
extends StaticBody3D
## Boards and two small goals, put up for a duel and taken away again. z runs from the player's goal to the rival's.

const SIZE := Vector2(9.0, 14.0)
const GOAL := Vector3(1.7, 1.0, 0.8)  ## width, height, depth
const BOARD := 0.62
const FENCE := 4.0  ## the ball does not fly over the boards; higher than anybody gets it
const CORNER := 1.3
const NET := preload("res://assets/materials/net.tres")
const NAVY := Color("232c3b")
const PALE := Color("e9ebea")

var _paint := {}  ## colour -> SurfaceTool


func _init() -> void:
	collision_layer = 32 | 64  # stops ball and bodies, not the camera
	collision_mask = 0
	var wood := Surface.new()
	wood.step = Surface.Step.WOOD
	wood.bounce = 0.55
	wood.friction = 0.4
	physics_material_override = wood


func _ready() -> void:
	var w := SIZE.x / 2.0
	var l := SIZE.y / 2.0
	var g := GOAL.x / 2.0
	for z: float in [-1.0, 1.0]:
		var corner: Array[Vector2] = [Vector2(-w, l - CORNER), Vector2(-w + CORNER, l), Vector2(-g, l), Vector2(g, l), Vector2(w - CORNER, l), Vector2(w, l - CORNER)]
		for i in 5:
			if i != 2:
				_board(corner[i] * Vector2(1, z), corner[i + 1] * Vector2(1, z))
		_goal(z, Ui.ACCENT if z > 0.0 else PALE)
	for x: float in [-w, w]:
		_board(Vector2(x, -l + CORNER), Vector2(x, l - CORNER))
	_box(Vector3(0, 0.012, 0), Vector3(SIZE.x, 0.012, 0.07), 0.0, PALE)
	var mesh := ArrayMesh.new()
	for color: Color in _paint:
		(_paint[color] as SurfaceTool).commit(mesh)
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	_paint.clear()
	var show := MeshInstance3D.new()
	show.mesh = mesh
	add_child(show)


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


func _goal(side: float, color: Color) -> void:
	var z := side * SIZE.y / 2.0
	var back := z + side * GOAL.z
	var half := GOAL.x / 2.0
	for x: float in [-half, half]:
		_box(Vector3(x, GOAL.y / 2.0, z), Vector3(0.08, GOAL.y, 0.08), 0.0, color)
		_box(Vector3(x, 0.03, (z + back) / 2.0), Vector3(0.05, 0.05, GOAL.z), 0.0, color)
		_wall(Vector3(x * 1.04, GOAL.y / 2.0, (z + back) / 2.0), Vector3(0.06, GOAL.y, GOAL.z), 0.0)
	_box(Vector3(0, GOAL.y, z), Vector3(GOAL.x + 0.08, 0.08, 0.08), 0.0, color)
	_box(Vector3(0, 0.03, back), Vector3(GOAL.x, 0.05, 0.05), 0.0, color)
	_box(Vector3(0, 0.014, z), Vector3(GOAL.x, 0.012, 0.09), 0.0, color)
	_wall(Vector3(0, GOAL.y / 2.0, back + side * 0.2), Vector3(GOAL.x, GOAL.y, 0.4), 0.0)
	_wall(Vector3(0, (GOAL.y + FENCE) / 2.0, z + side * GOAL.z / 2.0), Vector3(GOAL.x, FENCE - GOAL.y, GOAL.z), 0.0)
	var net := SurfaceTool.new()
	net.begin(Mesh.PRIMITIVE_TRIANGLES)
	net.set_normal(Vector3.UP)
	net.set_color(PALE)
	var top_l := Vector3(-half, GOAL.y, z)
	var top_r := Vector3(half, GOAL.y, z)
	var low_l := Vector3(-half, 0.02, back)
	var low_r := Vector3(half, 0.02, back)
	_quad(net, top_l, top_r, low_r, low_l)
	for x: float in [-half, half]:
		for p: Vector3 in [Vector3(x, GOAL.y, z), Vector3(x, 0.02, z), Vector3(x, 0.02, back)]:
			net.set_uv(Vector2(p.z, p.y))
			net.add_vertex(p)
	var show := MeshInstance3D.new()
	show.mesh = net.commit()
	show.material_override = NET
	add_child(show)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_uv(Vector2(p.x, p.distance_to(Vector3(p.x, a.y, a.z))))
		st.add_vertex(p)


func _box(at: Vector3, size: Vector3, turn: float, color: Color) -> void:
	if not _paint.has(color):
		_paint[color] = SurfaceTool.new()
		_paint[color].begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = size
	_paint[color].append_from(box, 0, Transform3D(Basis(Vector3.UP, turn), at))


func _wall(at: Vector3, size: Vector3, turn: float) -> void:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	c.transform = Transform3D(Basis(Vector3.UP, turn), at)
	add_child(c)
