extends Node
## Base of the test suites: checks, waiting, and a small stage with a floor, a player and a ball.

const PLAYER := preload("res://scenes/player/freestyler.tscn")
const BALL := preload("res://scenes/football/football.tscn")

var checks := 0
var failures: Array[String] = []


func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures.append(what)
	return ok


func near(got: float, want: float, margin: float, what: String) -> bool:
	return check(absf(got - want) <= margin, "%s: got %.3f, expected %.3f ± %.3f" % [what, got, want, margin])


func between(got: float, low: float, high: float, what: String) -> bool:
	return check(got >= low and got <= high, "%s: got %.3f, expected %.3f to %.3f" % [what, got, low, high])


func seconds(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## Waits until `done` returns true; false when `limit` seconds passed first.
func until(done: Callable, limit: float) -> bool:
	for i in ceili(limit * Engine.physics_ticks_per_second):
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func box(size: Vector3, at: Vector3, surface: Surface = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	b.add_child(c)
	b.physics_material_override = surface if surface else Surface.new()
	b.position = at
	add_child(b)
	return b


func floor_box(surface: Surface = null, at := Vector3.ZERO, size := 200.0) -> StaticBody3D:
	return box(Vector3(size, 1, size), at + Vector3.DOWN * 0.5, surface)


func new_ball(at: Vector3) -> Football:
	var b := BALL.instantiate() as Football
	b.position = at
	add_child(b)
	return b


## A player with a ball in front of the feet.
func new_player(at := Vector3.ZERO, seed_ := 1) -> Freestyler:
	var p := PLAYER.instantiate() as Freestyler
	p.ball = new_ball(at + Vector3(0, 0.12, 0.5))
	p.position = at
	add_child(p)
	p.play.rng.seed = seed_
	return p


func bot(body: Freestyler, routine: Array[StringName], loop := true) -> Bot:
	var b := Bot.new()
	b.body = body
	b.routine = routine
	b.loop = loop
	body.add_child(b)
	return b
