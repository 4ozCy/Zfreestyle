extends SceneTree
## Renders the city from above into assets/environment/map.jpg (map screen and minimap). Needs a real renderer.
const SIZE := 1536


func _initialize() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root3d.add_child(view)
	view.add_child((load("res://scenes/world/city.scn") as PackedScene).instantiate())
	var light := (load("res://scenes/world/daylight.tscn") as PackedScene).instantiate()
	light.held = &"day"
	view.add_child(light)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 700)
	sea.mesh = plane
	sea.position = Vector3(0, -1.95, 430)
	var blue := StandardMaterial3D.new()
	blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue.albedo_color = Color("3b8296")
	sea.material_override = blue
	view.add_child(sea)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 264.0  # MapView.SPAN
	camera.position = Vector3(0, 120, 8)  # MapView.CENTER
	camera.rotation_degrees = Vector3(-90, 0, 0)
	camera.far = 200.0
	view.add_child(camera)
	camera.current = true
	for i in 12:
		await process_frame
	(light.get_node("WorldEnvironment") as WorldEnvironment).environment.fog_enabled = false
	for i in 6:
		await process_frame
	var picture := view.get_texture().get_image()
	print("map ", error_string(picture.save_jpg("res://assets/environment/map.jpg", 0.86)))
	quit()
