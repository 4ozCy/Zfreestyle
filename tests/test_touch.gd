extends "res://tests/test_case.gd"
## How keeping the ball up behaves from one touch to the next: height, rhythm, spin, where the ball comes down and what the body does.

const BONES: Array[StringName] = [&"Hips", &"LeftHand", &"RightHand"]


class Run:
	var tops: Array[float] = []  ## highest point of the ball above the floor after each touch
	var gaps: Array[float] = []  ## seconds from touch to touch
	var spins: Array[float] = []
	var offs: Array[float] = []  ## metres from the comfortable spot at which the ball is going to come down
	var moves: Array[float] = []  ## metres the body moves from touch to touch
	var hips := 0.0  ## metres they travel per touch
	var feet := 0.0  ## the same for both feet together
	var grades: Array[int] = [0, 0, 0, 0]
	var drops := 0
	var spread := {}  ## bone -> mean distance in metres from its mean position at the same moment of the trick


	static func width(of: Array[float]) -> float:
		return of.max() - of.min()


	static func mean(of: Array[float]) -> float:
		return of.reduce(func(sum: float, x: float) -> float: return sum + x, 0.0) / maxi(of.size(), 1)


## Keeps the ball up `touches` times. `error`: seconds each touch is off the ideal moment, early and late in turn.
func _keep_up(p: Freestyler, touches: int, error := 0.0, id := &"instep_juggle") -> Run:
	var run := Run.new()
	var last := {"at": -1, "top": 0.0, "body": Vector3.ZERO}
	var seen := {}
	var before := {}
	var skeleton := p.avatar.rig.get_skeleton()
	p.play.combo_banked.connect(func(_c: Combo, _p: int, clean: bool) -> void: run.drops += 0 if clean else 1)
	p.ball.kicked.connect(func(_strength: float, _part: StringName) -> void:
		var now := Engine.get_physics_frames()
		if last.at >= 0:
			run.gaps.append(float(now - last.at) / Engine.physics_ticks_per_second)
			run.tops.append(last.top)
			run.moves.append(p.global_position.distance_to(last.body))
		run.grades[p.play.quality] += 1
		run.spins.append(p.ball.angular_velocity.length())
		var f := p.ball.fall(Tricks.FOOT.y)
		var foot := 1 - p.play.side
		run.offs.append((Vector3(f.x, 0, f.z) - p.play._meet_point(Tricks.get_trick(&"instep_juggle"), foot)).slide(Vector3.UP).length())
		last.at = now
		last.top = 0.0
		last.body = p.global_position)
	p.avatar.rig.modification_processed.connect(func() -> void:
		if last.at >= 0:
			for bone: StringName in [&"Hips", &"LeftFoot", &"RightFoot"]:
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
				var way := at.distance_to(before.get(bone, at))
				before[bone] = at
				run.hips += way / touches if bone == &"Hips" else 0.0
				run.feet += way / touches if bone != &"Hips" else 0.0
		var k := roundi(p.play.t * 60.0)
		if p.play.cur and p.play.cur.id == id and k in [-4, 0, 6, 12]:
			for bone in BONES:
				seen.get_or_add([bone, k, p.play.side], []).append(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin))
	p.play.perform(&"toe_flick")
	await seconds(0.3)
	var late := 1.0
	for i in ceili(touches * 2.0 * Engine.physics_ticks_per_second):
		if run.gaps.size() >= touches:
			break
		last.top = maxf(last.top, p.ball.height())
		if not p.play.busy() and p.play.mode == Freestyle.Mode.AIR:
			var next := id if id == &"instep_juggle" or run.gaps.size() % 2 else &"instep_juggle"
			if p.ball.fall(Tricks.FOOT.y).w <= maxf(Freestyle.LEAD + error * late, 0.02):
				p.play.perform(next)
				late = -late
		await get_tree().physics_frame
	for key: Array in seen:
		var at: Array = seen[key]
		var middle: Vector3 = at.reduce(func(sum: Vector3, x: Vector3) -> Vector3: return sum + x, Vector3.ZERO) / at.size()
		var off: float = at.reduce(func(sum: float, x: Vector3) -> float: return sum + x.distance_to(middle), 0.0) / at.size()
		run.spread.get_or_add(key[0], []).append(off)
	for bone: StringName in run.spread:
		run.spread[bone] = run.spread[bone].reduce(func(sum: float, x: float) -> float: return sum + x, 0.0) / run.spread[bone].size()
	return run


