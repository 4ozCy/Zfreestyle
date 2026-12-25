extends SceneTree
## Assembles scenes/world/city.scn from assets/environment/{city,props}.glb and city.json.
## Run: godot -s tools/build_world.gd (after tools/build_world.py and an import). Not --headless: the dummy
## renderer forgets MultiMesh transforms.

const CHUNK := 48.0
## Metres at which small things stop being drawn; everything else follows its size.
const NEAR_ONLY := {"flowers": 70, "grass_tuft": 60, "towel1": 80, "towel2": 80, "towel3": 80, "cone": 80, "bin": 90, "crate": 110}

var city: Node3D
var library: Node
var data: Dictionary


func own(node: Node, title: String, parent: Node = null) -> Node:
	node.name = title
	(parent if parent else city).add_child(node, true)
	node.owner = city
	return node


func _initialize() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/environment/city.json"))
	city = Node3D.new()
	city.name = "City"
	var blocks: Node3D = load("res://assets/environment/city.glb").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	own(blocks, "Blocks")
	library = load("res://assets/environment/props.glb").instantiate()
	place_props()
	add_colliders()
	add_occluders()
	add_lights()
	add_moving_parts()
	add_crowd()
	var ps := PackedScene.new()
	ps.pack(city)
	print("city.scn ", error_string(ResourceSaver.save(ps, "res://scenes/world/city.scn", ResourceSaver.FLAG_COMPRESS)))
	quit()


func place_props() -> void:
	var groups := {}
	for d: Dictionary in data.props:
		var at := Vector3(d.p[0], d.p[1], d.p[2])
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(d.yaw)).scaled(Vector3.ONE * d.scale), at)
		var key := [d.prop, Vector2i((Vector2(at.x, at.z) / CHUNK).round())]
		groups.get_or_add(key, []).append(t)
	var holder := own(Node3D.new(), "Props")
	for key: Array in groups:
		var mesh: Mesh = library.get_node(key[0]).mesh
		var origin := Vector3(key[1].x, 0, key[1].y) * CHUNK
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = groups[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, groups[key][i].translated(-origin))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.position = origin
		var size := mesh.get_aabb().size.length()
		node.visibility_range_end = NEAR_ONLY.get(key[0], clampf(60.0 + size * 32.0, 90.0, 420.0)) + CHUNK * 0.5
		node.visibility_range_end_margin = 8.0
		if size < 0.9:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		own(node, "%s_%d_%d" % [key[0], key[1].x, key[1].y], holder)


func add_colliders() -> void:
	var solids: Array = data.solids.duplicate()
	for d: Dictionary in data.props:
		var turn := Basis(Vector3.UP, deg_to_rad(d.yaw))
		for s: Dictionary in data.prop_solids.get(d.prop, []):
			var c := s.duplicate(true)
			c.at = Transform3D(turn, Vector3(d.p[0], d.p[1], d.p[2]))
			c.k = d.scale
			solids.append(c)
	var bodies := {}
	var holder := own(Node3D.new(), "Colliders")
	for s: Dictionary in solids:
		var key := "%s_%d" % [s.surface, s.layer]
		if not bodies.has(key):
			var b := StaticBody3D.new()
			b.collision_layer = int(s.layer)
			b.collision_mask = 0
			b.physics_material_override = load("res://assets/materials/surfaces/%s.tres" % s.surface)
			bodies[key] = own(b, key.to_pascal_case(), holder)
		var node := CollisionShape3D.new()
		var at: Transform3D = s.get("at", Transform3D.IDENTITY)
		var k: float = s.get("k", 1.0)
		var points: PackedVector3Array = []
		if s.has("p"):
			for i in range(0, s.p.size(), 3):
				points.append(Vector3(s.p[i], s.p[i + 1], s.p[i + 2]) * k)
		else:
			var b: Array = s.b
			at *= Transform3D(Basis(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), Vector3(b[6], b[7], b[8])).orthonormalized(), Vector3(s.c[0], s.c[1], s.c[2]) * k)
		match s.shape:
			"box":
				node.shape = BoxShape3D.new()
				node.shape.size = Vector3(s.s[0], s.s[1], s.s[2]) * k
			"cylinder":
				node.shape = CylinderShape3D.new()
				node.shape.radius = s.r * k
				node.shape.height = s.h * k
			"hull":
				node.shape = ConvexPolygonShape3D.new()
				node.shape.points = points
			"mesh":
				node.shape = ConcavePolygonShape3D.new()
				node.shape.set_faces(points)
				node.shape.backface_collision = true
		node.transform = at
		own(node, "Shape", bodies[key])


## Buildings hide what is behind them.
func add_occluders() -> void:
	var holder := own(Node3D.new(), "Occluders")
	for s: Dictionary in data.solids:
		if s.shape == "box" and s.layer == 1 and minf(s.s[0], s.s[2]) > 6.0 and s.s[1] > 6.0 and s.s[0] < 60.0:
			var o := OccluderInstance3D.new()
			var box := BoxOccluder3D.new()
			box.size = Vector3(s.s[0], s.s[1], s.s[2]) - Vector3(0.6, 0.8, 0.6)
			o.occluder = box
			o.position = Vector3(s.c[0], s.c[1], s.c[2])
			own(o, "Occluder", holder)


func add_lights() -> void:
	var holder := own(Node3D.new(), "Lights")
	var spots: Array = data.lights.duplicate()
	for d: Dictionary in data.props:
		if d.prop == "lamp":
			var head := Basis(Vector3.UP, deg_to_rad(d.yaw)) * Vector3(0.85, 4.1, 0)
			spots.append([d.p[0] + head.x, d.p[1] + head.y, d.p[2] + head.z, 1.7, 10.0, "ffcb8f"])
	for l: Array in spots:
		var o := OmniLight3D.new()
		o.position = Vector3(l[0], l[1], l[2])
		o.light_energy = l[3]
		o.omni_range = l[4]
		o.omni_attenuation = 1.3
		o.light_color = Color(l[5])
		o.light_specular = 0.3
		o.distance_fade_enabled = true
		o.distance_fade_begin = 32.0
		o.distance_fade_length = 12.0
		o.visible = false
		o.set_meta("energy", l[3])
		o.add_to_group("night_light", true)
		own(o, "Light", holder)


func part(prop: String, title: String, parent: Node, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = library.get_node(prop).mesh
	m.position = at
	return own(m, title, parent)


func add_moving_parts() -> void:
	var w: Array = data.wheel
	var wheel := Node3D.new()
	wheel.set_script(load("res://scripts/world/ferris_wheel.gd"))
	wheel.position = Vector3(w[0], w[1], w[2])
	own(wheel, "FerrisWheel")
	part("wheel_rim", "Rim", wheel)
	for i in 12:
		var a := TAU * i / 12.0
		part(["cabin_coral", "cabin_teal", "cabin_sun"][i % 3], "Cabin", wheel, Vector3(cos(a), sin(a), 0) * float(w[3]))
	var gate := StaticBody3D.new()
	gate.set_script(load("res://scripts/world/rooftop_gate.gd"))
	gate.position = Vector3(56.45, 0.08, -55.2)
	gate.physics_material_override = load("res://assets/materials/surfaces/metal.tres")
	own(gate, "RooftopGate")
	part("gate", "Mesh", gate)
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(2.6, 2.7, 0.16)
	c.position.y = 1.35
	own(c, "Shape", gate)


func add_crowd() -> void:
	var crowd := Node3D.new()
	crowd.set_script(load("res://scripts/world/crowd.gd"))
	crowd.spots = data.crowd
	crowd.walks = data.walks
	own(crowd, "Crowd")
