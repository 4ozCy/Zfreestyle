extends "res://tests/test_case.gd"
## Movement, jumping, dribbling and recovery of the body.

func test_speeds_and_stopping() -> void:
	floor_box()
	var p := new_player()
	p.ball.place(Vector3(50, 0.2, 50))
	for gait: Array in [[false, true, p.walk_speed], [false, false, p.jog_speed], [true, false, p.sprint_speed]]:
		p.sprinting = gait[0]
		p.close_control = gait[1]
		p.aim = Vector3.RIGHT
		p.wish = Vector3.RIGHT
		await seconds(1.2)
		near(p.velocity.length(), gait[2], 0.1, "top speed")
		p.wish = Vector3.ZERO
		await seconds(0.5)
		check(p.velocity.length() < 1.0, "half a second later it is a last small step (%.2f m/s)" % p.velocity.length())
		await seconds(0.5)
		check(p.velocity.length() < 0.05, "and then stands")


func test_analog_and_pivot() -> void:
	floor_box()
	var p := new_player()
	p.ball.place(Vector3(50, 0.2, 50))
	p.wish = Vector3.RIGHT * 0.5
	await seconds(1)
	near(p.velocity.x, p.jog_speed * 0.5, 0.1, "half a stick is half the speed")
	p.wish = Vector3.RIGHT
	await seconds(1)
	p.wish = Vector3.LEFT
	check(await until(func() -> bool: return p.velocity.x < -2.5, 0.6), "turns round in 0.6 seconds")


func test_jump_and_land() -> void:
	floor_box()
	var p := new_player()
	p.ball.place(Vector3(50, 0.2, 50))
	await seconds(0.3)
	p.jump()
	var top := 0.0
	for i in 60:
		await get_tree().physics_frame
		top = maxf(top, p.global_position.y)
	between(top, 0.7, 1.0, "jump height")
	check(p.is_on_floor(), "lands again")
	p.jump()
	await seconds(0.25)
	p.jump()  # in the air: no double jump
	await seconds(0.2)
	check(p.global_position.y < 1.0, "no double jump")


func test_dribbling_keeps_the_ball() -> void:
	floor_box()
	var p := new_player()
	await seconds(0.4)
	var worst := 0.0
	for turn: Array in [[Vector3.BACK, false], [Vector3.RIGHT, false], [Vector3(-1, 0, -1), false], [Vector3.BACK, true], [Vector3.LEFT, true], [Vector3(1, 0, 1), true], [Vector3.FORWARD, false]]:
		p.wish = (turn[0] as Vector3).normalized()
		p.sprinting = turn[1]
		for i in 90:
			await get_tree().physics_frame
			worst = maxf(worst, p.play.ball_distance())
	check(worst < 2.5, "ball never further than %.2f m while turning and sprinting" % worst)
	check(p.play.mode == Freestyle.Mode.GROUND, "still in control after seven turns")
	p.wish = Vector3.ZERO
	await seconds(1.2)
	check(p.play.ball_distance() < 1.1 and p.ball.linear_velocity.length() < 0.6, "the ball settles when the player stops (%.2f m)" % p.play.ball_distance())


func test_climbs_steps() -> void:
	floor_box()
	for i in 4:
		box(Vector3(0.6, 0.16 * (i + 1), 4), Vector3(3 + i * 0.6, 0.08 * (i + 1), 0))
	box(Vector3(6, 0.64, 4), Vector3(8.1, 0.32, 0))
	var p := new_player()
	p.ball.place(Vector3(50, 0.2, 50))
	p.wish = Vector3.RIGHT
	await seconds(2.6)
	near(p.global_position.y, 0.64, 0.05, "walks up a flight of steps")


func test_recovery() -> void:
	floor_box(null, Vector3.ZERO, 20.0)
	var p := new_player()
	await seconds(1.5)  # long enough to remember a safe spot
	p.wish = Vector3.RIGHT
	check(await until(func() -> bool: return p.global_position.y < -3.0, 8.0), "walks off the edge")
	p.wish = Vector3.ZERO
	check(await until(func() -> bool: return p.is_on_floor(), 6.0), "is put back on the ground")
	check(p.play.ball_distance() < 1.5, "with the ball at the feet (%.1f m)" % p.play.ball_distance())
	p.ball.place(Vector3(8, 0.2, 8))
	p.recall_ball()
	await seconds(1.0)
	check(p.play.ball_distance() < 1.2, "recall brings a far ball back")


## A loose ball is stopped by the body instead of passing through.
func test_body_blocks_a_loose_ball() -> void:
	floor_box()
	var p := new_player()
	p.ball.place(Vector3(0, 0.9, 6), Vector3(0, 1.5, -11))
	var past := false
	for i in 90:
		await get_tree().physics_frame
		past = past or p.ball.global_position.z < -0.6
	check(not past, "ball bounces off the chest")
