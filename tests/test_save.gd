extends "res://tests/test_case.gd"
## Progress and settings on disk, including damaged files.

func test_round_trip() -> void:
	Progress.reset()
	Progress.add_xp(1500)
	Progress.scored()
	Progress.wear("top", "Vest")
	Progress.wear("top_color", Color("c4503c"))
	Progress._on_trick_landed(Tricks.get_trick(&"crossover"), 3)
	var c := ChallengeLibrary.find(&"first_touches")
	Progress.record(c, true, 340)
	var before: Dictionary = Progress.data.duplicate(true)
	Progress.save()
	Progress.data = {}
	Progress.reload()
	for key: String in before:
		check(str(Progress.data.get(key)) == str(JSON.parse_string(JSON.stringify(before[key]))) or str(Progress.data.get(key)) == str(before[key]), "%s survives saving" % key)
	check(Progress.passed(&"first_touches") and Progress.best(&"first_touches") == 340, "challenge results survive")
	check(Progress.tier() == 1, "tier follows from the experience")
	check(Progress.look().top_color.is_equal_approx(Color("c4503c")), "colours survive")


func test_rewards_are_paid_once() -> void:
	Progress.reset()
	var c := ChallengeLibrary.find(&"first_touches")
	check(Progress.record(c, false, 50).xp == 0, "a failed run pays nothing")
	var first := Progress.record(c, true, 100)
	var again := Progress.record(c, true, 200)
	check(first.xp == c.xp and first.coins == c.coins, "the first pass pays")
	check(again.xp == 0 and again.coins == 0, "the second does not")
	check(again.record and Progress.best(c.id) == 200, "but counts as a record")
	var daily := ChallengeLibrary.daily("2026-03-02")
	check(Progress.record(daily, true, 10).xp == daily.xp and Progress.record(daily, true, 10).xp == 0, "the daily challenge pays once a day")
	Progress.data.daily.date = "2000-01-01"
	check(Progress.record(daily, true, 10).xp == daily.xp, "and again on another day")


func test_shop() -> void:
	Progress.reset()
	var vest := Closet.find("top", "Vest")
	Progress.data.coins = vest.price - 1
	check(not Progress.buy(vest) and not Progress.owns(vest), "too few coins")
	Progress.data.coins = vest.price + 5
	check(Progress.buy(vest) and Progress.owns(vest) and Progress.data.coins == 5, "bought and paid")
	check(not Progress.buy(vest) and Progress.data.coins == 5, "not sold twice")
	check(not Progress.owns(Closet.find("top", "Hoodie")), "prizes are not for sale")
	Progress.record(ChallengeLibrary.find(&"keep_up_30"), true, 1)
	check(Progress.owns(Closet.find("top", "Hoodie")), "but won by passing their challenge")


func test_the_golden_ball() -> void:
	Progress.reset()
	var gold := Closet.find("ball", "gold")
	check(not Progress.owns(gold), "not from the start")
	for i in gold.goals:
		Progress.scored()
	check(Progress.owns(gold), "a hundred goals earn it")
	Progress.reset()
	Progress.data.pickups = range(24)
	check(Progress.owns(gold), "and whoever found them all in the city keeps it")


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_damaged_files() -> void:
	Progress.reset()
	Progress.add_xp(777)
	Progress.save()
	Progress.save()  # now the backup holds the same career
	_write(Progress.path, "{ \"xp\": 12, \"coi")
	Progress.reload()
	check(Progress.data.xp == 777, "a cut-off save falls back to the backup, got %s" % Progress.data.xp)
	check(FileAccess.file_exists(Progress.path + ".corrupt"), "the damaged file is kept")
	for text: String in ["", "null", "[1,2]", "\u0001\u0002garbage", "{\"xp\": \"many\", \"stats\": 5, \"tricks\": {\"crossover\": 7, \"nonsense\": {}}, \"position\": [1, null, \"x\", 2], \"coins\": -50}"]:
		_write(Progress.path, text)
		DirAccess.remove_absolute(Progress.path + ".bak")
		Progress.reload()
		check(Progress.data.xp == 0 and Progress.data.coins >= 0 and Progress.data.stats is Dictionary and Progress.data.tricks.is_empty(), "survives: %s" % text.left(30).c_escape())
		check(Progress.data.keys().size() == Progress.DEFAULTS.size(), "and has every field")
	_write(Progress.path, "{\"xp\": 90, \"challenges\": {\"first_touches\": 4, \"keep_up_30\": {\"passed\": true}, \"basics\": {\"best\": \"x\", \"tries\": 3}}}")
	Progress.reload()
	check(Progress.data.xp == 90 and Progress.passed(&"keep_up_30") and not Progress.passed(&"first_touches"), "one damaged entry does not cost the others")
	for id: StringName in [&"first_touches", &"keep_up_30", &"basics"]:
		Progress.record(ChallengeLibrary.find(id), true, 5)
		check(Progress.best(id) == 5, "%s can be played on" % id)
	Progress.reset()