func _report(name: String, run: Run) -> void:
	print("      %s: top %.2f to %.2f m, gap %.2f to %.2f s, spin %.1f to %.1f, down %.0f cm off on average, body moves %.1f cm, hips travel %.1f and feet %.0f cm, grades %s, hips %.1f cm, hands %.1f cm, drops %d" % [name, run.tops.min(), run.tops.max(), run.gaps.min(), run.gaps.max(),
			run.spins.min(), run.spins.max(), Run.mean(run.offs) * 100.0, Run.mean(run.moves) * 100.0, run.hips * 100.0, run.feet * 100.0, run.grades, run.spread[&"Hips"] * 100.0, (run.spread[&"LeftHand"] + run.spread[&"RightHand"]) * 50.0, run.drops])


## One plain press at the ideal moment, let go after `for_` seconds. Returns how high the ball goes above the contact and when it is back.
func _press(p: Freestyler, for_: float) -> Vector2:
	await until(func() -> bool: return not p.play.busy() and p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD, 3.0)
	p.play.press("touch")
	var until_ := Engine.get_physics_frames() + roundi(for_ * Engine.physics_ticks_per_second)
	var hit := {"at": -1, "from": 0.0}
	var struck := func(_strength: float, _part: StringName) -> void:
		hit.at = Engine.get_physics_frames()
		hit.from = p.ball.global_position.y
	p.ball.kicked.connect(struck, CONNECT_ONE_SHOT)
	var top := 0.0
	for i in 240:
		if Engine.get_physics_frames() == until_:
			p.play.release("touch")
		if hit.at >= 0:
			top = maxf(top, p.ball.global_position.y)
			if p.ball.linear_velocity.y < 0.0 and Engine.get_physics_frames() > until_:
				break
		await get_tree().physics_frame
	return Vector2(top - hit.from, (Engine.get_physics_frames() - hit.at) / float(Engine.physics_ticks_per_second) + p.ball.fall(Tricks.FOOT.y).w)


func _juggling(at := Vector3.ZERO, seed_ := 1) -> Freestyler:
	var p := new_player(at, seed_)
	p.play.perform(&"toe_flick")
	await seconds(0.3)
	return p


func test_touches_vary() -> void:
	floor_box()
	for error: float in [0.0, 0.08, 0.15] if OS.has_environment("VERBOSE") else []:
		_report("%.2f s off" % error, await _keep_up(new_player(Vector3(error * 100.0, 0, 9)), 30, error))
	for seed_ in [1, 2, 3]:
		var p := new_player(Vector3(seed_ * 6.0, 0, 0), seed_)
		var run := await _keep_up(p, 30)
		between(Run.width(run.tops), 0.05, 0.15, "metres between the lowest and the highest perfect touch")
		check(Run.width(run.gaps) >= 0.02, "seconds between the quickest and the slowest: %.3f" % Run.width(run.gaps))
		check(Run.width(run.spins) > 2.0, "the spin differs by %.1f rad/s" % Run.width(run.spins))


func test_variation_never_costs_the_ball() -> void:
	floor_box()
	var runs := {}
	for assist in 3:
		var p := new_player(Vector3(assist * 6.0, 0, 0), assist + 1)
		p.play.assist = assist
		(func() -> void: runs[assist] = await _keep_up(p, 150)).call()
	await until(func() -> bool: return runs.size() == 3, 180.0)
	for assist in 3:
		var run: Run = runs.get(assist)
		if check(run != null and run.gaps.size() == 150, "150 touches in a row with assist %d" % assist):
			check(run.drops == 0, "dropped %d times" % run.drops)
			check(run.grades[3] == run.grades.reduce(func(a: int, b: int) -> int: return a + b), "all of them perfect: %s" % [run.grades])


