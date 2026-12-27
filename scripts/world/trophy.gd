class_name Trophy
extends MeshInstance3D
## The cup itself: one turned shape and two handles, standing on its foot.

const HIGH := 0.46
## radius and height, metres, from the foot up to the rim and down on the inside; the first four are the dark plinth
const SHAPE: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.082, 0.0), Vector2(0.082, 0.052), Vector2(0.074, 0.058), Vector2(0.062, 0.062), Vector2(0.056, 0.074), Vector2(0.024, 0.098),
	Vector2(0.016, 0.130), Vector2(0.030, 0.150), Vector2(0.018, 0.170), Vector2(0.030, 0.190), Vector2(0.078, 0.224), Vector2(0.106, 0.280), Vector2(0.116, 0.350), Vector2(0.124, 0.420),
	Vector2(0.136, HIGH), Vector2(0.126, HIGH), Vector2(0.108, 0.360), Vector2(0.070, 0.250), Vector2(0.0, 0.235)]
const PLINTH := 4
const AROUND := 28
const HANDLE: Array[Vector2] = [Vector2(0.112, 0.400), Vector2(0.160, 0.418), Vector2(0.196, 0.392), Vector2(0.198, 0.340), Vector2(0.168, 0.292), Vector2(0.128, 0.262), Vector2(0.086, 0.246)]
const THICK := 0.010

static var _made: ArrayMesh


func _init() -> void:
	if _made == null:
		_made = _build()
	mesh = _made


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turned := _fine(SHAPE.slice(PLINTH - 1))
	for part: Array in [[SHAPE.slice(0, PLINTH), 0.0], [turned, 1.0]]:
		var line: Array[Vector2] = part[0]
		st.set_color(Color(part[1], 0, 0))
		for i in line.size() - 1:
			st.set_smooth_group(1 if part[1] > 0.0 else 2 + i)
			for j in AROUND:
				var a := TAU * j / AROUND
				var b := TAU * (j + 1) / AROUND
				_face(st, _round(line[i], a), _round(line[i], b), _round(line[i + 1], b), _round(line[i + 1], a))
	st.set_smooth_group(1)
	var bow := _fine(HANDLE)
	for side: float in [-1.0, 1.0]:
		for i in bow.size() - 1:
			for j in 8:
				var ring: Array[Vector3] = []
				for at: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					var along := (bow[mini(at.x + 1, bow.size() - 1)] - bow[maxi(at.x - 1, 0)]).normalized()
					var out := Vector2(-along.y, along.x) * cos(TAU * at.y / 8.0) * THICK
					ring.append(Vector3((bow[at.x].x + out.x) * side, bow[at.x].y + out.y, sin(TAU * at.y / 8.0) * THICK * 1.5 * side))
				_face(st, ring[0], ring[1], ring[2], ring[3])
	st.generate_normals()
	st.index()
	var out := st.commit()
	out.surface_set_material(0, preload("res://assets/materials/gold.tres"))
	return out


## The same line with rounded corners.
static func _fine(line: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in line.size() - 1:
		for k in 3:
			out.append(line[i].cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, line.size() - 1)], k / 3.0))
	out.append(line[-1])
	return out


static func _round(p: Vector2, turn: float) -> Vector3:
	return Vector3(cos(turn) * p.x, p.y, sin(turn) * p.x)


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for t: Array in [[a, b, c], [a, c, d]]:
		if (t[1] - t[0]).cross(t[2] - t[0]).length_squared() > 1e-14:
			for v: Vector3 in t:
				st.add_vertex(v)
