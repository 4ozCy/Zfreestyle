extends "res://tests/test_case.gd"
## Every trick is performed for real by a bot on its own patch of floor; then the rules around tricks.

func test_every_trick_lands() -> void:
	floor_box()
	check(Tricks.all.size() >= 20, "at least 20 tricks, the catalogue has %d" % Tricks.all.size())
	var rows := {}
	for k in Tricks.all.size():
		var trick := Tricks.all[k]
		var p := new_player(Vector3((k % 7) * 10 - 30, 0, k / 7 * 10 - 30), k + 1)
		var routine: Array[StringName] = [trick.id]
		if not trick.follows.is_empty():
			routine.push_front(trick.follows[0])
		bot(p, routine)
		var row := {"landed": 0, "failed": 0, "gap": 0.0}
		rows[trick] = row
		p.play.trick_landed.connect(func(t: Trick, _q: int) -> void: row.landed += 1 if t == trick else 0)
		p.play.trick_failed.connect(func(t: Trick, _why: String) -> void: row.failed += 1 if t == trick else 0)
		p.play.touched.connect(func(part: StringName, side: int, _q: int) -> void:
			row.landed += 1 if trick.is_basic() and part == trick.part else 0
			if part == &"foot":  # the boot is where the ball is struck
				row.gap = maxf(row.gap, p.avatar.rig.foot_world[side].distance_to(p.ball.global_position)))
	await seconds(9)
	for trick: Trick in rows:
		check(rows[trick].landed >= 2, "%s landed %d times (%d failures)" % [trick.title, rows[trick].landed, rows[trick].failed])
		check(rows[trick].gap < 0.42, "%s: boot %.2f m from the ball at contact" % [trick.title, rows[trick].gap])


## Where the ball is relative to the body (x towards the working foot), every physics frame of one trick.
func _ball_path(id: StringName, at: Vector3) -> Array[Vector3]:
	var p := new_player(at)
	var out: Array[Vector3] = []
	await seconds(0.5)
	bot(p, [id], false)
	await until(func() -> bool: return p.play.cur == Tricks.get_trick(id), 4.0)
	for i in 100:
		out.append(p.global_transform.affine_inverse() * p.ball.global_position * Vector3(Freestyle.SIDE[p.play.side], 1, 1))
		await get_tree().physics_frame
	return out


func test_rainbow_goes_over_the_head_from_behind() -> void:
	floor_box()
	var path := await _ball_path(&"rainbow_flick", Vector3.ZERO)
	var rising := path.slice(0, 50).filter(func(b: Vector3) -> bool: return b.y > 0.35 and b.y < 1.5)
	check(rising.size() > 5 and rising.all(func(b: Vector3) -> bool: return b.z < -0.1), "the ball climbs behind the body")
	var crossing := range(30, path.size()).filter(func(i: int) -> bool: return path[i - 1].z < 0.0 and path[i].z >= 0.0)
	check(crossing.size() == 1 and path[crossing[0]].y > 1.95, "it passes over the head once")
	check(path[-1].z > 0.25, "and comes down in front, at %.2f m" % path[-1].z)


## A dribble goes somewhere: the body runs on, the ball stays close and nobody drifts off without it.
func test_dribbles_travel_with_the_ball() -> void:
	floor_box()
	var ids: Array[StringName] = [&"stepover", &"scissors", &"la_croqueta", &"elastico", &"body_feint", &"cruyff_turn", &"drag_back"]
	var players: Array[Freestyler] = []
	for i in ids.size():
		players.append(new_player(Vector3(i * 12.0, 0, 0), i + 1))
	await seconds(0.5)
	for i in ids.size():
		players[i].play.perform(ids[i])
	await seconds(1.3)
	for i in ids.size():
		var p := players[i]
		var gone := (p.global_position - Vector3(i * 12.0, 0, 0)).length()
		check(gone > 0.7, "%s takes the body along: %.2f m" % [ids[i], gone])
		check(p.play.ball_distance() < 1.5, "%s keeps the ball: %.2f m away" % [ids[i], p.play.ball_distance()])


func test_nobody_else_stops_the_recording_under_a_trick() -> void:
	floor_box()
	var p := new_player()
	bot(p, [&"pirouette"])
	for i in 600:
		if p.play.cur and p.play.cur.id == &"pirouette" and p.play.t > 0.2:
			break
		await get_tree().physics_frame
	p.avatar.stop_gesture()  # what the end of a fidget or a celebration does
	check(p.avatar.motion.clip == &"pirouette", "it goes on")


## A second press as the first leg lands: the other one goes round before the ball is taken away.
func test_a_double_stepover_comes_before_the_way_out() -> void:
	floor_box()
	var p := new_player()
	var kicks := [0]
	await seconds(0.5)
	p.ball.kicked.connect(func(_s: float, _part: StringName) -> void: kicks[0] += 1)
	p.play.perform(&"stepover")
	await seconds(0.1)
	var first := p.play.side
	p.play.perform(&"double_stepover")  # early, and still not forgotten
	await seconds(0.65)
	check(p.play.cur != null and p.play.cur.id == &"double_stepover" and p.play.side != first, "the other foot is on its way round")
	check(kicks[0] == 0 and p.play.combo.sequence.size() == 1, "the ball has not been touched, the first one counts")
	await seconds(0.8)
	check(kicks[0] == 1, "one way out for both, %d" % kicks[0])