func test_timing_shows_in_the_ball() -> void:
	floor_box()
	var perfect := await _keep_up(new_player(), 40)
	check(perfect.offs.max() <= 0.05, "perfect touches come down %.3f m off at most" % perfect.offs.max())
	var great := await _keep_up(new_player(Vector3(6, 0, 0)), 40, 0.08)
	var good := await _keep_up(new_player(Vector3(12, 0, 0)), 40, 0.15)
	check(good.grades[1] > 15, "half of them only good: %s" % [good.grades])
	between(Run.mean(great.offs), 0.06, 0.12, "metres off after great touches")
	check(good.drops == 0 and good.gaps.size() == 40, "good ones can all be played on: %d drops in %d" % [good.drops, good.gaps.size()])
	var worst := good.offs.duplicate()
	worst.sort()
	check(Run.mean(worst.slice(-good.grades[1])) >= 0.15, "merely good touches come down %.3f m off on average" % Run.mean(worst.slice(-good.grades[1])))


func test_the_press_sets_the_height() -> void:
	floor_box()
	for seed_ in [1, 2, 3]:
		var p := await _juggling(Vector3(seed_ * 6.0, 0, 0), seed_)
		var tap := await _press(p, 0.07)
		var normal := await _press(p, 0.10)
		var held := await _press(p, 0.40)
		between(tap.x, 0.35, 0.50, "metres a quick tap sends the ball up")
		between(normal.x, 0.50, 0.75, "metres a normal press sends it up")
		check(held.x >= 1.2, "a held button sends it up %.2f m" % held.x)
		check(tap.y <= normal.y - 0.1, "the ball is back after %.2f s from a tap, %.2f s from a press" % [tap.y, normal.y])
		check(p.play.mode == Freestyle.Mode.AIR, "still in the air")


func test_no_step_between_low_and_high() -> void:  # a thumb is not exact to the hundredth
	floor_box()
	var p := await _juggling()
	var before := 0.0
	for frames in range(4, 18):
		var up := (await _press(p, frames / 60.0)).x
		if before > 0.0:
			check(up - before < 0.2, "one sixtieth longer on the button: from %.2f to %.2f m" % [before, up])
		before = up


func test_nobody_else_minds_the_button() -> void:
	floor_box()
	var p := await _juggling()
	p.play.press("touch")  # too early for this ball, and the thumb stays down
	var run := await _keep_up(p, 10)
	between(run.tops.slice(1).max(), 0.88, 1.10, "metres high")


func test_a_quick_tap_still_reaches_the_mate() -> void:
	floor_box()
	var p := await _juggling()
	p.play.mate = new_player(Vector3(0, 0, Freestyle.APART), 2).play
	var tap := await _press(p, 0.05)
	between(tap.x, 1.2, 1.6, "metres up on the way over")


## Whatever the moment, a press by the ball does something, and the ball is up again soon.
func test_no_press_is_lost() -> void:
	floor_box()
	var results := {}
	var lates: Array[float] = [-0.3, -0.1, 0.0, 0.1, 0.14, 0.16, 0.18, 0.22, 0.3, 0.36, 0.42, 0.5, 0.6, 0.7, 0.9, 1.3, 2.0]
	for i in lates.size():
		var p := new_player(Vector3((i % 6 - 3) * 12, 0, (i / 6) * 12 - 12), i + 1)
		_press_late(p, lates[i], results)
	await until(func() -> bool: return results.size() == lates.size(), 9.0)
	for late in lates:
		check(results.get(late, INF) < 1.3, "%.2f s late: the ball is off the foot %.2f s after the press" % [late, results.get(late, INF)])


