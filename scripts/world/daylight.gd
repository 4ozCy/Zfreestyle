class_name Daylight
extends Node3D
## Sun, sky, fog and street lamps through the day. Shadows are baked, `shade` picks the channel of assets/environment/shade.png. `clock` runs 0..1 around CYCLE; a fixed look can be held instead.

const CYCLE: Array[StringName] = [&"golden", &"sunset", &"evening", &"morning", &"day"]
const NAMES := {&"golden": "golden hour", &"sunset": "sunset", &"evening": "evening", &"morning": "morning", &"day": "midday"}
const LOOKS := {
	&"golden": {
		"height": 27.0, "bearing": 14.0, "shade": Vector4(1, 0, 0, 0), "sun": Color(1.0, 0.80, 0.56), "power": 2.7, "ambient": 0.72, "night": 0.0,
		"top": Color(0.17, 0.43, 0.76), "horizon": Color(0.92, 0.80, 0.66), "ground": Color(0.66, 0.58, 0.50), "sun_tint": Color(1.0, 0.72, 0.40),
		"cloud_light": Color(1.0, 0.94, 0.84), "cloud_shade": Color(0.74, 0.68, 0.72), "cover": 0.58, "fog": Color(0.86, 0.78, 0.70), "haze": 0.0009,
	},
	&"sunset": {
		"height": 9.0, "bearing": 6.0, "shade": Vector4(0, 1, 0, 0), "sun": Color(1.0, 0.54, 0.30), "power": 2.3, "ambient": 0.75, "night": 0.45,
		"top": Color(0.20, 0.27, 0.55), "horizon": Color(1.0, 0.55, 0.36), "ground": Color(0.46, 0.33, 0.36), "sun_tint": Color(1.0, 0.45, 0.20),
		"cloud_light": Color(1.0, 0.66, 0.48), "cloud_shade": Color(0.50, 0.36, 0.50), "cover": 0.54, "fog": Color(0.80, 0.50, 0.44), "haze": 0.0013,
	},
	&"evening": {
		"height": 42.0, "bearing": -60.0, "shade": Vector4.ZERO, "sun": Color(0.55, 0.68, 1.0), "power": 0.45, "ambient": 1.15, "night": 1.0,
		"top": Color(0.035, 0.07, 0.19), "horizon": Color(0.24, 0.25, 0.42), "ground": Color(0.14, 0.14, 0.22), "sun_tint": Color(0.30, 0.34, 0.50),
		"cloud_light": Color(0.22, 0.26, 0.42), "cloud_shade": Color(0.11, 0.13, 0.26), "cover": 0.60, "fog": Color(0.17, 0.19, 0.34), "haze": 0.0014,
	},
	&"morning": {
		"height": 20.0, "bearing": 74.0, "shade": Vector4(0, 0, 1, 0), "sun": Color(1.0, 0.85, 0.70), "power": 2.3, "ambient": 0.78, "night": 0.0,
		"top": Color(0.25, 0.51, 0.80), "horizon": Color(0.90, 0.84, 0.82), "ground": Color(0.62, 0.58, 0.56), "sun_tint": Color(1.0, 0.80, 0.62),
		"cloud_light": Color(1.0, 0.95, 0.92), "cloud_shade": Color(0.76, 0.76, 0.85), "cover": 0.57, "fog": Color(0.84, 0.83, 0.86), "haze": 0.0014,
	},
	&"day": {
		"height": 54.0, "bearing": 24.0, "shade": Vector4(0, 0, 0, 1), "sun": Color(1.0, 0.95, 0.87), "power": 2.6, "ambient": 0.75, "night": 0.0,
		"top": Color(0.13, 0.41, 0.78), "horizon": Color(0.70, 0.85, 0.94), "ground": Color(0.60, 0.59, 0.55), "sun_tint": Color(1.0, 0.92, 0.76),
		"cloud_light": Color(1.0, 1.0, 0.98), "cloud_shade": Color(0.76, 0.81, 0.89), "cover": 0.58, "fog": Color(0.70, 0.82, 0.92), "haze": 0.0007,
	},
}
const SKY_COLORS: Array[String] = ["top", "horizon", "ground", "sun_tint", "cloud_light", "cloud_shade"]

@export var minutes_per_day := 24.0
@export_range(0.0, 1.0, 0.001) var clock := 0.0
@export var held: StringName = &""  ## a key of LOOKS, or empty to let time pass

var night := 0.0
var _since := 9.0
var _lamps: Array[Node]

@onready var sun: DirectionalLight3D = $Sun
@onready var environment: Environment = $WorldEnvironment.environment
@onready var _sky: ShaderMaterial = $Sky.material_override


