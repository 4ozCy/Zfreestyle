class_name Pickup
extends Node3D
## A hidden golden ball. Walk into it, or hit it with the football.

const TAKE := 1.0

var id := ""
var _asleep := 0.0  ## seconds until a far one looks again

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _player: Freestyler = get_tree().get_first_node_in_group("player")


func _process(delta: float) -> void:
	_mesh.rotation.y += delta * 1.4
	_mesh.position.y = sin(Time.get_ticks_msec() * 0.002 + position.x) * 0.06


func _physics_process(delta: float) -> void:
	_asleep -= delta
	if _asleep > 0.0:
		return
	var far := minf(global_position.distance_to(_player.global_position), global_position.distance_to(_player.ball.global_position))
	set_process(far < 50.0)
	if far > 10.0:
		_asleep = 0.2
	elif _player.global_position.distance_to(global_position + Vector3.DOWN * 0.5) < TAKE or _player.ball.global_position.distance_to(global_position) < 0.34:
		set_physics_process(false)
		Progress.collect(id)
		Events.item_collected.emit(id)
		var sparkle := Puffs.new()
		add_child(sparkle)
		sparkle.burst(global_position, Color(1.0, 0.80, 0.40), 1.0, 2.0)
		var tween := create_tween().set_parallel()
		tween.tween_property(_mesh, "scale", Vector3.ONE * 0.05, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		tween.tween_property(self, "position:y", position.y + 0.8, 0.35)
		tween.chain().tween_interval(0.5)
		tween.tween_callback(queue_free)