func _press_late(p: Freestyler, late: float, results: Dictionary) -> void:
	p.play.perform(&"toe_flick")
	var met := [false]
	await until(func() -> bool: return p.play.mode == Freestyle.Mode.AIR and p.ball.fall(Tricks.FOOT.y).w < 0.45, 2.0)
	await seconds(maxf(p.ball.fall(Tricks.FOOT.y).w - Freestyle.LEAD + late, 0.0))
	p.play.touched.connect(func(_part: StringName, _side: int, _quality: int) -> void: met[0] = true)
	p.play.trick_done.connect(func(_t: Trick, _q: int) -> void: met[0] = true)
	var from := Engine.get_physics_frames()
	p.play.press("touch")
	_let_go(p, 0.1)
	if await until(func() -> bool: return met[0], 2.0):
		results[late] = float(Engine.get_physics_frames() - from) / Engine.physics_ticks_per_second


func _let_go(p: Freestyler, after: float) -> void:
	await seconds(after)
	p.play.release("touch")


func test_a_save_keeps_the_combo_and_brings_time() -> void:
	floor_box()
	var p := await _juggling()
	var saves := [0]
	p.play.saved.connect(func() -> void: saves[0] += 1)
	await until(func() -> bool: return p.play._bounces == 1, 2.0)
	var points := p.play.combo.base
	p.play.press("touch")
	_let_go(p, 0.05)
	check(await until(func() -> bool: return saves[0] == 1, 0.3), "the foot gets to it at once")
	check(points > 0.0 and p.play.combo.base >= points, "the combo goes on")
	var top := 0.0
	for i in 50:
		top = maxf(top, p.ball.height())
		await get_tree().physics_frame
	between(top, 1.1, 1.35, "metres high, even after a quick tap")
	check(p.play._bounces == 0 and p.play.mode == Freestyle.Mode.AIR, "and it is in the air again")


func test_a_ball_out_of_reach_is_lost() -> void:
	floor_box()
	var p := await _juggling()
	p.ball.place(p.global_position + Vector3(2.0, 0.3, 0.0))
	p.play.press("touch")
	await seconds(0.3)
	check(not p.play.saving, "nobody is that long")


## The body lives between two touches, and is still while the ball rests on it.
func test_the_body_is_no_statue() -> void:
	floor_box()
	var p := await _juggling()
	var way := {"free": 0.0, "touches": 0, "slid": 0.0, "stood": 0.0}
	var last := {}
	var spots: Array[Array] = [[], []]
	var skeleton := p.avatar.rig.get_skeleton()
	var rig := p.avatar.rig
	rig.modification_processed.connect(func() -> void:
		var hips := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"Hips"))).origin
		if last.has("hips") and (p.play.cur == null or p.play.t > 0.3):
			way.free += hips.distance_to(last.hips)
		last.hips = hips
		for i in 2:
			var sole := (skeleton.global_transform * (rig.foot_out[i] * BodyRig.PATCH[&"sole"])).slide(Vector3.UP)
			if rig._step_t[i] >= 1.0 and rig.pose.foot_weight[i] == 0.0:
				if spots[i].is_empty() or spots[i][-1].distance_to(rig._plant[i]) > 0.02:
					spots[i].append(rig._plant[i])
				elif last.has(i):
					way.slid += sole.distance_to(last[i])
					way.stood += get_process_delta_time()
				last[i] = sole
			else:
				last.erase(i))
	for i in 600:
		if not p.play.busy() and p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD:
			p.play.perform(&"instep_juggle")
			way.touches += 1
		await get_tree().physics_frame
	check(way.free / way.touches > 0.03, "the hips travel %.1f cm after the foot is down again" % (way.free / way.touches * 100.0))
	check(mini(spots[0].size(), spots[1].size()) >= 3, "both feet find new places: %d and %d in ten seconds" % [spots[0].size(), spots[1].size()])
	check(way.slid / way.stood < 0.05, "a standing foot stands: %.3f m/s" % (way.slid / way.stood))
	p.play.perform(&"foot_stall")
	await until(func() -> bool: return p.play.mode == Freestyle.Mode.STALL, 1.5)
	await seconds(0.6)
	check(p.play.mode == Freestyle.Mode.STALL and p.avatar.get_node("../TrickPose")._alive == 0.0, "calm in a stall")


