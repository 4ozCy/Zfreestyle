class_name Stage
extends SubViewportContainer
## A small lit studio with its own 3D world, used for previews inside screens. Drag to turn the camera.

var view := SubViewport.new()
var camera := Camera3D.new()
var yaw := 0.35
var pitch := 0.10
var distance := 3.6
var focus := Vector3(0, 0.95, 0)


func _ready() -> void:
	stretch = true
	view.own_world_3d = true
	view.msaa_3d = get_viewport().msaa_3d
	view.physics_object_picking = false
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("1b222b")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("aebfd6")
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_color = Color("ffe0bd")
	sun.light_energy = 1.7
	view.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, -150, 0)
	rim.light_color = Color("ff9a70")
	rim.light_energy = 0.7
	rim.light_cull_mask = 1  # not the floor
	view.add_child(rim)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 2.6
	mesh.bottom_radius = 2.6
	mesh.height = 0.02
	mesh.radial_segments = 64
	disc.mesh = mesh
	disc.position.y = -0.01
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("323d49")
	mat.roughness = 0.9
	disc.material_override = mat
	disc.layers = 2
	floor_body.add_child(disc)
	view.add_child(floor_body)
	camera.fov = 34.0
	view.add_child(camera)
	build()
	for g: GeometryInstance3D in view.find_children("*", "GeometryInstance3D", true, false):
		g.set_instance_shader_parameter(&"studio", 1.0)  # out of the shade of the city


## Puts something on the stage. Overridden.
func build() -> void:
	pass


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.01
		pitch = clampf(pitch + event.relative.y * 0.006, -0.05, 0.9)
		accept_event()


func _process(delta: float) -> void:
	yaw -= Input.get_axis("look_left", "look_right") * 2.4 * delta
	camera.position = focus + Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch) * Vector3(0, 0, distance)
	camera.look_at(focus)
