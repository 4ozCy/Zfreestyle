class_name ChallengeSpot
extends Node3D
## Marks where a challenge starts: a slim ring on the ground and a small sign that turns towards the viewer.

const RANGE := 60.0
const NEW := Color("ff7a52")
const PASSED := Color("6fc3b0")

var challenge: Challenge
var _bob := randf() * TAU

@onready var ring: MeshInstance3D = $Ring
@onready var sign_: Node3D = $Sign
@onready var title: Label3D = $Sign/Title
@onready var kind: Label3D = $Sign/Kind
@onready var gem: MeshInstance3D = $Sign/Gem


func _ready() -> void:
	position = challenge.at
	title.text = challenge.title
	kind.text = Challenge.KIND_NAMES[challenge.kind]
	Events.progress_changed.connect(refresh)
	refresh()


func refresh() -> void:
	visible = Progress.open(challenge)
	var done := Progress.passed(challenge.id) if challenge.kind != Challenge.Kind.DAILY else Progress.daily_done()
	for m: MeshInstance3D in [ring, gem]:
		m.set_instance_shader_parameter("tint", PASSED if done else NEW)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not visible or camera == null:
		return
	var far := camera.global_position.distance_to(global_position)
	sign_.visible = far < RANGE and far > 4.4  # out of the way once you stand on it
	_bob += delta
	gem.position.y = sin(_bob * 1.7) * 0.05
	gem.rotation.y += delta * 1.1
	var near := smoothstep(22.0, 9.0, far)
	title.modulate.a = near
	title.outline_modulate.a = near * 0.6
	kind.modulate.a = near * 0.85
	kind.outline_modulate.a = near * 0.5