func test_behind_the_leg_uses_the_far_side() -> void:
	floor_box()
	var path := await _ball_path(&"behind_the_leg", Vector3.ZERO)
	check(path.slice(20, 50).any(func(b: Vector3) -> bool: return b.x < -0.25 and b.z < 0.1), "the ball is struck beside the standing leg")
	check(path[75].y > 0.5 and path[75].z > 0.2, "and comes back to the front")


func test_tricks_differ() -> void:
	var seen := {}
	for t in Tricks.all:
		var key := str(t.events, t.keys, t.clip)
		check(not seen.has(key), "%s does not copy the movement of %s" % [t.title, seen.get(key, "")])
		seen[key] = t.title
		check(t.tip != "" and t.points > 0, "%s has a description and a value" % t.title)
	var ground := Tricks.all.filter(func(t: Trick) -> bool: return t.category == Trick.Category.GROUND)
	for t: Trick in ground:
		if t.follows.is_empty() and not t.drawn:
			check(ground.any(func(o: Trick) -> bool: return t.id in o.follows and o.button == "trick" and o.direction == "N"), "%s flows into something on a second press" % t.title)
	var inputs := {}
	for t in Tricks.all:
		if t.follows.is_empty() and t.ball == Trick.Ball.GROUND and not t.drawn:
			var key := "%s%s%s" % [t.button, t.control, t.direction]
			check(not inputs.has(key), "%s has an input of its own" % t.title)
			inputs[key] = true


## The same press grades from perfect to failure as it moves away from the right moment.
func test_timing_grades() -> void:
	floor_box()
	var got := {}
	for error: float in [0.0, 0.08, 0.15]:
		var p := new_player(Vector3(error * 100, 0, 0))
		await get_tree().physics_frame
		p.ball.place(Vector3(error * 100, 1.2, 0.4))
		var q := [-1]
		p.play.touched.connect(func(_part: StringName, _side: int, quality: int) -> void:
			if q[0] < 0:
				q[0] = quality)
		p.play.mode = Freestyle.Mode.AIR
		await until(func() -> bool: return p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD + error, 1.0)
		p.play.perform(&"instep_juggle")  # a plain press this early would pick the thigh
		await seconds(0.5)
		got[error] = q[0]
	check(got[0.0] == 3, "on the beat is perfect, got %d" % got[0.0])
	check(got[0.08] < 3 and got[0.08] >= 1, "slightly early is good or great, got %d" % got[0.08])
	check(got[0.15] < got[0.08], "earlier still is worse, got %d after %d" % [got[0.15], got[0.08]])


func test_no_input_drops_the_ball() -> void:
	floor_box()
	var p := new_player()
	var log := {"grounded": 0, "banked": -1, "clean": true}
	p.play.ball_grounded.connect(func() -> void: log.grounded += 1)
	p.play.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		log.banked = points
		log.clean = clean)
	await seconds(0.5)
	p.play.perform(&"toe_flick")
	await seconds(3.5)
	check(log.grounded == 1, "the ball reaches the floor once")
	check(log.banked > 0 and not log.clean, "the combo ends without the clean bonus")
	check(p.play.combo.is_empty(), "a new combo starts empty")


func test_locked_and_unreachable() -> void:
	floor_box()
	var p := new_player()
	var locked := []
	p.play.locked_trick.connect(func(t: Trick) -> void: locked.append(t.id))
	p.play.tier = 0
	await seconds(0.5)
	p.play.press("jump", true, "N")  # two-foot hop flick, opens at tier 1
	await seconds(0.8)
	check(&"hop_flick" in locked, "a locked trick reports itself")
	check(p.play.previous != &"hop_flick", "and is not performed")
	p.ball.place(Vector3(0, 0.12, 4))
	await seconds(0.3)
	p.play.press("trick")
	await seconds(1)
	check(p.play.combo.is_empty(), "no trick without a ball in reach")


## A follow-up that is still locked must not swallow the press: the plain move comes instead.
func test_locked_follow_up_gives_the_plain_move() -> void:
	var p := new_player()
	p.play.tier = 0
	p.play.previous = &"scissors"
	p.play.since_previous = 0.1
	check(p.play.preview("trick", false, "N").id == &"stepover", "a rookie gets a stepover after the scissors")
	p.play.tier = 1
	check(p.play.preview("trick", false, "N").id == &"heel_chop", "a street player gets the heel chop")


