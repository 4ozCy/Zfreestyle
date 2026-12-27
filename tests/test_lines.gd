extends "res://tests/test_case.gd"
## Drawing on the buttons: free lines in the air, moves under the ball, catches, and strings of ground tricks.

const OUT := Vector2i(2, 0)  ## a circle that goes to the body's left first
const BACK := Vector2i(-2, 0)
const UP := Vector2i(0, 1)
const DOWN := Vector2i(0, -1)
const LEFT := Vector2i(1, 0)
const RIGHT := Vector2i(-1, 0)


## A player who keeps the ball up already.
func _juggling(at := Vector3.ZERO, seed_ := 1) -> Freestyler:
	var p := new_player(at, seed_)
	await seconds(0.4)
	p.play.perform(&"toe_flick")
	await until(func() -> bool: return p.play.mode == Freestyle.Mode.AIR and p.play.cur == null, 2.0)
	return p


func _landed(p: Freestyler) -> Array[String]:
	var out: Array[String] = []
	p.play.trick_landed.connect(func(t: Trick, _q: int) -> void: out.append_array([t.title] if t.category != Trick.Category.FLICK else []))
	p.play.trick_failed.connect(func(t: Trick, why: String) -> void: out.append("%s: %s" % [t.title, why]))
	return out


func _draw(p: Freestyler, button: String, strokes: Array) -> void:
	p.play.sketch(button)
	for k: Vector2i in strokes:
		p.play.draw(button, k)
	p.play.lift(button)


## Plain touches until the ball is safe again, so that the last trick counts.
func _settle(p: Freestyler, touches := 2) -> void:
	for i in touches:
		_draw(p, "touch", [UP])
		await until(func() -> bool: return p.play.cur != null and p.play.t >= 0.0, 2.0)
		await until(func() -> bool: return p.play.cur == null, 2.0)


func test_spelling() -> void:
	check(Lines.spell([OUT, BACK], 1.0) == "oi" and Lines.spell([OUT, BACK], -1.0) == "io", "a circle to the left is outside for the left foot and inside for the right one")
	check(Lines.spell([LEFT, RIGHT], -1.0) == "cC", "a swipe takes the leg of the far side over the ball")
	check(Lines.title("ooo") == "Triple World" and Lines.title("oocO") == "Double World + Crossover + Hop World", "lines are named after their parts: " + Lines.title("oocO"))
	check(Tricks.line("oo") == Tricks.get_trick(&"double_around_the_world"), "a line that is in the book is the trick from the book")
	for code: String in ["i", "ooo", "oooo", "oi", "oc", "ic", "oO", "oCo", "cC", "OoO", "ioC", "ccc"]:
		var t := Tricks.line(code)
		for limb: String in ["foot", "other"]:
			var keys: Array = t.keys.get(limb, [])
			for i in range(1, keys.size()):
				check(keys[i][0] > keys[i - 1][0], "%s, %s: key %d comes after the one before" % [code, limb, i])


## Every combination of up to three letters that fits into one flight is done for real.
func test_any_line_works() -> void:
	floor_box()
	var letters := {"o": OUT, "i": BACK, "c": LEFT, "C": RIGHT, "O": UP}  # for the right foot, i is out and o is in: all get their turn
	var rows := []
	var n := 0
	for a: String in letters:
		for b: String in ["", "o", "i", "c", "C", "O"]:
			for c: String in ["", "o", "c"]:
				var strokes: Array[Vector2i] = []
				strokes.assign([a, b, c].filter(func(x: String) -> bool: return x != "").map(func(x: String) -> Vector2i: return letters[x]))
				if b == "" and c != "" or not Freestyle.SIDE.all(func(s: float) -> bool: return Lines.fits(Lines.spell(strokes, s))):
					continue
				rows.append([Vector3(n % 10 * 6 - 30, 0, n / 10 * 6 - 30), strokes])
				n += 1
	check(rows.size() > 30, "%d lines" % rows.size())
	var done := [0]
	for r: Array in rows:
		_one_line(r[0], r[1], done)
	await until(func() -> bool: return done[0] == rows.size(), 12.0)
	check(done[0] == rows.size(), "%d of %d finished" % [done[0], rows.size()])


