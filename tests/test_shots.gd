extends "res://tests/test_case.gd"
## The shoot button: out of the air, off tricks, and what the touch button does now that it no longer shoots.

const MOUTH := Vector3(0, 0, 9)


## Kept up in front of a goal, or with the back to one, every shot meets the ball with the body and puts it in.
func test_shots_out_of_the_air_go_in() -> void:
	floor_box(null, Vector3.ZERO, 900.0)
	var rows: Array[Dictionary] = []
	for id: StringName in [&"volley", &"half_volley", &"side_volley", &"bicycle_kick", &"power_header"]:
		for k in 6:  # three tries each: a great shot may miss now and then
			var back := k % 2
			var trick := Tricks.get_trick(id)
			var p := new_player(Vector3(rows.size() * 15.0, 0, 0), rows.size() + 1)
			var goal := p.position + (-MOUTH if trick.backwards != (back == 1) else MOUTH)
			if back == 1 and not trick.backwards:
				continue
			p.play.goals = [goal]
			var row := {"p": p, "id": id, "goal": goal, "gap": INF, "in": false, "clean": false, "what": "%s%s" % [trick.title, " from facing the goal" if back else ""]}
			rows.append(row)
			p.play.trick_done.connect(func(t: Trick, _q: int) -> void: row.done = t.id)
			p.play.combo_banked.connect(func(_c: Combo, _n: int, clean: bool) -> void: row.clean = clean)
			p.ball.kicked.connect(func(_v: float, part: StringName) -> void:
				if part == &"strike":
					var sk := p.avatar.rig.get_skeleton()
					var at := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin if trick.part == &"head" else p.avatar.rig.foot_world[p.play.side]
					row.gap = at.distance_to(p.ball.global_position))
	await seconds(1.0)
	for row in rows:
		row.p.play.perform(&"toe_flick")
	await seconds(0.75)
	for row in rows:
		row.p.play.perform(row.id)
	for i in 280:
		for row in rows:
			var b: Vector3 = row.p.ball.global_position - row.goal
			row["in"] = row["in"] or absf(b.z) < 0.3 and absf(b.x) < Pitch.GOAL.x / 2.0 and b.y < Pitch.GOAL.y
		await get_tree().physics_frame
	var hits := {}
	for row in rows:
		hits[row.what] = hits.get(row.what, 0) + int(row["in"])
		check(row.get("done", &"") == row.id and row.clean, "%s ends the combo cleanly" % row.what)
		check(row.gap < 0.42, "%s: %.2f m from the ball at the contact" % [row.what, row.gap])
		check(row.p.play.cur == null and row.p.global_position.y < 0.05, "%s: back on the feet" % row.what)
	for what: String in hits:
		check(hits[what] >= 2, "%s goes in %d times out of 3" % [what, hits[what]])


## The button itself: with a direction in the air, after a trick on the ground, and without goals to aim at.
func test_shoot_in_the_air_waits_for_the_ball() -> void:
	floor_box()
	var p := new_player()
	await seconds(0.8)
	p.play.perform(&"toe_flick")
	await until(func() -> bool: return p.play.mode == Freestyle.Mode.AIR and p.play.cur == null, 2.0)
	p.play.press("shoot", false, "S")
	p.play.release("shoot")
	check(await until(func() -> bool: return p.play.cur != null and p.play.cur.id == &"side_volley", 2.0), "an early press is kept until the ball is there")
	await seconds(1.0)
	check(p.ball.global_position.distance_to(p.global_position) > 4.0, "and it is a shot")


func test_touch_no_longer_shoots() -> void:
	floor_box()
	var p := new_player()
	await seconds(1.0)
	p.play.press("touch")
	await seconds(0.4)
	p.play.release("touch")
	await seconds(0.4)
	check(p.play.mode == Freestyle.Mode.STALL and p.play.stall_part == &"sole", "standing, the foot goes on the ball")
	p.play.press("shoot")
	await seconds(0.3)
	p.play.release("shoot")
	await seconds(0.8)
	check(p.play.ball_distance() > 3.0, "from there it can be shot: %.1f m" % p.play.ball_distance())

	var far: Array[float] = []
	for knock: bool in [false, true]:
		var q := new_player(Vector3(8, 0, 0))
		await seconds(0.6)
		q.wish = Vector3.BACK
		await seconds(1.2)
		if knock:
			q.play.press("touch")
			q.play.release("touch")
		var most := 0.0
		for i in 60:
			await get_tree().physics_frame
			most = maxf(most, q.play.ball_distance())
		far.append(most)
		q.ball.free()
		q.free()
	check(far[1] > far[0] + 0.5, "on the run it is knocked on: %.1f m instead of %.1f m" % [far[1], far[0]])


## An analogue trigger keeps sending while it is pulled; that is still one press.
func test_a_trigger_is_one_press() -> void:
	floor_box()
	var p := new_player()
	var control := PlayerInput.new()
	control.body = p
	add_child(control)
	control.set_physics_process(false)  # it has no camera here
	await seconds(1.0)
	for i in 20:
		var pull := InputEventJoypadMotion.new()
		pull.axis = JOY_AXIS_TRIGGER_LEFT
		pull.axis_value = 0.3 + 0.03 * i
		Input.parse_input_event(pull)
		await get_tree().physics_frame
		await get_tree().process_frame
	check(p.play.charge > 0.2, "the shot keeps winding up: %.2f s" % p.play.charge)
	var off := InputEventJoypadMotion.new()
	off.axis = JOY_AXIS_TRIGGER_LEFT
	Input.parse_input_event(off)
	await seconds(1.0)
	check(p.play.ball_distance() > 4.0, "and goes off when it is let go")


## The camera turns to where the ball goes, so it has to be told the new way and not the old one.
func test_who_hears_a_kick_sees_where_it_goes() -> void:
	floor_box()
	var p := new_player()
	var seen: Array[Vector3] = []
	p.ball.linear_velocity = Vector3(0, 0, -3)
	p.ball.kicked.connect(func(_v: float, _part: StringName) -> void: seen.append(p.ball.linear_velocity))
	p.ball.kick(Vector3(5, 2, 0), &"strike")
	check(seen == [Vector3(5, 2, 0)], "heard %s" % [seen])


## A skill has to be seen: nothing on the ground is over before the eye has followed it.
func test_ground_skills_can_be_read() -> void:
	for t in Tricks.all:
		if t.category == Trick.Category.GROUND and not t.drawn and t.follows.is_empty():
			check(t.duration >= 0.6, "%s takes %.2f s" % [t.title, t.duration])
	var push: float = Tricks.get_trick(&"elastico").leaves
	check(push > 0.4 and push < 0.8, "an elastico leaves the foot after %.2f s" % push)
