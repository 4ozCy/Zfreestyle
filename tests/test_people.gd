extends "res://tests/test_case.gd"
## Playing with the people at the side: passes that come back, and keeping the ball up together.

var world: World
var person: Bystander
var home := Vector3.ZERO


## The player stands opposite somebody who has open ground in front of them.
func _open(far: float, seed_ := 1) -> void:
	Progress.reset()
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	world.enter()
	world.get_node("Interface").close_all()
	world.control.set_physics_process(false)
	world.control.enabled = false
	world.partner.rng.seed = seed_
	world.player.play.rng.seed = seed_
	await seconds(0.7)
	person = world.get_node("Crowd").bodies()[2]
	home = person.global_position
	var way := world.partner.open_side(home, Vector3.RIGHT, far)
	world.player.recover(Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), home + way * far + Vector3.UP * 0.05))
	world.player.wish = Vector3.ZERO
	await seconds(1.0)


func _strike(power := 0.0) -> void:
	var play := world.player.play
	var to := world.partner.body.global_position if world.partner.state != Partner.State.AWAY else home
	world.player.aim = (to - world.player.global_position).slide(Vector3.UP).normalized()
	play.strike(power)


func test_a_pass_comes_back() -> void:
	await _open(5.0)
	var at_once := 0
	var tricks := [0]
	world.partner.body.play.trick_started.connect(func(t: Trick) -> void: tricks[0] += int(not t.is_basic() and t.id != &"pass"))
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
	world.enter()
	await seconds(0.3)
	check(world.partner.state == Partner.State.AWAY and world.player.play.mate == null, "a new game ends it")
	if check(person.visible, "they are still around"):
		world.partner.ask(person)
		world.runner.start(ChallengeLibrary.find(&"basics"))
		check(not world.partner.together, "a challenge ends it")


## A combo worth about that many points, without playing it.
## Somebody comes running at them: they step aside, look, and go back. Turning round takes steps.
func test_people_mind_the_player() -> void:
	await _open(6.0)
	person.set_distance(4.0, true)
	var way := (home - world.player.global_position).slide(Vector3.UP).normalized()
	var closest := INF
	var aside := 0.0
	world.player.wish = way
	for i in 150:
		await get_tree().physics_frame
		aside = maxf(aside, person.global_position.distance_to(home))
		closest = minf(closest, (person.global_position - world.player.global_position).slide(Vector3.UP).length())
	check(aside > 0.3 and aside < Bystander.ASIDE + 0.1, "they give way, %.2f m" % aside)
	check(closest > 0.5, "nobody is run over, %.2f m between them" % closest)
	world.player.recover(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	world.player.wish = Vector3.ZERO
	await seconds(5.0)
	check(person.global_position.distance_to(home) < 0.05, "and come back, %.2f m off" % person.global_position.distance_to(home))

	person.set_distance(4.0, true)
	var fastest := 0.0
	var slid := 0.0
	var feet: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var before := person._heading
	person._person.yaw = wrapf(before + PI * 0.9, -PI, PI)
	person._watching = 0.0
	for i in 200:
		var was := person._heading
		await get_tree().physics_frame
		person.avatar.rig.active = true
		fastest = maxf(fastest, absf(angle_difference(was, person._heading)) * 60.0)
		for k in 2:
			var at := person.avatar.rig.foot_world[k]
			if at.y < BodyRig.ANKLE + 0.01 and feet[k].y < BodyRig.ANKLE + 0.01:
				slid += at.distance_to(feet[k]) * 0.5
			feet[k] = at
	check(absf(angle_difference(person._heading, person._person.yaw)) < 0.3, "they turned round")
	check(fastest < 5.0 and slid / 200.0 * 60.0 < 0.25, "with steps, not on a turntable (%.1f rad/s, feet on the floor slide %.2f m/s)" % [fastest, slid / 200.0 * 60.0])


func _combo(points: int) -> Combo:
	var c := Combo.new()
	c.base = points / 2.0
	c.multiplier = 2.0
	return c


func test_street_show() -> void:
	Progress.reset()
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	world.enter(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 2)))
	world.get_node("Interface").close_all()
	world.control.set_physics_process(false)
	world.control.enabled = false
	await seconds(1.5)
	var show := world.street_show
	Events.combo_changed.emit(_combo(300))
	check(not show.active(), "a few touches do not turn heads")
	Events.combo_changed.emit(_combo(800))
	check(show.active() and show.people.size() >= 2, "a good combo does (%d people)" % show.people.size())
	var homes := {}
	for b in show.people:
		homes[b] = b.global_position
	await seconds(13)
	var first := show.people.size()
	for b in show.people:
		var line := (show.middle - b.global_position).slide(Vector3.UP)
		check(absf(line.length() - StreetShow.RING) < 0.4 and b.velocity == Vector3.ZERO, "they stand in the circle (%.1f m from the middle)" % line.length())
		check(b.global_basis.z.dot(line.normalized()) > 0.9, "and look at the player")
	for a in show.people:
		for b in show.people:
			check(a == b or a.global_position.distance_to(b.global_position) > 1.0, "with room between them")

	var coins: int = Progress.data.coins
	Events.combo_banked.emit(_combo(4000), 4000, true)
	check(Progress.data.coins == coins + first * 2 and show.tips == first * 2, "a clean finish brings tips: %d coins from %d people" % [Progress.data.coins - coins, first])
	var now := show.people.size()
	Events.combo_banked.emit(_combo(4000), 2000, false)
	check(show.people.size() == now - 1 and Progress.data.coins == coins + first * 2, "a drop costs one of them and earns nothing")

	world.player.recover(Transform3D(Basis.IDENTITY, show.middle + Vector3(0, 0, -9)))
	await seconds(0.1)
	check(not show.active() and show.people.is_empty() and Progress.data.stats.best_show == first * 2, "walking off ends it, and the record is kept")
	await seconds(25)
	for b: Bystander in homes:
		check(not b.visible or not b.visiting() and b.global_position.distance_to(b._person.at) < 0.3, "everybody is back where they belong")

	world.player.recover(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 2)))
	await seconds(2.5)
	Events.combo_changed.emit(_combo(800))
	check(show.active(), "it can start again")
	world.runner.start(ChallengeLibrary.find(&"first_touches"))
	check(not show.active(), "a challenge ends it")