func _one_line(at: Vector3, strokes: Array[Vector2i], done: Array) -> void:
	var p := await _juggling(at, int(at.x * 7 + at.z))
	var landed := _landed(p)
	var side := [0]
	p.play.trick_started.connect(func(t: Trick) -> void: side[0] = p.play.side if not t.is_basic() else side[0])
	_draw(p, "trick", strokes)
	await until(func() -> bool: return p.play.cur != null and p.play._line != "", 2.0)
	await until(func() -> bool: return p.play.cur == null, 2.0)
	await _settle(p, 1)
	var want := Tricks.line(Lines.spell(strokes, Freestyle.SIDE[side[0]])).title
	check(landed == [want], "%s: got %s" % [want, landed])
	done[0] += 1


## Circles drawn after the kick still count, as long as the ball is up.
## Quick and low round a low ball, slow and high round a high one, and the boot goes round it. More than one circle in a flight brushes it.
func test_tricks_fit_the_height_of_the_ball() -> void:
	floor_box()
	var out := {}
	var ids: Array[StringName] = [&"around_the_world", &"reverse_around_the_world", &"double_around_the_world", &"line_oi", &"line_ooo", &"line_oc"]
	for i in ids.size():
		for how in 2:
			for foot in 2:
				_fitted(Vector3(i * 6 - 15, 0, how * 6 + foot * 12), ids[i], how == 1, foot, out)
	await until(func() -> bool: return out.size() == ids.size() * 4, 9.0)
	for id in ids:
		for foot in 2:
			var low: Dictionary = out.get([id, false, foot], {})
			var high: Dictionary = out.get([id, true, foot], {})
			if check(not low.is_empty() and not high.is_empty(), "%s is played from both" % id):
				check(low.lasts < high.lasts - 0.04 and low.top < high.top - 0.05, "%s: %.2f s and %.2f m from low, %.2f s and %.2f m from high" % [id, low.lasts, low.top, high.lasts, high.top])
				var turns := String(id).trim_prefix("line_").length() if String(id).begins_with("line_") else 2 if id == &"double_around_the_world" else 1
				check(minf(low.near, high.near) > [0.0, 0.115, 0.095, 0.070][turns], "%s: the boot stays %.1f and %.1f cm from the middle of the ball" % [id, low.near * 100.0, high.near * 100.0])
				check(low.quality == high.quality and low.quality == 3 and low.points == high.points and low.points > 0, "%s: perfect from both, %d and %d points" % [id, low.points, high.points])


func _fitted(at: Vector3, id: StringName, high: bool, foot: int, out: Dictionary) -> void:
	var p := await _juggling(at, int(at.x * 3 + at.z) + foot)
	var trick := Tricks.line(String(id).trim_prefix("line_")) if String(id).begins_with("line_") else Tricks.get_trick(id)
	await until(func() -> bool: return p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD, 2.0)
	p.play.press("touch")
	await seconds(0.3 if high else 0.04)
	p.play.release("touch")
	await until(func() -> bool: return not p.play.busy() and p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD, 2.0)
	var r := Freestyle.Request.new()
	r.trick = trick
	r.button = "trick"
	r.side = foot
	p.play._request = r
	await until(func() -> bool: return p.play.cur == trick and p.play.t >= 0.0, 0.5)
	var row := {"top": 0.0, "near": 9.0, "quality": p.play.quality, "points": 0, "lasts": p.ball.fall(Tricks.FOOT.y).w}
	p.play.trick_done.connect(func(_t: Trick, _q: int) -> void: row.points = p.play.combo.last_gain)
	while p.play.cur == trick:
		row.top = maxf(row.top, p.ball.height())
		if p.play.t > 0.08:
			var rig := p.avatar.rig
			for patch: StringName in [&"sole", &"toe", &"instep"]:
				var spot: Vector3 = rig.get_skeleton().global_transform * (rig.foot_out[p.play.side] * (BodyRig.PATCH[patch] * Vector3(Freestyle.SIDE[p.play.side], 1, 1)))
				row.near = minf(row.near, spot.distance_to(p.ball.global_position))
		await get_tree().physics_frame
	out[[id, high, foot]] = row


