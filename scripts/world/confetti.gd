class_name Confetti
extends GPUParticles3D
## Comes down from the roof when a rival is beaten.


func _ready() -> void:
	emitting = false
	one_shot = true
	amount = 150
	lifetime = 5.0
	explosiveness = 0.75
	visibility_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 8, 12))
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(3.6, 0.5, 3.6)
	how.direction = Vector3.DOWN
	how.spread = 70.0
	how.initial_velocity_min = 0.2
	how.initial_velocity_max = 1.2
	how.gravity = Vector3(0, -1.5, 0)
	how.damping_min = 0.5
	how.damping_max = 1.0
	how.use_rotation_3d = true
	how.rotation_3d_min = Vector3(-180, -180, -180)
	how.rotation_3d_max = Vector3(180, 180, 180)
	how.use_rotation_velocity_3d = true
	how.rotation_velocity_3d_min = Vector3(-6, -4, -6)
	how.rotation_velocity_3d_max = Vector3(6, 4, 6)
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = [0.0, 0.3, 0.55, 0.8]
	colors.colors = [Ui.ACCENT, Ui.TEXT, Ui.GOLD, Ui.GOOD]
	how.color_initial_ramp = GradientTexture1D.new()
	how.color_initial_ramp.gradient = colors
	process_material = how
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.05, 0.09)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	leaf.material = look
	draw_pass_1 = leaf


func burst(at: Vector3) -> void:
	global_position = at + Vector3.UP * 4.6
	restart()
