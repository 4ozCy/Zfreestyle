@tool
extends EditorScenePostImport
## Gives glTF surfaces the project material of the same name (assets/materials/<name>.tres), so the city
## can be edited in Blender and re-exported without touching materials.

func _post_import(scene: Node) -> Object:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, load("res://assets/materials/%s.tres" % mesh.surface_get_material(i).resource_name))
	return scene