## Eight in a row look like a person who does something eight times. A recorded move keeps its own time.
func test_no_trick_is_a_copy_of_the_last() -> void:
	floor_box()
	var at := {&"Hips": [], &"LeftHand": [], &"RightHand": []}
	var done := [0]
	for i in 8:
		_copy(Vector3(i % 4 * 6 - 9, 0, i / 4 * 6 - 3), i, at, done)
	await until(func() -> bool: return done[0] == 8, 5.0)
	var off := func(bone: StringName) -> float:
		var mean: Vector3 = at[bone].reduce(func(a: Vector3, b: Vector3) -> Vector3: return a + b) / 8.0
		return at[bone].reduce(func(sum: float, v: Vector3) -> float: return sum + v.distance_to(mean), 0.0) / 8.0
	check(done[0] == 8 and off.call(&"Hips") > 0.01, "the hips are %.1f cm off their mean" % (off.call(&"Hips") * 100.0))
	check((off.call(&"LeftHand") + off.call(&"RightHand")) * 0.5 > 0.04, "the hands %.1f and %.1f cm" % [off.call(&"LeftHand") * 100.0, off.call(&"RightHand") * 100.0])
	var p := await _juggling(Vector3(0, 0, 12))
	for trick: Trick in Tricks.all.filter(func(t: Trick) -> bool: return t.clip != &"" or t.category != Trick.Category.AERIAL):
		check(p.play._fit(trick) == 1.0, "%s keeps its time" % trick.title)


func _copy(where: Vector3, i: int, at: Dictionary, done: Array) -> void:
	var p := await _juggling(where, i)
	for k in 1 + i % 3:  # not all of them at the same point of their breath
		await until(func() -> bool: return not p.play.busy() and p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD, 2.0)
		p.play.perform(&"instep_juggle", 0)
		await until(func() -> bool: return p.play.cur == null, 2.0)
	await until(func() -> bool: return p.ball.fall(Tricks.FOOT.y).w <= Freestyle.LEAD, 2.0)
	p.play.perform(&"around_the_world", 0)
	await until(func() -> bool: return p.play.cur != null and p.play.cur.id == &"around_the_world" and p.play.t >= 0.2, 1.0)
	await p.avatar.rig.modification_processed
	var sk := p.avatar.rig.get_skeleton()
	for bone: StringName in at:
		at[bone].append(p.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin))
	done[0] += 1


func test_adding_in_flight() -> void:
	floor_box()
	var p := await _juggling()
	var landed := _landed(p)
	await until(func() -> bool: return p.ball.fall(Tricks.FOOT.y).w < 0.25, 2.0)  # too late for anything without a kick
	_draw(p, "trick", [OUT])
	await until(func() -> bool: return p.play.cur != null and p.play.t > 0.1, 2.0)
	var first := p.play._line
	p.play.draw("trick", LEFT if p.play.side == 1 else RIGHT)
	p.play.lift("trick")
	await seconds(0.04)
	check(p.play._line == first + "c", "a crossover joins the circle: " + p.play._line)
	for i in 6:
		p.play.draw("trick", OUT)
	p.play.lift("trick")
	await seconds(0.04)
	check(p.play._line.length() < 5 and p.play.waiting(), "what does not fit waits for the next touch")
	await seconds(0.9)
	check(p.play.mode == Freestyle.Mode.AIR and landed.size() == 1, "and is done there: %s" % [landed])


func test_circle_after_a_pop() -> void:
	floor_box()
	var p := await _juggling()
	p.play.perform(&"instep_juggle")
	await until(func() -> bool: return p.play.cur != null and p.play.t > 0.05, 2.0)
	_draw(p, "trick", [OUT])
	await seconds(0.04)
	check(p.play._loose and p.play._line in ["o", "i"], "the other foot goes round the ball without a kick of its own")
	await seconds(0.3)
	check(p.play.mode == Freestyle.Mode.AIR and p.play.combo.sequence.size() == 1, "it counts")


## Letting go of the button in time is what makes a drawn trick a good one.
func test_letting_go() -> void:
	floor_box()
	var got := {}
	for when: float in [-0.05, -0.4, 0.5]:
		var p := await _juggling(Vector3(when * 40.0, 0, 0))
		p.play.trick_done.connect(func(_t: Trick, q: int) -> void: got[when] = q)
		for i in 3:
			p.play.draw("trick", OUT)
		await until(func() -> bool: return p.play.cur != null and p.play.t >= when if when > -0.3 else true, 2.0)
		p.play.lift("trick")
		await seconds(1.2)
	check(got.get(-0.05) == 3 and got.get(-0.4) == 1 and got.get(0.5) == 1, "perfect at the contact, just good otherwise: %s" % got)


