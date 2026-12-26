extends SceneTree
## Writes every triangle of the city that throws a shadow to the file named after --, for tools/build_shade.py.

const CLEAR: Array[String] = ["net.tres", "water.tres", "glow.tres"]


func _initialize() -> void:
	var city: Node3D = load("res://scenes/world/city.scn").instantiate()
	root.add_child(city)
	await process_frame  # places are known inside the tree only
	var out: PackedFloat32Array = []
	for m: MeshInstance3D in city.find_children("*", "MeshInstance3D", true, false):
		if city.get_node("Crowd").is_ancestor_of(m) or city.get_node("RooftopGate").is_ancestor_of(m):
			continue
		for i in m.mesh.get_surface_count():
			var material := m.mesh.surface_get_material(i)
			if material and material.resource_path.get_file() in CLEAR:
				continue
			var arrays := m.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = m.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for v: int in arrays[Mesh.ARRAY_INDEX]:
				out.append_array([points[v].x, points[v].y, points[v].z])
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_buffer(out.to_byte_array())
	print("%d triangles" % (out.size() / 9))
	quit()