## A ball that comes down a little off gets steps, one that is as good as lost gets the whole body.
func test_a_loose_ball_is_worked_for() -> void:
	floor_box()
	var out := {}
	for i in 12:
		_go_and_get_it(Vector3(i % 4 * 6 - 9, 0, i / 4 * 6 - 6), [0.0, 0.14, 0.32][i / 4], i, out)
	await until(func() -> bool: return out.size() == 12, 6.0)
	var mean := func(from: int, what: String) -> float: return range(from, from + 4).reduce(func(sum: float, i: int) -> float: return sum + out[i][what], 0.0) / 4.0
	check(range(8).all(func(i: int) -> bool: return out[i].quality == 3) and range(8, 12).all(func(i: int) -> bool: return out[i].saved), "all of them can be played")
	check(mean.call(4, "way") > 0.05, "14 cm off: the feet or the body go %.1f cm with it" % (mean.call(4, "way") * 100.0))
	check(mean.call(8, "low") < mean.call(0, "low") - 0.08, "the hips go down to %.2f m instead of %.2f" % [mean.call(8, "low"), mean.call(0, "low")])
	check(mean.call(8, "arm") > mean.call(0, "arm") + 0.08, "the arm on the other side goes out to %.2f m instead of %.2f" % [mean.call(8, "arm"), mean.call(0, "arm")])
	check(mean.call(8, "after") > mean.call(0, "after") - 0.03, "and one touch later they stand at %.2f m again, usual is %.2f" % [mean.call(8, "after"), mean.call(0, "after")])


func _go_and_get_it(at: Vector3, off: float, i: int, out: Dictionary) -> void:
	var p := await _juggling(at, i)
	var rig := p.avatar.rig
	var sk := rig.get_skeleton()
	var bone := {}
	rig.modification_processed.connect(func() -> void:  # any other time shows the bones without what the rig does to them
		for what: StringName in [&"Hips", &"LeftHand", &"RightHand"]:
			bone[what] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(what)).origin)
	await until(func() -> bool: return p.play.cur == null and p.play.mode == Freestyle.Mode.AIR and p.ball.linear_velocity.y > 0.0, 2.0)
	await seconds(0.05)
	var v := p.ball.linear_velocity
	var to := Vector3(off, 0, 0).rotated(Vector3.UP, i * TAU / 4.0 + 0.4)
	p.ball.linear_velocity = v + to / maxf(p.ball.fall(Tricks.FOOT.y).w, 0.1)
	var from: Vector3 = p.global_position
	if off > 0.3:  # the press comes after the bounce
		await until(func() -> bool: return p.play._bounces == 1, 2.0)
		p.play.press("touch")
		_let_go(p, 0.1)
	else:
		await until(func() -> bool: return not p.play.busy() and p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD, 2.0)
		p.play.perform(&"instep_juggle")
	var row := {"low": 9.0, "arm": 0.0, "after": 0.0}
	await until(func() -> bool: return p.play.cur != null and p.play.t >= -0.03, 0.5)
	while p.play.cur != null and p.play.t < 0.12:
		row.low = minf(row.low, bone[&"Hips"].y)
		var hand: Vector3 = bone[&"LeftHand" if p.play.side == 1 else &"RightHand"] - bone[&"Hips"]
		row.arm = maxf(row.arm, Vector2(hand.x, hand.z).length())
		row.quality = p.play.quality
		row.saved = p.play.saving
		await get_tree().process_frame
	row.way = (p.global_position - from).slide(Vector3.UP).length()
	await until(func() -> bool: return not p.play.busy() and p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD, 2.0)
	p.play.perform(&"instep_juggle")
	await until(func() -> bool: return p.play.cur != null and p.play.t >= 0.0, 0.5)
	row.after = bone[&"Hips"].y
	out[i] = row