func _ready() -> void:
	_lamps = get_tree().get_nodes_in_group("night_light")
	_adjust("effects_quality")
	Settings.changed.connect(_adjust)
	refresh()


func _adjust(key: String) -> void:
	if key == "effects_quality":
		environment.glow_enabled = Settings.values.effects_quality == 2  # several passes over the whole screen


func _process(delta: float) -> void:
	if held == &"":
		clock = fposmod(clock + delta / (minutes_per_day * 60.0), 1.0)
	_since += delta
	if _since > 0.25:  # a quarter second of sun movement is invisible, updating the sky every frame is not free
		_since = 0.0
		refresh()


func hold(look: StringName) -> void:
	held = look
	refresh()


## The current light in words.
func now() -> String:
	return NAMES[held if held else CYCLE[int(roundf(clock * CYCLE.size())) % CYCLE.size()]]


## Jumps to the next light of the day.
func skip() -> void:
	clock = ceilf(clock * CYCLE.size() + 0.01) / CYCLE.size()
	clock = fposmod(clock, 1.0)
	refresh()


func refresh() -> void:
	if held != &"":
		_show(LOOKS[held], LOOKS[held], 0.0)
		return
	var at := clock * CYCLE.size()
	var i := int(at)
	_show(LOOKS[CYCLE[i % CYCLE.size()]], LOOKS[CYCLE[(i + 1) % CYCLE.size()]], smoothstep(0.35, 1.0, at - i))


func _show(a: Dictionary, b: Dictionary, t: float) -> void:
	for key in SKY_COLORS:
		_sky.set_shader_parameter(key, a[key].lerp(b[key], t))
	_sky.set_shader_parameter("cover", lerpf(a.cover, b.cover, t))
	var power: float = lerpf(a.power, b.power, t)
	var height: float = lerpf(a.height, b.height, t)
	var bearing: float = lerpf(a.bearing, b.bearing, t)
	var shade: Vector4 = a.shade.lerp(b.shade, t)
	if absf(a.bearing - b.bearing) > 60.0:  # sun and moon trade places below the horizon
		var side := a if t < 0.5 else b
		shade = side.shade
		bearing = side.bearing
		height = lerpf(-3.0, side.height, absf(2.0 * t - 1.0))
		power *= smoothstep(0.0, 0.35, absf(2.0 * t - 1.0))
	sun.rotation_degrees = Vector3(-height, bearing, 0)
	sun.light_color = a.sun.lerp(b.sun, t)
	sun.light_energy = power
	sun.visible = power > 0.01
	RenderingServer.global_shader_parameter_set("shade_mix", shade)
	var way := -sun.basis.z
	RenderingServer.global_shader_parameter_set("sun_way", Vector3(way.x, minf(way.y, -0.3), way.z))  # no endless shadows behind people
	_sky.set_shader_parameter("sun_direction", sun.basis.z)
	_sky.set_shader_parameter("sun_disc", sun.light_color * power)
	var air: Color = (a.horizon.lerp(b.horizon, t) as Color).lerp(a.top.lerp(b.top, t), 0.6)
	RenderingServer.global_shader_parameter_set("sky_color", air)
	environment.ambient_light_color = air.lerp(a.ground.lerp(b.ground, t), 0.15).lerp(Color(0.80, 0.79, 0.95), 0.45) * 1.15
	environment.ambient_light_energy = lerpf(a.ambient, b.ambient, t)
	var dim := environment.ambient_light_color.srgb_to_linear() * environment.ambient_light_energy
	var lit := dim + sun.light_color.srgb_to_linear() * power * maxf(sin(deg_to_rad(height)), 0.0)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":  # mixes finished colours: those of a light floor
		dim = _finished(dim)
		lit = _finished(lit)
	RenderingServer.global_shader_parameter_set("shade_tint", Vector3(dim.r / lit.r, dim.g / lit.g, dim.b / lit.b))
	environment.fog_light_color = a.fog.lerp(b.fog, t)
	environment.fog_density = lerpf(a.haze, b.haze, t)
	night = lerpf(a.night, b.night, t)
	RenderingServer.global_shader_parameter_set("night", night)
	for lamp: OmniLight3D in _lamps:
		lamp.visible = night > 0.03
		lamp.light_energy = float(lamp.get_meta("energy")) * night * 5.0


## A light on a floor of middle brightness as the filmic curve and the screen make it, up to a constant.
static func _finished(light: Color) -> Color:
	for i in 3:
		var x: float = light[i] * 0.55
		light[i] = (x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.6) + 0.06) - 0.033333
	return light.linear_to_srgb()
