extends "res://tests/test_case.gd"
## The rules of the challenge framework: valid data, and no reward for anything but doing it.

func _stage(c: Challenge) -> ChallengeRunner:
	floor_box(null, c.at)
	var p := new_player(c.at)
	var course := Course.new()
	add_child(course)
	var r := ChallengeRunner.new()
	r.player = p
	r.course = course
	add_child(r)
	return r


func _make(d: Dictionary) -> Challenge:
	return ChallengeLibrary._build({"id": &"test", "title": "Test"}.merged(d))


func test_catalogue() -> void:
	var all := ChallengeLibrary.all()
	var ids := {}
	var kinds := {}
	check(all.size() >= 15, "at least 15 challenges, there are %d" % all.size())
	for c in all:
		check(not ids.has(c.id), "%s has an id of its own" % c.title)
		ids[c.id] = true
		kinds[c.kind] = true
	check(kinds.size() == Challenge.Kind.size(), "every kind of challenge exists")
	var days: Array[Challenge] = []
	for i in ChallengeLibrary.DAILY.size():
		days.append(ChallengeLibrary.daily(Time.get_date_string_from_unix_time(i * 86400)))
	for c: Challenge in all + days:
		for id in c.after:
			check(ids.has(id), "%s waits for an existing challenge (%s)" % [c.title, id])
			check(ChallengeLibrary.find(id).tier <= c.tier, "%s does not wait for something that opens later" % c.title)
		check(c.xp > 0 and c.brief != "" and not c.stages.is_empty(), "%s has a reward, a text and a task" % c.title)
		for d in c.stages:
			var o := Objective.make(d)
			check(o.text != "" and o.goal > 0.0 and not o.done(), "%s: stage has a text and starts unfinished" % c.title)
			for id: StringName in d.get("ids", []):
				check(Tricks.get_trick(id).tier <= c.tier, "%s asks for %s, which its players know" % [c.title, id])
			if d.do == "unique":
				var known := Tricks.all.filter(func(t: Trick) -> bool: return t.tier <= c.tier and not t.is_basic() and (o.category < 0 or t.category == o.category)).size()
				check(known >= o.goal, "%s asks for %d different tricks, its players know %d" % [c.title, o.goal, known])


func test_standing_still_earns_nothing() -> void:
	for c in ChallengeLibrary.all():
		var r := _stage(c)
		r.start(c)
		await seconds(3)
		check(r.running() and r.stage == 0 and r.objective.progress < 0.01 and not Progress.passed(c.id), "%s: being there is not enough" % c.title)
		for n in get_children():
			n.free()


func test_gates_need_the_ball() -> void:
	var c := _make({"stages": [{"do": "gates", "width": 2.0, "points": [Vector3(0, 0, 4), Vector3(0, 0, 8)]}]})
	var r := _stage(c)
	r.start(c)
	await seconds(1.6)
	var p := r.player
	p.ball.place(Vector3(6, 0.12, 0))
	p.wish = Vector3.BACK
	await seconds(3.2)
	check(p.global_position.z > 8.0 and r.objective.progress == 0.0, "walking through without the ball does not count")
	r.restart()
	await seconds(1.6)
	p.ball.place(Vector3(0, 0.3, 1), Vector3(0, 2, 16))
	p.wish = Vector3.ZERO
	await seconds(1.0)
	check(r.objective.progress == 0.0, "nor does shooting the ball through")
	r.restart()
	await seconds(1.6)
	p.wish = Vector3.BACK
	await seconds(3.4)
	check(r.state == ChallengeRunner.State.DONE and r.result.xp > 0, "dribbling through does")


