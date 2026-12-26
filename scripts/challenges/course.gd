class_name Course
extends Node3D
## Shows what the running objective needs in the world: gates with the next one lit, the area ring, the targets left.

## Covers the far goal for shooting practice.
class Sheet extends Boards:
	func _ready() -> void:
		var at := Vector3(0, Pitch.GOAL.y / 2.0, -Pitch.SIZE.y / 2.0)
		_box(at, Vector3(Pitch.GOAL.x, Pitch.GOAL.y, 0.08), 0.0, NAVY)
		_wall(at, Vector3(Pitch.GOAL.x, Pitch.GOAL.y, 0.08))
		_show()


const LIT := Color("ffa02e")
const DIM := Color("7d8a96")

var _objective: Objective
var _parts: Array[Node3D] = []
var _materials := {}
var _drawn := -1.0


func present(objective: Objective, challenge: Challenge) -> void:
	clear()
	_objective = objective
	if objective is Objective.Gates:
		for i in objective.points.size():
			_parts.append(_gate(objective.gate(i), objective.width))
	elif objective is Objective.Targets:
		add_child(Sheet.new())
		for t: Array in objective.points:
			var ring := _mesh(_torus(t[3] + 0.03, 0.035), LIT)
			ring.position = Vector3(t[0], t[1], t[2])
			ring.rotation.x = PI / 2
			_parts.append(ring)
	if challenge.area > 0.0:
		var ring := _mesh(_torus(challenge.area, 0.03), LIT)
		ring.position = challenge.at
		ring.set_meta("area", true)
	_refresh()


func clear() -> void:
	_objective = null
	_parts.clear()
	for c in get_children():
		c.queue_free()


func _process(_delta: float) -> void:
	if _objective and _objective.progress != _drawn:
		if _objective.progress > _drawn and not _parts.is_empty():
			Sound.play(&"gate", 1.0, 2.0 ** (mini(int(_objective.progress), 12) / 24.0))
		_refresh()


func _refresh() -> void:
	_drawn = _objective.progress
	for i in _parts.size():
		if _objective is Objective.Gates:
			var next := int(_objective.progress)
			_parts[i].visible = i >= next and i < next + 3
			_paint(_parts[i], LIT if i == next else DIM)
		elif _objective is Objective.Targets:
			_parts[i].visible = _objective.any or not i in _objective.down


func _gate(t: Transform3D, width: float) -> Node3D:
	var g := Node3D.new()
	add_child(g)
	g.global_transform = t
	for s: float in [-0.5, 0.5]:
		var post := CylinderMesh.new()
		post.top_radius = 0.045
		post.bottom_radius = 0.06
		post.height = 1.5
		post.radial_segments = 8
		var m := _mesh(post, DIM, g)
		m.position = Vector3(s * width, 0.75, 0)
	var line := BoxMesh.new()
	line.size = Vector3(width, 0.012, 0.14)
	_mesh(line, DIM, g).position.y = 0.012
	for i in 2:  # chevrons point the way
		var arrow := PrismMesh.new()
		arrow.size = Vector3(0.5, 0.42, 0.012)
		var a := _mesh(arrow, DIM, g)
		a.rotation.x = PI / 2
		a.position = Vector3(0, 0.015, 0.45 + i * 0.5)
	return g


func _torus(radius: float, thickness: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = radius - thickness
	t.outer_radius = radius + thickness
	t.rings = 48
	t.ring_segments = 6
	return t


func _mesh(mesh: Mesh, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = _material(color)
	parent.add_child(m)
	return m


func _paint(part: Node3D, color: Color) -> void:
	for m: MeshInstance3D in part.get_children():
		m.material_override = _material(color)


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		_materials[color] = m
	return _materials[color]