func test_under_the_ball() -> void:
	floor_box()
	for row: Array in [[LEFT, &"side_flip", 1.0], [RIGHT, &"side_flip", -1.0], [UP, &"high_backflip", 0.0], [OUT, &"jump_spin", 0.0]]:
		var p := await _juggling(Vector3(row[2] * 20.0, 0, float(row[1].length()) * 4.0))
		var from := p.global_transform
		_draw(p, "jump", [row[0]])
		await until(func() -> bool: return p.play.cur != null and p.play.cur.clip == row[1], 2.0)
		if not check(p.play.cur != null and p.play.cur.clip == row[1], "%s starts" % row[1]):
			continue
		await until(func() -> bool: return p.play.t > 0.4, 2.0)
		check(p.avatar.motion.clip == row[1], "%s: the recording plays" % row[1])
		await until(func() -> bool: return p.play.cur == null, 3.0)
		var moved := from.basis.inverse() * (p.global_position - from.origin)
		check(moved.x * row[2] >= 0.0 and (row[2] == 0.0 or absf(moved.x) > 0.5), "%s goes to the side that was drawn: %.2f" % [row[1], moved.x])
		await seconds(0.05)
		var f := p.ball.fall(Tricks.FOOT.y)
		var ahead := p.global_transform.affine_inverse() * Vector3(f.x, f.y, f.z)
		check(f.w < 0.6 and absf(ahead.x) < 0.6 and ahead.z > 0.1 and ahead.z < 1.1, "%s: the ball comes down in front of the feet: %s in %.2f s" % [row[1], ahead, f.w])
		check(not p.avatar.gesturing(), "%s: the body is free again" % row[1])


## Draw down to catch, up and down to pass the ball on from part to part.
func test_from_part_to_part() -> void:
	floor_box()
	var p := await _juggling()
	_draw(p, "touch", [DOWN])
	check(await until(func() -> bool: return p.play.mode == Freestyle.Mode.STALL, 2.0), "caught")
	for want: StringName in [&"thigh", &"chest", &"head", &"chest", &"thigh", &"foot"]:
		await seconds(0.35)
		p.play.balance *= 0.2
		_draw(p, "touch", [UP if Freestyle.PARTS.find(want) > Freestyle.PARTS.find(p.play.stall_part) else DOWN])
		check(await until(func() -> bool: return p.play.mode == Freestyle.Mode.STALL and p.play.stall_part == want, 1.5), "on to the %s, it is on the %s" % [want, p.play.stall_part])


func test_a_string_on_the_ground() -> void:
	floor_box()
	var p := new_player()
	await seconds(0.5)
	var landed := _landed(p)
	_draw(p, "trick", [OUT, OUT, OUT, LEFT])
	await seconds(4.0)
	check(landed.size() == 4 and landed[0] != landed[1], "three circles with alternating feet and a way out: %s" % [landed])


## Whichever way the first circle goes, the foot that fits does a scissors.
func test_the_first_circle_is_a_scissors() -> void:
	floor_box()
	for way: Vector2i in [OUT, BACK]:
		var p := new_player(Vector3(way.x * 5, 0, 0))
		await seconds(0.7)
		var landed := _landed(p)
		_draw(p, "trick", [way])
		await seconds(0.9)
		check(landed == [Tricks.get_trick(&"quick_scissors").title], "circle %s: %s" % [way, landed])


## The stick moves and turns the player while the ball stays up.
func test_keeping_it_up_on_the_run() -> void:
	floor_box()
	var p := await _juggling()
	var from := p.global_position
	p.wish = Vector3(1, 0, 0)
	var touches := [0]
	p.play.touched.connect(func(_part: StringName, _side: int, _q: int) -> void: touches[0] += 1)
	for i in 6:
		_draw(p, "touch", [Vector2i.ZERO])
		await until(func() -> bool: return p.play.cur != null and p.play.t >= 0.0, 2.0)
		await until(func() -> bool: return p.play.cur == null, 2.0)
	check(touches[0] >= 6 and p.play.mode == Freestyle.Mode.AIR, "the ball stays up: %d touches" % touches[0])
	check(p.global_position.x - from.x > 4.0, "it goes along: %.1f m" % (p.global_position.x - from.x))
	near(angle_difference(p.heading, PI / 2.0), 0.0, 0.2, "and the body faces that way")


