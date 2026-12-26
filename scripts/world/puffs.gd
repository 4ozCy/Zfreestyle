class_name Puffs
extends Node3D
## A few reusable particle bursts: dust, sand, drops, sparkles. Nothing is created while they are used.

const COUNT := 4
const AMOUNT := 16

static var _quad: QuadMesh

var _next := 0


func _ready() -> void:
	add_to_group(&"not_in_replay")
	top_level = true
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.12, 1.0]
	fade.colors = [Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)]
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	for i in COUNT:
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.07
		m.direction = Vector3.UP
		m.spread = 70.0
		m.damping_min = 1.5
		m.damping_max = 2.5
		m.scale_min = 0.6
		m.scale_max = 1.5
		m.color_ramp = ramp
		var p := GPUParticles3D.new()
		p.process_material = m
		p.draw_pass_1 = _mesh()
		p.amount = AMOUNT
		p.lifetime = 0.7
		p.one_shot = true
		p.explosiveness = 0.95
		p.emitting = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
		add_child(p)


static func _mesh() -> QuadMesh:
	if _quad == null:
		var spot := GradientTexture2D.new()
		spot.gradient = Gradient.new()
		spot.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0)]
		spot.width = 32
		spot.height = 32
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(0.5, 0.0)
		var look := StandardMaterial3D.new()
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		look.vertex_color_use_as_albedo = true
		look.albedo_texture = spot
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_quad = QuadMesh.new()
		_quad.size = Vector2(0.2, 0.2)
		_quad.material = look
	return _quad


## strength 0..1 sets speed and number, weight how fast it falls back: dust hangs, sand and water drop.
func burst(at: Vector3, color: Color, strength: float, weight := 1.2) -> void:
	var detail: int = Settings.values.effects_quality
	if detail == 0:
		return
	var p: GPUParticles3D = get_child(_next)
	_next = (_next + 1) % COUNT
	var m: ParticleProcessMaterial = p.process_material
	m.color = color
	m.initial_velocity_min = 0.25 + strength * (0.5 + weight * 0.12)
	m.initial_velocity_max = 0.5 + strength * (1.4 + weight * 0.25)
	m.gravity = Vector3.DOWN * weight
	p.amount_ratio = clampf(0.35 + strength * 0.65, 0.0, 1.0) * detail / 2.0
	p.global_position = at
	p.restart()
