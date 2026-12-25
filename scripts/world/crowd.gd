class_name Crowd
extends Node3D
## The people of the city. Everyone has a fixed spot or a walking loop, but only a small pool of bodies exists:
## it is handed to whoever is closest to the player. Looks are seeded by index, so faces stay where they were.

const REACH := 62.0
const PACE := 1.25
const BODIES: Array[int] = [5, 8, 14]  ## by effects quality
const BYSTANDER := preload("res://scenes/world/bystander.tscn")

@export var spots: Array = []  ## [x, y, z, yaw in degrees, act]
@export var walks: Array = []  ## closed loops of [x, z]
@export var walkers_per_loop := 3

var avoid: Array[Node3D] = []  ## everybody walkers keep clear of

var _people: Array[Dictionary] = []
var _bodies: Array[Bystander] = []
var _clock := 0.0
var _next := 0.0


func _ready() -> void:
	for s: Array in spots:
		_people.append({"at": Vector3(s[0], s[1], s[2]), "yaw": deg_to_rad(s[3]), "act": s[4], "body": null})
	for w: Array in walks:
		var curve := Curve3D.new()
		for p: Array in w + [w[0]]:
			curve.add_point(Vector3(p[0], 0.08, p[1]))
		for i in walkers_per_loop:
			_people.append({"curve": curve, "start": curve.get_baked_length() * (i + 0.37 * (i % 2)) / walkers_per_loop, "act": "walk", "body": null})
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if clean and points >= 400:
			_applaud(clampf(points / 6000.0, 0.35, 1.0)))
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		if passed:
			_applaud(1.0))
	for i in BODIES[-1]:
		var b := BYSTANDER.instantiate() as Bystander
		add_child(b)
		b.leave()
		_bodies.append(b)
		b.others = avoid
		avoid.append(b)


func bodies() -> Array[Bystander]:
	return _bodies


## Clapping, as loud as there are people close enough to watch.
func _applaud(volume: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var watching := _bodies.filter(func(b: Bystander) -> bool: return b.visible and b.global_position.distance_to(player.global_position) < Bystander.CHEER_RANGE).size()
	Sound.play(&"applause", volume * minf(watching / 4.0, 1.0), 1.0, 2.0)


func _physics_process(delta: float) -> void:
	_clock += delta
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.5
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var here := camera.global_position
	var near: Array[Dictionary] = []
	for i in _people.size():
		var p := _people[i]
		if p.has("curve"):
			var body: Bystander = p.body
			p.at = body.global_position if body else p.curve.sample_baked(fposmod(p.start + _clock * PACE, p.curve.get_baked_length()))
		p.index = i
		p.far = here.distance_to(p.at)
		if p.far < REACH + (6.0 if p.body else 0.0):
			near.append(p)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	near.resize(mini(near.size(), BODIES[Settings.values.effects_quality]))
	for p in _people:
		if p.body and not p in near and not p.body.away:
			if p.has("curve"):
				p.start = p.body.progress() - _clock * PACE
			p.body.leave()
			p.body = null
	for p in near:
		if p.body:
			p.body.set_distance(p.far)
		if p.body == null and p.far > 9.0 or p.body == null and _clock < 1.0:  # nobody pops up right beside the player
			for b in _bodies:
				if not b.visible and not b.away:
					p.body = b
					b.enter(p)
					b.set_distance(p.far)
					break