func test_ground_tricks_go_where_the_stick_points() -> void:
	floor_box()
	var ways: Array[Vector3] = []
	for x: float in [-1.0, 0.0, 1.0]:
		var p := new_player(Vector3(x * 20.0, 0, 0))
		await seconds(0.5)
		p.play.perform(&"stepover", 1)
		await until(func() -> bool: return p.play.cur != null, 1.0)
		p.wish = Vector3(x, 0, 0.3) if x != 0.0 else Vector3.ZERO
		await until(func() -> bool: return p.play.cur == null or p.play.t > p.play.cur.leaves + 0.05, 1.5)
		ways.append(p.ball.linear_velocity)
	check(ways[0].x < ways[1].x - 0.4 or ways[2].x > ways[1].x + 0.4, "%s" % [ways])
	check(ways[2].x > ways[0].x + 1.0, "left and right differ: %s" % [ways])


## What fingers draw: circles of any size, swipes, corners, and presses that slip a little.
func test_reading_strokes() -> void:
	var arc := func(center: Vector2, r: float, from: float, turns: float, wobble := 0.0) -> Array[Vector2]:
		var out: Array[Vector2] = []
		for i in int(absf(turns) * 22) + 1:
			var a := from + i / 22.0 * TAU * signf(turns)
			out.append(center + Vector2.from_angle(a) * (r + sin(i * 2.7) * wobble) * Vector2(1.0, 0.8))
		return out
	var line := func(a: Vector2, b: Vector2) -> Array[Vector2]:
		var out: Array[Vector2] = []
		for i in 9:
			out.append(a.lerp(b, i / 8.0))
		return out
	for r: float in [28.0, 45.0, 80.0, 130.0]:
		for from: float in [0.0, 1.3, 2.9, 4.4]:
			check(_read(arc.call(Vector2.ZERO, r, from, 1.0, r * 0.05)) == [OUT], "one circle of %d from %.1f: %s" % [r, from, _read(arc.call(Vector2.ZERO, r, from, 1.0, r * 0.05))])
			check(_read(arc.call(Vector2.ZERO, r, from, -3.0)) == [BACK, BACK, BACK], "three circles the other way: %s" % [_read(arc.call(Vector2.ZERO, r, from, -3.0))])
	for i in 8:
		var way := Vector2.from_angle(i * PI / 4.0 + 0.2)
		var want := Vector2i(roundi(cos(i * PI / 4.0)), -roundi(sin(i * PI / 4.0)))
		for far: float in [55.0, 260.0]:
			check(_read(line.call(Vector2.ZERO, way * far)) == [want], "a swipe of %d that way: %s, not %s" % [far, want, _read(line.call(Vector2.ZERO, way * far))])
	var zigzag: Array[Vector2] = line.call(Vector2.ZERO, Vector2(120, 0))
	zigzag.append_array(line.call(Vector2(120, 0), Vector2(0, 10)))
	check(_read(zigzag) == [Vector2i(1, 0), Vector2i(-1, 0)], "there and back are two swipes: %s" % [_read(zigzag)])
	check(_read(line.call(Vector2.ZERO, Vector2(12, 9))).is_empty(), "a press that slips is a press")


func _read(points: Array[Vector2]) -> Array[Vector2i]:
	var stroke := Stroke.new()
	var out: Array[Vector2i] = []
	for p in points:
		out.append_array(stroke.feed(p))
	out.append_array(stroke.finish())
	return out


## A thumb that trembles must not lose the trick the press asked for.
func test_a_slip_is_still_a_press() -> void:
	floor_box()
	var p := await _juggling()
	await until(func() -> bool: return p.ball.fall(Tricks.FOOT.y).w < 0.16, 2.0)
	p.play.press("trick", false, "N")
	await seconds(0.03)
	p.play.sketch("trick")
	await seconds(0.03)
	p.play.lift("trick")
	await seconds(0.5)
	check(p.play.combo.sequence.has(&"crossover"), "%s" % [p.play.combo.sequence])