func test_time_drops_area_and_floor() -> void:
	var c := _make({"time": 2.0, "stages": [{"do": "touches", "goal": 5}]})
	var r := _stage(c)
	var ends := []
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, result: Dictionary) -> void: ends.append([passed, result.reason, result.xp]))
	r.start(c)
	await seconds(4)
	check(ends == [[false, "Out of time", 0]], "time runs out: %s" % [ends])

	ends.clear()
	r.start(_make({"lives": 2, "stages": [{"do": "touches", "goal": 50}]}))
	for i in 2:
		await until(func() -> bool: return r.running() and r.player.play.mode == Freestyle.Mode.GROUND and not r.player.play.busy() and not r.player.play.ball_in_air(), 5.0)
		r.player.play.perform(&"toe_flick")
		await seconds(2.5)
		check(r.drops == i + 1, "drop %d is counted, got %d" % [i + 1, r.drops])
	check(ends.size() == 1 and not ends[0][0], "the second drop ends it: %s" % [ends])

	ends.clear()
	r.start(_make({"area": 2.0, "stages": [{"do": "touches", "goal": 5}]}))
	await seconds(1.6)
	r.player.wish = Vector3.BACK
	await seconds(2.5)
	r.player.wish = Vector3.ZERO
	check(ends.size() == 1 and "circle" in ends[0][1], "leaving the circle ends it: %s" % [ends])

	ends.clear()
	r.start(_make({"no_ground": true, "stages": [{"do": "touches", "goal": 5}]}))
	await seconds(2)
	check(ends.is_empty(), "the ball may start on the floor")
	r.player.play.perform(&"toe_flick")
	await seconds(2)
	check(ends.size() == 1 and "floor" in ends[0][1], "a bounce ends it: %s" % [ends])


## Objectives fed by hand: what counts and what does not.
func test_objectives() -> void:
	var atw := Tricks.get_trick(&"around_the_world")
	var cross := Tricks.get_trick(&"crossover")
	var step := Tricks.get_trick(&"stepover")
	var o := Objective.make({"do": "touches", "goal": 4, "alternate": true})
	for side: int in [0, 0, 1, 1]:
		o.touched(&"foot", side, 2)
	check(o.progress == 2.0, "the same foot twice counts once")
	o.dropped()
	check(o.progress == 0.0, "a drop starts it over")
	o = Objective.make({"do": "touches", "goal": 3, "parts": [&"head"]})
	o.touched(&"foot", 0, 3)
	o.touched(&"head", 0, 3)
	o.touched(&"foot", 0, 3)
	o.touched(&"head", 0, 3)
	check(o.progress == 2.0, "feet may set up headers but earn nothing")
	o.touched(&"thigh", 0, 3)
	check(o.progress == 0.0, "other parts break the run")
	o = Objective.make({"do": "sequence", "ids": [&"around_the_world", &"crossover"]})
	o.landed(atw, 2)
	o.landed(step, 2)
	check(o.progress == 0.0, "a wrong trick breaks a sequence")
	o.landed(atw, 2)
	o.landed(cross, 2)
	check(o.done(), "the right order completes it")
	o = Objective.make({"do": "unique", "goal": 3, "repeats": 1})
	for t: Trick in [atw, cross, atw]:
		o.landed(t, 2)
	check(o.progress == 0.0, "too many repeats start it over")
	o = Objective.make({"do": "bank", "points": 100, "unique": 2})
	var c := Combo.new()
	c.add(atw, 3)
	o.banked(c, 500, true)
	check(not o.done(), "one trick is not two")
	c.add(cross, 3)
	o.banked(c, 500, false)
	check(not o.done(), "a dropped combo is not a clean finish")
	o.banked(c, 90, true)
	check(not o.done(), "too few points")
	o.banked(c, 500, true)
	check(o.done(), "all of it passes")
	o = Objective.make({"do": "hold", "part": &"foot", "goal": 2})
	o.held(&"thigh", 5.0, 0.1)
	check(not o.done(), "the wrong body part does not count")
	o.held(&"foot", 2.0, 0.1)
	check(o.done(), "the right one does")
	o = Objective.make({"do": "targets", "points": [[0, 1, 0, 0.5], [3, 1, 0, 0.5]]})
	o.hit(Vector3(0, 1.2, 0))
	o.hit(Vector3(0, 1.2, 0))
	o.hit(Vector3(1.5, 1, 0))
	check(o.progress == 1.0, "each disc counts once and misses do not")
