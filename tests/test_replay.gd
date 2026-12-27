extends "res://tests/test_case.gd"
## What is shown again is what happened, and afterwards the game goes on as if nothing had been shown.

var world: World
var ui: Interface


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(world):
		world.free()


## A bot plays for some seconds.
func _play(time: float) -> void:
	Progress.reset()
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	world.enter(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0)))
	ui = world.get_node("Interface")
	ui.close_all()
	world.control.set_physics_process(false)
	var bot := Bot.new()
	bot.body = world.player
	bot.routine = [&"toe_flick", &"around_the_world", &"crossover", &"hop_the_world", &"foot_stall"]
	world.player.add_child(bot)
	await seconds(time)


func _foot() -> Vector3:
	var bones := world.player.avatar.rig.get_skeleton()
	return bones.get_global_transform_interpolated() * bones.get_bone_global_pose(bones.find_bone("LeftFoot")).origin


func test_shows_what_happened() -> void:
	await _play(3.0)
	var replay := world.replay
	var seen: Array[Array] = []
	var rig := world.player.avatar.rig
	rig.modification_processed.connect(func() -> void:
		if not replay.running:
			seen.append([replay._shown(), _foot(), world.ball.get_node("Mesh").get_global_transform_interpolated().origin]))
	await seconds(11.4)
	Engine.time_scale = 0.3  # a save or a hard trick
	await until(func() -> bool: return world.player.play.cur != null and world.player.play.t > -0.05, 1.5)
	await seconds(0.12)
	Engine.time_scale = 1.0
	await seconds(0.3)
	check(absf(replay.length() - Replay.LENGTH) < 0.1, "the last seconds are kept and nothing older (%.1f s)" % replay.length())
	check(replay._me.samples.size() < Replay.LENGTH * 66, "with a limited number of samples (%d)" % replay._me.samples.size())

	var body := world.player.avatar.transform
	var ball := world.ball.get_node("Mesh") as Node3D
	var at := ball.global_position
	var foot := _foot()
	ui.open("replay")
	check(get_tree().paused and replay.running and world.get_viewport().get_camera_3d() == replay._camera, "the replay stops the game and has a camera of its own")
	check(not world.ball.get_node("Trail").visible, "effects are out of the picture")
	replay.playing = false
	var worst := [0.0, 0.0]
	for i in 40:
		var s: Array = seen[seen.size() - 10 - i * 12]
		replay.time = s[0] - replay._first
		await get_tree().process_frame
		await get_tree().process_frame
		worst[0] = maxf(worst[0], _foot().distance_to(s[1]))
		worst[1] = maxf(worst[1], ball.global_position.distance_to(s[2]))
	check(worst[0] < 0.03 and worst[1] < 0.03, "foot and ball are where they were (%.3f and %.3f m off)" % worst)
	check(not replay.marks.is_empty() and replay.marks.all(func(m: float) -> bool: return m > 0.0 and m < replay.length()), "the best moments are marked: %s" % [replay.marks])
	replay.time = replay.marks[0]
	check(is_equal_approx(replay.pace(), Replay.SLOW), "and shown slowly")
	for v in Replay.VIEWS.size():
		replay.view = v
		await get_tree().process_frame
		var camera: Vector3 = replay._camera.global_position
		check(camera.is_finite() and camera.y > 0.1 and camera.distance_to(world.player.global_position) < 12.0, "camera %s is somewhere sensible: %s" % [Replay.VIEWS[v].title, camera])

	ui.back()
	check(not get_tree().paused and world.camera.current and rig.active and ball.transform.is_equal_approx(Transform3D.IDENTITY) and world.player.avatar.transform.is_equal_approx(body), "afterwards everything is as before")
	await get_tree().process_frame
	await get_tree().process_frame
	check(ball.global_position.distance_to(at) < 0.5 and _foot().distance_to(foot) < 0.4, "and goes on from there")
	await seconds(1.5)
	check(world.player.play.mode != Freestyle.Mode.FREE and world.player.play.ball_distance() < 1.5, "the bot has not lost its ball over it")


func test_cuts_and_what_is_offered() -> void:
	await _play(3.0)
	var replay := world.replay
	check(replay.offer == 0.0, "nothing special yet")
	Events.combo_banked.emit(Combo.new(), 3000, true)
	check(replay.offer > 0.0, "a big combo is worth seeing again")
	var there := world.player.global_position + Vector3(0, 0, 9)
	world.player.recover(Transform3D(world.player.global_basis, there))
	await seconds(2)
	ui.open("replay")
	replay.playing = false
	var between := 0
	for i in 60:
		replay.time = replay.length() * i / 60.0
		await get_tree().process_frame
		var z := world.player.avatar.global_position.z
		if z > there.z - 7.5 and z < there.z - 1.5:
			between += 1
	check(between == 0, "whoever was put somewhere else does not slide there")
	ui.back()
	var length := replay.length()
	var last: float = replay._me.samples[-1][0]
	ui.open("result", {"challenge": ChallengeLibrary.find(&"first_touches"), "passed": false, "result": {"reason": "Out of time", "score": 0, "best": 0, "seconds": 1.0, "record": false, "xp": 0, "coins": 0, "items": []}})
	await seconds(1)
	check(not get_tree().paused and replay.length() == length and replay._me.samples[-1][0] == last, "the end of a challenge is not overwritten while its result is on the screen")
	ui.close_all()
	await seconds(0.2)
	check(replay._me.samples[-1][0] > last, "then it goes on")
	world.enter()
	check(replay.length() == 0.0 and not replay.ready_to_show(), "nothing is left when a new game starts")
