extends "res://tests/test_case.gd"
## Football physics: bounce, roll, drag, prediction, walls, reset.

func test_bounces_get_lower_and_stop() -> void:
	floor_box()
	var ball := new_ball(Vector3(0, 2.0, 0))
	var peaks: Array[float] = []
	var rising := false
	for i in 60 * 8:
		await get_tree().physics_frame
		if ball.linear_velocity.y > 0.2:
			rising = true
		elif rising:
			rising = false
			peaks.append(ball.height())
	check(peaks.size() >= 3, "bounces at least three times, got %d" % peaks.size())
	for i in range(1, peaks.size()):
		check(peaks[i] < peaks[i - 1], "bounce %d (%.2f) is lower than the one before (%.2f)" % [i, peaks[i], peaks[i - 1]])
	between(peaks[0], 0.6, 1.5, "first bounce from two metres")
	near(ball.global_position.y, Football.RADIUS, 0.02, "rests on the floor")
	check(ball.linear_velocity.length() < 0.05, "comes to rest")


func test_surfaces_roll_differently() -> void:
	var far := {}
	for name: String in ["concrete", "grass", "sand"]:
		var s: Surface = load("res://assets/materials/surfaces/%s.tres" % name)
		var z := far.size() * 30.0
		box(Vector3(120, 1, 20), Vector3(0, -0.5, z), s)
		far[name] = new_ball(Vector3(-50, Football.RADIUS + 0.01, z))
	await seconds(0.2)
	for b: Football in far.values():
		b.kick(Vector3(6, 0, 0), &"foot", Vector3(0, 0, -6 / Football.RADIUS))
	await seconds(9)
	var d := func(n: String) -> float: return far[n].position.x + 50.0
	check(d.call("concrete") > d.call("grass") * 1.3, "concrete %.1f m rolls further than grass %.1f m" % [d.call("concrete"), d.call("grass")])
	check(d.call("grass") > d.call("sand") * 1.3, "grass %.1f m rolls further than sand %.1f m" % [d.call("grass"), d.call("sand")])
	check(d.call("sand") > 0.5, "sand does not stop the ball dead")


func test_prediction_matches_flight() -> void:
	floor_box()
	var ball := new_ball(Vector3(0, 0.3, 0))
	await seconds(0.05)
	ball.kick(Vector3(7, 6, -2), &"foot", Vector3(4, 10, 0))
	await get_tree().physics_frame
	var path := ball.predict(50)
	for i in 50:
		await get_tree().physics_frame
	check(path[50].distance_to(ball.global_position) < 0.06, "50 steps ahead is %.3f m off" % path[50].distance_to(ball.global_position))


func test_launch_hits_its_target() -> void:
	floor_box()
	var ball := new_ball(Vector3(0, 0.35, 0))
	var goal := Vector3(1.5, 0.35, -0.8)
	await seconds(0.02)
	var v := ball.launch_velocity(ball.global_position, goal, 1.2)
	ball.kick(Vector3(v.x, v.y, v.z), &"foot", Vector3.ZERO)
	var top := 0.0
	for i in roundi(v.w * 60):
		await get_tree().physics_frame
		top = maxf(top, ball.global_position.y)
	near(top, 1.55, 0.08, "apex")
	check(ball.global_position.distance_to(goal) < 0.12, "lands %.2f m from the target" % ball.global_position.distance_to(goal))


func test_fast_ball_does_not_pass_walls() -> void:
	floor_box()
	box(Vector3(0.12, 6, 20), Vector3(6, 3, 0))
	for i in 6:
		var ball := new_ball(Vector3(0, 0.4 + i * 0.3, i * 1.5 - 4))
		ball.kick(Vector3(20 + i * 4, 1.5, 0))
	await seconds(2)
	for b in get_children().filter(func(n: Node) -> bool: return n is Football):
		check(b.global_position.x < 6.0 and b.global_position.y > 0.0, "ball stays in front of the wall and above the floor: %s" % b.global_position)


func test_spin_bends_the_path() -> void:
	var straight := new_ball(Vector3(0, 5, 0))
	var bent := new_ball(Vector3(0, 5, 10))
	straight.kick(Vector3(15, 3, 0), &"foot", Vector3.ZERO)
	bent.kick(Vector3(15, 3, 0), &"foot", Vector3(0, 40, 0))
	await seconds(0.7)
	near(straight.position.z, 0.0, 0.02, "no spin flies straight")
	check(absf(bent.position.z - 10.0) > 0.4, "side spin bends the ball by %.2f m" % absf(bent.position.z - 10.0))


func test_lost_ball_is_reported() -> void:
	var ball := new_ball(Vector3(0, 1, 0))
	var seen := [0]
	ball.lost.connect(func() -> void: seen[0] += 1)
	await seconds(1.6)
	check(seen[0] > 0, "falling out of the world emits lost")
	ball.place(Vector3(0, 1, 0))
	check(ball.linear_velocity == Vector3.ZERO and ball.global_position == Vector3(0, 1, 0), "place() resets the ball")


func test_trail_follows_the_ball() -> void:
	floor_box()
	var camera := Camera3D.new()
	camera.position = Vector3(40, 3, 12)
	add_child(camera)
	camera.make_current()
	var ball := new_ball(Vector3(40, 1.0, 5))
	await seconds(0.1)
	ball.kick(Vector3(0, 5, -16))
	await seconds(0.25)
	var trail: BallTrail = ball.get_node("Trail")
	# drawn between physics steps, so up to two of them (0.28 m each) behind the body
	var ribbon := trail.global_transform * trail.mesh.get_aabb()
	check(ribbon.size.length() > 0.5 and ribbon.grow(0.7).has_point(ball.global_position), "the trail ends at the ball: %s, ball %s" % [ribbon, ball.global_position])
