extends SceneTree
## Assembles scenes/world/city.scn from assets/environment/{city,props}.glb and city.json.
## Run: godot --headless -s tools/build_world.gd (after tools/build_world.py and an import).

const SHADE := "Shade"
## layer -> tile size, pieces thinner than this belong here (for Shade: are left out), distance at which it stops being drawn
const LAYERS := {"Base": [48.0, INF, INF], "Middle": [32.0, 0.35, 105.0], "Fine": [32.0, 0.12, 50.0], SHADE: [24.0, 0.14, INF]}
## Metres at which small props stop being drawn, whatever their pieces measure.
const NEAR_ONLY := {"flowers": 50, "grass_tuft": 50, "towel1": 105, "towel2": 105, "towel3": 105, "cone": 105, "bin": 105, "crate": 105}

var city: Node3D
var library: Node
var data: Dictionary
var tiles := {}  ## [layer, tile] -> material -> SurfaceTool
var dark := StandardMaterial3D.new()  ## of the shadow meshes


func own(node: Node, title: String, parent: Node = null) -> Node:
	node.name = title
	(parent if parent else city).add_child(node, true)
	node.owner = city
	return node


func _initialize() -> void:
	await process_frame  # routes are measured inside the tree
	data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/environment/city.json"))
	city = Node3D.new()
	city.name = "City"
	library = load("res://assets/environment/props.glb").instantiate()
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_scenery()
	add_colliders()
	add_occluders()
	add_lights()
	add_moving_parts()
	add_crowd()
	var ps := PackedScene.new()
	ps.pack(city)
	print("city.scn ", error_string(ResourceSaver.save(ps, "res://scenes/world/city.scn", ResourceSaver.FLAG_COMPRESS)))
	quit()


## The city and its props as one mesh per tile: phones choke on many small draws. Connected pieces are sorted by how
## thick they are, so rails and slats are only drawn up close, and shadows get their own meshes without them.
func add_scenery() -> void:
	var blocks: Node3D = load("res://assets/environment/city.glb").instantiate()
	for m: MeshInstance3D in blocks.get_children():
		_add(m.mesh, m.transform, INF, true)
	for d: Dictionary in data.props:
		var mesh: Mesh = library.get_node(d.prop).mesh
		var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(d.yaw)).scaled(Vector3.ONE * d.scale), Vector3(d.p[0], d.p[1], d.p[2]))
		_add(mesh, turn, NEAR_ONLY.get(d.prop, INF), mesh.get_aabb().size.length() >= 0.9)
	var holder := own(Node3D.new(), "Scenery")
	for key: Array in tiles:
		var layer: Array = LAYERS[key[0]]
		var mesh := ArrayMesh.new()
		for material: Material in tiles[key]:
			var tool: SurfaceTool = tiles[key][material]
			tool.index()
			tool.optimize_indices_for_cache()
			tool.commit(mesh, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if key[0] != SHADE else 0)
			mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = Vector3(key[1].x, 0, key[1].y) * float(layer[0])
		if layer[2] < INF:
			node.visibility_range_end = layer[2] + layer[0] * 0.5
			node.visibility_range_end_margin = 6.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if key[0] == SHADE else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		own(node, key[0], holder)


func _add(mesh: Mesh, at: Transform3D, reach: float, shades: bool) -> void:
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		var arrays := mesh.surface_get_arrays(i)
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var local: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var points := at * local
		var boxes := _pieces(points, index)
		var normals := at.basis.orthonormalized()
		var plant := material.resource_path.ends_with("foliage.tres")
		var solid := not material.resource_path.ends_with("net.tres")
		for k in range(0, index.size(), 3):
			var middle := (points[index[k]] + points[index[k + 1]] + points[index[k + 2]]) / 3.0
			var box := boxes[k / 3]
			var size := box.x + box.y + box.z - box[box.min_axis_index()] - box[box.max_axis_index()]
			var title := "Base"
			for l: String in ["Middle", "Fine"]:
				if size < LAYERS[l][1] or reach <= LAYERS[l][2]:
					title = l
			var offset := Vector3.ZERO
			var tool := _tool(title, middle, material)
			offset = _origin(title, middle)
			for n in 3:
				var v := index[k + n]
				tool.set_normal(normals * arrays[Mesh.ARRAY_NORMAL][v])
				tool.set_color(arrays[Mesh.ARRAY_COLOR][v])
				tool.set_uv(arrays[Mesh.ARRAY_TEX_UV][v])
				tool.set_uv2(Vector2(local[v].y, 0) if plant else arrays[Mesh.ARRAY_TEX_UV2][v])  # plants sway more the higher above their foot
				tool.add_vertex(points[v] - offset)
			if shades and solid and size > LAYERS[SHADE][1] and box.y > 0.16:  # paving has nothing to throw a shadow on
				tool = _tool(SHADE, middle, dark)
				offset = _origin(SHADE, middle)
				for n in 3:
					tool.add_vertex((points[index[k + n]] - offset).snappedf(0.004))


