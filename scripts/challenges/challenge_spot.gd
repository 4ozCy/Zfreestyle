class_name ChallengeSpot
extends Node3D
## Marks where a challenge starts: a slim ring on the ground and a small sign that turns towards the viewer.

const RANGE := 60.0
const NEW := Color("ff7a52")
const PASSED := Color("6fc3b0")

var challenge: Challenge
var _bob := randf() * TAU

@onready var _player: Node3D = get_tree().get_first_node_in_group("player")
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED and sign_:  # the world puts far ones to sleep
		sign_.visible = false


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not visible or camera == null:
		return
	var far := camera.global_position.distance_to(global_position)
	var clear := smoothstep(3.0, 5.0, far)  # never in the face of a camera that passes by
	sign_.visible = clear > 0.01 and far < RANGE and _player.global_position.distance_to(global_position) > 2.4  # out of the way once you stand on it
	if not sign_.visible:
		return
	_bob += delta
	gem.scale = Vector3.ONE * clear
	title.transparency = 1.0 - clear
	kind.transparency = 1.0 - clear
	gem.position.y = sin(_bob * 1.7) * 0.05
	gem.rotation.y += delta * 1.1