func test_lines_of_your_own_are_kept() -> void:
	Progress.reset()
	for code: String in ["oc", "o"]:
		Events.trick_landed.emit(Tricks.line(code), 2)
	Progress.data.tricks["line_oxo"] = {"landed": 1, "points": 3}
	Progress.data.tricks["line_ooooooooo"] = {"landed": 1, "points": 3}
	Progress.save()
	Tricks.by_id.erase(&"line_oc")  # the way it is after a start
	Progress.reload()
	check(Progress.own_lines().map(func(t: Trick) -> String: return t.title) == ["Touzani Around the World"], "only the real one: %s" % [Progress.data.tricks.keys()])
	check(Progress.landed_count() == 1, "and it does not count as one of the catalogue")
	Progress.reset()


func test_settings_and_bindings() -> void:
	Settings.set_value("swipe_sensitivity", 1.7)
	Settings.set_value("shortcuts", ["crossover", "stepover", "roulette"])
	var k := InputEventJoypadButton.new()
	k.button_index = JOY_BUTTON_LEFT_STICK
	Settings.rebind("jump", k)
	var taken := InputEventJoypadButton.new()
	taken.button_index = JOY_BUTTON_Y
	check(Settings.rebind("trickbook", taken) == "interact", "taking a used button names the action that lost it")
	Settings.save()
	Settings.reset_bindings()
	Settings.set_value("swipe_sensitivity", 1.0)
	Settings.reload()
	near(Settings.values.swipe_sensitivity, 1.7, 0.001, "value survives")
	check(Settings.values.shortcuts[2] == "roulette", "shortcuts survive")
	check(InputMap.event_is_action(k, "jump") and InputMap.event_is_action(taken, "trickbook") and not InputMap.event_is_action(taken, "interact"), "bindings survive")
	Settings.reset_bindings()
	check(InputMap.event_is_action(taken, "interact"), "reset restores the defaults")
	_write(Settings.path, "{\"assist\": 99, \"master\": 5, \"render_scale\": 0, \"shortcuts\": [\"crossover\"], \"bindings\": {\"jump\": [\"bad\", {\"pad\": 7}], \"touch\": 3}}")
	Settings.reload()
	check(Settings.values.assist == 2 and Settings.values.master == 1.0 and Settings.values.render_scale == 0.45, "out-of-range values are clamped")
	check(not InputMap.action_get_events("touch").is_empty(), "nonsense bindings leave the defaults")
	check(Settings.values.shortcuts.size() == 3, "there are always three shortcuts")
	_write(Settings.path, "{\"version\": 2, \"shadows\": 2, \"effects_quality\": 2, \"render_scale\": 1.0, \"swipe_sensitivity\": 1.4}")
	Settings.reload()
	check(Settings.values.effects_quality == Settings.DEFAULTS.effects_quality and Settings.values.render_scale == Settings.DEFAULTS.render_scale, "graphics from before the speed test start over")
	near(Settings.values.swipe_sensitivity, 1.4, 0.001, "everything else in an older save is kept")
	DirAccess.remove_absolute(Settings.path)
	Settings.reload()


