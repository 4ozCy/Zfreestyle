extends "res://tests/test_case.gd"
## A bot plays every challenge from start to reward, using only tricks its tier has unlocked.
## In the environment: SHARD=0/4 runs a quarter of the list (for parallel processes), ONLY=id one challenge, VERBOSE=1 prints each run.

const LIMIT := 330.0  ## simulated seconds

func test_every_challenge_can_be_passed() -> void:
	Progress.reset()
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	world.get_node("Interface").free()  # screens have their own suite
	add_child(world)
	world.enter()
	world.control.enabled = false
	world.control.set_physics_process(false)
	var player: Node = load("res://tests/challenge_bot.gd").new()
	player.world = world
	add_child(player)
	var shard := OS.get_environment("SHARD").split("/")
	var list := ChallengeLibrary.all().duplicate()
	for i in ChallengeLibrary.DAILY.size():  # all seven days
		list.append(ChallengeLibrary.daily(Time.get_date_string_from_unix_time(i * 86400)))
	var only := OS.get_environment("ONLY")
	for i in list.size():
		if only != "" and String(list[i].id) != only:
			continue
		if shard.size() == 2 and i % int(shard[1]) != int(shard[0]):
			continue
		var c: Challenge = list[i]
		if c.id == &"daily":
			Progress.reset()  # a Rookie gets it too
		var passed := false
		var r := {}
		for attempt in 5 if c.stages.any(func(s: Dictionary) -> bool: return s.do == "duel") else 1:  # a good player does not win every duel
			seed(7 + attempt)
			world.player.play.rng.seed = 7 + attempt
			world.rival.body.play.rng.seed = 70 + attempt
			world.runner.start(c)
			await until(func() -> bool: return world.runner.state == ChallengeRunner.State.DONE, LIMIT)
			r = world.runner.result
			passed = world.runner.state == ChallengeRunner.State.DONE and Progress.passed(c.id) and r.get("reason", "") == ""
			if passed:
				break
		check(passed, "%s: %s at stage %d, %s" % [c.title, r.get("reason", "never finished"), world.runner.stage + 1, world.runner.objective.status()])
		if OS.has_environment("VERBOSE"):
			print("  %-28s %s  %5.1f s of %3.0f  %6d points  %d drops" % [c.title, "pass" if passed else "FAIL", world.runner.clock, c.time, world.runner.banked, world.runner.drops])
		world.runner.close()
		await seconds(0.2)
	player.free()
	world.free()