func _origin(layer: String, at: Vector3) -> Vector3:
	return (Vector3(at.x, 0, at.z) / LAYERS[layer][0]).round() * LAYERS[layer][0]


func _tool(layer: String, at: Vector3, material: Material) -> SurfaceTool:
	var o: Vector3 = _origin(layer, at) / LAYERS[layer][0]
	var surfaces: Dictionary = tiles.get_or_add([layer, Vector2i(roundi(o.x), roundi(o.z))], {})
	if not surfaces.has(material):
		surfaces[material] = SurfaceTool.new()
		surfaces[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	return surfaces[material]


## For every triangle the size of the connected piece it belongs to.
func _pieces(points: PackedVector3Array, index: PackedInt32Array) -> PackedVector3Array:
	var known := {}
	var root: PackedInt32Array = []
	var weld: PackedInt32Array = []
	for p in points:
		var id: int = known.get_or_add(Vector3i((p * 500.0).round()), known.size())
		if id == root.size():
			root.append(id)
		weld.append(id)
	var find := func(a: int) -> int:
		while root[a] != a:
			root[a] = root[root[a]]
			a = root[a]
		return a
	for k in range(0, index.size(), 3):
		var a: int = find.call(weld[index[k]])
		root[find.call(weld[index[k + 1]])] = a
		root[find.call(weld[index[k + 2]])] = a
	var boxes := {}
	for i in points.size():
		var a: int = find.call(weld[i])
		boxes[a] = boxes[a].expand(points[i]) if boxes.has(a) else AABB(points[i], Vector3.ZERO)
	var out: PackedVector3Array = []
	for k in range(0, index.size(), 3):
		out.append(boxes[find.call(weld[index[k]])].size)
	return out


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
	crowd.walks = free_routes()
	own(crowd, "Crowd")


## The walking loops, led around everything solid and everyone who stands. Worked out here, so the game needs no navigation mesh.
func free_routes() -> Array:
	var ground := NavigationMesh.new()
	ground.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	ground.geometry_collision_mask = 1 | 32 | 64
	ground.cell_size = 0.15
	ground.cell_height = 0.1
	ground.agent_radius = 0.6
	ground.agent_height = 1.8
	ground.agent_max_climb = 0.3
	ground.agent_max_slope = 35.0
	var solid := NavigationMeshSourceGeometryData3D.new()
	root.add_child(city)
	NavigationServer3D.parse_source_geometry_data(ground, solid, city)
	for s: Dictionary in data.solids.filter(func(d: Dictionary) -> bool: return d.shape == "mesh"):  # the sand, whose triangles face down
		var faces: PackedVector3Array = []
		for i in range(s.p.size() - 3, -1, -3):
			faces.append(Vector3(s.p[i], s.p[i + 1], s.p[i + 2]))
		solid.add_faces(faces, Transform3D.IDENTITY)
	for s: Array in data.crowd:
		var around: PackedVector3Array = []
		for i in 6:
			around.append(Vector3(s[0], 0, s[2]) + Vector3(0.3, 0, 0).rotated(Vector3.UP, -TAU * i / 6.0))
		solid.add_projected_obstruction(around, s[1] - 0.3, 2.0, false)
	NavigationServer3D.bake_from_source_geometry_data(ground, solid)
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, ground.cell_size)
	NavigationServer3D.map_set_cell_height(map, ground.cell_height)
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_navigation_mesh(region, ground)
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.map_force_update(map)
	var out := []
	for walk: Array in data.walks:
		var stops := walk.map(func(p: Array) -> Vector3: return NavigationServer3D.map_get_closest_point(map, Vector3(p[0], 0.1, p[1])))
		var route := []
		for i in stops.size():
			var way := NavigationServer3D.map_get_path(map, stops[i], stops[(i + 1) % stops.size()], true)
			if way.size() < 2 or way[-1].distance_to(stops[(i + 1) % stops.size()]) > 0.5:
				push_error("No way from %s to %s, it ends at %s" % [stops[i], stops[(i + 1) % stops.size()], way])
			for p in way.slice(0, -1):
				route.append([snappedf(p.x, 0.01), snappedf(p.z, 0.01)])
		out.append(route)
		print("loop of %d stops, %d corners" % [walk.size(), route.size()])
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)
	root.remove_child(city)
	return out