func test_a_cup_is_drawn_and_played() -> void:
	Progress.reset()
	check(not Cup.open(), "closed for beginners")
	for id: StringName in Cup.OPENS:
		Progress.record(ChallengeLibrary.find(id), true, 1)
	check(Cup.open(), "open after one duel and one battle")
	for n in 20:
		Cup.draw()
		var seats: Array = Progress.data.cup.seats
		check(seats.size() == 8 and seats.all(func(id: String) -> bool: return seats.count(id) == 1), "eight different names")
		check(seats[0] == Cup.YOU and seats.find("vega") >= 4 and Rivals.TABLE[StringName(seats[1])].level < 2, "a soft start, the best in the other half")
	var coins: int = Progress.data.coins
	for r in 3:
		var tie := Cup.tie()
		check(tie.heading == Cup.ROUNDS[r] and tie.stages.size() == 1 and tie.id == Cup.ID, "%s against %s" % [tie.heading, tie.title])
		check(ChallengeLibrary.find(tie.rival).id != Cup.ID, "which does not change the rival's own challenge")
		var result := Progress.record(tie, true, 0, [3, 1])
		check(result.coins == Cup.COINS[r] and (result.items.size() == 1) == (r == 2), "pays %d coins" % result.coins)
		check(Progress.data.cup.ties.filter(func(score: Array) -> bool: return not score.is_empty()).size() == [4, 6, 7][r], "and the whole round is played")
	check(Cup.won() and not Cup.running() and Progress.data.cup.titles == 1 and Progress.data.coins >= coins + 680, "three wins are the cup")
	check(Progress.owns(Closet.find("ball", "cup")) and Progress.passed_count() == 2, "with its ball, and it is not one of the challenges")
	Cup.draw()
	Progress.record(Cup.tie(), true, 0, [3, 1])
	Progress.record(Cup.tie(), false, 0, [2, 2])
	var score: Array = Progress.data.cup.ties[Cup.FIRST[1]]
	check(score[0] == 0 and score[1] in [3, 5], "leaving counts as a defeat (%d : %d)" % [score[0], score[1]])
	check(not Cup.running() and not Cup.won() and Cup.winner(6) in Rivals.TABLE and Cup.stage() == 1, "then somebody else wins")
	check(Progress.data.cup.titles == 1, "and the old title stays")


func test_a_damaged_cup_is_drawn_again() -> void:
	Progress.reset()
	Cup.draw()
	Cup.book(true, [5, 2])
	var good: Dictionary = JSON.parse_string(JSON.stringify(Progress.data.cup))  # numbers come back as floats
	Cup.repair(good)
	check(good.seats.size() == 8, "a sound one goes on")
	var spoil := {
		"a name is gone": func(c: Dictionary) -> void: c.seats[3] = "nobody", "somebody plays twice": func(c: Dictionary) -> void: c.seats[3] = c.seats[2],
		"too few": func(c: Dictionary) -> void: c.seats.pop_back(), "a number for a name": func(c: Dictionary) -> void: c.seats[0] = 4.0, "a draw": func(c: Dictionary) -> void: c.ties[1] = [2.0, 2.0],
		"words for goals": func(c: Dictionary) -> void: c.ties[1] = ["a", "b"], "a hole": func(c: Dictionary) -> void: c.ties[1] = [], "a round ahead": func(c: Dictionary) -> void: c.ties[6] = [5.0, 1.0],
		"no list": func(c: Dictionary) -> void: c.ties[1] = 3.0, "out but going on": func(c: Dictionary) -> void: c.ties[0] = [1.0, 5.0],
	}
	for what: String in spoil:
		var bad := good.duplicate(true)
		spoil[what].call(bad)
		Cup.repair(bad)
		check(bad.seats.is_empty() and bad.ties.is_empty(), what)
	Progress.reset()