func test_two_presses_make_a_chain() -> void:
	floor_box()
	var p := new_player()
	p.play.tier = 4
	var done := []
	p.play.trick_landed.connect(func(t: Trick, _q: int) -> void: done.append(t.id))
	await seconds(0.8)
	p.play.press("trick", true, "S")
	await seconds(0.05)
	p.play.release("trick")
	await seconds(0.3)
	p.play.press("trick")  # while the first move is still running
	await seconds(1.4)
	check(done == [&"la_croqueta", &"double_croqueta"], "two presses gave %s" % [done])


func test_stall_needs_balance() -> void:
	floor_box()
	var held := {}
	for steer: bool in [true, false]:
		var p := new_player(Vector3(0 if steer else 10, 0, 0))
		var b := bot(p, [&"foot_stall"], false)
		b.stall_for = 6.0
		var best := [0.0]
		p.play.stall_held.connect(func(_part: StringName, s: float) -> void: best[0] = maxf(best[0], s))
		await until(func() -> bool: return p.play.mode == Freestyle.Mode.STALL, 6.0)
		if not steer:
			b.set_physics_process(false)
			p.wish = Vector3.ZERO
		await seconds(5.5)
		held[steer] = best[0]
	check(held[true] > 5.0, "steering holds the stall (%.1f s)" % held[true])
	check(held[false] < 4.0, "doing nothing loses it (%.1f s)" % held[false])


## Holding the button winds up beside the ball, letting go brings foot and ball together, standing and on the run.
func test_shots_and_passes() -> void:
	floor_box()
	for run: bool in [false, true]:
		for hold: float in [0.05, 0.4, 0.9]:
			var p := new_player()
			var play := p.play
			var what := "%s, held %.2f s" % ["on the run" if run else "standing", hold]
			await seconds(0.6)
			p.aim = Vector3.BACK
			p.wish = Vector3.BACK if run else Vector3.ZERO
			await seconds(1.0)
			var gaps: Array[float] = []
			var speed: Array[float] = []
			p.ball.kicked.connect(func(strength: float, part: StringName) -> void:
				if part == &"strike":
					gaps.append((p.avatar.rig.get_skeleton().global_transform * p.avatar.rig.foot_out[play.side].origin).distance_to(p.ball.global_position))
					speed.append(strength))
			play.press("shoot")
			await seconds(hold)
			if not run and hold > 0.5:
				check(play.cur.id == &"strike" and p.avatar.rig.foot_out[play.side].origin.z < -0.4, "%s: the leg is drawn back" % what)
			play.release("shoot")
			check(await until(func() -> bool: return not gaps.is_empty(), 0.6), "%s: the ball is hit soon" % what)
			if gaps:
				check(gaps[0] < 0.42, "%s: with the foot, %.2f m away" % [what, gaps[0]])
				check((speed[0] < 7.0) == (hold < 0.1), "%s: %.1f m/s" % [what, speed[0]])
			p.ball.free()
			p.free()


func test_a_wind_up_can_be_a_fake() -> void:
	floor_box()
	var p := new_player()
	await seconds(1.0)
	p.play.press("shoot")
	await seconds(0.4)
	check(p.play.cur.id == &"strike", "winding up")
	p.play.press("trick")
	await seconds(0.1)
	check(p.play.cur != null and p.play.cur.id == &"stepover" and p.play.charge < 0.0, "a trick instead")
	await seconds(1.0)
	p.play.release("shoot")
	await seconds(0.4)
	check(p.play.ball_distance() < 1.5, "and the ball stays")
	p.play.press("shoot")
	await seconds(0.4)
	p.wish = Vector3.BACK
	await seconds(0.1)
	check(p.play.cur == null and p.play.charge > 0.0, "running off keeps the power")


func test_shoot_again_during_a_kick_or_a_trick() -> void:
	floor_box()
	var p := new_player()
	await seconds(1.0)
	p.play.press("shoot")
	await seconds(0.5)
	p.play.release("shoot")
	await until(func() -> bool: return p.play.t > 0.05, 0.5)
	p.play.press("shoot")
	await seconds(0.1)
	check(p.play.cur.id == &"strike" and p.play.t > 0.1, "the swing goes on (%.2f)" % p.play.t)
	p.play.release("shoot")
	await seconds(1.0)
	p.ball.place(p.global_position + Vector3(0, 0.11, 0.4))
	await seconds(0.5)
	p.play.press("trick")
	await seconds(0.2)
	var move := p.play.cur
	p.play.press("shoot")
	p.play.press("trick")
	await seconds(0.05)
	check(move != null and p.play.cur == move, "a second press does not cut the running trick")


func test_full_power_stays_under_the_bar() -> void:
	floor_box()
	var p := new_player()
	for metres: float in [5.0, 7.0, 9.0, 11.0]:
		var top := 0.0
		for q in p.ball.predict(90, Vector3(0, 0.11, 0), p.play.strike_velocity(Vector3.BACK, 1.0)):
			if q.z < metres:
				top = q.y
		between(top, 0.5, Pitch.GOAL.y - Football.RADIUS, "height after %d metres" % metres)
