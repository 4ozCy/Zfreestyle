extends "res://tests/test_case.gd"
## Playing with the people of the city: passes that come back, and keeping the ball up together.

var world: World
var person: Bystander
var home := Vector3.ZERO


## The player stands opposite somebody who has open ground in front of them.
func _open(far: float, seed_ := 1) -> void:
	Progress.reset()
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	world.enter(Transform3D(Basis(Vector3.UP, PI), Vector3(-6.5, 0.12, 13)))
	world.get_node("Interface").close_all()
	world.control.set_physics_process(false)
	world.control.enabled = false
	world.partner.rng.seed = seed_
	world.player.play.rng.seed = seed_
	await seconds(0.7)
	person = world.partner.candidate(Vector3(-9.2, 0.08, 14.4), 0.5)
	home = person.global_position
	var way := world.partner.open_side(home, Vector3.BACK, far)
	world.player.recover(Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), home + way * far + Vector3.UP * 0.05))
	world.player.wish = Vector3.ZERO
	await seconds(1.0)


func _strike(power := 0.0) -> void:
	var play := world.player.play
	var to := world.partner.body.global_position if world.partner.state != Partner.State.AWAY else home
	world.player.aim = (to - world.player.global_position).slide(Vector3.UP).normalized()
	play._power = power
	play.perform(&"strike")


func test_a_pass_comes_back() -> void:
	await _open(5.0)
	var at_once := 0
	var tricks := [0]
	world.partner.body.play.trick_started.connect(func(t: Trick) -> void: tricks[0] += int(not t.is_basic() and t.id != &"strike"))
	for i in 8:
		var before: int = tricks[0]
		var play := world.player.play
		_strike()
		check(await until(func() -> bool: return world.partner.state == Partner.State.RECEIVE, 1.5), "pass %d is taken" % i)
		var back: bool = await until(func() -> bool: return world.partner.state == Partner.State.WAIT and play.mode == Freestyle.Mode.GROUND and play.ball_distance() < 1.0, 16.0)
		check(back, "pass %d comes back (%.1f m away)" % [i, play.ball_distance()])
		at_once += int(tricks[0] == before)
		await seconds(0.5)
	between(at_once, 1, 7, "sometimes straight back, sometimes after a trick")
	check(await until(func() -> bool: return world.partner.state == Partner.State.AWAY, 16.0), "they go back to what they were doing")
	await seconds(0.1)
	check(person.visible and person.global_position.distance_to(home) < 0.05 and not world.partner.body.visible, "and stand where they stood")


func test_shots_are_not_passes() -> void:
	await _open(5.0)
	_strike(1.0)
	await seconds(1.0)
	check(world.partner.state == Partner.State.AWAY, "nobody steps into a shot")


func test_keepy_uppy_together() -> void:
	await _open(1.9, 2)
	check(world.near.get("kind", "") == "person", "somebody next to the player can be asked")
	world.get_node("Interface").interact()
	var partner := world.partner
	person = partner._person
	check(partner.together and not person.visible and partner.body.visible, "they join in")
	var b := bot(world.player, [&"instep_juggle"])
	b.sloppiness = 0.03
	check(await until(func() -> bool: return partner.rally >= 8, 50.0), "eight passes without a drop (%d)" % partner.rally)
	check(world.near.get("kind", "") == "partner", "the same button ends it")
	b.queue_free()
	await until(func() -> bool: return partner.rally == 0, 12.0)
	check(Progress.data.stats.best_rally >= 8, "the longest rally is kept (%d)" % Progress.data.stats.best_rally)
	world.get_node("Interface").interact()
	check(not partner.together and world.player.play.mate == null, "over")
	check(await until(func() -> bool: return partner.state == Partner.State.AWAY, 8.0) and person.visible, "they go home")


func test_leaving_and_challenges_end_it() -> void:
	await _open(1.9)
	world.partner.ask(person)
	await seconds(0.5)
	world.travel("pier")
	await seconds(0.3)
	check(world.partner.state == Partner.State.AWAY and world.player.play.mate == null, "travelling ends it")
	world.enter(Transform3D(Basis(Vector3.UP, PI), Vector3(-6.5, 0.12, 13)))
	await seconds(1.0)
	person = world.partner.candidate(Vector3(-9.2, 0.08, 14.4), 0.5)
	if check(person != null, "they are still around"):
		world.partner.ask(person)
		world.runner.start(ChallengeLibrary.find(&"basics"))
		check(not world.partner.together, "a challenge ends it")
