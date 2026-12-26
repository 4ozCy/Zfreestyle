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
	await seconds(3.0)
	check(landed.size() == 4 and landed[0] != landed[1], "three circles with alternating feet and a way out: %s" % [landed])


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
		await until(func() -> bool: return p.play._pushed, 1.0)
		await seconds(0.05)
		ways.append(p.ball.linear_velocity)
	check(ways[0].x < ways[1].x - 0.4 or ways[2].x > ways[1].x + 0.4, "%s" % [ways])
	check(ways[2].x > ways[0].x + 1.0, "left and right differ: %s" % [ways])
