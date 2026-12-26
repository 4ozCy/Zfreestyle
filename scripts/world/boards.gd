class_name Boards
extends StaticBody3D
## Builds a place to play out of plain painted shapes: one mesh with the light baked into its colours, one of thin lines
## for the nets, and the shapes the ball and the people run into.

const MATERIAL := preload("res://assets/materials/paint.tres")
const NAVY := Color("232c3b")
const PALE := Color("e9ebea")
const RED := Color("c8452f")
const DARK := Color("0d1219")  ## what everything sinks into where no light reaches

var _faces := SurfaceTool.new()
var _lines := SurfaceTool.new()
var _netting := StaticBody3D.new()  ## takes the pace off the ball


func _init() -> void:
	collision_layer = 32 | 64  # stops ball and bodies, not the camera
	collision_mask = 0
	physics_material_override = preload("res://assets/materials/surfaces/board.tres")
	_netting.collision_layer = 32 | 64
	_netting.collision_mask = 0
	_netting.physics_material_override = preload("res://assets/materials/surfaces/net.tres")
	add_child(_netting)
	_faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lines.begin(Mesh.PRIMITIVE_LINES)


## Call it once everything is built.
func _show() -> ArrayMesh:
	var mesh := _faces.commit()
	mesh = _lines.commit(mesh)
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, MATERIAL)
	var show := MeshInstance3D.new()
	show.mesh = mesh
	show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(show)
	return mesh


## How bright it is somewhere, 0..1.
func _light(_at: Vector3) -> float:
	return 1.0


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, shade := 1.0) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		_faces.set_color(_lit(color, shade * _light(p)))
		_faces.add_vertex(p)


static func _lit(color: Color, light: float) -> Color:
	return DARK.lerp(color, light) if light < 1.0 else color


func _box(at: Vector3, size: Vector3, turn := 0.0, color := PALE) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn), at)
	var h := size / 2.0
	for side: Array in [[Vector3.UP, 1.0], [Vector3.RIGHT, 0.72], [Vector3.LEFT, 0.72], [Vector3.BACK, 0.84], [Vector3.FORWARD, 0.84]]:
		var n: Vector3 = side[0]
		var u := Vector3(n.y, n.z, n.x)
		var v := n.cross(u)
		_face(t * ((n - u - v) * h), t * ((n + u - v) * h), t * ((n + u + v) * h), t * ((n - u + v) * h), color, side[1])


## Netting between four corners, a line every `gap` metres.
func _net(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, gap: float) -> void:
	for way: Array in [[a, b, d, c], [a, d, b, c]]:  # from the first edge to the opposite one
		var n := ceili(maxf(way[0].distance_to(way[1]), way[2].distance_to(way[3])) / gap)
		for i in n + 1:
			for p: Vector3 in [way[0].lerp(way[1], float(i) / n), way[2].lerp(way[3], float(i) / n)]:
				_lines.set_color(color)
				_lines.add_vertex(p)


func _wall(at: Vector3, size: Vector3, turn := 0.0, body: Node3D = self) -> void:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	c.transform = Transform3D(Basis(Vector3.UP, turn), at)
	body.add_child(c)


## A goal whose line lies at z, open towards the middle. size: width, height, depth.
func _goal(z: float, size: Vector3, color: Color, stripes := color) -> void:
	var out := signf(z)
	var back := z + out * size.z
	var half := size.x / 2.0
	const POST := 0.08
	for x: float in [-half, half]:
		for i in 10:
			_box(Vector3(x, (i + 0.5) * size.y / 10.0, z), Vector3(POST, size.y / 10.0, POST), 0.0, stripes if i % 2 else color)
		_box(Vector3(x, 0.03, (z + back) / 2.0), Vector3(0.05, 0.05, size.z), 0.0, PALE)
		_wall(Vector3(x, size.y / 2.0, z), Vector3(POST, size.y, POST))
		_wall(Vector3(x * 1.03, size.y / 2.0, (z + back) / 2.0), Vector3(0.06, size.y, size.z), 0.0, _netting)
	var n := roundi(size.x / size.y * 10.0)
	for i in n:
		_box(Vector3((i + 0.5) * size.x / n - half, size.y, z), Vector3(size.x / n, POST, POST), 0.0, stripes if i % 2 else color)
	_box(Vector3(0, 0.03, back), Vector3(size.x, 0.05, 0.05))
	_wall(Vector3(0, size.y, z), Vector3(size.x, POST, POST))
	_wall(Vector3(0, size.y / 2.0, back + out * 0.2), Vector3(size.x, size.y, 0.4), 0.0, _netting)
	_wall(Vector3(0, size.y + 0.05, (z + back) / 2.0), Vector3(size.x, 0.06, size.z), 0.0, _netting)
	var bend := z + out * size.z * 0.45
	for x: float in [-half, half]:
		_net(Vector3(x, 0, z), Vector3(x, 0, back), Vector3(x, size.y, bend), Vector3(x, size.y, z), Color("8f9aa3"), 0.14)
	_net(Vector3(-half, size.y, z), Vector3(half, size.y, z), Vector3(half, size.y, bend), Vector3(-half, size.y, bend), Color("8f9aa3"), 0.14)
	_net(Vector3(-half, size.y, bend), Vector3(half, size.y, bend), Vector3(half, 0, back), Vector3(-half, 0, back), Color("9aa5ae"), 0.14)
