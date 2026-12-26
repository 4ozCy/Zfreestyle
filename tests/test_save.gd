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
